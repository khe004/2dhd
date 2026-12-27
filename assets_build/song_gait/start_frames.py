#!/usr/bin/env python3
"""宋明远走跑视频的首帧：三个朝向抠出来，统一身高，放到 1280x720 的纯绿底上（他身上没有绿色）。"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

RAW = Path(__file__).resolve().parent / "raw"
TALL = 560

for k in ("front", "left", "back"):
    a = np.asarray(Image.open(RAW / f"{k}.jpg").convert("RGB")).astype(int)
    m = a[..., 1] - np.maximum(a[..., 0], a[..., 2]) < 40
    lab, _ = ndimage.label(m); m = lab == 1 + np.argmax(np.bincount(lab.ravel())[1:])
    y, x = np.where(m); im = Image.fromarray(np.dstack([a.astype(np.uint8), m.astype(np.uint8) * 255])[y.min():y.max() + 1, x.min():x.max() + 1])
    im = im.resize((round(im.width * TALL / im.height), TALL), Image.NEAREST)
    c = Image.new("RGBA", (1280, 720), (0, 255, 0, 255)); c.alpha_composite(im, ((1280 - im.width) // 2, 90)); c.convert("RGB").save(RAW / f"start_{k}.png", optimize=True)
