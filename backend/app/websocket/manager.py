"""WebSocket connection manager placeholder."""

from __future__ import annotations

from fastapi import WebSocket

from app.utils.logger import get_logger

logger = get_logger(__name__)


class WebSocketManager:
    """Manage active WebSocket connections.

    TODO: Add room-based routing for meeting streams in Phase 4+.
    """

    def __init__(self) -> None:
        self._connections: dict[str, WebSocket] = {}

    async def connect(self, client_id: str, websocket: WebSocket) -> None:
        await websocket.accept()
        self._connections[client_id] = websocket
        logger.info("websocket.connected", client_id=client_id)

    def disconnect(self, client_id: str) -> None:
        self._connections.pop(client_id, None)
        logger.info("websocket.disconnected", client_id=client_id)

    async def send_to(self, client_id: str, message: dict) -> None:
        websocket = self._connections.get(client_id)
        if websocket:
            await websocket.send_json(message)

    async def broadcast(self, message: dict) -> None:
        for websocket in self._connections.values():
            await websocket.send_json(message)


ws_manager = WebSocketManager()
