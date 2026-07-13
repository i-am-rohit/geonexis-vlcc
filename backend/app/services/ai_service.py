"""Ollama-powered meeting transcript insights (Open WebUI compatible stack)."""

from __future__ import annotations

import json
import re
from typing import Any

import httpx
from fastapi import HTTPException, status

from app.core.config import get_settings
from app.utils.logger import get_logger

logger = get_logger(__name__)

INSIGHTS_SYSTEM_PROMPT = """You are an enterprise field-meeting analyst for Geonexis x VLCC.
Analyze customer meeting transcripts from field executives.

Respond with ONLY valid JSON (no markdown, no code fences) using this schema:
{
  "summary": "2-3 sentence executive summary",
  "mom": "Minutes of meeting as bullet points separated by newlines",
  "action_items": ["clear action item 1", "clear action item 2"],
  "sentiment": "positive|neutral|negative|mixed",
  "follow_up": "recommended follow-up steps for the executive or manager",
  "key_insights": ["insight 1", "insight 2", "insight 3"]
}

Keep language clear for managers. If transcript is Hindi/Hinglish, you may summarize in English but preserve key customer names and commitments."""


class AIService:
    """Generate structured meeting insights via Ollama (used by Open WebUI)."""

    def __init__(self, db: Any | None = None) -> None:
        self.db = db
        self.settings = get_settings()

    async def generate_transcript_insights(
        self,
        transcript_text: str,
        *,
        language: str | None = None,
    ) -> dict[str, Any]:
        transcript = transcript_text.strip()
        if not transcript:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Transcript is empty")

        base_url = self.settings.ollama_base_url.rstrip("/")
        model = self.settings.ollama_model
        if not base_url:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Ollama is not configured. Set OLLAMA_BASE_URL in backend .env",
            )

        language_hint = f"\nDetected language code: {language}" if language else ""
        user_prompt = (
            f"Analyze this meeting transcript and return JSON insights.{language_hint}\n\n"
            f"TRANSCRIPT:\n{transcript[:12000]}"
        )

        payload = {
            "model": model,
            "messages": [
                {"role": "system", "content": INSIGHTS_SYSTEM_PROMPT},
                {"role": "user", "content": user_prompt},
            ],
            "stream": False,
            "format": "json",
        }

        chat_url = f"{base_url}/api/chat"
        try:
            async with httpx.AsyncClient(timeout=self.settings.ollama_timeout_seconds) as client:
                response = await client.post(chat_url, json=payload)
        except httpx.RequestError as exc:
            logger.warning("ollama.request_failed", error=str(exc))
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Unable to reach Ollama at {base_url}. Is Ollama / Open WebUI running?",
            ) from exc

        if response.status_code >= 400:
            detail = response.text.strip() or "Ollama request failed"
            raise HTTPException(status_code=status.HTTP_502_BAD_GATEWAY, detail=detail[:500])

        body = response.json()
        raw_content = body.get("message", {}).get("content", "")
        if not raw_content and "response" in body:
            raw_content = body["response"]

        parsed = self._parse_insights_json(raw_content)
        parsed["model"] = model
        parsed["provider"] = "ollama"
        return parsed

    def open_web_ui_url(self) -> str | None:
        url = self.settings.open_web_ui_url.strip()
        return url or None

    @staticmethod
    def _parse_insights_json(raw: str) -> dict[str, Any]:
        text = raw.strip()
        if not text:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Ollama returned an empty insights response",
            )

        fence_match = re.search(r"```(?:json)?\s*([\s\S]*?)\s*```", text, re.IGNORECASE)
        if fence_match:
            text = fence_match.group(1).strip()

        try:
            data = json.loads(text)
        except json.JSONDecodeError as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Ollama returned invalid JSON for meeting insights",
            ) from exc

        action_items = data.get("action_items") or []
        if isinstance(action_items, str):
            action_items = [line.strip("- ").strip() for line in action_items.splitlines() if line.strip()]

        key_insights = data.get("key_insights") or []
        if isinstance(key_insights, str):
            key_insights = [line.strip("- ").strip() for line in key_insights.splitlines() if line.strip()]

        return {
            "summary": str(data.get("summary", "")).strip(),
            "mom": str(data.get("mom", "")).strip() or None,
            "action_items": [str(item).strip() for item in action_items if str(item).strip()],
            "sentiment": str(data.get("sentiment", "neutral")).strip().lower() or "neutral",
            "follow_up": str(data.get("follow_up", "")).strip() or None,
            "key_insights": [str(item).strip() for item in key_insights if str(item).strip()],
        }
