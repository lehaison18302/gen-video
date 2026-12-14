"""Procedural ambient music + SFX (numpy) and the final voice/music mix."""
from __future__ import annotations

import subprocess
import wave
import zlib
from pathlib import Path

import numpy as np
from scipy.ndimage import uniform_filter1d
from scipy.signal import butter, fftconvolve, sosfilt

from common import find_ffmpeg

MOODS = {
    "dark": [55.0, 82.41, 110.0, 130.81, 164.81],
    "wonder": [65.41, 98.0, 130.81, 196.0, 246.94],
    "tense": [55.0, 58.27, 82.41, 110.0, 116.54],
}


def decode_mono(path: Path, sr: int) -> np.ndarray:
    raw = subprocess.run(
        [find_ffmpeg(), "-v", "error", "-i", str(path), "-f", "f32le", "-ac", "1", "-ar", str(sr), "-"],
        check=True, capture_output=True,
    ).stdout
    return np.frombuffer(raw, dtype=np.float32).copy()


def _lp(x: np.ndarray, cutoff: float, sr: int) -> np.ndarray:
    return sosfilt(butter(2, cutoff, btype="low", fs=sr, output="sos"), x)


def _bp(x: np.ndarray, lo: float, hi: float, sr: int) -> np.ndarray:
    return sosfilt(butter(2, [lo, hi], btype="band", fs=sr, output="sos"), x)


def _add(buf: np.ndarray, sig: np.ndarray, at: float, sr: int) -> None:
    i = int(at * sr)
    if i >= buf.shape[1] or i + sig.shape[-1] <= 0:
        return
    j = min(buf.shape[1], i + sig.shape[-1])
    buf[:, max(i, 0):j] += sig[..., max(-i, 0):j - i]


def sfx_boom(sr: int, rng) -> np.ndarray:
    t = np.arange(int(3.0 * sr)) / sr
    f = 28.0 + 70.0 * np.exp(-t * 1.6)
    body = np.sin(2 * np.pi * np.cumsum(f) / sr) * np.exp(-t * 1.3)
    noise = _lp(rng.standard_normal(t.size), 600, sr) * np.exp(-t * 4.0) * 1.6
    return (body + noise) * 0.9


def sfx_riser(sr: int, rng, length: float = 3.5) -> np.ndarray:
    t = np.arange(int(length * sr)) / sr
    k = t / length
    f = 120.0 * np.exp(k * np.log(1800.0 / 120.0))
    tone = np.sin(2 * np.pi * np.cumsum(f) / sr) * 0.25
    noise = _bp(rng.standard_normal(t.size), 300, 5000, sr) * 0.5
    return (tone + noise) * (k ** 2.2) * 0.8 * np.minimum(1.0, (length - t) / 0.05 + 0.0)


def sfx_ping(sr: int, rng) -> np.ndarray:
    t = np.arange(int(2.5 * sr)) / sr
    return (np.sin(2 * np.pi * 880 * t) * 0.5 + np.sin(2 * np.pi * 1320 * t) * 0.25) * np.exp(-t * 2.5) * 0.45


def sfx_whoosh(sr: int, rng) -> np.ndarray:
    t = np.arange(int(1.2 * sr)) / sr
    env = np.exp(-((t - 0.6) / 0.25) ** 2)
    return _bp(rng.standard_normal(t.size), 200, 2500, sr) * env * 0.25


def make_music(total: float, mood: str, seed: str, sfx: list[tuple[str, float, float]],
               transitions: list[float], sr: int) -> np.ndarray:
    """Return stereo float array (2, n)."""
    rng = np.random.default_rng(zlib.crc32(seed.encode()))
    n = int(total * sr)
    t = np.arange(n) / sr
    notes = MOODS.get(mood, MOODS["dark"])
    out = np.zeros((2, n), dtype=np.float64)
    for ch in range(2):
        det = 0.35 if ch == 0 else -0.35
        sig = np.zeros(n)
        for i, f in enumerate(notes):
            lfo = 0.5 + 0.5 * np.sin(2 * np.pi * (0.04 + 0.013 * i) * t + rng.uniform(0, 6.28))
            vib = 1.0 + 0.002 * np.sin(2 * np.pi * (0.2 + 0.05 * i) * t)
            amp = (0.22 if i < 2 else 0.1) * lfo
            sig += amp * np.sin(2 * np.pi * (f + det) * vib * t + rng.uniform(0, 6.28))
            sig += amp * 0.25 * np.sin(2 * np.pi * (f * 2 + det) * t + rng.uniform(0, 6.28))
        out[ch] = sig
    # slow filtered noise bed
    for ch in range(2):
        out[ch] += _lp(rng.standard_normal(n), 400, sr) * 0.06
    # reverb
    ir_t = np.arange(int(2.6 * sr)) / sr
    ir = rng.standard_normal(ir_t.size) * np.exp(-ir_t / 0.8)
    for ch in range(2):
        wet = fftconvolve(out[ch], ir / np.sqrt(np.sum(ir ** 2)) * 0.5, mode="full")[:n]
        out[ch] = out[ch] * 0.65 + wet * 0.55
    # fades
    fade = np.minimum(1.0, np.minimum(t / 1.5, (total - t) / 2.0))
    out *= fade
    for kind, at, ln in sfx:
        if kind == "boom":
            sig = sfx_boom(sr, rng)
        elif kind == "riser":
            sig = sfx_riser(sr, rng, ln or 3.5)
            at = at  # riser ends at at+len
        elif kind == "ping":
            sig = sfx_ping(sr, rng)
        else:
            continue
        _add(out, np.stack([sig, sig]), at, sr)
    for at in transitions:
        w = sfx_whoosh(sr, rng)
        _add(out, np.stack([w, w]), at - 0.6, sr)
    return out


def mix_master(voice: np.ndarray, music: np.ndarray, sr: int, music_gain: float, duck: float) -> np.ndarray:
    n = max(voice.size, music.shape[1])
    v = np.zeros(n)
    v[: voice.size] = voice
    m = np.zeros((2, n))
    m[:, : music.shape[1]] = music
    mask = (np.abs(v) > 0.02).astype(np.float64)
    env = np.clip(uniform_filter1d(mask, int(0.35 * sr)) * 1.6, 0.0, 1.0)
    env = uniform_filter1d(env, int(0.15 * sr))
    m *= (1.0 - duck * env)[None, :]
    peak = np.max(np.abs(m)) or 1.0
    m = m / peak * music_gain
    mix = m + v[None, :] * 0.9
    mix = np.tanh(mix * 1.1) / np.tanh(1.1)
    mix = mix / max(np.max(np.abs(mix)), 1e-6) * 0.89
    return mix


def write_wav(path: Path, stereo: np.ndarray, sr: int) -> None:
    pcm = (np.clip(stereo.T, -1, 1) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(pcm.tobytes())
