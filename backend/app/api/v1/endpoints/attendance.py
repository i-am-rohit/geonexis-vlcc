"""Executive attendance endpoints."""

from __future__ import annotations

from datetime import date

from fastapi import APIRouter, Depends, File, Form, Query, UploadFile

from app.auth.dependencies import RequireExecutive
from app.core.dependencies import get_attendance_service
from app.models.entities import User
from app.schemas.attendance import (
    AttendanceActionRequest,
    AttendanceHistoryResponse,
    AttendanceLocationTrackRequest,
    AttendanceTodayResponse,
)
from app.schemas.base import CommonResponse
from app.services.attendance_service import AttendanceService

router = APIRouter(prefix="/attendance", tags=["Attendance"])


@router.get("/today", response_model=CommonResponse[AttendanceTodayResponse])
async def get_today(
    user: User = Depends(RequireExecutive),
    attendance_service: AttendanceService = Depends(get_attendance_service),
) -> CommonResponse[AttendanceTodayResponse]:
    return CommonResponse(message="Attendance loaded", data=attendance_service.today(user))


@router.get("/history", response_model=CommonResponse[AttendanceHistoryResponse])
async def get_history(
    limit: int = Query(default=10, ge=1, le=100, description="Maximum records to return"),
    from_date: date | None = Query(default=None, description="Start date (YYYY-MM-DD)"),
    to_date: date | None = Query(default=None, description="End date (YYYY-MM-DD)"),
    user: User = Depends(RequireExecutive),
    attendance_service: AttendanceService = Depends(get_attendance_service),
) -> CommonResponse[AttendanceHistoryResponse]:
    history = attendance_service.history(user, limit=limit, from_date=from_date, to_date=to_date)
    return CommonResponse(message="Attendance history loaded", data=history)


@router.post("/checkin", response_model=CommonResponse[AttendanceTodayResponse])
async def checkin(
    selfie: UploadFile = File(...),
    latitude: float | None = Form(default=None),
    longitude: float | None = Form(default=None),
    address: str | None = Form(default=None),
    user: User = Depends(RequireExecutive),
    attendance_service: AttendanceService = Depends(get_attendance_service),
) -> CommonResponse[AttendanceTodayResponse]:
    payload = AttendanceActionRequest(latitude=latitude, longitude=longitude, address=address)
    selfie_bytes = await selfie.read()
    result = attendance_service.checkin(
        user,
        payload,
        selfie_bytes,
        selfie_filename=selfie.filename,
    )
    return CommonResponse(message="Checked in", data=result)


@router.post("/checkout", response_model=CommonResponse[AttendanceTodayResponse])
async def checkout(
    selfie: UploadFile = File(...),
    latitude: float | None = Form(default=None),
    longitude: float | None = Form(default=None),
    address: str | None = Form(default=None),
    user: User = Depends(RequireExecutive),
    attendance_service: AttendanceService = Depends(get_attendance_service),
) -> CommonResponse[AttendanceTodayResponse]:
    payload = AttendanceActionRequest(latitude=latitude, longitude=longitude, address=address)
    selfie_bytes = await selfie.read()
    result = attendance_service.checkout(
        user,
        payload,
        selfie_bytes=selfie_bytes,
        selfie_filename=selfie.filename,
    )
    return CommonResponse(message="Checked out", data=result)


@router.post("/location", response_model=CommonResponse[AttendanceTodayResponse])
async def track_location(
    payload: AttendanceLocationTrackRequest,
    user: User = Depends(RequireExecutive),
    attendance_service: AttendanceService = Depends(get_attendance_service),
) -> CommonResponse[AttendanceTodayResponse]:
    return CommonResponse(message="Location recorded", data=attendance_service.track_location(user, payload))
