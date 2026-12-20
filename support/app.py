from __future__ import annotations

import asyncio
import hashlib
import json
import logging
import os
import re
import secrets
import time
from datetime import datetime, timedelta, timezone
from collections import defaultdict, deque
from typing import Any, Literal

import httpx
from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import JSONResponse
from pydantic import BaseModel, ConfigDict, Field

import policy

LOGGER = logging.getLogger("seismik.support")

PROJECT = os.getenv("GOOGLE_CLOUD_PROJECT", "seismik-15bbb")
MODEL = os.getenv("SUPPORT_MODEL", "gemini-3.5-flash-lite")
MODEL_LOCATION = os.getenv("SUPPORT_MODEL_LOCATION", "global")
MAX_TURNS = 14
MAX_CHARS = 1000
DATABASE = os.getenv("SUPPORT_FIRESTORE_DATABASE", "abuse-cases")
SUPPORT_EMAIL = os.getenv("SUPPORT_EMAIL", "support@seismik.org")
MAIL_FROM = os.getenv("SUPPORT_MAIL_FROM", "Seismik Soporte <noreply@seismik.org>")
RESEND_KEY = os.getenv("RESEND_API_KEY", "").strip()
CASE_RETENTION_DAYS = 180
EMAIL_PATTERN = re.compile(r"^[^@\s]{1,64}@[^@\s]{1,200}\.[^@\s]{2,24}$")
PHONE_PATTERN = re.compile(r"^\+?[0-9][0-9 ()-]{6,18}[0-9]$")

app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)

_hits: dict[str, deque[float]] = defaultdict(deque)
_salt = {"day": -1, "value": b""}
_credentials: dict[str, Any] = {}


class Turn(BaseModel):
    model_config = ConfigDict(extra="forbid")
    role: Literal["user", "model"]
    text: str = Field(min_length=1, max_length=MAX_CHARS)


class ChatRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    turns: list[Turn] = Field(min_length=1, max_length=MAX_TURNS)


def _client_key(request: Request) -> str:
    day = int(time.time()) // 86_400
    if _salt["day"] != day:
        _salt.update(day=day, value=secrets.token_bytes(16))
    ip = request.headers.get("cf-connecting-ip") or (request.client.host if request.client else "?")
    return hashlib.sha256(_salt["value"] + ip.encode()).hexdigest()[:20]


def _limited(key: str, limit: int, window: int) -> bool:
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


async def _vertex_token() -> str:
    import google.auth
    import google.auth.transport.requests

    def refresh() -> str:
        creds = _credentials.get("creds")
        if creds is None:
            creds, _ = google.auth.default(scopes=["https://www.googleapis.com/auth/cloud-platform"])
            _credentials["creds"] = creds
        if not creds.valid:
            creds.refresh(google.auth.transport.requests.Request())
        return str(creds.token)

    return await asyncio.to_thread(refresh)


def _model_url() -> str:
    host = "aiplatform.googleapis.com" if MODEL_LOCATION == "global" else f"{MODEL_LOCATION}-aiplatform.googleapis.com"
    return (
        f"https://{host}/v1/projects/{PROJECT}/locations/{MODEL_LOCATION}/publishers/google/models/{MODEL}:generateContent"
    )


async def ask_model(turns: list[dict[str, str]]) -> dict[str, Any]:
    body = {
        "systemInstruction": {"parts": [{"text": policy.SYSTEM_PROMPT}]},
        "contents": [{"role": t["role"], "parts": [{"text": t["text"]}]} for t in turns],
        "generationConfig": {
            "temperature": 0.3,
            "maxOutputTokens": 900,
            "responseMimeType": "application/json",
            "responseSchema": {
                "type": "OBJECT",
                "properties": {
                    "reply": {"type": "STRING"},
                    "needs_human": {"type": "BOOLEAN"},
                    "handoff_ready": {"type": "BOOLEAN"},
                    "restricted": {"type": "BOOLEAN"},
                    "category": {"type": "STRING"},
                    "summary": {"type": "STRING"},
                    "contact": {"type": "STRING"},
                },
                "required": ["reply", "needs_human", "handoff_ready", "restricted"],
            },
        },
    }
    token = await _vertex_token()
    async with httpx.AsyncClient(timeout=25) as client:
        response = await client.post(_model_url(), json=body, headers={"Authorization": f"Bearer {token}"})
    response.raise_for_status()
    parts = response.json()["candidates"][0]["content"]["parts"]
    return json.loads("".join(p.get("text", "") for p in parts))


@app.middleware("http")
async def no_store(request: Request, call_next):
    response = await call_next(request)
    response.headers["Cache-Control"] = "no-store"
    response.headers["X-Content-Type-Options"] = "nosniff"
    return response


@app.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok"}


def _db():
    if "db" not in _credentials:
        from google.cloud import firestore

        _credentials["db"] = firestore.AsyncClient(project=PROJECT, database=DATABASE)
    return _credentials["db"]


def _valid_contact(value: str) -> str | None:
    value = value.strip()
    if EMAIL_PATTERN.match(value) or PHONE_PATTERN.match(value):
        return value[:120]
    return None


async def _notify(case: dict[str, Any]) -> None:
    if not RESEND_KEY:
        return
    lines = [
        f"Caso {case['case_id']} · {case['category']} · {'RESTRINGIDO' if case['restricted'] else 'estándar'}",
        f"Contacto: {case['contact']}",
        "",
        "Resumen:",
        case["summary"],
        "",
        "La conversación completa está en Firestore (base abuse-cases, colección support_cases).",
        "Verifica la identidad de la persona antes de tocar su cuenta.",
    ]
    payload = {
        "from": MAIL_FROM,
        "to": [SUPPORT_EMAIL],
        "subject": f"[Soporte] {case['case_id']} · {case['category']}",
        "text": "\n".join(lines),
    }
    try:
        async with httpx.AsyncClient(timeout=10) as client:
            sent = await client.post("https://api.resend.com/emails", json=payload, headers={"Authorization": f"Bearer {RESEND_KEY}"})
        if sent.status_code >= 300:
            LOGGER.warning("Resend rechazó el aviso del caso %s con estado %s", case["case_id"], sent.status_code)
    except httpx.HTTPError:
        LOGGER.warning("No se pudo enviar el aviso del caso %s", case["case_id"])


async def open_case(turns: list[dict[str, str]], data: dict[str, Any], contact: str) -> str:
    case_id = "SP-" + secrets.token_hex(4).upper()
    category = str(data.get("category") or "otro")
    restricted = bool(data.get("restricted")) or category in policy.RESTRICTED_CATEGORIES
    now = datetime.now(timezone.utc)
    case = {
        "case_id": case_id,
        "created_at": now.isoformat(),
        "expire_at": now + timedelta(days=CASE_RETENTION_DAYS),
        "status": "open",
        "category": category if category in policy.CATEGORIES or category in policy.RESTRICTED_CATEGORIES else "otro",
        "restricted": restricted,
        "contact": contact,
        "summary": str(data.get("summary", ""))[:900],
        "conversation": [{"role": t["role"], "text": t["text"]} for t in turns],
    }
    await _db().collection("support_cases").document(case_id).set(case)
    await _notify(case)
    return case_id


@app.post("/v1/support/chat")
async def chat(payload: ChatRequest, request: Request) -> JSONResponse:
    if _limited("c:" + _client_key(request), 30, 600) or _limited("global", 900, 600):
        raise HTTPException(429, policy.TOO_BUSY)
    turns = [t.model_dump() for t in payload.turns]
    if turns[0]["role"] != "user" or turns[-1]["role"] != "user":
        raise HTTPException(422, "Conversación inválida")
    try:
        data = await ask_model(turns)
    except Exception:
        LOGGER.exception("Fallo del modelo")
        return JSONResponse({"reply": policy.FALLBACK, "needs_human": True})
    reply = str(data.get("reply", "")).strip()[:1500] or policy.FALLBACK
    result: dict[str, Any] = {"reply": reply, "needs_human": bool(data.get("needs_human")) or bool(data.get("restricted"))}
    if data.get("handoff_ready") and not data.get("restricted"):
        contact = _valid_contact(str(data.get("contact", "")))
        if not contact:
            result["reply"] = policy.HANDOFF_NEEDS_CONTACT
        elif _limited("case:" + _client_key(request), 3, 86_400):
            result["reply"] = "Ya registraste varios casos hoy. Soporte los está revisando; escribe a support@seismik.org si es urgente."
        else:
            try:
                result["case_id"] = await open_case(turns, data, contact)
                result["reply"] = reply + f"\n\nTu número de caso es {result['case_id']}."
            except Exception:
                LOGGER.exception("No se pudo guardar el caso")
                result["reply"] = policy.FALLBACK
                result["needs_human"] = True
    return JSONResponse(result)
