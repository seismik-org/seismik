from __future__ import annotations

import logging
import re
from pathlib import Path
from typing import Any, Literal

from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import FileResponse, JSONResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, ConfigDict, Field

import common

LOGGER = logging.getLogger("seismik.support.panel")

STATIC = Path(__file__).parent / "panel_static"
CASE_ID = re.compile(r"^SP-[A-F0-9]{8}$")
EMAIL = r"^[^@\s]{1,64}@[^@\s]{1,200}\.[^@\s]{2,24}$"
ACCOUNT_ROUTES = {
    "lookup": "/v1/account/internal/support/lookup",
    "close-sessions": "/v1/account/internal/support/close-sessions",
    "unlink-devices": "/v1/account/internal/support/unlink-devices",
    "lift-suspension": "/v1/account/internal/support/lift-suspension",
}
HEADERS = {
    "Content-Security-Policy": "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self' data:; "
    "connect-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
    "X-Content-Type-Options": "nosniff",
    "Referrer-Policy": "no-referrer",
    "Cache-Control": "no-store",
}

app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)


class Status(BaseModel):
    model_config = ConfigDict(extra="forbid")
    status: Literal["open", "in_progress", "resolved"]


class Text(BaseModel):
    model_config = ConfigDict(extra="forbid")
    text: str = Field(min_length=1, max_length=4000)


class Account(BaseModel):
    model_config = ConfigDict(extra="forbid")
    email: str = Field(max_length=254, pattern=EMAIL)


def actor_of(request: Request) -> str:
    return request.headers.get("x-support-actor", "").strip()


@app.middleware("http")
async def guard(request: Request, call_next):
    if request.url.path != "/health" and not actor_of(request):
        return JSONResponse({"detail": "No autorizado"}, status_code=403, headers=HEADERS)
    if request.method not in ("GET", "HEAD") and request.headers.get("x-panel") != "1":
        return JSONResponse({"detail": "Solicitud no permitida"}, status_code=403, headers=HEADERS)
    response = await call_next(request)
    for name, value in HEADERS.items():
        response.headers[name] = value
    return response


@app.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/")
async def index() -> FileResponse:
    return FileResponse(STATIC / "index.html")


def _plain(doc: dict[str, Any]) -> dict[str, Any]:
    out = dict(doc)
    out.pop("expire_at", None)
    return out


@app.get("/api/me")
async def me(request: Request) -> dict[str, str]:
    return {"actor": actor_of(request)}


@app.get("/api/cases")
async def cases() -> list[dict[str, Any]]:
    query = common.db().collection("support_cases").order_by("created_at", direction="DESCENDING").limit(200)
    rows = []
    async for snap in query.stream():
        d = snap.to_dict()
        rows.append(
            {
                "case_id": d["case_id"], "created_at": d["created_at"], "status": d.get("status", "open"),
                "category": d.get("category"), "contact": d.get("contact"), "verified": d.get("verified", False),
                "summary": (d.get("summary") or "")[:160],
            }
        )
    return rows


async def _case(case_id: str):
    if not CASE_ID.match(case_id):
        raise HTTPException(404, "Caso no encontrado")
    ref = common.db().collection("support_cases").document(case_id)
    snap = await ref.get()
    if not snap.exists:
        raise HTTPException(404, "Caso no encontrado")
    return ref, snap.to_dict()


@app.get("/api/cases/{case_id}")
async def case(case_id: str) -> dict[str, Any]:
    _, data = await _case(case_id)
    return _plain(data)


@app.post("/api/cases/{case_id}/status")
async def set_status(case_id: str, payload: Status, request: Request) -> dict[str, str]:
    ref, _ = await _case(case_id)
    await ref.update({"status": payload.status})
    await common.audit(actor_of(request), "case_status_" + payload.status, case_id, {"ok": True}, case_id)
    return {"status": payload.status}


@app.post("/api/cases/{case_id}/note")
async def add_note(case_id: str, payload: Text, request: Request) -> dict[str, bool]:
    from google.cloud import firestore

    ref, _ = await _case(case_id)
    entry = {"at": common.now_iso(), "by": actor_of(request), "text": payload.text}
    await ref.update({"notes": firestore.ArrayUnion([entry])})
    return {"ok": True}


@app.post("/api/cases/{case_id}/reply")
async def reply(case_id: str, payload: Text, request: Request) -> dict[str, bool]:
    from google.cloud import firestore

    ref, data = await _case(case_id)
    contact = str(data.get("contact") or "")
    if not re.match(EMAIL, contact):
        raise HTTPException(422, "El contacto del caso no es un correo")
    body = payload.text.strip() + f"\n\n— Soporte Seismik\nCaso {case_id}\n"
    if not await common.send_mail(contact, f"Seismik · caso {case_id}", body):
        raise HTTPException(502, "No se pudo enviar el correo")
    entry = {"at": common.now_iso(), "by": actor_of(request), "text": payload.text}
    await ref.update({"replies": firestore.ArrayUnion([entry])})
    await common.audit(actor_of(request), "case_reply", contact, {"ok": True}, case_id)
    return {"ok": True}


@app.post("/api/account/{action}")
async def account(action: str, payload: Account, request: Request) -> dict[str, Any]:
    path = ACCOUNT_ROUTES.get(action)
    if path is None:
        raise HTTPException(404, "Acción desconocida")
    result = await common.api_post(path, {"email": payload.email.strip().lower()})
    await common.audit(actor_of(request), action, payload.email, result)
    return result


@app.get("/api/audit")
async def audit_log() -> list[dict[str, Any]]:
    query = common.db().collection("support_audit").order_by("at", direction="DESCENDING").limit(100)
    return [snap.to_dict() async for snap in query.stream()]


app.mount("/static", StaticFiles(directory=STATIC), name="static")
