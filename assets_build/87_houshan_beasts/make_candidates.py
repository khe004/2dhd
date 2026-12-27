#!/usr/bin/env python3
"""任务 #87 野兽造型候选：抠品红、还原成 1:1 像素，和主角、同一块战斗棋盘背景摆在一起出对比图。"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "assets_build/59_qingxu_combat"))
import make_qingxu as mq

UP = 4


## 站姿在游戏里的长或高（像素，1 像素 0.0175 米），出招按同一比例缩
SIZE = {"tiger": ("w", 118), "python": ("h", 96), "wolf": ("w", 78)}
SIZE_LEADER = 92  # 狼 C 左边那只是头狼


def poses(path: Path):
    """抠品红、分开左右两只、缩到游戏里的大小。"""
    rgb = np.asarray(Image.open(path).convert("RGB")); fg = mq.pbs.extract_fg_mask_crimson_safe(rgb)
    lab, _ = ndimage.label(ndimage.binary_dilation(fg, iterations=6)); size = np.bincount(lab.ravel()); size[0] = 0
    two = sorted(np.argsort(size)[-2:], key=lambda i: np.where(lab == i)[1].mean())  # 尾巴和爪子上下交错也分得开
    cut = []
    for i in two:
        m = ndimage.binary_erosion(fg & (lab == i), iterations=1); ys, xs = np.where(m); box = np.s_[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        cut.append((rgb[box], m[box]))
    kind = path.stem[:-2]; axis, px = SIZE[kind]
    k = px / cut[0][0].shape[1 if axis == "w" else 0]
    ks = [SIZE_LEADER / cut[0][0].shape[1], SIZE["wolf"][1] / cut[1][0].shape[1]] if path.stem == "wolf_c" else [k, k]
    out = [shrink(c, m, z) for (c, m), z in zip(cut, ks)]
    print(path.stem, "站姿", out[0].size, "出招", out[1].size)
    return out


def shrink(c: np.ndarray, m: np.ndarray, k: float, colors: int = 28) -> Image.Image:
    size = (max(1, round(c.shape[1] * k)), max(1, round(c.shape[0] * k)))
    f = m.astype(np.float32); cov = np.asarray(Image.fromarray(f).resize(size, Image.BOX))
    ch = [np.asarray(Image.fromarray(c[:, :, i].astype(np.float32) * f).resize(size, Image.BOX)) / np.maximum(cov, .01) for i in range(3)]
    im = Image.fromarray(np.dstack(ch).clip(0, 255).astype(np.uint8)).quantize(colors, dither=Image.Dither.NONE).convert("RGB")
    im.putalpha(Image.fromarray(((cov > .5) * 255).astype(np.uint8))); return im


def main():
    bg = Image.open(ROOT / "files/2026-12-23-houshan-boards-1.jpg").convert("RGB")
    crops = {"tiger": (700, 380, 1160, 560), "python": (1290 + 760, 180, 1290 + 1220, 360), "wolf": (750, 1150, 1210, 1330)}
    hero = Image.open(mq.TEX / "swordsman_sheet.png").convert("RGBA").crop((0, 192, 64, 288))
    font = ImageFont.truetype("/System/Library/Fonts/STHeiti Medium.ttc", 44)
    for kind in ("tiger", "python", "wolf"):
        rows = []
        for n in "abc":
            a, b = poses(HERE / f"candidates/{kind}_{n}.jpg")
            row = bg.crop(crops[kind]).resize((400, 116), Image.BOX).convert("RGBA"); x = 46
            for im in (hero.crop(hero.getbbox()), a, b):
                sh = Image.new("RGBA", row.size); ImageDraw.Draw(sh).ellipse((x + 2, 104, x + im.width - 2, 112), fill=(20, 26, 18, 110)); row.alpha_composite(sh)
                row.alpha_composite(im, (x, 109 - im.height)); x += im.width + 16
            row = row.convert("RGB").resize((400 * UP, 116 * UP), 0)
            ImageDraw.Draw(row).text((26, 22), n.upper(), font=font, fill=(255, 244, 214), stroke_width=4, stroke_fill=(30, 26, 20)); rows.append(row)
        o = Image.new("RGB", (400 * UP, 116 * UP * 3 + 16), (24, 24, 22))
        for i, r in enumerate(rows): o.paste(r, (0, i * (116 * UP + 8)))
        o.save(ROOT / f"files/2026-12-24-beasts-{kind}.png", optimize=True)


if __name__ == "__main__": main()
