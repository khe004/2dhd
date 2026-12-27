#!/usr/bin/env python3
"""师姐走跑视频的首帧：把定稿 A 的三个朝向抠出来，放到 1280x720 的纯品红底上。
她的玉簪和玉佩是绿的，所以不用主角那种绿底。"""
from pathlib import Path
import numpy as np
from PIL import Image

RAW = Path(__file__).resolve().parent / "raw"
TALL = 560  # 三张统一身高，上下留边，头发和衣摆甩起来不出画
MAGENTA = (255, 0, 255)


def cut(name: str) -> Image.Image:
    a = np.asarray(Image.open(RAW / name).convert("RGB")).astype(int); r, g, b = a[..., 0], a[..., 1], a[..., 2]
    bg = (g > 150) & (g > r + 60) & (g > b + 60) & (r < 90) if name.startswith("front") else (np.minimum(r, b) > g + 70) & (np.abs(r - b) < 70)
    y, x = np.where(~bg)
    out = np.dstack([a.astype(np.uint8), (~bg).astype(np.uint8) * 255])[y.min():y.max() + 1, x.min():x.max() + 1]
    return Image.fromarray(out)


for src, dst in (("front_a.jpg", "start_front.png"), ("left_a.jpg", "start_left.png"), ("back_a.jpg", "start_back.png")):
    im = cut(src); im = im.resize((round(im.width * TALL / im.height), TALL), Image.NEAREST)
    c = Image.new("RGBA", (1280, 720), (*MAGENTA, 255)); c.alpha_composite(im, ((1280 - im.width) // 2, 90)); c.convert("RGB").save(RAW / dst, optimize=True)
    print(dst, im.size)
