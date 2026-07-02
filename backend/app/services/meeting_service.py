from sqlalchemy.orm import Session


class MeetingDomainService:
    def __init__(self, db: Session):
        self.db = db

    def start_meeting(self) -> None:
        # TODO: Create meeting row, initialize websocket state.
        pass

    def close_meeting(self) -> None:
        # TODO: Finalize transcript and summary persistence.
        pass
