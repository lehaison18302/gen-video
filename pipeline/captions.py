"""Caption / overlay rendering with Pillow (Vietnamese-safe, no libass needed)."""
from __future__ import annotations

import re
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont


def _font(cfg: dict, size: int) -> ImageFont.FreeTypeFont:
    for p in (cfg["font"], cfg.get("font_fallback", "")):
        try:
            return ImageFont.truetype(p, size)
        except Exception:
            continue
    return ImageFont.load_default()


def _wrap(draw: ImageDraw.ImageDraw, text: str, font, max_w: int) -> list[str]:
    lines, cur = [], ""
    for w in text.split():
        trial = (cur + " " + w).strip()
        if draw.textlength(trial, font=font) <= max_w or not cur:
            cur = trial
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


def render_text(text: str, cfg: dict, canvas_w: int, size: int, fill=(255, 255, 255, 255),
                stroke=(0, 0, 0, 255), glow=None) -> Image.Image:
    font = _font(cfg, size)
    probe = ImageDraw.Draw(Image.new("RGBA", (10, 10)))
    lines = _wrap(probe, text, font, int(canvas_w * 0.86))
    lh = int(size * 1.22)
    pad = int(size * 0.35)
    w = canvas_w
    h = lh * len(lines) + pad * 2
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    layers = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layers)
    sw = max(3, size // 9)
    for i, line in enumerate(lines):
        tw = d.textlength(line, font=font)
        x, y = (w - tw) / 2, pad + i * lh
        d.text((x, y), line, font=font, fill=fill, stroke_width=sw, stroke_fill=stroke)
    shadow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    for i, line in enumerate(lines):
        tw = sd.textlength(line, font=font)
        sd.text(((w - tw) / 2 + 3, pad + i * lh + 6), line, font=font, fill=(0, 0, 0, 200),
                stroke_width=sw, stroke_fill=(0, 0, 0, 200))
    shadow = shadow.filter(ImageFilter.GaussianBlur(size // 14))
    img.alpha_composite(shadow)
    if glow:
        g = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        gd = ImageDraw.Draw(g)
        for i, line in enumerate(lines):
            tw = gd.textlength(line, font=font)
            gd.text(((w - tw) / 2, pad + i * lh), line, font=font, fill=glow, stroke_width=sw + 4, stroke_fill=glow)
        img.alpha_composite(g.filter(ImageFilter.GaussianBlur(size // 6)))
    img.alpha_composite(layers)
    return img


def chunk_narration(text: str, max_words: int) -> list[str]:
    """Split into short caption chunks, respecting sentence/clause boundaries."""
    parts = re.split(r"(?<=[.!?…:;,])\s+", text.strip())
    chunks: list[str] = []
    for part in parts:
        words = part.split()
        if not words:
            continue
        n = max(1, -(-len(words) // max_words))  # ceil
        size = -(-len(words) // n)
        for i in range(0, len(words), size):
            chunks.append(" ".join(words[i:i + size]))
    merged: list[str] = []
    for c in chunks:  # avoid 1-2 word flashes
        if merged and len(c.split()) < 3 and len((merged[-1] + " " + c).split()) <= max_words + 2:
            merged[-1] += " " + c
        else:
            merged.append(c)
    return merged


def build_caption_items(timeline: dict, cfg: dict, out_dir: Path) -> list[dict]:
    """Render PNGs; return [{png, x, y, start, end}] for the ffmpeg overlay chain."""
    out_dir.mkdir(parents=True, exist_ok=True)
    W, H = timeline["width"], timeline["height"]
    k = W / 1080.0
    items: list[dict] = []
    n = 0
    for sc in timeline["scenes"]:
        # narration captions, timed by character weight across the voice span
        chunks = chunk_narration(sc["narration"], cfg["max_words"])
        weights = [max(len(c), 1) for c in chunks]
        total_w = sum(weights)
        t = sc["voice_start"]
        span = sc["voice_end"] - sc["voice_start"]
        for c, wgt in zip(chunks, weights):
            dur = span * wgt / total_w
            img = render_text(c, cfg, W, int(cfg["size"] * k))
            p = out_dir / f"cap_{n:03d}.png"
            img.save(p)
            items.append({"png": str(p), "x": 0, "y": int(H * cfg["y_ratio"]),
                          "start": t, "end": t + dur + 0.04})
            t += dur
            n += 1
        # big overlay text
        for ov in sc.get("overlays", []):
            pos = ov.get("pos", "center")
            size = int((104 if pos == "top" else 88) * k)
            img = render_text(ov["text"], cfg, W, size, fill=(255, 225, 150, 255), glow=(255, 160, 40, 180))
            p = out_dir / f"ov_{n:03d}.png"
            img.save(p)
            y = int(H * (0.10 if pos == "top" else 0.30))
            s = sc["start"] + float(ov.get("at", 0.5))
            items.append({"png": str(p), "x": 0, "y": y, "start": s, "end": s + float(ov.get("dur", 3.0))})
            n += 1
    return items
