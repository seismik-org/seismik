"""Durable copy of Admin second factors.

Redis is a cache: a restart of the Memorystore instance (or a lost RDB window)
must never erase an administrator's authenticator or passkeys and force a new
enrollment. Every change is mirrored to Firestore and restored on a cache miss.
The TOTP secret stays Fernet-encrypted; recovery codes stay hashed.
"""
from __future__ import annotations

import asyncio
import hashlib
import logging
import time
from typing import Any

from redis.asyncio import Redis

LOG = logging.getLogger("seismik.admin.vault")
COLLECTION = "seismik_admin_security"
MISS_PREFIX = "seismik:admin:vault-miss:"
MFA_PREFIX = "seismik:admin:mfa:"
PASSKEY_PREFIX = "seismik:admin:passkeys:"
BINDING_PREFIX = "seismik:admin:identity:"


def _digest(value: str) -> str:
    return hashlib.sha256(value.encode()).hexdigest()


def _collection(app: Any) -> Any | None:
    state = app.state
    if hasattr(state, "admin_vault"):
        return state.admin_vault
    settings = getattr(state, "settings", None)
    if settings is None or settings.environment.lower() == "development":
        state.admin_vault = None
        return None
    try:
        from google.cloud import firestore

        client = firestore.Client(project=settings.firebase_web_project_id or None, database="liveahora")
        state.admin_vault = client.collection(COLLECTION)
    except Exception:  # pragma: no cover - depends on cloud credentials
        LOG.exception("admin vault unavailable")
        state.admin_vault = None
    return state.admin_vault


async def persist(app: Any, redis: Redis, identity: str, email: str | None = None) -> None:
    """Mirror the current Redis state of one identity; never fails the request."""
    collection = _collection(app)
    if collection is None:
        return
    try:
        mfa = await redis.get(MFA_PREFIX + identity)
        keys = await redis.hgetall(PASSKEY_PREFIX + identity)
        data: dict[str, Any] = {"mfa": mfa, "passkeys": keys, "updated": int(time.time())}
        if email:
            data["email_ref"] = _digest(email)
        await asyncio.to_thread(collection.document("id-" + identity).set, data)
        if email and mfa:
            await asyncio.to_thread(collection.document("email-" + _digest(email)).set,
                                    {"identity": identity, "updated": int(time.time())})
        await redis.delete(MISS_PREFIX + identity)
    except Exception:
        LOG.exception("admin vault persist failed")


async def restore(app: Any, redis: Redis, identity: str, email: str) -> None:
    """Bring back factors and the email→identity binding after a Redis loss."""
    collection = _collection(app)
    if collection is None or await redis.exists(MFA_PREFIX + identity):
        return
    if await redis.exists(MISS_PREFIX + identity):
        return
    try:
        snap = await asyncio.to_thread(collection.document("id-" + identity).get)
        binding = await asyncio.to_thread(collection.document("email-" + _digest(email)).get)
        pipe = redis.pipeline(transaction=True)
        if binding.exists and (owner := (binding.to_dict() or {}).get("identity")):
            pipe.set(BINDING_PREFIX + _digest(email), owner, nx=True)
        data = snap.to_dict() if snap.exists else {}
        if data.get("mfa"):
            pipe.set(MFA_PREFIX + identity, data["mfa"], nx=True)
            keys = data.get("passkeys") or {}
            if keys and not await redis.exists(PASSKEY_PREFIX + identity):
                pipe.hset(PASSKEY_PREFIX + identity, mapping=keys)
            LOG.warning("admin factors restored from vault")
        else:
            pipe.set(MISS_PREFIX + identity, "1", ex=60)
        await pipe.execute()
    except Exception:
        LOG.exception("admin vault restore failed")

