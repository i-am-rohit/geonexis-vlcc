class AIPipelineService:
    def transcribe_stream(self) -> None:
        # TODO: Implement real-time Faster Whisper processing (Hindi/English/Hinglish).
        # TODO: Ensure audio chunks are processed in-memory only and never persisted.
        pass

    def translate_text(self, text: str) -> str:
        # TODO: Integrate translation service with auto language detection fallback.
        return text

    def generate_summary_bundle(self, transcript: str) -> dict:
        # TODO: Integrate Ollama for summary, MoM, sentiment, action items.
        return {
            "summary": "",
            "mom": "",
            "action_items": [],
            "sentiment": "neutral",
            "follow_up_suggestions": [],
        }
