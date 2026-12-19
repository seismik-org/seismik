from __future__ import annotations

import asyncio
import json
import logging
import signal
import time
from datetime import datetime, timezone
from typing import Any, cast

from redis.asyncio import Redis
from redis.exceptions import ResponseError

from api.accounts import devices_for_account
from api.beta_phones import DRILL_KEY_PREFIX, PHONES_KEY, phone_ref
from api.config import AppSettings, get_settings
from api.devices_store import DeviceRepository
from api.family import family_members_key
from api.family_automatic import share_alert_locations
from api.runtime_controls import heartbeat, paused, service_info
from api.schemas import DeviceTarget
from dispatcher.candidate_quality import candidate_alarm_reason
from dispatcher.policy import (
    CATALOG_ORIGIN,
    EARLY_ALARM_MMI,
    OFFICIAL_NOTICE_MMI,
    AlertPolicy,
)
from dispatcher.push import PushDispatcher, PushResult, notification_content
from runtime_health import start_health_server

LOGGER = logging.getLogger(__name__)


def _as_float(value: Any) -> float | None:
    try:
        return float(value) if value is not None else None
    except (TypeError, ValueError):
        return None


class StreamConsumer:
    def __init__(
        self,
        redis: Redis,
        settings: AppSettings,
        devices: DeviceRepository,
        push: PushDispatcher,
        policy: AlertPolicy | None = None,
    ):
        self.redis = redis
        self.settings = settings
        self.devices = devices
        self.push = push
        self.policy = policy or AlertPolicy(redis, settings)
        self.streams = (
            settings.candidate_stream,
            settings.official_stream,
            settings.family_notification_stream,
            settings.admin_drill_stream,
        )
        self._stop = asyncio.Event()

    async def ensure_groups(self) -> None:
        for stream in self.streams:
            try:
                await self.redis.xgroup_create(
                    stream, self.settings.dispatcher_group, id="0-0", mkstream=True
                )
            except ResponseError as exc:
                if "BUSYGROUP" not in str(exc):
                    raise

    async def run(self) -> None:
        await self.ensure_groups()
        while not self._stop.is_set():
            try:
                raw_messages = await self.redis.xreadgroup(
                    self.settings.dispatcher_group,
                    self.settings.consumer_name,
                    {stream: ">" for stream in self.streams},
                    count=self.settings.consumer_batch_size,
                    block=self.settings.consumer_block_ms,
                )
                messages = cast(
                    list[tuple[str, list[tuple[str, dict[str, str]]]]], raw_messages
                )
                for stream, entries in messages:
                    for message_id, fields in entries:
                        await self._handle(stream, message_id, fields)
                await self._recover_pending()
            except asyncio.CancelledError:
                raise
            except Exception:
                LOGGER.exception("Dispatcher loop failed")
                await asyncio.sleep(1)

    def stop(self) -> None:
        self._stop.set()

    async def _handle(self, stream: str, message_id: str, fields: dict[str, str]) -> None:
        try:
            event = json.loads(fields["payload"])
            event_type = event.get("type")
            if event_type in {"earthquake_candidate", "crowdsourced_earthquake_candidate"}:
                await self._handle_candidate(event)
            elif event_type == "official_report_update":
                await self._handle_official(event)
            elif event_type == "family_status":
                await self._handle_family_status(event)
            elif event_type == "family_message":
                await self._handle_family_message(event)
            elif event_type == "admin_drill":
                await self._handle_admin_drill(event)
            else:
                raise ValueError(f"Unsupported event type: {event_type}")
            await self.redis.xack(stream, self.settings.dispatcher_group, message_id)
            await self.redis.delete(self._failure_key(stream, message_id))
        except Exception:
            LOGGER.exception("Message failed stream=%s id=%s", stream, message_id)
            await self._record_failure(stream, message_id, fields)

    async def _handle_candidate(self, event: dict[str, Any]) -> None:
        zone_id = str(event["zone_id"])
        latitude = event.get("estimated_latitude")
        longitude = event.get("estimated_longitude")
        mapping = json.dumps({"zone_id": zone_id, "latitude": latitude, "longitude": longitude})
        await self.redis.set(
            f"seismik:event-zone:{event['event_id']}", mapping, ex=self.settings.event_zone_ttl_seconds
        )
        quality_reason = candidate_alarm_reason(event)
        diagnostic = quality_reason not in {"eligible", "not_seedlink"}
        if diagnostic:
            if zone_id not in self.settings.seedlink_diagnostic_zones:
                LOGGER.info("Candidate diagnostics outside configured zones event_id=%s zone=%s",
                            event["event_id"], zone_id)
                return
            LOGGER.info("Candidate quality event_id=%s reason=%s diagnostic_only=true",
                        event["event_id"], quality_reason)
            if not self.settings.seedlink_diagnostic_device_ids:
                return
            event = {**event, "diagnostic_only": True, "quality_reason": quality_reason}
            # Centroid is not a distance to the earthquake. Diagnostics are selected
            # by explicit device ID, not this geographical approximation.
            latitude = longitude = None
        elif quality_reason == "eligible":
            latitude = event["association_quality"]["latitude"]
            longitude = event["association_quality"]["longitude"]
            event = {**event, "estimated_latitude": latitude, "estimated_longitude": longitude}
        # La reclamación ocurre antes del envío: dos dispatchers en paralelo no
        # pueden alertar la misma zona, y el cooldown ya no depende de que el
        # push termine sin fallar.
        claim_event = {**event, "zone_id": f"{zone_id}:diagnostic"} if diagnostic else event
        decision = await self.policy.claim_candidate(claim_event)
        if decision.suppressed:
            LOGGER.info(
                "Critical alert suppressed reason=%s zone=%s event_id=%s",
                decision.reason, zone_id, event["event_id"],
            )
            return
        if not diagnostic:
            await self._enqueue_integration_event(event)
        magnitude = _as_float(event.get("magnitude_estimate"))
        try:
            if diagnostic:
                targets = []
                for diagnostic_id in self.settings.seedlink_diagnostic_device_ids:
                    target = await self.devices.resolve(diagnostic_id)
                    if target is not None:
                        targets.append(target)
            else:
                targets = await self.devices.recipients(
                    zone_id=zone_id,
                    latitude=latitude,
                    longitude=longitude,
                    radius_km=self.policy.perimeter_search_radius_km(magnitude, None, EARLY_ALARM_MMI),
                )
            targets = self.policy.filter_critical(
                targets,
                latitude=latitude,
                longitude=longitude,
                magnitude=magnitude,
                depth_km=(event.get("association_quality") or {}).get("depth_km"),
                diagnostic=diagnostic,
                legacy_crowd_fallback=quality_reason == "not_seedlink",
                origin_time=(event.get("association_quality") or {}).get("origin_time")
                if not diagnostic else None,
            )
            result = await self._send_earthquake(event, targets, critical=True)
            await self._record_dry_run(event, result, critical=True)
            if not diagnostic:
                await self._record_ledger(event, critical=True, delivered=result.attempted)
            await self._remove_invalid(result.invalid_device_ids)
        except Exception:
            await self.policy.release(decision)
            raise
        LOGGER.info(
            "Critical push event_id=%s attempted=%d succeeded=%d",
            event["event_id"], result.attempted, result.succeeded,
        )

    async def _handle_official(self, event: dict[str, Any]) -> None:
        decision = await self.policy.claim_official(event)
        if decision.suppressed:
            LOGGER.info(
                "Official update suppressed reason=%s event_id=%s",
                decision.reason, event["event_id"],
            )
            return
        # Los sismos de los catálogos no son detecciones propias: los webhooks
        # de organizaciones siguen recibiendo exactamente lo mismo que antes.
        if event.get("origin") != CATALOG_ORIGIN:
            await self._enqueue_integration_event(event)
        report = event["preferred_report"]
        candidate_event_id = event.get("candidate_event_id")
        mapping_raw = (
            await self.redis.get(f"seismik:event-zone:{candidate_event_id}")
            if candidate_event_id
            else None
        )
        mapping = json.loads(mapping_raw) if mapping_raw else {}
        latitude = report.get("latitude", mapping.get("latitude"))
        longitude = report.get("longitude", mapping.get("longitude"))
        magnitude = _as_float(report.get("magnitude"))
        depth_km = _as_float(report.get("depth_km"))
        try:
            targets = await self.devices.recipients(
                zone_id=mapping.get("zone_id"),
                latitude=latitude,
                longitude=longitude,
                radius_km=self.policy.perimeter_search_radius_km(
                    magnitude, depth_km, OFFICIAL_NOTICE_MMI
                ),
            )
            alarms, notices = self.policy.split_official(
                targets,
                magnitude=magnitude,
                latitude=latitude,
                longitude=longitude,
                depth_km=depth_km,
                origin_time=report.get("origin_time"),
            )
            attempted = 0
            if alarms:
                # Quien quedó en la zona de sacudida fuerte recibe la alarma,
                # aunque haya apagado los avisos o subido su magnitud mínima.
                alarm_result = await self._send_earthquake(event, alarms, critical=True)
                await self._record_dry_run(event, alarm_result, critical=True)
                await self._remove_invalid(alarm_result.invalid_device_ids)
                attempted += alarm_result.attempted
            result = await self._send_earthquake(event, notices, critical=False)
            await self._record_dry_run(event, result, critical=False)
            await self._remove_invalid(result.invalid_device_ids)
            attempted += result.attempted
            await self._record_ledger(event, critical=bool(alarms), delivered=attempted)
            await self.policy.remember_official_quake(report)
        except Exception:
            await self.policy.release(decision)
            raise
        LOGGER.info(
            "Official push event_id=%s alarms=%d notices=%d",
            event["event_id"], len(alarms), len(notices),
        )

    async def _send_earthquake(
        self, event: dict[str, Any], targets: list[DeviceTarget], *, critical: bool,
    ) -> PushResult:
        if await paused(self.redis, "alerts"):
            await self.redis.xadd(self.settings.developer_audit_stream, {
                "action": "alert.skipped_paused", "event_id": str(event["event_id"]),
                "at": datetime.now(timezone.utc).isoformat(),
            }, maxlen=self.settings.stream_maxlen, approximate=True)
            return PushResult(0, 0)
        result = await self.push.send(event, targets, critical=critical)
        if critical and not event.get("diagnostic_only") and not result.dry_run and result.attempted:
            try:
                await share_alert_locations(self.redis, self.settings, event, targets)
            except Exception:
                LOGGER.exception("Automatic family location failed; critical push already sent")
        return result

    async def _handle_admin_drill(self, event: dict[str, Any]) -> None:
        """Simulacro del panel de administración, sólo a teléfonos de prueba.

        No pasa por la política de alertas ni por integraciones, bitácora,
        webhooks, X, Facebook o ubicación familiar: es un push directo a los
        teléfonos que el administrador inscribió y que siguen inscritos ahora.
        """

        drill_id = str(event["event_id"])
        if not drill_id.startswith("drill-"):
            raise ValueError("Un simulacro debe llevar un identificador drill-")
        claim = f"seismik:admin:drill:push:{drill_id}"
        if not await self.redis.set(claim, "1", nx=True, ex=86_400):
            return
        critical = event.get("critical") is True
        try:
            targets: list[DeviceTarget] = []
            for device_id in event.get("device_ids") or []:
                if not await self.redis.hexists(PHONES_KEY, phone_ref(str(device_id))):
                    continue
                target = await self.devices.resolve(str(device_id))
                if target is not None:
                    targets.append(target)
            push_event = {**event, "type": "official_report_update"}
            started = time.monotonic()
            result = await self.push.send(push_event, targets, critical=critical)
            push_ms = int((time.monotonic() - started) * 1000)
            await self._record_dry_run(push_event, result, critical=critical)
            await self._remove_invalid(result.invalid_device_ids)
        except Exception:
            await self.redis.delete(claim)
            raise
        status = "dry_run" if result.dry_run else "sent" if result.attempted else "no_targets"
        finished = datetime.now(timezone.utc)
        try:
            queue_ms = int((finished - datetime.fromisoformat(str(event["requested_at"]))).total_seconds() * 1000) - push_ms
        except (KeyError, ValueError):
            queue_ms = -1
        await self.redis.hset(DRILL_KEY_PREFIX + drill_id, mapping={
            "status": status, "attempted": str(result.attempted), "succeeded": str(result.succeeded),
            "ios": str(sum(1 for item in targets if item.platform.value == "ios")),
            "android": str(sum(1 for item in targets if item.platform.value == "android")),
            "push_ms": str(push_ms), "queue_ms": str(max(queue_ms, 0)),
            "finished_at": finished.isoformat(),
        })
        LOGGER.info(
            "Admin drill drill_id=%s critical=%s attempted=%d succeeded=%d status=%s",
            drill_id, critical, result.attempted, result.succeeded, status,
        )

    async def _handle_family_status(self, event: dict[str, Any]) -> None:
        """Avisa al resto del círculo que alguien reportó su estado tras un sismo."""

        # El stream puede reentregar el mensaje tras un reinicio: reclamarlo
        # antes de enviar evita que la familia reciba el mismo aviso dos veces.
        claim = f"seismik:family:push:{event['event_id']}"
        if not await self.redis.set(claim, "1", nx=True, ex=86_400):
            return
        try:
            targets = await self._family_targets(str(event["circle_id"]), str(event["member_id"]))
            result = await self.push.send(event, targets, critical=False)
            await self._record_dry_run(event, result, critical=False)
            await self._remove_invalid(result.invalid_device_ids)
        except Exception:
            await self.redis.delete(claim)
            raise
        LOGGER.info(
            "Family status push event_id=%s attempted=%d succeeded=%d",
            event["event_id"], result.attempted, result.succeeded,
        )

    async def _handle_family_message(self, event: dict[str, Any]) -> None:
        """Avisa de un mensaje nuevo del chat familiar (grupal o privado), sin su texto."""

        claim = f"seismik:family:push:{event['event_id']}"
        if not await self.redis.set(claim, "1", nx=True, ex=86_400):
            return
        recipient = event.get("recipient_member_id")
        targets = await self._family_targets(
            str(event["circle_id"]), str(event["member_id"]),
            only=str(recipient) if recipient else None,
        )
        result = await self.push.send(event, targets, critical=False)
        await self._remove_invalid(result.invalid_device_ids)
        LOGGER.info(
            "Family message push event_id=%s private=%s attempted=%d succeeded=%d",
            event["event_id"], bool(recipient), result.attempted, result.succeeded,
        )

    async def _family_targets(
        self, circle_id: str, reporter: str, only: str | None = None
    ) -> list[DeviceTarget]:
        members = {str(item) for item in await self.redis.smembers(family_members_key(circle_id))}
        if only is not None:
            members &= {only}
        linked_devices: set[str] = set()
        unlinked_members: set[str] = set()
        for member in members - {reporter}:
            linked = await devices_for_account(self.redis, member)
            if linked:
                linked_devices.update(linked)
            else:
                # Familiar que todavía no inició sesión en la versión con cuenta:
                # su pertenencia al círculo sigue ligada al teléfono.
                unlinked_members.add(member)
        # Tampoco se avisa en otros teléfonos de quien reportó. Un teléfono que
        # cambió de dueño sin cerrar sesión limpiamente sigue enlazado a la
        # cuenta anterior, y entonces se descarta aquí aunque su dueño actual
        # sea otro miembro del círculo: por eso se cuentan.
        own_devices = await devices_for_account(self.redis, reporter)
        candidates = linked_devices | unlinked_members
        device_ids = candidates - own_devices
        targets: list[DeviceTarget] = []
        # «No me llegó» tiene dos causas muy distintas y desde fuera se ven
        # igual: que esa cuenta no tenga ningún teléfono enlazado, o que el
        # teléfono esté enlazado pero sin token de notificaciones, por permiso
        # denegado o porque aún no lo entregó el sistema.
        without_link = 0
        without_token = 0
        for device_id in sorted(device_ids):
            target = await self.devices.resolve(device_id)
            if target is None:
                if device_id in unlinked_members:
                    without_link += 1
                else:
                    without_token += 1
                continue
            targets.append(target)
        LOGGER.info(
            "Family fan-out circle=%s miembros=%d destinos=%d sin_enlace=%d sin_token=%d propios=%d plataformas=%s",
            circle_id,
            len(members),
            len(targets),
            without_link,
            without_token,
            len(candidates & own_devices),
            ",".join(sorted({target.platform.value for target in targets})) or "-",
        )
        return targets

    async def _enqueue_integration_event(self, event: dict[str, Any]) -> None:
        """Desacopla el push móvil de las salidas de terceros.

        Los receptores de organizaciones se procesan en otro consumer: una
        URL lenta o caída no puede retrasar la alerta de las personas.
        """

        await self.redis.xadd(
            self.settings.integration_stream,
            {"event_id": str(event["event_id"]), "payload": json.dumps(event, separators=(",", ":"))},
            maxlen=self.settings.stream_maxlen,
            approximate=True,
        )

    async def _record_ledger(
        self, event: dict[str, Any], *, critical: bool, delivered: int
    ) -> None:
        """Guarda la alerta emitida para que una app sin conexión la recupere."""

        report = event.get("preferred_report") or (
            event.get("association_quality") if candidate_alarm_reason(event) == "eligible" else {}
        ) or {}
        entry = {
            "event_id": str(event["event_id"]),
            "type": str(event["type"]),
            "critical": "true" if critical else "false",
            "emitted_at": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z"),
            "delivered": str(delivered),
            "payload": json.dumps(
                {
                    "event_id": event["event_id"],
                    "type": event["type"],
                    "zone_id": event.get("zone_id"),
                    "latitude": report.get("latitude", event.get("estimated_latitude")),
                    "longitude": report.get("longitude", event.get("estimated_longitude")),
                    "magnitude": report.get("magnitude", event.get("magnitude_estimate")),
                    "depth_km": report.get("depth_km"),
                    # La bitácora vuelve a decidir alarma o aviso con la edad del sismo.
                    "origin_time": report.get("origin_time"),
                    "place": report.get("place"),
                    "agency": report.get("agency"),
                    "official_url": report.get("official_url"),
                },
                ensure_ascii=False,
                separators=(",", ":"),
                default=str,
            ),
        }
        await self.redis.xadd(
            self.settings.alert_ledger_stream,
            cast(dict[Any, Any], entry),
            maxlen=self.settings.alert_ledger_maxlen,
            approximate=True,
        )

    async def _remove_invalid(self, device_ids: tuple[str, ...]) -> None:
        for device_id in device_ids:
            await self.devices.unregister(device_id)
        if device_ids:
            # Cuántos tokens rechazó APNs/FCM por día: el panel lo muestra agregado.
            key = f"seismik:metrics:invalid-tokens:{datetime.now(timezone.utc):%Y%m%d}"
            await self.redis.incrby(key, len(device_ids))
            await self.redis.expire(key, 40 * 86_400)

    async def _record_dry_run(
        self, event: dict[str, Any], result: PushResult, *, critical: bool
    ) -> None:
        """Persiste la evidencia TEST sin incluir tokens de APNs/FCM."""

        if not result.dry_run:
            return
        title, body, payload = notification_content(event, critical=critical)
        await self.redis.xadd(
            self.settings.push_audit_stream,
            {
                "event_id": str(event["event_id"]),
                "event_type": str(event["type"]),
                "test": "true",
                "critical": "true" if critical else "false",
                "attempted": str(result.attempted),
                "target_device_ids": json.dumps(result.target_device_ids),
                "payload": json.dumps(
                    {"title": title, "body": body, "data": payload},
                    ensure_ascii=False,
                    separators=(",", ":"),
                ),
            },
            maxlen=self.settings.stream_maxlen,
            approximate=True,
        )

    async def _recover_pending(self) -> None:
        for stream in self.streams:
            result = await self.redis.xautoclaim(
                stream,
                self.settings.dispatcher_group,
                self.settings.consumer_name,
                min_idle_time=self.settings.pending_claim_idle_ms,
                start_id="0-0",
                count=self.settings.consumer_batch_size,
            )
            entries = result[1] if len(result) > 1 else []
            for message_id, fields in entries:
                await self._handle(stream, message_id, fields)

    async def _record_failure(
        self, stream: str, message_id: str, fields: dict[str, str]
    ) -> None:
        key = self._failure_key(stream, message_id)
        pipe = self.redis.pipeline(transaction=True)
        pipe.incr(key)
        pipe.expire(key, 86_400)
        attempts, _ = await pipe.execute()
        if int(attempts) < self.settings.max_delivery_attempts:
            return
        await self.redis.xadd(
            self.settings.dead_letter_stream,
            {
                "source_stream": stream,
                "source_id": message_id,
                "payload": fields.get("payload", ""),
                "attempts": str(attempts),
            },
            maxlen=self.settings.stream_maxlen,
            approximate=True,
        )
        await self.redis.xack(stream, self.settings.dispatcher_group, message_id)
        await self.redis.delete(key)
        LOGGER.critical("Message moved to dead letter stream=%s id=%s", stream, message_id)

    @staticmethod
    def _failure_key(stream: str, message_id: str) -> str:
        return f"seismik:dispatch:failures:{stream}:{message_id}"


async def run_dispatcher(*, serve_health: bool = True) -> None:
    """Run mobile-push delivery.

    ``serve_health`` is false only when this consumer shares a Cloud Run
    container with another long-running worker.  A container may bind its
    health port once, not once per coroutine.
    """

    health_server = start_health_server() if serve_health else None
    settings = get_settings()
    redis = Redis.from_url(settings.redis_url, decode_responses=True)
    devices = DeviceRepository(redis)
    registered_diagnostics = 0
    for diagnostic_id in settings.seedlink_diagnostic_device_ids:
        target = await devices.resolve(diagnostic_id)
        registered_diagnostics += int(target is not None and target.receive_early_alerts)
    LOGGER.info("SeedLink diagnostics configured=%d registered_and_subscribed=%d zones=%s",
                len(settings.seedlink_diagnostic_device_ids), registered_diagnostics,
                ",".join(settings.seedlink_diagnostic_zones))
    worker = StreamConsumer(
        redis,
        settings,
        devices,
        PushDispatcher(settings, invalid_token_handler=devices.unregister),
    )
    loop = asyncio.get_running_loop()
    for signal_name in (signal.SIGINT, signal.SIGTERM):
        try:
            loop.add_signal_handler(signal_name, worker.stop)
        except (NotImplementedError, RuntimeError):
            pass
    operations = asyncio.create_task(heartbeat(
        redis, {"alerts": settings.push_enabled},
        service_info("alerts", {
            "push_enabled": settings.push_enabled, "push_mode": settings.push_mode,
            "push_test_devices": len(settings.push_test_device_ids),
            "official_alarm_max_age_minutes": settings.official_alarm_max_age_minutes,
        }),
    ))
    try:
        await worker.run()
    finally:
        operations.cancel()
        await asyncio.gather(operations, return_exceptions=True)
        if health_server is not None:
            health_server.shutdown()
        await redis.aclose()


def main() -> None:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)sZ %(levelname)s %(name)s %(message)s",
    )
    asyncio.run(run_dispatcher())


if __name__ == "__main__":
    main()
