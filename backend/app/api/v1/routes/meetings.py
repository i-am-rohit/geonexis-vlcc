from fastapi import APIRouter, WebSocket

router = APIRouter()


@router.post("/start")
async def start_meeting() -> dict[str, str]:
    # TODO: Start meeting session and return meeting ID.
    return {"status": "started"}


@router.post("/stop")
async def stop_meeting() -> dict[str, str]:
    # TODO: Stop meeting and trigger summary generation.
    return {"status": "stopped"}


@router.websocket("/stream")
async def meeting_stream(websocket: WebSocket) -> None:
    await websocket.accept()
    # TODO: Process live speech chunks and emit interim transcripts.
    await websocket.send_json({"message": "stream placeholder"})
    await websocket.close()
