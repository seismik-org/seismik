from __future__ import annotations

import hashlib
import hmac
import json
import logging
import os
import re
import secrets
from datetime import datetime, timedelta, timezone
from typing import Any, Literal

import httpx
from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import JSONResponse
from pydantic import BaseModel, ConfigDict, Field

import common
import policy

LOGGER = logging.getLogger("seismik.support")

MODEL = os.getenv("SUPPORT_MODEL", "gemini-3.5-flash-lite")
MODEL_LOCATION = os.getenv("SUPPORT_MODEL_LOCATION", "global")
MAX_TURNS = 14
MAX_CHARS = 1000
CASE_RETENTION_DAYS = 180
CODE_TTL_SECONDS = 600
CODE_MAX_ATTEMPTS = 5
EMAIL_PATTERN = re.compile(r"^[^@\s]{1,64}@[^@\s]{1,200}\.[^@\s]{2,24}$")
PHONE_PATTERN = re.compile(r"^\+?[0-9][0-9 ()-]{6,18}[0-9]$")
AFFIRMATIVE = re.compile(r"^\s*(s[ií]|sí claro|claro|dale|ok(ay)?|adelante|procede|hazlo|h[aá]zlo|confirmo|confirmado|de acuerdo|por favor)\b", re.IGNORECASE)
ASKED_CONFIRMATION = re.compile(r"confirm|¿.*(continu|proced|segur|quieres|deseas)", re.IGNORECASE)
LOOKUP = "/v1/account/internal/support/lookup"
CLOSE = "/v1/account/internal/support/close-sessions"
UNLINK = "/v1/account/internal/support/unlink-devices"

app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)


class Turn(BaseModel):
    model_config = ConfigDict(extra="forbid")
    role: Literal["user", "model"]
    text: str = Field(min_length=1, max_length=MAX_CHARS)


class ChatRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    turns: list[Turn] = Field(min_length=1, max_length=MAX_TURNS)
    token: str | None = Field(default=None, max_length=600)


class VerifyStart(BaseModel):
    model_config = ConfigDict(extra="forbid")
    email: str = Field(max_length=254, pattern=EMAIL_PATTERN.pattern)


class VerifyConfirm(VerifyStart):
    code: str = Field(min_length=6, max_length=6, pattern=r"^[0-9]{6}$")


def _model_url() -> str:
    host = "aiplatform.googleapis.com" if MODEL_LOCATION == "global" else f"{MODEL_LOCATION}-aiplatform.googleapis.com"
    return (
        f"https://{host}/v1/projects/{common.PROJECT}/locations/{MODEL_LOCATION}/publishers/google/models/{MODEL}:generateContent"
    )


async def _generate(body: dict[str, Any]) -> dict[str, Any]:
    token = await common.vertex_token()
    async with httpx.AsyncClient(timeout=25) as client:
        response = await client.post(_model_url(), json=body, headers={"Authorization": f"Bearer {token}"})
    response.raise_for_status()
    return response.json()


def _contents(turns: list[dict[str, str]]) -> list[dict[str, Any]]:
    return [{"role": t["role"], "parts": [{"text": t["text"]}]} for t in turns]


async def ask_model(turns: list[dict[str, str]], verified: bool, tool_notes: list[str]) -> dict[str, Any]:
    system = policy.SYSTEM_PROMPT + (policy.NOTE_VERIFIED if verified else policy.NOTE_UNVERIFIED)
    if tool_notes:
        system += "\n\nResultados reales de las acciones ejecutadas ahora mismo sobre la cuenta de la persona:\n" + "\n".join(tool_notes)
    body = {
        "systemInstruction": {"parts": [{"text": system}]},
        "contents": _contents(turns),
        "generationConfig": {
            "temperature": 0.3,
            "maxOutputTokens": 900,
            "responseMimeType": "application/json",
            "responseSchema": {
                "type": "OBJECT",
                "properties": {
                    "reply": {"type": "STRING"},
                    "needs_human": {"type": "BOOLEAN"},
                    "needs_verification": {"type": "BOOLEAN"},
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
    data = await _generate(body)
    parts = data["candidates"][0]["content"]["parts"]
    return json.loads("".join(p.get("text", "") for p in parts))


def _describe_status(info: dict[str, Any]) -> str:
    if info.get("error"):
        return "account_status: no se pudo consultar ahora."
    if not info.get("found"):
        return "account_status: no se encontró la cuenta."
    states = []
    if info.get("disabled"):
        states.append("deshabilitada")
    if info.get("account_suspended"):
        states.append("suspendida por seguridad")
    if info.get("chat_suspended"):
        states.append("chat familiar suspendido")
    return (
        f"account_status: estado={', '.join(states) or 'activa'}; proveedores={', '.join(info.get('providers') or []) or 'ninguno'}; "
        f"correo verificado={'sí' if info.get('email_verified') else 'no'}; dispositivos vinculados={info.get('devices', 0)}."
    )


async def run_tools(turns: list[dict[str, str]], email: str) -> list[str]:
    body = {
        "systemInstruction": {"parts": [{"text": policy.TOOL_PROMPT}]},
        "contents": _contents(turns),
        "tools": [{"functionDeclarations": policy.TOOL_DECLARATIONS}],
        "toolConfig": {"functionCallingConfig": {"mode": "AUTO"}},
        "generationConfig": {"temperature": 0, "maxOutputTokens": 200},
    }
    try:
        data = await _generate(body)
        parts = data["candidates"][0]["content"]["parts"]
    except Exception:
        LOGGER.exception("Fallo del módulo de acciones")
        return []
    names: list[str] = []
    for part in parts:
        call = part.get("functionCall")
        if call and call.get("name") in {"account_status", "close_sessions", "unlink_devices"} and call["name"] not in names:
            names.append(call["name"])
    notes: list[str] = []
    for name in names[:3]:
        if name == "account_status":
            result = await common.api_post(LOOKUP, {"email": email})
            notes.append(_describe_status(result))
        elif not _confirmed(turns):
            result = {"blocked": "missing_confirmation"}
            notes.append(f"{name}: NO se ejecutó porque falta la confirmación explícita de la persona. Explica qué pasará y pregunta si confirma.")
        elif name == "close_sessions":
            result = await common.api_post(CLOSE, {"email": email})
            ok = bool(result.get("revoked"))
            notes.append("close_sessions: " + (f"hecho; se cerraron las sesiones ({result.get('sessions_removed', 0)} locales)." if ok else "no se pudo completar."))
        else:
            result = await common.api_post(UNLINK, {"email": email})
            ok = "unlinked" in result
            notes.append("unlink_devices: " + (f"hecho; dispositivos desvinculados={result.get('unlinked', 0)}." if ok else "no se pudo completar."))
        await common.audit("ai", name, email, result)
    return notes


def _confirmed(turns: list[dict[str, str]]) -> bool:
    if len(turns) < 3 or turns[-1]["role"] != "user" or turns[-2]["role"] != "model":
        return False
    return bool(ASKED_CONFIRMATION.search(turns[-2]["text"]) and AFFIRMATIVE.search(turns[-1]["text"]))


def _valid_contact(value: str) -> str | None:
    value = value.strip()
    if EMAIL_PATTERN.match(value) or PHONE_PATTERN.match(value):
        return value[:120]
    return None


async def _notify_case(case: dict[str, Any]) -> None:
    lines = [
        f"Caso {case['case_id']} · {case['category']}",
        f"Contacto: {case['contact']}",
        f"Verificado por código: {'sí' if case['verified'] else 'no'}",
        "",
        "Resumen:",
        case["summary"],
        "",
        "Ábrelo en el panel de soporte. Verifica la identidad antes de tocar la cuenta si no está verificado.",
    ]
    await common.send_mail(common.SUPPORT_EMAIL, f"[Soporte] {case['case_id']} · {case['category']}", "\n".join(lines))


async def open_case(turns: list[dict[str, str]], data: dict[str, Any], contact: str, verified_email: str | None) -> str:
    case_id = "SP-" + secrets.token_hex(4).upper()
    category = str(data.get("category") or "otro")
    now = datetime.now(timezone.utc)
    case = {
        "case_id": case_id,
        "created_at": now.isoformat(),
        "expire_at": now + timedelta(days=CASE_RETENTION_DAYS),
        "status": "open",
        "category": category if category in policy.CATEGORIES else "otro",
        "contact": contact,
        "verified": bool(verified_email),
        "verified_email": verified_email,
        "summary": str(data.get("summary", ""))[:900],
        "conversation": [{"role": t["role"], "text": t["text"]} for t in turns],
        "notes": [],
        "replies": [],
    }
    await common.db().collection("support_cases").document(case_id).set(case)
    await _notify_case(case)
    return case_id


@app.middleware("http")
async def no_store(request: Request, call_next):
    response = await call_next(request)
    response.headers["Cache-Control"] = "no-store"
    response.headers["X-Content-Type-Options"] = "nosniff"
    return response


@app.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok"}


def _code_hash(email: str, code: str) -> str:
    return hashlib.sha256(f"{common.TOKEN_SECRET}:{email.strip().lower()}:{code}".encode()).hexdigest()


@app.post("/v1/support/verify/start")
async def verify_start(payload: VerifyStart, request: Request) -> JSONResponse:
    email = payload.email.strip().lower()
    if (
        common.limited("vs:" + common.client_key(request), 10, 3600)
        or common.limited("ve:" + common.email_ref(email), 3, 3600)
        or common.limited("vg", 300, 3600)
    ):
        raise HTTPException(429, policy.TOO_BUSY)
    info = await common.api_post(LOOKUP, {"email": email})
    if info.get("found") and not info.get("disabled"):
        code = f"{secrets.randbelow(1_000_000):06d}"
        expires = datetime.now(timezone.utc) + timedelta(seconds=CODE_TTL_SECONDS)
        await common.db().collection("support_verifications").document(common.email_ref(email)).set(
            {"hash": _code_hash(email, code), "expires": expires.isoformat(), "attempts": 0, "expire_at": expires + timedelta(hours=1)}
        )
        await common.send_mail(email, policy.VERIFY_MAIL_SUBJECT, policy.verify_mail_body(code))
    return JSONResponse({"sent": True})


@app.post("/v1/support/verify/confirm")
async def verify_confirm(payload: VerifyConfirm, request: Request) -> JSONResponse:
    email = payload.email.strip().lower()
    if common.limited("vc:" + common.client_key(request), 20, 3600):
        raise HTTPException(429, policy.TOO_BUSY)
    invalid = HTTPException(400, "Código incorrecto o vencido. Pide uno nuevo.")
    ref = common.db().collection("support_verifications").document(common.email_ref(email))
    snapshot = await ref.get()
    if not snapshot.exists:
        raise invalid
    record = snapshot.to_dict()
    if record.get("attempts", 0) >= CODE_MAX_ATTEMPTS or datetime.fromisoformat(record["expires"]) < datetime.now(timezone.utc):
        await ref.delete()
        raise invalid
    if not hmac.compare_digest(record["hash"], _code_hash(email, payload.code)):
        await ref.update({"attempts": record.get("attempts", 0) + 1})
        raise invalid
    await ref.delete()
    await common.audit("user", "verified", email, {"ok": True})
    return JSONResponse({"token": common.make_token(email), "expires_in": common.TOKEN_TTL})


@app.post("/v1/support/chat")
async def chat(payload: ChatRequest, request: Request) -> JSONResponse:
    if common.limited("c:" + common.client_key(request), 30, 600) or common.limited("global", 900, 600):
        raise HTTPException(429, policy.TOO_BUSY)
    turns = [t.model_dump() for t in payload.turns]
    if turns[0]["role"] != "user" or turns[-1]["role"] != "user":
        raise HTTPException(422, "Conversación inválida")
    verified_email = common.read_token(payload.token)
    tool_notes = await run_tools(turns, verified_email) if verified_email else []
    try:
        data = await ask_model(turns, bool(verified_email), tool_notes)
    except Exception:
        LOGGER.exception("Fallo del modelo")
        return JSONResponse({"reply": policy.FALLBACK, "needs_human": True})
    reply = str(data.get("reply", "")).strip()[:1500] or policy.FALLBACK
    result: dict[str, Any] = {
        "reply": reply,
        "needs_human": bool(data.get("needs_human")) or bool(data.get("restricted")),
        "verified": bool(verified_email),
    }
    if data.get("needs_verification") and not verified_email and not data.get("restricted"):
        result["needs_verification"] = True
    if data.get("handoff_ready") and not data.get("restricted"):
        contact = _valid_contact(str(data.get("contact", "")))
        if not contact:
            result["reply"] = policy.HANDOFF_NEEDS_CONTACT
        elif common.limited("case:" + common.client_key(request), 3, 86_400):
            result["reply"] = "Ya registraste varios casos hoy. Soporte los está revisando; escribe a support@seismik.org si es urgente."
        else:
            try:
                result["case_id"] = await open_case(turns, data, contact, verified_email)
                result["reply"] = reply + f"\n\nTu número de caso es {result['case_id']}."
            except Exception:
                LOGGER.exception("No se pudo guardar el caso")
                result["reply"] = policy.FALLBACK
                result["needs_human"] = True
    return JSONResponse(result)
