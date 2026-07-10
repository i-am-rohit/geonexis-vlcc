"""Advertise the API on the local network via mDNS (Bonjour)."""

from __future__ import annotations

import socket

from zeroconf import ServiceInfo
from zeroconf.asyncio import AsyncZeroconf

from app.core.config import get_settings
from app.utils.logger import get_logger

logger = get_logger(__name__)

SERVICE_TYPE = "_geonexis._tcp.local."
SERVICE_NAME = "Geonexis API._geonexis._tcp.local."


def _local_ip() -> str:
    probe = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        probe.connect(("8.8.8.8", 80))
        return probe.getsockname()[0]
    except OSError:
        return "127.0.0.1"
    finally:
        probe.close()


class BonjourAdvertiser:
    def __init__(self) -> None:
        self._zeroconf: AsyncZeroconf | None = None
        self._service: ServiceInfo | None = None

    async def start(self) -> None:
        settings = get_settings()
        if settings.app_env == "production":
            logger.info("bonjour.skip", reason="production")
            return

        ip = _local_ip()
        self._zeroconf = AsyncZeroconf()
        self._service = ServiceInfo(
            SERVICE_TYPE,
            SERVICE_NAME,
            addresses=[socket.inet_aton(ip)],
            port=settings.port,
            properties={"path": b"/health"},
        )
        await self._zeroconf.async_register_service(self._service)
        logger.info("bonjour.registered", ip=ip, port=settings.port)

    async def stop(self) -> None:
        if self._zeroconf and self._service:
            await self._zeroconf.async_unregister_service(self._service)
            await self._zeroconf.async_close()
        self._zeroconf = None
        self._service = None
        logger.info("bonjour.stopped")


_advertiser = BonjourAdvertiser()


async def start_bonjour() -> None:
    await _advertiser.start()


async def stop_bonjour() -> None:
    await _advertiser.stop()
