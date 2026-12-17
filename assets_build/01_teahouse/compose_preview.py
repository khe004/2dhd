#!/usr/bin/env python3
"""Composite the 4 rendered views into a clean labeled 2x2 JPG collage (<500 KB)."""

import os
from PIL import Image, ImageDraw, ImageFont

from config import WORK_DIR, PREVIEW_OUT

RENDER_DIR = os.path.join(WORK_DIR, "renders")


def main():
    panels = [
        ("v1_main_34.png", "1. 3/4 Main Camera View"),
        ("v2_front.png", "2. Front Elevation"),
        ("v3_closeup_plaque.png", "3. Plaque, Dougong, Lantern & Lattice"),
        ("v4_closeup_eave_roof.png", "4. Flying Eave, 3D Tiles, Gable & Finial"),
    ]
    imgs = [Image.open(os.path.join(RENDER_DIR, f)).convert("RGB") for f, _ in panels]
    pw, ph = imgs[0].size
    pad = 8
    out_w = pw * 2 + pad * 3
    out_h = ph * 2 + pad * 3
    canvas = Image.new("RGB", (out_w, out_h), (28, 30, 34))
    draw = ImageDraw.Draw(canvas)

    try:
        font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 20)
    except Exception:
        font = ImageFont.load_default()

    coords = [
        (pad, pad),
        (pw + pad * 2, pad),
        (pad, ph + pad * 2),
        (pw + pad * 2, ph + pad * 2),
    ]
    for (img, (_, label)), (ox, oy) in zip(zip(imgs, panels), coords):
        canvas.paste(img, (ox, oy))
        draw.rectangle([ox + 8, oy + 8, ox + 430, oy + 38], fill=(18, 20, 24))
        draw.text((ox + 16, oy + 12), label, fill=(242, 224, 178), font=font)

    os.makedirs(os.path.dirname(PREVIEW_OUT), exist_ok=True)
    # Enforce < 500 KB JPG rule
    for q in (88, 82, 76, 70):
        canvas.save(PREVIEW_OUT, format="JPEG", quality=q, optimize=True)
        sz_kb = os.path.getsize(PREVIEW_OUT) / 1024.0
        if sz_kb < 490.0:
            print(f"[compose_preview] Saved {PREVIEW_OUT} ({sz_kb:.1f} KB, q={q})")
            return
    # Downscale slightly if still > 500KB
    canvas = canvas.resize((int(out_w * 0.85), int(out_h * 0.85)), Image.Resampling.LANCZOS)
    canvas.save(PREVIEW_OUT, format="JPEG", quality=80, optimize=True)
    print(f"[compose_preview] Saved downscaled {PREVIEW_OUT} ({os.path.getsize(PREVIEW_OUT) / 1024.0:.1f} KB)")


if __name__ == "__main__":
    main()
