"""Lightweight face comparison for enrollment and attendance verification."""

from __future__ import annotations

from pathlib import Path
from uuid import UUID

import cv2
import numpy as np

from app.utils.logger import get_logger

logger = get_logger(__name__)


class FaceRecognitionError(ValueError):
    """Raised when a selfie cannot be processed for face verification."""


class FaceRecognitionService:
    """Detect a frontal face and compare normalized grayscale embeddings."""

    MATCH_THRESHOLD = 0.60

    def __init__(self) -> None:
        cascade_path = cv2.data.haarcascades + "haarcascade_frontalface_default.xml"
        self._detector = cv2.CascadeClassifier(cascade_path)

    def _load_image(self, data: bytes) -> np.ndarray:
        array = np.frombuffer(data, dtype=np.uint8)
        image = cv2.imdecode(array, cv2.IMREAD_COLOR)
        if image is None:
            raise FaceRecognitionError("Invalid image data")
        return image

    def _prepare_gray(self, image: np.ndarray) -> np.ndarray:
        gray = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY)
        clahe = cv2.createCLAHE(clipLimit=2.0, tileGridSize=(8, 8))
        return clahe.apply(gray)

    def _extract_face_vector(self, image: np.ndarray) -> np.ndarray:
        gray = self._prepare_gray(image)
        faces = self._detector.detectMultiScale(
            gray,
            scaleFactor=1.08,
            minNeighbors=4,
            minSize=(72, 72),
        )
        if len(faces) == 0:
            raise FaceRecognitionError("No face detected in selfie")

        x, y, width, height = max(faces, key=lambda item: item[2] * item[3])
        face = gray[y : y + height, x : x + width]
        face = cv2.resize(face, (128, 128))
        vector = face.astype(np.float32).flatten()
        vector -= vector.mean()
        norm = float(np.linalg.norm(vector))
        if norm < 1e-6:
            raise FaceRecognitionError("Unable to process face")
        return vector / norm

    def _embedding_variants(self, data: bytes) -> list[np.ndarray]:
        image = self._load_image(data)
        variants = [image, cv2.flip(image, 1)]
        embeddings: list[np.ndarray] = []
        errors: list[str] = []

        for variant in variants:
            try:
                embeddings.append(self._extract_face_vector(variant))
            except FaceRecognitionError as exc:
                errors.append(str(exc))

        if embeddings:
            return embeddings

        if errors:
            raise FaceRecognitionError(errors[0])
        raise FaceRecognitionError("No face detected in selfie")

    def embedding_from_bytes(self, data: bytes) -> np.ndarray:
        return self._extract_face_vector(self._load_image(data))

    def similarity(self, left: np.ndarray, right: np.ndarray) -> float:
        return float(np.dot(left, right))

    def faces_match(self, reference: bytes, candidate: bytes) -> bool:
        reference_vectors = self._embedding_variants(reference)
        candidate_vectors = self._embedding_variants(candidate)

        best_score = max(
            self.similarity(reference_vector, candidate_vector)
            for reference_vector in reference_vectors
            for candidate_vector in candidate_vectors
        )
        matched = best_score >= self.MATCH_THRESHOLD
        logger.info("face.match", score=round(best_score, 4), matched=matched)
        return matched

    def save_reference_image(self, user_id: UUID, image_bytes: bytes, uploads_root: Path) -> str:
        relative_dir = Path("faces")
        full_dir = uploads_root / relative_dir
        full_dir.mkdir(parents=True, exist_ok=True)
        relative_path = str(relative_dir / f"{user_id}.jpg")
        (uploads_root / relative_path).write_bytes(image_bytes)
        return relative_path.replace("\\", "/")

    def load_reference_bytes(self, uploads_root: Path, relative_path: str) -> bytes:
        path = uploads_root / relative_path
        if not path.exists():
            raise FileNotFoundError(f"Reference face image not found: {relative_path}")
        return path.read_bytes()
