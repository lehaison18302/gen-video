"""Build one topic: TTS -> timeline -> music -> Godot render -> ffmpeg compose."""
from __future__ import annotations

import json
import shutil
from pathlib import Path

from PIL import Image

import audio
import captions
import tts
from common import (BUILD, ENGINE, OUTPUT, ROOT, find_ffmpeg, find_godot, load_config, load_plan, run)
from plan_tools import validate, write_plan_md


def make_timeline(topic: Path, cfg: dict, scale: float = 1.0) -> dict:
    plan = load_plan(topic)
    errs = validate(plan)
    if errs:
        raise SystemExit("Plan không hợp lệ:\n- " + "\n- ".join(errs))
    b = BUILD / topic.name
    (b / "audio").mkdir(parents=True, exist_ok=True)
    tm = cfg["timing"]
    scenes, cursor = [], 0.0
    for i, sc in enumerate(plan["scenes"]):
        path, vdur = tts.synth_scene(sc["narration"], b / "audio", cfg["tts"])
        dur = max(tm["min_scene"], float(sc.get("min_duration", 0)), tm["lead"] + vdur + tm["tail"])
        scenes.append({
            "index": i, "type": sc["type"], "params": sc.get("params", {}), "seed": 1000 + i * 17,
            "start": round(cursor, 3), "duration": round(dur, 3),
            "voice_file": str(path), "voice_start": round(cursor + tm["lead"], 3),
            "voice_end": round(cursor + tm["lead"] + vdur, 3),
            "narration": sc["narration"], "overlays": sc.get("overlays", []), "sfx": sc.get("sfx", []),
        })
        cursor += dur
    w, h = cfg["video"]["width"], cfg["video"]["height"]
    tl = {"slug": topic.name, "width": int(w * scale), "height": int(h * scale), "fps": cfg["video"]["fps"],
          "total": round(cursor, 3), "mood": plan.get("mood", "dark"), "scenes": scenes}
    (b / "timeline.json").write_text(json.dumps(tl, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"  timeline: {len(scenes)} cảnh, {cursor:.1f}s")
    return tl


def make_audio(topic: Path, tl: dict, cfg: dict) -> Path:
    sr = cfg["audio"]["sample_rate"]
    total = tl["total"]
    voice = audio.np.zeros(int((total + 1) * sr), dtype=audio.np.float32)
    sfx, trans = [], []
    for sc in tl["scenes"]:
        v = audio.decode_mono(Path(sc["voice_file"]), sr)
        i = int(sc["voice_start"] * sr)
        voice[i:i + v.size] += v[: voice.size - i]
        for fx in sc["sfx"]:
            at = sc["start"] + (fx["at"] if "at" in fx else fx.get("at_frac", 0.0) * sc["duration"])
            sfx.append((fx["type"], at, float(fx.get("len", 0.0))))
        if sc["index"] > 0:
            trans.append(sc["start"])
    music = audio.make_music(total, tl["mood"], tl["slug"], sfx, trans, sr)
    master = audio.mix_master(voice[: int(total * sr)], music, sr, cfg["audio"]["music_gain"], cfg["audio"]["duck"])
    out = BUILD / topic.name / "master.wav"
    audio.write_wav(out, master, sr)
    return out


def render_frames(topic: Path, tl_path: Path, frames: Path, start=None, end=None, stride: int = 1) -> None:
    frames.mkdir(parents=True, exist_ok=True)
    cmd = [find_godot(), "--path", ENGINE, "--rendering-method", "gl_compatibility", "--audio-driver", "Dummy",
           "--resolution", "270x480", "--", f"--timeline={tl_path.as_posix()}", f"--out={frames.as_posix()}",
           f"--stride={stride}"]
    if start is not None:
        cmd.append(f"--start={start}")
    if end is not None:
        cmd.append(f"--end={end}")
    run(cmd)


def compose(topic: Path, tl: dict, cfg: dict, master: Path, frames: Path) -> Path:
    b = BUILD / topic.name
    items = captions.build_caption_items(tl, cfg["captions"], b / "captions")
    ff = find_ffmpeg()
    OUTPUT.mkdir(exist_ok=True)
    out = OUTPUT / f"{topic.name}.mp4"
    cmd = [ff, "-y", "-hide_banner", "-loglevel", "warning", "-framerate", tl["fps"], "-i", (frames / "f%05d.jpg"),
           "-i", master]
    for it in items:
        cmd += ["-i", it["png"]]
    chain, prev = [], "[0:v]"
    for i, it in enumerate(items):
        lbl = f"[v{i}]"
        chain.append(f"{prev}[{i + 2}:v]overlay=x={it['x']}:y={it['y']}:"
                     f"enable='between(t,{it['start']:.3f},{it['end']:.3f})'{lbl}")
        prev = lbl
    chain.append(f"{prev}format=yuv420p[vout]")
    cmd += ["-filter_complex", ";".join(chain), "-map", "[vout]", "-map", "1:a",
            "-c:v", "libx264", "-preset", "medium", "-crf", cfg["video"]["crf"], "-r", tl["fps"],
            "-af", "loudnorm=I=-15:TP=-1.5:LRA=11", "-c:a", "aac", "-b:a", "192k", "-ar", "48000",
            "-t", f"{tl['total']:.3f}", "-movflags", "+faststart", out]
    run(cmd)
    run([ff, "-y", "-hide_banner", "-loglevel", "error", "-ss", "1.5", "-i", out, "-frames:v", "1",
         "-q:v", "2", b / "thumbnail.jpg"])
    return out


def build(topic: Path, only: str | None = None, scale: float = 1.0, force: bool = False) -> Path | None:
    cfg = load_config()
    print(f"== Build {topic.name} ==")
    write_plan_md(topic)
    b = BUILD / topic.name
    frames = b / ("frames" if scale == 1.0 else f"frames_{scale}")
    tl = make_timeline(topic, cfg, scale)
    tl_path = b / "timeline.json"
    if only in (None, "audio"):
        master = make_audio(topic, tl, cfg)
        print(f"  audio: {master}")
    master = b / "master.wav"
    if only in (None, "render"):
        expected = int(tl["total"] * tl["fps"])
        have = len(list(frames.glob("f*.jpg"))) if frames.exists() else 0
        if force or have < expected - 1:
            if frames.exists():
                shutil.rmtree(frames)
            render_frames(topic, tl_path, frames)
        else:
            print(f"  frames đã có ({have}); dùng --force để render lại")
    if only in (None, "compose"):
        out = compose(topic, tl, cfg, master, frames)
        print(f"  => {out}")
        return out
    return None


def contact_sheet(topic: Path, fracs=(0.15, 0.85), cols: int = 7, scale: float = 0.3) -> Path:
    """Render a low-res still at a few moments of every scene and tile them (fast visual check)."""
    cfg = load_config()
    tl = make_timeline(topic, cfg, scale=scale)
    b = BUILD / topic.name
    tmp = b / "preview"
    if tmp.exists():
        shutil.rmtree(tmp)
    tl_path = b / "timeline.json"
    files = []
    for sc in tl["scenes"]:
        for k, fr in enumerate(fracs):
            t = sc["start"] + sc["duration"] * fr
            d = tmp / f"s{sc['index']}_{k}"
            render_frames(topic, tl_path, d, start=round(t, 3), end=round(t + 0.05, 3), stride=1)
            files.append(sorted(d.glob("f*.jpg"))[0])
    ims = [Image.open(f) for f in files]
    w, h = ims[0].size
    rows = -(-len(ims) // cols)
    sheet = Image.new("RGB", (w * min(cols, len(ims)), h * rows))
    for i, im in enumerate(ims):
        sheet.paste(im, ((i % cols) * w, (i // cols) * h))
    out = b / "contact_sheet.jpg"
    sheet.save(out, quality=90)
    return out
