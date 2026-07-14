"""Meeting speech-to-text — faster-whisper (local, multilingual) or optional OpenAI Whisper."""

from __future__ import annotations

import asyncio
import tempfile
import threading
from pathlib import Path

import httpx
from fastapi import HTTPException, status

from app.core.config import get_settings
from app.utils.logger import get_logger

logger = get_logger(__name__)


class SpeechService:
    """Transcribes short meeting audio chunks without persisting audio files."""

    OPENAI_TRANSCRIBE_URL = "https://api.openai.com/v1/audio/transcriptions"
    _local_model = None
    _local_model_key: tuple[str, str, str] | None = None
    _local_model_lock = threading.Lock()

    def __init__(self) -> None:
        self.settings = get_settings()

    async def transcribe_audio(
        self,
        audio_bytes: bytes,
        *,
        filename: str,
        mime_type: str,
        language_hint: str | None = None,
        previous_text: str | None = None,
    ) -> tuple[str, str | None]:
        if not audio_bytes:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Empty audio payload")

        max_bytes = self.settings.whisper_max_upload_bytes
        if len(audio_bytes) > max_bytes:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Audio chunk exceeds {max_bytes // (1024 * 1024)} MB limit.",
            )

        normalized_hint = self._normalize_language_hint(language_hint)
        provider = self._resolve_provider()
        if provider == "openai":
            return await self._transcribe_openai(
                audio_bytes,
                filename=filename,
                mime_type=mime_type,
                language_hint=normalized_hint,
            )

        return await asyncio.to_thread(
            self._transcribe_local_sync,
            audio_bytes,
            filename=filename,
            language_hint=normalized_hint,
            previous_text=previous_text,
        )

    def _normalize_language_hint(self, language_hint: str | None) -> str | None:
        if not language_hint:
            return None
        trimmed = language_hint.strip().lower()
        return trimmed or None

    def _resolve_language_for_transcription(self, language_hint: str | None) -> str | None:
        """Auto-detect by default — best for Hindi/English code-switching in one meeting."""
        if self.settings.local_whisper_auto_language and language_hint is None:
            return None
        return language_hint

    def _build_initial_prompt(self, previous_text: str | None) -> str | None:
        base = (self.settings.local_whisper_initial_prompt or "").strip()
        tail = (previous_text or "").strip()
        if tail:
            tail = tail[-220:]
        parts = [part for part in (base, tail) if part]
        return " ".join(parts) if parts else None

    def _resolve_provider(self) -> str:
        configured = self.settings.speech_provider
        has_openai = bool(self.settings.openai_api_key.strip())

        if configured == "openai":
            if not has_openai:
                raise HTTPException(
                    status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                    detail="OpenAI API key is not configured on the server.",
                )
            return "openai"

        if configured == "local":
            return "local"

        return "openai" if has_openai else "local"

    async def _transcribe_openai(
        self,
        audio_bytes: bytes,
        *,
        filename: str,
        mime_type: str,
        language_hint: str | None,
    ) -> tuple[str, str | None]:
        api_key = self.settings.openai_api_key.strip()
        if not api_key:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="OpenAI API key is not configured on the server.",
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

    def _transcribe_local_sync(
        self,
        audio_bytes: bytes,
        *,
        filename: str,
        language_hint: str | None,
        previous_text: str | None,
    ) -> tuple[str, str | None]:
        try:
            from faster_whisper import WhisperModel
        except ImportError as exc:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail=(
                    "faster-whisper is not installed. Run: pip install faster-whisper "
                    "(and brew install ffmpeg)."
                ),
            ) from exc

        suffix = Path(filename).suffix or ".wav"
        model = self._get_local_model(WhisperModel)
        temp_path: str | None = None
        language = self._resolve_language_for_transcription(language_hint)
        initial_prompt = self._build_initial_prompt(previous_text)

        try:
            with tempfile.NamedTemporaryFile(suffix=suffix, delete=False) as tmp:
                tmp.write(audio_bytes)
                tmp.flush()
                temp_path = tmp.name

            transcribe_kwargs: dict = {
                "language": language,
                "task": self.settings.local_whisper_task,
                "beam_size": max(1, self.settings.local_whisper_beam_size),
                "best_of": 1,
                "vad_filter": self.settings.local_whisper_vad_filter,
                "without_timestamps": True,
                "condition_on_previous_text": False,
                "no_speech_threshold": 0.45,
                "compression_ratio_threshold": 2.4,
                "log_prob_threshold": -1.0,
            }
            if initial_prompt:
                transcribe_kwargs["initial_prompt"] = initial_prompt
            if self.settings.local_whisper_vad_filter:
                transcribe_kwargs["vad_parameters"] = {
                    "min_silence_duration_ms": 250,
                    "speech_pad_ms": 200,
                }

            segments, info = model.transcribe(temp_path, **transcribe_kwargs)
            text = " ".join(segment.text.strip() for segment in segments).strip()
            if not text:
                logger.info("speech.no_speech_detected", bytes=len(audio_bytes))
                return "", None

            detected_language = getattr(info, "language", None)
            language_probability = getattr(info, "language_probability", None)
            resolved_language = (
                str(detected_language).strip()
                if isinstance(detected_language, str) and detected_language.strip()
                else language_hint
            )
            logger.info(
                "speech.transcribed_local",
                model=self.settings.local_whisper_model,
                language=resolved_language,
                language_probability=language_probability,
                task=self.settings.local_whisper_task,
                chars=len(text),
            )
            return text, resolved_language
        except HTTPException:
            raise
        except Exception as exc:
            logger.warning("speech.local_failed", error=str(exc))
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=(
                    "faster-whisper transcription failed. Ensure ffmpeg is installed and the "
                    f"'{self.settings.local_whisper_model}' model can download."
                ),
            ) from exc
        finally:
            if temp_path:
                Path(temp_path).unlink(missing_ok=True)

    def _get_local_model(self, whisper_model_cls: type) -> object:
        key = (
            self.settings.local_whisper_model,
            self.settings.local_whisper_device,
            self.settings.local_whisper_compute_type,
        )
        with self._local_model_lock:
            if SpeechService._local_model is None or SpeechService._local_model_key != key:
                logger.info(
                    "speech.loading_local_model",
                    model=key[0],
                    device=key[1],
                    compute_type=key[2],
                    auto_language=self.settings.local_whisper_auto_language,
                    task=self.settings.local_whisper_task,
                )
                try:
                    SpeechService._local_model = whisper_model_cls(
                        key[0],
                        device=key[1],
                        compute_type=key[2],
                        local_files_only=True,
                    )
                except Exception:
                    SpeechService._local_model = whisper_model_cls(
                        key[0],
                        device=key[1],
                        compute_type=key[2],
                    )
                SpeechService._local_model_key = key
            return SpeechService._local_model
