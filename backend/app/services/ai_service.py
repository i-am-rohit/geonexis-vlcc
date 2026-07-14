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

INSIGHTS_MODEL_FALLBACKS = (
    "llama3.2",
    "llama3.2:latest",
    "llama3.1:8b",
    "llama3.1",
    "mistral:latest",
    "phi3:latest",
)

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

        chat_url = f"{base_url}/api/chat"
        try:
            async with httpx.AsyncClient(timeout=self.settings.ollama_timeout_seconds) as client:
                model = await self._resolve_ollama_model(client, base_url)
                payload = {
                    "model": model,
                    "messages": [
                        {"role": "system", "content": INSIGHTS_SYSTEM_PROMPT},
                        {"role": "user", "content": user_prompt},
                    ],
                    "stream": False,
                    "format": "json",
                }
                response = await client.post(chat_url, json=payload)
        except HTTPException:
            raise
        except httpx.RequestError as exc:
            logger.warning("ollama.request_failed", error=str(exc))
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Unable to reach Ollama at {base_url}. Is Ollama / Open WebUI running?",
            ) from exc

        if response.status_code >= 400:
            detail = response.text.strip() or "Ollama request failed"
            if "not found" in detail.lower():
                detail = (
                    f"{detail}. Install a model with: ollama pull llama3.2 "
                    f"(or set OLLAMA_MODEL to an installed model)"
                )
            raise HTTPException(status_code=status.HTTP_502_BAD_GATEWAY, detail=detail[:500])

        body = response.json()
        raw_content = body.get("message", {}).get("content", "")
        if not raw_content and "response" in body:
            raw_content = body["response"]

        parsed = self._parse_insights_json(raw_content)
        parsed["model"] = model
        parsed["provider"] = "ollama"
        return parsed

    async def _resolve_ollama_model(self, client: httpx.AsyncClient, base_url: str) -> str:
        """Pick the configured Ollama model, or the first compatible installed fallback."""
        configured = self.settings.ollama_model.strip()
        candidates: list[str] = []
        if configured:
            candidates.append(configured)
        candidates.extend(name for name in INSIGHTS_MODEL_FALLBACKS if name not in candidates)

        installed: set[str] = set()
        try:
            tags_response = await client.get(f"{base_url}/api/tags")
            if tags_response.status_code == 200:
                installed = {
                    str(item.get("name", "")).strip()
                    for item in tags_response.json().get("models", [])
                    if item.get("name")
                }
        except httpx.RequestError:
            return configured or INSIGHTS_MODEL_FALLBACKS[0]

        if not installed:
            return configured or INSIGHTS_MODEL_FALLBACKS[0]

        for candidate in candidates:
            if candidate in installed:
                return candidate
            candidate_base = candidate.split(":", 1)[0]
            for name in installed:
                if name.split(":", 1)[0] == candidate_base:
                    logger.info("ollama.model_fallback", requested=candidate, using=name)
                    return name

        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=(
                f"No Ollama chat model found. Install one with: ollama pull llama3.2 "
                f"(configured: {configured or 'unset'})"
            ),
        )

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
