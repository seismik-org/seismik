from __future__ import annotations

from types import SimpleNamespace

import pytest
from fakeredis.aioredis import FakeRedis
from fastapi import HTTPException

from api.account_deletion import _enforce_rate


def visitor(address: str) -> SimpleNamespace:
    return SimpleNamespace(
        client=SimpleNamespace(host="169.254.1.1"),
        scope={"seismik.edge_authenticated": True},
        headers={"X-Seismik-Client-IP": address},
    )


@pytest.mark.asyncio
async def test_deletion_limit_is_counted_per_visitor() -> None:
    redis = FakeRedis(decode_responses=True)
    settings = SimpleNamespace(account_deletion_requests_per_hour=1)
    await _enforce_rate(visitor("203.0.113.1"), redis, settings)
    await _enforce_rate(visitor("203.0.113.2"), redis, settings)
    with pytest.raises(HTTPException) as blocked:
        await _enforce_rate(visitor("203.0.113.1"), redis, settings)
    assert blocked.value.status_code == 429
