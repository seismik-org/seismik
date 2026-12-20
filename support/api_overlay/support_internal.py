from __future__ import annotations

import asyncio
import hmac
import json
import logging
import os
from typing import Any, cast

from fastapi import APIRouter, Depends, Header, HTTPException, Request
from pydantic import BaseModel, ConfigDict, Field
from redis.asyncio import Redis

from api.dependencies import get_redis

LOGGER = logging.getLogger("seismik.support_internal")

router = APIRouter(prefix="/v1/account/internal/support", tags=["support-internal"])

EMAIL_PATTERN = r"^[^@\s]{1,64}@[^@\s]{1,200}\.[^@\s]{2,24}$"
SESSION_PREFIX = "seismik:oauth:mobile-session:"
SESSION_SCAN_LIMIT = 50_000


class _Body(BaseModel):
    model_config = ConfigDict(extra="forbid")
    email: str = Field(max_length=254, pattern=EMAIL_PATTERN)


def _require(provided: str | None) -> None:
    secret = os.getenv("SEISMIK_SUPPORT_INTERNAL_SECRET", "").strip().encode()
    if not secret:
        raise HTTPException(503, "Support tools are not configured")
    if not provided or not hmac.compare_digest(provided.encode(), secret):
        raise HTTPException(403, "Not allowed")


async def _resolve(request: Request, redis: Redis, email: str) -> tuple[Any, str] | None:
    from firebase_admin import auth

    from api.firebase_login import _firebase_app, binding_key

    try:
        record = await asyncio.to_thread(auth.get_user_by_email, email.strip().lower(), app=_firebase_app(request))
    except auth.UserNotFoundError:
        return None
    mapped = await redis.get(binding_key(record.uid))
    return record, str(mapped or record.uid)


def _keys(uid: str) -> tuple[str, str]:
    from api.accounts import account_suspension_key
    from api.family import _suspension_key

    return _suspension_key(uid), account_suspension_key(uid)


async def _device_ids(redis: Redis, uid: str) -> set[str]:
    from api.accounts import devices_for_account

    return await devices_for_account(redis, uid)


@router.post("/lookup")
async def lookup(
    payload: _Body,
    request: Request,
    redis: Redis = Depends(get_redis),
    x_support_internal: str | None = Header(default=None),
) -> dict[str, object]:
    _require(x_support_internal)
    resolved = await _resolve(request, redis, payload.email)
    if resolved is None:
        return {"found": False}
    record, uid = resolved
    chat_key, account_key = _keys(uid)
    meta = record.user_metadata
    sessions = 0
    scanned = 0
    async for key in redis.scan_iter(match=SESSION_PREFIX + "*", count=500):
        scanned += 1
        if scanned > SESSION_SCAN_LIMIT:
            break
        raw = await redis.get(key)
        try:
            if raw and str(json.loads(raw).get("uid") or "") == uid:
                sessions += 1
        except ValueError:
            continue
    chat_ttl = int(await redis.ttl(chat_key))
    account_ttl = int(await redis.ttl(account_key))
    return {
        "sessions": sessions,
        "chat_suspension_seconds": max(chat_ttl, 0),
        "account_suspension_seconds": max(account_ttl, 0),
        "in_family_circle": bool(await redis.exists(f"seismik:family:account:{uid}")),
        "found": True,
        "disabled": bool(record.disabled),
        "email_verified": bool(record.email_verified),
        "providers": sorted({p.provider_id for p in record.provider_data}),
        "created_at": meta.creation_timestamp,
        "last_sign_in": meta.last_sign_in_timestamp,
        "devices": len(await _device_ids(redis, uid)),
        "chat_suspended": bool(await redis.exists(chat_key)),
        "account_suspended": bool(await redis.exists(account_key)),
    }


@router.post("/close-sessions")
async def close_sessions(
    payload: _Body,
    request: Request,
    redis: Redis = Depends(get_redis),
    x_support_internal: str | None = Header(default=None),
) -> dict[str, object]:
    _require(x_support_internal)
    resolved = await _resolve(request, redis, payload.email)
    if resolved is None:
        return {"found": False}
    from firebase_admin import auth

    from api.firebase_login import _firebase_app

    record, uid = resolved
    await asyncio.to_thread(auth.revoke_refresh_tokens, record.uid, app=_firebase_app(request))
    removed = 0
    scanned = 0
    async for key in redis.scan_iter(match=SESSION_PREFIX + "*", count=500):
        scanned += 1
        if scanned > SESSION_SCAN_LIMIT:
            break
        raw = await redis.get(key)
        try:
            owner = str(json.loads(raw).get("uid") or "") if raw else ""
        except ValueError:
            continue
        if owner == uid:
            removed += int(await redis.delete(key))
    LOGGER.info("support close-sessions removed=%s", removed)
    return {"found": True, "revoked": True, "sessions_removed": removed}


@router.post("/unlink-devices")
async def unlink_devices(
    payload: _Body,
    request: Request,
    redis: Redis = Depends(get_redis),
    x_support_internal: str | None = Header(default=None),
) -> dict[str, object]:
    _require(x_support_internal)
    resolved = await _resolve(request, redis, payload.email)
    if resolved is None:
        return {"found": False}
    from api.accounts import unlink_device

    _, uid = resolved
    devices = await _device_ids(redis, uid)
    for device_id in devices:
        await unlink_device(redis, uid, device_id)
    LOGGER.info("support unlink-devices count=%s", len(devices))
    return {"found": True, "unlinked": len(devices)}


@router.post("/lift-suspension")
async def lift_suspension(
    payload: _Body,
    request: Request,
    redis: Redis = Depends(get_redis),
    x_support_internal: str | None = Header(default=None),
) -> dict[str, object]:
    _require(x_support_internal)
    resolved = await _resolve(request, redis, payload.email)
    if resolved is None:
        return {"found": False}
    _, uid = resolved
    removed = int(await redis.delete(*_keys(uid)))
    LOGGER.info("support lift-suspension removed=%s", removed)
    return {"found": True, "lifted": removed > 0}
