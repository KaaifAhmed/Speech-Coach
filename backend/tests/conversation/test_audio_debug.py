import asyncio
from pathlib import Path
from uuid import UUID

from app.config import settings
from app.conversation.audio_debug import save_debug_audio_dump


def test_save_debug_audio_dump_writes_audio_to_configured_directory(
    tmp_path: Path,
    monkeypatch,
):
    session_id = UUID("00000000-0000-0000-0000-000000000001")
    audio_wav = b"RIFF\x00\x00\x00\x00WAVE"
    monkeypatch.setattr(settings, "debug_audio_dump_dir", str(tmp_path))

    output_path = asyncio.run(
        save_debug_audio_dump(session_id, audio_wav, "live-response")
    )

    assert output_path.parent == tmp_path
    assert output_path.name.startswith(f"{session_id}_live-response_")
    assert output_path.suffix == ".wav"
    assert output_path.read_bytes() == audio_wav
