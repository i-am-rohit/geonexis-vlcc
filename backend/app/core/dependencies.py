from fastapi import Depends
from sqlalchemy.orm import Session

from app.db.session import get_db
from app.services.ai_pipeline import AIPipelineService
from app.services.meeting_service import MeetingDomainService


def get_ai_pipeline() -> AIPipelineService:
    return AIPipelineService()


def get_meeting_service(db: Session = Depends(get_db)) -> MeetingDomainService:
    return MeetingDomainService(db=db)
