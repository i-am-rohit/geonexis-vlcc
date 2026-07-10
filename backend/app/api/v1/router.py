"""API v1 router aggregation."""

from __future__ import annotations

from fastapi import APIRouter

from app.api.v1.endpoints import attendance, auth, manager, system, websocket

api_router = APIRouter()
api_router.include_router(system.router)
api_router.include_router(auth.router)
api_router.include_router(manager.router)
api_router.include_router(attendance.router)
api_router.include_router(websocket.router, prefix="/ws")

# TODO: Phase 4+ routers
# api_router.include_router(meetings.router, prefix="/meetings", tags=["Meetings"])
