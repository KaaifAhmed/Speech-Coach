import asyncio
from datetime import datetime, timezone
from pathlib import Path
from uuid import UUID

from app.config import settings


def _write_audio_dump(session_id: UUID, audio_wav: bytes, kind: str) -> Path:
    output_dir = Path(settings.debug_audio_dump_dir)
    if not output_dir.is_absolute():
        output_dir = Path(__file__).resolve().parents[2] / output_dir
    output_dir.mkdir(parents=True, exist_ok=True)
    timestamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S.%fZ")
    output_path = output_dir / f"{session_id}_{kind}_{timestamp}.wav"
    output_path.write_bytes(audio_wav)
    return output_path


async def save_debug_audio_dump(session_id: UUID, audio_wav: bytes, kind: str) -> Path:
    return await asyncio.to_thread(_write_audio_dump, session_id, audio_wav, kind)
