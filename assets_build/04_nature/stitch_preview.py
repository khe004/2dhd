#!/usr/bin/env python3
"""Stitch individual Cycles renders into <500KB labeled multi-view preview JPG."""

import os
from PIL import Image, ImageDraw, ImageFont

TMP_RENDERS = "/Users/kaihe/projects/2dhd/assets_build/04_nature/renders_tmp"
OUT_JPG = "/Users/kaihe/projects/2dhd/assets_build/previews/04_nature_preview.jpg"
os.makedirs(os.path.dirname(OUT_JPG), exist_ok=True)

ROWS = [
    [("willow_left_front.png", "Willow Left - Front"),
     ("willow_left_hd2d.png", "Willow Left - 3/4 HD-2D"),
     ("willow_left_detail.png", "Willow Left - Trunk & Bark Detail")],
    [("willow_right_front.png", "Willow Right - Front"),
     ("willow_right_hd2d.png", "Willow Right - 3/4 HD-2D"),
     ("bamboo_cluster_front.png", "Bamboo Cluster - Front (5.6-8.2m)")],
    [("bamboo_cluster_hd2d.png", "Bamboo Cluster - 3/4 HD-2D"),
     ("bamboo_cluster_detail.png", "Bamboo - Nodes & Leaf Plumes"),
     ("shrub_kit_front.png", "Shrub Kit (01..03) - Front")],
    [("shrub_kit_hd2d.png", "Shrub Kit (01..03) - 3/4 HD-2D"),
     ("cliff_kit_front.png", "Cliff Kit (L / Gorge / R) - Front"),
     ("cliff_kit_hd2d.png", "Cliff Kit - 3/4 HD-2D")],
    [("cliff_kit_detail.png", "Cliff Right - Strata & Moss Detail")],
]

CELL_W, CELL_H = 540, 405
COLS = 3
PAD = 12
HEADER_H = 38

total_w = COLS * CELL_W + (COLS + 1) * PAD
total_h = HEADER_H + len(ROWS) * (CELL_H + PAD) + PAD

canvas = Image.new("RGB", (total_w, total_h), (28, 32, 34))
draw = ImageDraw.Draw(canvas)
font = ImageFont.load_default()

draw.text((PAD, 12), "04_nature - Cuihu Teahouse Nature Kit (Blender 5.3 Cycles Metal Studio Preview)", fill=(235, 240, 235), font=font)

for r_idx, row in enumerate(ROWS):
    for c_idx, (fname, label) in enumerate(row):
        fpath = os.path.join(TMP_RENDERS, fname)
        if not os.path.exists(fpath):
            continue
        im = Image.open(fpath).convert("RGB").resize((CELL_W, CELL_H), Image.Resampling.LANCZOS)
        x = PAD + c_idx * (CELL_W + PAD)
        y = HEADER_H + r_idx * (CELL_H + PAD)
        canvas.paste(im, (x, y))
        draw.rectangle([x, y, x + 280, y + 22], fill=(20, 24, 24))
        draw.text((x + 6, y + 5), label, fill=(220, 245, 200), font=font)

# Save < 500 KB
for q in (86, 80, 74, 68):
    canvas.save(OUT_JPG, format="JPEG", quality=q, optimize=True)
    sz = os.path.getsize(OUT_JPG)
    if sz < 480_000:
        print(f"Saved {OUT_JPG} ({sz // 1024} KB, q={q})")
        break
else:
    canvas.thumbnail((1400, 1800), Image.Resampling.LANCZOS)
    canvas.save(OUT_JPG, format="JPEG", quality=72, optimize=True)
    print(f"Saved resized {OUT_JPG} ({os.path.getsize(OUT_JPG) // 1024} KB)")
