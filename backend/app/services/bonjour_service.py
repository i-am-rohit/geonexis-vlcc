"""Advertise the API on the local network via mDNS (Bonjour)."""

from __future__ import annotations

import socket
import subprocess

from zeroconf import ServiceInfo
from zeroconf.asyncio import AsyncZeroconf

from app.core.config import get_settings
from app.utils.logger import get_logger

logger = get_logger(__name__)

SERVICE_TYPE = "_geonexis._tcp.local."
SERVICE_NAME = "Geonexis API._geonexis._tcp.local."


def _interface_ip(iface: str) -> str | None:
    try:
        result = subprocess.run(
            ["ipconfig", "getifaddr", iface],
            capture_output=True,
            text=True,
            timeout=1,
            check=False,
        )
    except (OSError, subprocess.SubprocessError):
        return None
    ip = result.stdout.strip()
    if not ip or ip.startswith("127."):
        return None
    return ip


def _default_route_ip() -> str | None:
    probe = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        probe.connect(("8.8.8.8", 80))
        return probe.getsockname()[0]
    except OSError:
        return None
    finally:
        probe.close()


def _local_ips() -> list[str]:
    """Collect LAN IPs (Wi‑Fi first) so iPhone and Mac on the same network can connect."""
    ordered: list[str] = []
    for iface in ("en0", "en1", "en2", "bridge0"):
        ip = _interface_ip(iface)
        if ip and ip not in ordered:
            ordered.append(ip)
    default_ip = _default_route_ip()
    if default_ip and default_ip not in ordered and not default_ip.startswith("127."):
        ordered.append(default_ip)
    return ordered


class BonjourAdvertiser:
    def __init__(self) -> None:
        self._zeroconf: AsyncZeroconf | None = None
        self._service: ServiceInfo | None = None

    async def start(self) -> None:
        settings = get_settings()
        if settings.app_env == "production":
            logger.info("bonjour.skip", reason="production")
            return

        ips = _local_ips()
        if not ips:
            logger.warning("bonjour.skip", reason="no_lan_ip")
            return

        self._zeroconf = AsyncZeroconf()
        self._service = ServiceInfo(
            SERVICE_TYPE,
            SERVICE_NAME,
            addresses=[socket.inet_aton(ip) for ip in ips],
            port=settings.port,
            properties={"path": b"/health"},
        )
        await self._zeroconf.async_register_service(self._service)
        logger.info("bonjour.registered", ips=ips, port=settings.port)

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
