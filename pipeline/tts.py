"""Text-to-speech per scene (edge-tts neural voices; Windows SAPI as offline fallback)."""
from __future__ import annotations

import asyncio
import hashlib
import subprocess
import time
from pathlib import Path

from common import ffprobe_duration


async def _edge(text: str, path: Path, tts: dict) -> None:
    import edge_tts  # type: ignore

    comm = edge_tts.Communicate(text, tts["voice"], rate=tts.get("rate", "+0%"),
                                pitch=tts.get("pitch", "+0Hz"), volume=tts.get("volume", "+0%"))
    await comm.save(str(path))


def _sapi(text: str, path: Path) -> None:
    ps = (
        "Add-Type -AssemblyName System.Speech;"
        "$s=New-Object System.Speech.Synthesis.SpeechSynthesizer;"
        f"$s.SetOutputToWaveFile('{path}');"
        "$s.Speak([Console]::In.ReadToEnd());$s.Dispose()"
    )
    subprocess.run(["powershell", "-NoProfile", "-Command", ps], input=text, text=True,
                   encoding="utf-8", check=True)


def synth_scene(text: str, out_dir: Path, tts: dict) -> tuple[Path, float]:
    """Return (audio_path, duration_seconds). Cached by text+voice settings."""
    out_dir.mkdir(parents=True, exist_ok=True)
    key = hashlib.sha1(f"{text}|{tts}".encode("utf-8")).hexdigest()[:12]
    mp3 = out_dir / f"voice_{key}.mp3"
    if not mp3.exists() or mp3.stat().st_size < 1000:
        last: Exception | None = None
        for attempt in range(1, 6):  # the free edge service is flaky: retry with backoff
            try:
                asyncio.run(_edge(text, mp3, tts))
                last = None
                break
            except Exception as e:
                last = e
                mp3.unlink(missing_ok=True)
                time.sleep(1.5 * attempt)
        if last is not None:
            if not tts.get("allow_sapi_fallback", False):
                raise SystemExit(f"edge-tts thất bại sau 5 lần thử: {last}\n"
                                 "Thử lại sau, hoặc đặt tts.allow_sapi_fallback=true (giọng Windows, KHÔNG có tiếng Việt).")
            wav = out_dir / f"voice_{key}.wav"
            _sapi(text, wav)
            return wav, ffprobe_duration(wav)
    return mp3, ffprobe_duration(mp3)
