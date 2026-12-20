from __future__ import annotations

import asyncio
import base64
import hashlib
import hmac
import json
import logging
import os
import secrets
import time
from collections import defaultdict, deque
from datetime import datetime, timezone
from typing import Any

import httpx
from fastapi import Request

LOGGER = logging.getLogger("seismik.support")

PROJECT = os.getenv("GOOGLE_CLOUD_PROJECT", "seismik-15bbb")
DATABASE = os.getenv("SUPPORT_FIRESTORE_DATABASE", "abuse-cases")
API_BASE = os.getenv("SUPPORT_API_BASE", "https://internal.api.seismik.org")
API_AUDIENCE = os.getenv("SUPPORT_API_AUDIENCE", "https://seismik-api-izkzxyaukq-ue.a.run.app")
SUPPORT_EMAIL = os.getenv("SUPPORT_EMAIL", "support@seismik.org")
MAIL_FROM = os.getenv("SUPPORT_MAIL_FROM", "Seismik Soporte <noreply@seismik.org>")
RESEND_KEY = os.getenv("RESEND_API_KEY", "").strip()
INTERNAL_SECRET = os.getenv("SEISMIK_SUPPORT_INTERNAL_SECRET", "").strip()
EDGE_SECRET = os.getenv("SEISMIK_EDGE_ORIGIN_SECRET", "").strip()
TOKEN_SECRET = os.getenv("SUPPORT_TOKEN_SECRET", "").strip()
TOKEN_TTL = 1800

_hits: dict[str, deque[float]] = defaultdict(deque)
_salt = {"day": -1, "value": b""}
_state: dict[str, Any] = {}


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def email_ref(email: str) -> str:
    return hashlib.sha256(email.strip().lower().encode()).hexdigest()[:16]


def client_key(request: Request) -> str:
    day = int(time.time()) // 86_400
    if _salt["day"] != day:
        _salt.update(day=day, value=secrets.token_bytes(16))
    ip = request.headers.get("cf-connecting-ip") or (request.client.host if request.client else "?")
    return hashlib.sha256(_salt["value"] + ip.encode()).hexdigest()[:20]


def limited(key: str, limit: int, window: int) -> bool:
    now = time.monotonic()
    hits = _hits[key]
    while hits and now - hits[0] > window:
        hits.popleft()
    if len(hits) >= limit:
        return True
    hits.append(now)
    if len(_hits) > 5000:
        for stale in [k for k, v in _hits.items() if not v or now - v[-1] > window][:1000]:
            _hits.pop(stale, None)
    return False


def db():
    if "db" not in _state:
        from google.cloud import firestore

        _state["db"] = firestore.AsyncClient(project=PROJECT, database=DATABASE)
    return _state["db"]


async def vertex_token() -> str:
    import google.auth
    import google.auth.transport.requests

    def refresh() -> str:
        creds = _state.get("creds")
        if creds is None:
            creds, _ = google.auth.default(scopes=["https://www.googleapis.com/auth/cloud-platform"])
            _state["creds"] = creds
        if not creds.valid:
            creds.refresh(google.auth.transport.requests.Request())
        return str(creds.token)

    return await asyncio.to_thread(refresh)


async def identity_token(audience: str) -> str:
    import google.auth.transport.requests
    from google.oauth2 import id_token

    return await asyncio.to_thread(id_token.fetch_id_token, google.auth.transport.requests.Request(), audience)


async def api_post(path: str, body: dict[str, Any]) -> dict[str, Any]:
    if not INTERNAL_SECRET:
        return {"error": "not_configured"}
    headers = {"X-Support-Internal": INTERNAL_SECRET}
    if EDGE_SECRET:
        headers["X-Seismik-Origin-Auth"] = EDGE_SECRET
    try:
        headers["X-Serverless-Authorization"] = "Bearer " + await identity_token(API_AUDIENCE)
    except Exception:
        LOGGER.warning("Sin identidad de Cloud Run para llamar al API")
    try:
        async with httpx.AsyncClient(timeout=20) as client:
            response = await client.post(f"{API_BASE}{path}", json=body, headers=headers)
        if response.status_code != 200:
            return {"error": f"http_{response.status_code}"}
        return response.json()
    except (httpx.HTTPError, ValueError):
        return {"error": "unreachable"}


async def send_mail(to: str, subject: str, text: str) -> bool:
    if not RESEND_KEY:
        return False
    payload = {"from": MAIL_FROM, "to": [to], "subject": subject, "text": text}
    try:
        async with httpx.AsyncClient(timeout=10) as client:
            sent = await client.post(
                "https://api.resend.com/emails", json=payload, headers={"Authorization": f"Bearer {RESEND_KEY}"}
            )
        if sent.status_code >= 300:
            LOGGER.warning("Resend rechazó un correo con estado %s", sent.status_code)
            return False
        return True
    except httpx.HTTPError:
        LOGGER.warning("No se pudo enviar un correo")
        return False


async def audit(actor: str, action: str, email: str, result: dict[str, Any], case_id: str | None = None) -> None:
    entry = {
        "at": now_iso(),
        "actor": actor,
        "action": action,
        "subject": email_ref(email),
        "case_id": case_id,
        "result": {k: v for k, v in result.items() if isinstance(v, (bool, int, float, str))},
    }
    try:
        await db().collection("support_audit").add(entry)
    except Exception:
        LOGGER.exception("No se pudo registrar la auditoría")


def _b64(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).rstrip(b"=").decode()


def _unb64(text: str) -> bytes:
    return base64.urlsafe_b64decode(text + "=" * (-len(text) % 4))


def make_token(email: str) -> str:
    body = _b64(json.dumps({"v": 1, "e": email.strip().lower(), "exp": int(time.time()) + TOKEN_TTL}).encode())
    signature = _b64(hmac.new(TOKEN_SECRET.encode(), body.encode(), hashlib.sha256).digest())
    return f"{body}.{signature}"


def read_token(token: str | None) -> str | None:
    if not token or not TOKEN_SECRET or token.count(".") != 1:
        return None
    body, signature = token.split(".")
    expected = _b64(hmac.new(TOKEN_SECRET.encode(), body.encode(), hashlib.sha256).digest())
    if not hmac.compare_digest(signature, expected):
        return None
    try:
        claims = json.loads(_unb64(body))
    except ValueError:
        return None
    if claims.get("v") != 1 or int(claims.get("exp", 0)) < int(time.time()):
        return None
    return str(claims.get("e") or "") or None
