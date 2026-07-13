"""OpenAI Whisper speech-to-text (in-memory audio only — never persisted)."""

from __future__ import annotations

import httpx
from fastapi import HTTPException, status

from app.core.config import get_settings


class SpeechService:
    """Transcribes short meeting audio chunks via the OpenAI Whisper API."""

    OPENAI_TRANSCRIBE_URL = "https://api.openai.com/v1/audio/transcriptions"

    def __init__(self) -> None:
        self.settings = get_settings()

    async def transcribe_audio(
        self,
        audio_bytes: bytes,
        *,
        filename: str,
        mime_type: str,
        language_hint: str | None = None,
    ) -> tuple[str, str | None]:
        api_key = self.settings.openai_api_key.strip()
        if not api_key:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="OpenAI API key is not configured on the server.",
            )

        if not audio_bytes:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Empty audio payload")

        max_bytes = self.settings.whisper_max_upload_bytes
        if len(audio_bytes) > max_bytes:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Audio chunk exceeds {max_bytes // (1024 * 1024)} MB limit.",
            )

        files = {"file": (filename, audio_bytes, mime_type)}
        data: dict[str, str] = {
            "model": self.settings.whisper_model,
            "response_format": "verbose_json",
        }
        if language_hint:
            data["language"] = language_hint

        headers = {"Authorization": f"Bearer {api_key}"}

        try:
            async with httpx.AsyncClient(timeout=self.settings.whisper_timeout_seconds) as client:
                response = await client.post(
                    self.OPENAI_TRANSCRIBE_URL,
                    headers=headers,
                    files=files,
                    data=data,
                )
        except httpx.RequestError as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Unable to reach OpenAI Whisper: {exc}",
            ) from exc

        if response.status_code >= 400:
            detail = response.text.strip() or "Whisper transcription failed"
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=detail[:500],
            )

        payload = response.json()
        text = str(payload.get("text", "")).strip()
        language = payload.get("language")
        if isinstance(language, str) and language.strip():
            return text, language.strip()
        return text, None
