#!/usr/bin/env python3
"""路人行走视频的首帧：一张 1280x720 放 10 个人，两排五列，直接用游戏里的站姿放大 4 倍，长相不会走样。
civ_03/04/06 是 civ_02 换色，civ_07 是 civ_01 换色，取帧后跟着换色，不占位置。
用法：start_frames.py left|front|back"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
TEX = ROOT / "demos/godot-cuihu/assets/textures"
OUT = Path(__file__).resolve().parent / "raw"
PEOPLE = ["civ_01", "civ_02", "civ_05", "ly_townswoman", "ly_scholar_walker",
          "ly_traveling_merchant", "ly_elder_man", "ly_elder_woman", "ly_constable", "song"]
ROWS = {"front": 0, "left": 1, "back": 3}
SCALE, CELL, FEET = 4, (256, 360), 330


def figure(name: str, view: str) -> Image.Image:
    if name == "song":  # 宋明远用不带剑的首帧，剑鞘取帧后再贴
        a = np.asarray(Image.open(ROOT / f"assets_build/song_gait/raw/start_{view}.png").convert("RGB")).astype(int)
        m = a[..., 1] - np.maximum(a[..., 0], a[..., 2]) < 40
        y, x = np.where(m)
        im = Image.fromarray(np.dstack([a.astype(np.uint8), m.astype(np.uint8) * 255])[y.min():y.max() + 1, x.min():x.max() + 1])
        return im.resize((round(im.width * 74 * SCALE / im.height), 74 * SCALE), Image.NEAREST)
    im = Image.open(TEX / f"npc_{name}_sheet.png").convert("RGBA").crop((0, 96 * ROWS[view], 64, 96 * ROWS[view] + 96))
    im.putalpha(im.getchannel("A").point(lambda v: 255 if v > 127 else 0))
    im = im.crop(im.getbbox())
    return im.resize((im.width * SCALE, im.height * SCALE), Image.NEAREST)


if __name__ == "__main__":
    for view in sys.argv[1:] or ["left"]:
        c = Image.new("RGBA", (1280, 720), (0, 255, 0, 255))
        for i, n in enumerate(PEOPLE):
            f = figure(n, view)
            c.alpha_composite(f, (i % 5 * CELL[0] + (CELL[0] - f.width) // 2, i // 5 * CELL[1] + FEET - f.height))
            print(n, f.size)
        c.convert("RGB").save(OUT / f"start_{view}.png", optimize=True)
