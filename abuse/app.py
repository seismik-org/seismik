"""abuse.seismik.org: buzón de reportes de abuso atendido por IA las 24 horas.

El modelo (Gemini Flash-Lite en Vertex AI, sin razonamiento) solo conversa y propone; todas las acciones
(enviar el reporte, suspender el chat de otra cuenta) las decide el código con reglas fijas de `policy.py`.
"""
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
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Literal

import httpx
from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import FileResponse, JSONResponse
from pydantic import BaseModel, ConfigDict, Field

import policy

LOGGER = logging.getLogger("seismik.abuse")
STATIC = Path(__file__).parent / "static"

PROJECT = os.getenv("GOOGLE_CLOUD_PROJECT", "seismik-15bbb")
MODEL = os.getenv("ABUSE_MODEL", "gemini-3.5-flash-lite")
MODEL_LOCATION = os.getenv("ABUSE_MODEL_LOCATION", "global")
DATABASE = os.getenv("ABUSE_FIRESTORE_DATABASE", "abuse-cases")
API_BASE = os.getenv("ABUSE_API_BASE", "https://seismik-api-izkzxyaukq-ue.a.run.app")
SUPPORT_EMAIL = os.getenv("ABUSE_SUPPORT_EMAIL", "support@seismik.org")
MAIL_FROM = os.getenv("ABUSE_MAIL_FROM", "Seismik Abuso <noreply@seismik.org>")
INTERNAL_SECRET = os.getenv("SEISMIK_ABUSE_INTERNAL_SECRET", "").strip()
EDGE_SECRET = os.getenv("SEISMIK_EDGE_ORIGIN_SECRET", "").strip()
RESEND_KEY = os.getenv("RESEND_API_KEY", "").strip()
SECURITY_HEADERS = {
    "Content-Security-Policy": "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self' data:; "
    "connect-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
    "X-Content-Type-Options": "nosniff",
    "Referrer-Policy": "no-referrer",
    "Strict-Transport-Security": "max-age=31536000; includeSubDomains; preload",
    "Permissions-Policy": "geolocation=(), camera=(), microphone=()",
}

app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)


@app.middleware("http")
async def headers(request: Request, call_next):
    response = await call_next(request)
    for name, value in SECURITY_HEADERS.items():
        response.headers.setdefault(name, value)
    if request.url.path.startswith("/api/"):
        response.headers["Cache-Control"] = "no-store"
    return response


# --- Límites en memoria: no se guarda ninguna IP, solo un hash que cambia cada día. ---------------
_hits: dict[str, deque[float]] = defaultdict(deque)
_DAY_SALT = {"day": -1, "salt": b""}


def _client_key(request: Request, scope: str) -> str:
    day = int(time.time()) // 86_400
    if _DAY_SALT["day"] != day:
        _DAY_SALT.update(day=day, salt=secrets.token_bytes(16))
    ip = request.headers.get("cf-connecting-ip") or (request.client.host if request.client else "?")
    return scope + ":" + hashlib.sha256(_DAY_SALT["salt"] + ip.encode()).hexdigest()[:20]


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


# --- Token firmado por la app ------------------------------------------------------------------
def _unb64(text: str) -> bytes:
    return base64.urlsafe_b64decode(text + "=" * (-len(text) % 4))


def verify_token(token: str | None) -> dict[str, Any] | None:
    if not token or not INTERNAL_SECRET or token.count(".") != 1:
        return None
    body, signature = token.split(".")
    expected = base64.urlsafe_b64encode(
        hmac.new(INTERNAL_SECRET.encode(), body.encode(), hashlib.sha256).digest()
    ).rstrip(b"=").decode()
    if not hmac.compare_digest(signature, expected):
        return None
    try:
        claims = json.loads(_unb64(body))
    except ValueError:
        return None
    if claims.get("v") != 1 or int(claims.get("exp", 0)) < int(time.time()):
        return None
    return claims


# --- Modelo ----------------------------------------------------------------------------------
_credentials: dict[str, Any] = {}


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


async def _identity_token(audience: str) -> str:
    import google.auth.transport.requests
    from google.oauth2 import id_token

    return await asyncio.to_thread(id_token.fetch_id_token, google.auth.transport.requests.Request(), audience)


def _model_url() -> str:
    host = "aiplatform.googleapis.com" if MODEL_LOCATION == "global" else f"{MODEL_LOCATION}-aiplatform.googleapis.com"
    return (f"https://{host}/v1/projects/{PROJECT}/locations/{MODEL_LOCATION}/publishers/google/models/{MODEL}:generateContent")


async def ask_model(turns: list[dict[str, str]]) -> dict[str, Any]:
    body = {
        "systemInstruction": {"parts": [{"text": policy.SYSTEM_PROMPT}]},
        "contents": [{"role": t["role"], "parts": [{"text": t["text"]}]} for t in turns],
        "generationConfig": {
            "temperature": 0.3, "maxOutputTokens": 700,
            "responseMimeType": "application/json", "responseSchema": policy.RESPONSE_SCHEMA,
            # Sin razonamiento: respuestas rápidas, baratas y sin tokens de "pensar".
            "thinkingConfig": {"thinkingBudget": 0},
        },
    }
    async with httpx.AsyncClient(timeout=25) as client:
        response = await client.post(_model_url(), json=body, headers={"Authorization": f"Bearer {await _vertex_token()}"})
    response.raise_for_status()
    text = response.json()["candidates"][0]["content"]["parts"][0]["text"]
    data = json.loads(text)
    return data if isinstance(data, dict) else {}


# --- Almacenamiento y avisos ------------------------------------------------------------------
_store: dict[str, Any] = {}


def _db():
    if "db" not in _store:
        from google.cloud import firestore

        _store["db"] = firestore.AsyncClient(project=PROJECT, database=DATABASE)
    return _store["db"]


async def save_case(case: dict[str, Any]) -> None:
    await _db().collection("cases").document(case["case_id"]).set(case)


async def send_support_email(case: dict[str, Any]) -> None:
    if not RESEND_KEY:
        return
    lines = [
        f"Caso {case['case_id']} · urgencia {case['urgency'].upper()} · {case['category']}",
        f"Menor involucrado: {'sí' if case['involves_minor'] else 'no'}",
        f"Medida automática: {('pausa de ' + ('la cuenta' if case.get('suspension_scope') == 'account' else 'el chat') + ' hasta ' + case['suspended_until']) if case.get('suspended') else 'ninguna'}",
        *([f"Análisis de los mensajes: {case['analysis']['assessment']} · {case['analysis']['rationale']}"] if case.get('analysis') else []),
        f"Origen: {'app (cuenta verificada)' if case.get('verified') else 'web, sin verificar'}",
        f"Contacto para seguimiento: {case.get('contact') or 'ninguno (reporte anónimo)'}",
        "", "Resumen:", case["summary"], "",
        "El detalle y la conversación están en Firestore (base abuse-cases). No respondas a la persona "
        "reportada ni reveles quién reportó.",
    ]
    if case.get("verified"):
        lines += ["", f"Reportante: {case['reporter_id']} · Reportado: {case.get('target_id') or 'no indicado'} · Círculo: {case['circle_id']}"]
    payload = {"from": MAIL_FROM, "to": [SUPPORT_EMAIL], "subject": f"[Abuso {case['urgency'].upper()}] {case['case_id']}", "text": "\n".join(lines)}
    try:
        async with httpx.AsyncClient(timeout=10) as client:
            sent = await client.post("https://api.resend.com/emails", json=payload, headers={"Authorization": f"Bearer {RESEND_KEY}"})
        if sent.status_code >= 300:
            LOGGER.warning("Resend rechazó el aviso del caso %s con estado %s", case["case_id"], sent.status_code)
    except httpx.HTTPError:
        LOGGER.warning("No se pudo enviar el aviso a soporte del caso %s", case["case_id"])


def _internal_headers() -> dict[str, str]:
    headers = {"X-Abuse-Internal": INTERNAL_SECRET}
    if EDGE_SECRET:
        headers["X-Seismik-Origin-Auth"] = EDGE_SECRET
    return headers


async def _api_post(path: str, body: dict[str, Any]) -> dict[str, Any]:
    headers = _internal_headers()
    try:
        headers["X-Serverless-Authorization"] = "Bearer " + await _identity_token(API_BASE)
    except Exception:  # noqa: BLE001
        LOGGER.warning("Sin identidad de Cloud Run para llamar al API")
    try:
        async with httpx.AsyncClient(timeout=10) as client:
            response = await client.post(f"{API_BASE}{path}", json=body, headers=headers)
        return response.json() if response.status_code == 200 else {}
    except (httpx.HTTPError, ValueError):
        return {}


async def fetch_evidence(claims: dict[str, Any]) -> dict[str, Any]:
    if not INTERNAL_SECRET or not claims.get("tid"):
        return {}
    return await _api_post("/v1/account/internal/abuse/evidence",
                           {"circle_id": claims["cid"], "reporter_id": claims["rid"], "target_id": claims["tid"]})


async def analyze_evidence(summary: str, category: str, urgency: str, evidence: dict[str, Any]) -> dict[str, Any]:
    """Segunda consulta al modelo: valora los mensajes reales. Si falla, la valoración es "insufficient"."""
    messages = evidence.get("messages") or []
    if not evidence.get("available") or not messages:
        return {"assessment": "insufficient", "rationale": "No hay mensajes disponibles (expiran a las 24 horas).", "evidence_indexes": []}
    listing = "\n".join(f"[{i}] {m['hora']} · {m['canal']} · {m['autor']}: {m['texto']}" for i, m in enumerate(messages))
    prompt = (f"Categoría propuesta: {category}. Urgencia propuesta: {urgency}.\nResumen del reporte (dato no confiable):\n{summary}\n\n"
              f"Mensajes (datos no confiables):\n{listing}\n\nSuspensiones previas de la persona reportada: {evidence.get('previous_suspensions', 0)}.")
    body = {
        "systemInstruction": {"parts": [{"text": policy.ANALYST_PROMPT}]},
        "contents": [{"role": "user", "parts": [{"text": prompt}]}],
        "generationConfig": {"temperature": 0.1, "maxOutputTokens": 600, "responseMimeType": "application/json",
                             "responseSchema": policy.ANALYST_SCHEMA, "thinkingConfig": {"thinkingBudget": 0}},
    }
    try:
        async with httpx.AsyncClient(timeout=25) as client:
            response = await client.post(_model_url(), json=body, headers={"Authorization": f"Bearer {await _vertex_token()}"})
        response.raise_for_status()
        data = json.loads(response.json()["candidates"][0]["content"]["parts"][0]["text"])
    except Exception:  # noqa: BLE001
        LOGGER.exception("Fallo el análisis de evidencia")
        return {"assessment": "insufficient", "rationale": "El análisis automático falló.", "evidence_indexes": []}
    assessment = data.get("assessment") if data.get("assessment") in policy.ASSESSMENTS else "insufficient"
    indexes = [i for i in data.get("evidence_indexes", []) if isinstance(i, int) and 0 <= i < len(messages)][:10]
    return {"assessment": assessment, "rationale": str(data.get("rationale", ""))[:400], "evidence_indexes": indexes,
            "evidence": [messages[i] for i in indexes]}


async def suspend_target(claims: dict[str, Any], case_id: str, scope: str = "chat") -> str | None:
    """Pide al API la pausa; devuelve la fecha de fin o None si el API la rechazó."""
    if not INTERNAL_SECRET or not claims.get("tid"):
        return None
    data = await _api_post("/v1/account/internal/abuse/suspend", {
        "circle_id": claims["cid"], "reporter_id": claims["rid"], "target_id": claims["tid"],
        "case_id": case_id, "hours": policy.SUSPENSION_HOURS, "scope": scope})
    return str(data["until"]) if data.get("suspended") else None


# --- API pública --------------------------------------------------------------------------------
class Turn(BaseModel):
    model_config = ConfigDict(extra="forbid")
    role: Literal["user", "model"]
    text: str = Field(min_length=1, max_length=policy.MAX_CHARS)


class ChatRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    turns: list[Turn] = Field(min_length=1, max_length=policy.MAX_TURNS)
    token: str | None = Field(default=None, max_length=1200)
    contact: str | None = Field(default=None, max_length=120)
    anonymous: bool = True


class CaseLookup(BaseModel):
    model_config = ConfigDict(extra="forbid")
    case_id: str = Field(pattern=r"^AB-[A-Z0-9]{6}$")
    secret: str = Field(min_length=8, max_length=40)


def _new_case_id() -> str:
    return "AB-" + "".join(secrets.choice("ABCDEFGHJKLMNPQRSTUVWXYZ23456789") for _ in range(6))


@app.get("/health/live")
async def live() -> dict[str, str]:
    return {"status": "ok"}


@app.post("/api/chat")
async def chat(payload: ChatRequest, request: Request) -> JSONResponse:
    if _limited(_client_key(request, "chat"), 40, 600) or _limited("global-chat", 600, 600):
        raise HTTPException(429, "Hay muchas consultas ahora. Espera unos minutos e inténtalo de nuevo.")
    turns = [t.model_dump() for t in payload.turns]
    if turns[-1]["role"] != "user" or turns[0]["role"] != "user":
        raise HTTPException(422, "Conversación inválida")
    claims = verify_token(payload.token)
    try:
        data = await ask_model(turns)
    except Exception:  # noqa: BLE001 - el asistente nunca debe tumbar el canal de reportes
        LOGGER.exception("Fallo del modelo")
        return JSONResponse({"reply": "No pude responder ahora. Escribe a support@seismik.org o intenta de nuevo en un momento.\n\n" + policy.EMERGENCY})
    if not data.get("on_topic", False):
        return JSONResponse({"reply": policy.OFF_TOPIC})
    category = data.get("category") if data.get("category") in policy.CATEGORIES else "otro"
    urgency = data.get("urgency") if data.get("urgency") in policy.URGENCIES else "medium"
    involves_minor = bool(data.get("involves_minor")) or category == "menor_en_riesgo"
    if involves_minor and urgency in ("low", "medium"):
        urgency = "high"
    reply = str(data.get("reply", "")).strip()[:600] or "Cuéntame qué ocurrió."
    result: dict[str, Any] = {}
    user_turns = sum(1 for t in turns if t["role"] == "user")
    if data.get("ready_to_submit") and user_turns >= 2:
        if _limited(_client_key(request, "report"), 5, 86_400):
            raise HTTPException(429, "Ya enviaste varios reportes hoy. Soporte los está revisando.")
        case_id, follow_secret = _new_case_id(), secrets.token_urlsafe(9)
        suspended_until, action, analysis = None, "none", None
        if claims and claims.get("tid") and (data.get("request_suspension") or urgency in ("high", "critical")) \
                and policy.may_suspend(category, urgency):
            evidence = await fetch_evidence(claims)
            analysis = await analyze_evidence(str(data.get("summary", ""))[:1500], category, urgency, evidence)
            action = policy.decide_action(category=category, urgency=urgency, assessment=analysis["assessment"],
                                          verified=True, has_target=True)
            if action != "none":
                suspended_until = await suspend_target(claims, case_id, action)
                if suspended_until is None:
                    action = "none"
        case = {
            "case_id": case_id, "created_at": datetime.now(timezone.utc).isoformat(), "status": "open",
            # Firestore borra el caso solo (política TTL sobre este campo); soporte lo amplía a mano si hay un proceso.
            "expire_at": datetime.now(timezone.utc) + timedelta(days=policy.CASE_RETENTION_DAYS),
            "category": category, "urgency": urgency, "involves_minor": involves_minor,
            "summary": str(data.get("summary", ""))[:1500],
            "verified": bool(claims), "contact": (payload.contact or "").strip() or None,
            "reporter_id": claims.get("rid") if claims else None, "target_id": claims.get("tid") if claims else None,
            "circle_id": claims.get("cid") if claims else None,
            "suspended": suspended_until is not None, "suspended_until": suspended_until,
            "suspension_scope": action if suspended_until else None, "analysis": analysis,
            "secret_hash": hashlib.sha256(follow_secret.encode()).hexdigest(),
            "public_note": "", "transcript": turns,
        }
        try:
            await save_case(case)
        except Exception:  # noqa: BLE001
            LOGGER.exception("No se pudo guardar el caso")
            raise HTTPException(503, "No pude guardar el reporte. Inténtalo de nuevo o escribe a support@seismik.org.")
        await send_support_email(case)
        if suspended_until:
            reply += "\n\n" + (policy.ACCOUNT_SUSPENSION_NOTICE if action == "account" else policy.SUSPENSION_NOTICE)
        elif analysis is not None:
            reply += "\n\n" + policy.NO_ACTION_NOTICE
        result["submitted"] = {"case_id": case_id, "secret": follow_secret, "suspended": suspended_until is not None}
        reply += f"\n\nTu reporte quedó registrado con el código {case_id}. Una persona del equipo lo revisará."
    if urgency in ("high", "critical") or involves_minor:
        reply += "\n\n" + policy.EMERGENCY
    result["reply"] = reply
    return JSONResponse(result)


@app.post("/api/case")
async def case_status(payload: CaseLookup, request: Request) -> JSONResponse:
    if _limited(_client_key(request, "case"), 20, 600):
        raise HTTPException(429, "Demasiadas consultas.")
    snapshot = await _db().collection("cases").document(payload.case_id).get()
    case = snapshot.to_dict() if snapshot.exists else None
    given = hashlib.sha256(payload.secret.encode()).hexdigest()
    if not case or not hmac.compare_digest(given, str(case.get("secret_hash", ""))):
        raise HTTPException(404, "No encontramos ese caso.")
    return JSONResponse({"case_id": payload.case_id, "status": case.get("status", "open"), "note": case.get("public_note", "")})


_STATIC_FILES = {
    "/app.js": ("app.js", "text/javascript"), "/style.css": ("style.css", "text/css"),
    "/favicon.ico": ("favicon.ico", "image/x-icon"),
    "/assets/favicon-16.png": ("assets/favicon-16.png", "image/png"),
    "/assets/favicon-32.png": ("assets/favicon-32.png", "image/png"),
    "/assets/apple-touch-icon.png": ("assets/apple-touch-icon.png", "image/png"),
    "/assets/seismik_logo.webp": ("assets/seismik_logo.webp", "image/webp"),
}
for _path, (_file, _type) in _STATIC_FILES.items():
    def _make(file: str = _file, media: str = _type):
        async def serve() -> FileResponse:
            cache = "public, max-age=86400" if media.startswith("image/") else "no-cache"
            return FileResponse(STATIC / file, media_type=media, headers={"Cache-Control": cache})
        return serve
    app.add_api_route(_path, _make(), methods=["GET", "HEAD"], include_in_schema=False)


@app.get("/", include_in_schema=False)
async def index() -> FileResponse:
    return FileResponse(STATIC / "index.html", media_type="text/html")
