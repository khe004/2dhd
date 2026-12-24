#!/usr/bin/env python3
"""任务 #87 后山野兽精灵表：老虎、巨蟒、头狼、山狼。造型是 Kai 2026-12-24 挑的 C。
raw/<野兽>_walk.jpg 和 _combat.jpg 每张 4 列 3 行：侧面（朝左）、正面、背面；朝右那行用侧面镜像。
走路四步；出招四格是警戒、蓄力、扑咬、倒地。每格脚底离格底 3 像素，和人物精灵一样。"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import make_candidates as mc

wd, pbs = mc.mq.wd, mc.mq.pbs
from scipy import ndimage

# 原稿名：(精灵名, 格子, 按侧面第一格的 "w" 长还是 "h" 高定大小, 走路表多少像素, 出招表多少像素)
# 山狼两张原稿一张头低一张头高，长度不能直接比，按正面的头对齐
BEASTS = {
    "tiger": ("beast_tiger", (160, 128), "w", 118, 118), "python": ("beast_python", (160, 112), "h", 98, 98),
    "alpha": ("beast_wolf_alpha", (128, 112), "w", 92, 92), "wolf": ("beast_wolf", (128, 112), "w", 88, 70),
}
COLORS = 40
EYE = (236, 172, 66)


def cut(path: Path, n: int = 3) -> list[list[tuple[np.ndarray, np.ndarray]]]:
    """抠品红，取最大的 4 × n 只，按行按列排好。"""
    rgb = np.asarray(Image.open(path).convert("RGB")); fg = pbs.extract_fg_mask_crimson_safe(rgb)
    lab, _ = ndimage.label(ndimage.binary_dilation(fg, iterations=2)); size = np.bincount(lab.ravel()); size[0] = 0
    got = []
    for i in np.argsort(size)[-4 * n:]:
        m = ndimage.binary_erosion(fg & (lab == i)); ys, xs = np.where(m); box = np.s_[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        got.append((ys.max(), (xs.min() + xs.max()) / 2, rgb[box], m[box]))
    got.sort(key=lambda g: g[0])
    rows = [sorted(got[r * 4:r * 4 + 4], key=lambda g: g[1]) for r in range(n)]
    for r in range(n):
        assert all(abs(g[1] / rgb.shape[1] * 4 - c - .5) < .35 for c, g in enumerate(rows[r])), (path.name, r)
    return [[(g[2], g[3]) for g in row] for row in rows]


def scaled(rows, how: tuple[str, int], ref_cols, wolf: bool) -> list[list[Image.Image]]:
    k = how[1] / np.mean([rows[0][c][0].shape[1 if how[0] == "w" else 0] for c in ref_cols])
    return [[eyes(mc.shrink(c, m, k, 64), c, k) if wolf else mc.shrink(c, m, k, 64) for c, m in row] for row in rows]


def eyes(im: Image.Image, c: np.ndarray, k: float) -> Image.Image:
    """狼眼缩小以后只剩灰色，像闭着眼：按原稿里琥珀色的位置点回去。"""
    r, g, b = (c[:, :, i].astype(int) for i in range(3))
    lab, n = ndimage.label(ndimage.binary_dilation((r > 180) & (g > 90) & (b < 110) & (r - b > 95), iterations=2))
    size = np.bincount(lab.ravel())
    for i in range(1, n + 1):
        if size[i] < 30: continue
        y, x = (int(v * k) for v in ndimage.center_of_mass(lab == i))
        if im.getpixel((x, y))[3]: im.putpixel((x, y), (*EYE, 255))
    return im


# 侧面走路的后腿：(从多高往下算腿, 远侧后腿从哪开始, 两条后腿的分界, 脚尖摆几像素)，前三个是占全身的比例
HIND = {"tiger": (.70, .57, .77, 6), "alpha": (.70, .47, .71, 5), "wolf": (.68, .51, .71, 4)}


def step_hind(im: Image.Image, col: int, spec) -> Image.Image:
    """agy 画的后腿几乎不动。把两条后腿从胯下往脚尖斜着推开、收拢，第 1 格最开，第 3 格最拢，中间两格不动。"""
    a = np.asarray(im); h, w = a.shape[:2]; top, x0, x1 = int(h * spec[0]), int(w * spec[1]), int(w * spec[2])
    way = (1, 0, -1, 0)[col] * spec[3]; pad = 8
    out = np.zeros((h, w + pad * 2, 4), np.uint8); out[:, pad:-pad] = a
    for y in range(top, h):
        d = round(way * (y - top) / (h - 1 - top)); out[y, pad + x0:] = 0
        for lo, hi, dx in ((x0, x1, -d), (x1, w, d)):
            px = a[y, lo:hi]; on = np.where(px[:, 3] > 0)[0]; out[y, pad + lo + on + dx] = px[on]
    return Image.fromarray(out)


def put(sheet: Image.Image, im: Image.Image, r: int, c: int, cell: tuple[int, int]):
    im = im.crop(im.getbbox()); assert im.width <= cell[0] and im.height <= cell[1] - 3, (im.size, cell, r, c)
    sheet.alpha_composite(im, (c * cell[0] + (cell[0] - im.width) // 2, (r + 1) * cell[1] - 3 - im.height))


def lock_palette(sheets: list[Image.Image]) -> list[Image.Image]:
    """两张表共用一套颜色。"""
    px = np.concatenate([np.asarray(s)[np.asarray(s)[:, :, 3] > 0][:, :3] for s in sheets])
    pal = Image.fromarray(px[None]).quantize(COLORS, dither=Image.Dither.NONE)
    out = []
    for s in sheets:
        q = s.convert("RGB").quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB")
        a = np.asarray(q).copy(); eye = (np.asarray(s)[:, :, :3] == EYE).all(2); a[eye] = EYE; q = Image.fromarray(a); q.putalpha(s.getchannel("A")); out.append(q)
    return out


def save(name: str, sheet: Image.Image, cell: tuple[int, int]):
    a = np.asarray(sheet).copy(); a[a[:, :, 3] == 0] = 0
    assert wd.compute_strict_magenta_count(a) == 0, name
    old = pbs.CELL_H; pbs.CELL_H = cell[1]
    try: n = pbs.generate_tangent_normal_sheet_rgba(a, cell_w=cell[0])
    finally: pbs.CELL_H = old
    for suffix, x in (("sheet", a), ("normal", n)):
        f = f"enemy_{name}_{suffix}.png"; Image.fromarray(x).save(wd.TEX_DIR / f, optimize=True); wd.write_import_file(f, suffix == "normal")


def main():
    for raw, (name, cell, axis, px_walk, px_combat) in BEASTS.items():
        sheets = []
        for kind, how, ref_cols in (("walk", (axis, px_walk), range(4)), ("combat", (axis, px_combat), [0])):
            side, front, back = scaled(cut(HERE / f"raw/{raw}_{kind}.jpg"), how, ref_cols, raw in ("alpha", "wolf"))
            legs = HERE / f"raw/{raw}_side.jpg" # 侧面走路单独重画过，后腿迈得开
            if kind == "walk" and legs.exists(): side = scaled(cut(legs, 1), how, ref_cols, raw in ("alpha", "wolf"))[0]
            if kind == "walk" and raw in HIND: side = [step_hind(im, c, HIND[raw]) for c, im in enumerate(side)]
            sheet = Image.new("RGBA", (cell[0] * 4, cell[1] * 4))
            for r, line in enumerate((front, side, [im.transpose(Image.FLIP_LEFT_RIGHT) for im in side], back)):
                for c, im in enumerate(line): put(sheet, im, r, c, cell)
            print(name, kind, *("/".join(f"{im.width}x{im.height}" for im in line) for line in (side, front, back)), sep="  "); sheets.append(sheet)
        for kind, sheet in zip(("walk", "combat"), lock_palette(sheets)): save(f"{name}_{kind}", sheet, cell)


if __name__ == "__main__": main()
