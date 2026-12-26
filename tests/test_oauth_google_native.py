from __future__ import annotations

import asyncio
import json
import time

import httpx
import jwt
import pytest
from fakeredis.aioredis import FakeRedis
from fastapi import FastAPI, HTTPException
from cryptography.hazmat.primitives.asymmetric import rsa


from api import oauth
from api.config import AppSettings

CLIENT = "client.apps.googleusercontent.com"
KEY = rsa.generate_private_key(public_exponent=65537, key_size=2048)


def _token(**changes: object) -> str:
    now = int(time.time())
    claims = {
        "iss": "https://accounts.google.com", "aud": CLIENT, "sub": "123", "iat": now, "exp": now + 3600,
        "email": "persona@example.com", "email_verified": True, **changes,
    }
    return jwt.encode(claims, KEY, algorithm="RS256", headers={"kid": "k1"})


@pytest.fixture(autouse=True)
def _keys(monkeypatch: pytest.MonkeyPatch) -> None:
    jwk = json.loads(jwt.algorithms.RSAAlgorithm.to_jwk(KEY.public_key()))

    async def keys() -> dict[str, object]:
        return {"keys": [{**jwk, "kid": "k1"}]}

    monkeypatch.setattr(oauth, "_google_keys", keys)


def test_accepts_a_fresh_verified_token() -> None:
    claims = asyncio.run(oauth._verified_google_claims(_token(), CLIENT))
    assert claims["sub"] == "123"


@pytest.mark.parametrize(
    "changes",
    [
        {"aud": "otro"},
        {"iss": "https://evil.example"},
        {"iat": int(time.time()) - 3600},
        {"exp": int(time.time()) - 600},
        {"email_verified": False},
    ],
)
def test_rejects_an_untrusted_token(changes: dict[str, object]) -> None:
    with pytest.raises(HTTPException):
        asyncio.run(oauth._verified_google_claims(_token(**changes), CLIENT))


@pytest.mark.asyncio
async def test_native_login_issues_one_session_and_refuses_a_replay() -> None:
    app = FastAPI()
    app.state.redis = FakeRedis(decode_responses=True)
    app.state.settings = AppSettings(oauth_google_client_id=CLIENT, oauth_google_client_secret="secreto")
    app.include_router(oauth.router)
    token = _token()
    transport = httpx.ASGITransport(app=app)
    async with httpx.AsyncClient(transport=transport, base_url="https://auth.seismik.org") as client:
        first = await client.post("/v1/oauth/mobile/google", json={"id_token": token})
        second = await client.post("/v1/oauth/mobile/google", json={"id_token": token})

    assert first.status_code == 200, first.text
    assert first.json()["uid"] == "123"
    session = first.json()["mobile_session_token"]
    assert await app.state.redis.get(f"seismik:oauth:mobile-session:{session}")
    assert second.status_code == 401
