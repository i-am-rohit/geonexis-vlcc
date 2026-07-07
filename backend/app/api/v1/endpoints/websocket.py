"""WebSocket placeholder endpoints."""

from __future__ import annotations

from fastapi import APIRouter, WebSocket, WebSocketDisconnect

from app.websocket.manager import ws_manager

router = APIRouter(tags=["WebSocket"])


@router.websocket("/echo")
async def websocket_echo(websocket: WebSocket) -> None:
    """Placeholder echo WebSocket — no business logic."""
    client_id = websocket.headers.get("sec-websocket-key", "anonymous")
    await ws_manager.connect(client_id, websocket)
    try:
        while True:
            data = await websocket.receive_json()
            await ws_manager.send_to(client_id, {"echo": data})
    except WebSocketDisconnect:
        ws_manager.disconnect(client_id)
