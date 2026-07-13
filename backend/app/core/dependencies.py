"""FastAPI dependency injection providers."""

from __future__ import annotations

from collections.abc import Generator

from fastapi import Depends
from sqlalchemy.orm import Session

from app.database.session import get_db
from app.repositories.customer_repository import CustomerRepository
from app.repositories.meeting_repository import MeetingRepository
from app.repositories.user_repository import UserRepository
from app.services.ai_service import AIService
from app.services.attendance_service import AttendanceService
from app.services.authentication_service import AuthenticationService
from app.services.customer_service import CustomerService
from app.services.location_service import LocationService
from app.services.meeting_service import MeetingService
from app.services.notification_service import NotificationService
from app.services.report_service import ReportService
from app.services.face_recognition_service import FaceRecognitionService
from app.services.manager_service import ManagerService
from app.services.speech_service import SpeechService
from app.services.user_service import UserService
from app.core.config import get_settings


def get_user_repository(db: Session = Depends(get_db)) -> UserRepository:
    return UserRepository(db)


def get_customer_repository(db: Session = Depends(get_db)) -> CustomerRepository:
    return CustomerRepository(db)


def get_meeting_repository(db: Session = Depends(get_db)) -> MeetingRepository:
    return MeetingRepository(db)


def get_meeting_service(db: Session = Depends(get_db)) -> MeetingService:
    return MeetingService(db)


def get_authentication_service(db: Session = Depends(get_db)) -> AuthenticationService:
    return AuthenticationService(db)


def get_user_service(db: Session = Depends(get_db)) -> UserService:
    return UserService(db)


def get_manager_service(db: Session = Depends(get_db)) -> ManagerService:
    return ManagerService(db)


def get_customer_service(db: Session = Depends(get_db)) -> CustomerService:
    return CustomerService(db)


def get_ai_service(db: Session = Depends(get_db)) -> AIService:
    return AIService(db)


def get_location_service(db: Session = Depends(get_db)) -> LocationService:
    return LocationService(db)


def get_notification_service(db: Session = Depends(get_db)) -> NotificationService:
    return NotificationService(db)


def get_report_service(db: Session = Depends(get_db)) -> ReportService:
    return ReportService(db)


def get_attendance_service(db: Session = Depends(get_db)) -> AttendanceService:
    settings = get_settings()
    return AttendanceService(
        db,
        uploads_root=settings.uploads_path,
        uploads_url_prefix="/uploads",
        face_service=FaceRecognitionService(),
    )


def get_face_recognition_service() -> FaceRecognitionService:
    return FaceRecognitionService()


def get_speech_service() -> SpeechService:
    return SpeechService()
