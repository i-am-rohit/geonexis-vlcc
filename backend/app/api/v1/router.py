from fastapi import APIRouter

from app.api.v1.routes import auth, manager, meetings

api_router = APIRouter()
api_router.include_router(auth.router, prefix="/auth", tags=["auth"])
api_router.include_router(meetings.router, prefix="/meetings", tags=["meetings"])
api_router.include_router(manager.router, prefix="/manager", tags=["manager"])
