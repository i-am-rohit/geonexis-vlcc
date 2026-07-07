"""AI service placeholder."""

from __future__ import annotations

from sqlalchemy.orm import Session


class AIService:
    """TODO: Integrate Ollama for summaries, MoM, sentiment, action items."""

    def __init__(self, db: Session | None = None) -> None:
        self.db = db
