"""Cuenta Seismik dentro de la app móvil.

La sesión de dispositivo identifica una instalación; la cuenta identifica a una
persona. Búsqueda de familiares necesita la segunda: el círculo debe seguir a
la persona si cambia de teléfono o reinstala la app, y el nombre que ve su
familia proviene de un inicio de sesión verificado.

La sesión se emite en ``/v1/oauth/mobile/exchange`` y la app la envía en
``X-Seismik-Account-Session``.
"""
from __future__ import annotations

import json
from dataclasses import dataclass
from typing import cast

from fastapi import Header, HTTPException, Request, status
from redis.asyncio import Redis

ACCOUNT_SESSION_HEADER = "X-Seismik-Account-Session"


@dataclass(frozen=True)
class AccountPrincipal:
    uid: str
    email: str
    name: str


def mobile_session_key(token: str) -> str:
    return f"seismik:oauth:mobile-session:{token}"


def account_devices_key(uid: str) -> str:
    """Teléfonos donde la persona inició sesión: destino de los avisos familiares."""
    return f"seismik:account:devices:{uid}"


def account_suspension_key(uid: str) -> str:
    """Pausa cautelar de toda la cuenta por un reporte de abuso (máximo 72 horas, vence sola)."""
    return f"seismik:account:suspended:{uid}"


def device_account_key(device_id: str) -> str:
    return f"seismik:device:account:{device_id}"


async def require_account_session(
    request: Request,
    x_account_session: str | None = Header(default=None, alias=ACCOUNT_SESSION_HEADER),
) -> AccountPrincipal:
    if not x_account_session:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED, detail="Account session required"
        )
    redis: Redis = request.app.state.redis
    key = mobile_session_key(x_account_session)
    raw = await redis.get(key)
    user = json.loads(raw) if raw else {}
    uid = str(user.get("uid") or "")
    if not uid:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED, detail="Account session expired"
        )
    from api.firebase_login import validate_session

    await validate_session(request, user)
    # La pausa cautelar corta el uso social de la cuenta. Quedan fuera borrar la cuenta (derechos del titular)
    # y «Estoy bien / Necesito ayuda», que nunca se bloquea por seguridad de quien lo envíe.
    if (
        request.method != "DELETE"
        and not (request.method == "PUT" and request.url.path == "/v1/family/status")
        and await redis.exists(account_suspension_key(uid))
    ):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="account_suspended")
    if request.url.path.startswith("/v1/family") and request.method != "DELETE":
        from api.parental_authorizations import check_account_purpose

        await check_account_purpose(redis, uid, "family")
    await redis.expire(key, request.app.state.settings.mobile_account_session_ttl_seconds)
    return AccountPrincipal(
        uid=uid,
        email=str(user.get("email") or ""),
        name=str(user.get("name") or ""),
    )


async def link_device(redis: Redis, uid: str, device_id: str) -> None:
    """Asocia el teléfono a la cuenta; un teléfono pertenece a una sola cuenta."""

    previous = await redis.get(device_account_key(device_id))
    pipe = redis.pipeline(transaction=True)
    if previous and str(previous) != uid:
        pipe.srem(account_devices_key(str(previous)), device_id)
    pipe.sadd(account_devices_key(uid), device_id)
    pipe.set(device_account_key(device_id), uid)
    parental = await redis.get(f"seismik:privacy:parental-device:{device_id}")
    if parental:
        import hashlib
        from api.parental_authorizations import PREFIX, _read

        grant = await _read(redis, str(parental))
        account_hash = hashlib.sha256(uid.encode()).hexdigest()
        if grant.get("guardian_hash") == account_hash:
            raise HTTPException(403, "El representante y el menor deben usar cuentas separadas")
        binding = PREFIX + "child-account:" + str(parental)
        await redis.set(binding, account_hash, nx=True, ex=365 * 86400)
        if await redis.get(binding) != account_hash:
            raise HTTPException(403, "La autorización parental pertenece a otra cuenta")
        pipe.set(f"seismik:privacy:minor-account:{uid}", parental)
    await pipe.execute()


async def unlink_device(redis: Redis, uid: str, device_id: str) -> None:
    owner = await redis.get(device_account_key(device_id))
    pipe = redis.pipeline(transaction=True)
    pipe.srem(account_devices_key(uid), device_id)
    if owner is not None and str(owner) == uid:
        pipe.delete(device_account_key(device_id))
    await pipe.execute()


async def devices_for_account(redis: Redis, uid: str) -> set[str]:
    members = cast(set[str], await redis.smembers(account_devices_key(uid)))
    return {str(item) for item in members}
