#!/usr/bin/env python3
"""任务 #87 后山野兽精灵表。造型定稿之前先用候选图的两个侧面姿势拼草稿表，好让战斗和地图跑起来；
正面、背面、走路和倒地等 Kai 挑完造型再画。每格脚底离格底 3 像素，和人物精灵一样。"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import make_candidates as mc

wd, pbs = mc.mq.wd, mc.mq.pbs
BEASTS = {"beast_tiger": ("tiger_c", (160, 112), 0), "beast_python": ("python_b", (160, 112), 0), "beast_wolf_alpha": ("wolf_c", (128, 96), 0), "beast_wolf": ("wolf_a", (128, 96), 0)}


def put(sheet: Image.Image, im: Image.Image, r: int, c: int, cell: tuple[int, int]):
    assert im.width <= cell[0] and im.height <= cell[1] - 3, (im.size, cell)
    sheet.alpha_composite(im, (c * cell[0] + (cell[0] - im.width) // 2, (r + 1) * cell[1] - 3 - im.height))


def save(name: str, sheet: Image.Image, cell: tuple[int, int]):
    a = np.asarray(sheet).copy(); a[a[:, :, 3] == 0] = 0
    assert wd.compute_strict_magenta_count(a) == 0, name
    old = pbs.CELL_H; pbs.CELL_H = cell[1]
    n = pbs.generate_tangent_normal_sheet_rgba(a, cell_w=cell[0]); pbs.CELL_H = old
    for suffix, x in (("sheet", a), ("normal", n)):
        f = f"enemy_{name}_{suffix}.png"; Image.fromarray(x).save(wd.TEX_DIR / f, optimize=True); wd.write_import_file(f, suffix == "normal")


def main():
    for name, (src, cell, _) in BEASTS.items():
        stand, bite = mc.poses(HERE / f"candidates/{src}.jpg")
        down = stand.transpose(Image.FLIP_TOP_BOTTOM).resize((stand.width, stand.height * 6 // 10), 0)
        walk, combat = (Image.new("RGBA", (cell[0] * 4, cell[1] * 4)) for _ in range(2))
        for r in range(4):
            f = (lambda im: im.transpose(Image.FLIP_LEFT_RIGHT)) if r == 2 else (lambda im: im)
            for c in range(4):
                put(walk, f(stand), r, c, cell); put(combat, f((stand, stand, bite, down)[c]), r, c, cell)
        save(name + "_walk", walk, cell); save(name + "_combat", combat, cell)


if __name__ == "__main__": main()
