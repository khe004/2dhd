#!/usr/bin/env python3
"""洛阳西坊与夜间暗市（任务 #21）专属像素贴图生成。

全部按 0.0175 m/px（≈57.14 px/m）出图，低饱和国风色板，量化无抖动。
复用的基础材质（夯土/灰瓦/青石/朱漆/深木/粉墙/暖窗格/红灯笼）直接从 assets_build/12_luoyang/textures/ 读取，
这里只生成西坊与暗市专属贴图：
  - ly_west_bluestone         偏巷/西大街青石板（略深略冷，与中央广场方砖区分层次）
  - ly_west_dark_door         暗市黑木铁钉厚门（暗褐木板 + 熟铁包钉 + 铜门环）
  - ly_west_ghost_lantern_emissive  暗市幽青鬼灯（青玉色发光灯纸 + 深竹骨架）
  - ly_west_plaque_pawn       「恒通当」匾额 (1.26 x 0.42 m)
  - ly_west_plaque_grocer     「西坊杂货」匾额 (1.40 x 0.42 m)
  - ly_west_plaque_lane       「幽巷」石额 (0.98 x 0.42 m)
  - ly_west_plaque_dark       「子夜」暗匾 (0.98 x 0.35 m)
  - ly_west_foliage           古树秋叶像素簇 (32 x 32 RGBA，二值透明)
  - ly_west_bark              古树老皮 (32 x 32)
"""
from __future__ import annotations

import os
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parent / "textures"
PX_PER_M = 1.0 / 0.0175
RNG = np.random.default_rng(21)


def hx(s: str) -> np.ndarray:
    s = s.lstrip("#")
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255.0


def noise(h: int, w: int, scale: float = 1.0) -> np.ndarray:
    return RNG.random((h, w)).astype(np.float32) * scale


def quantize(rgb: np.ndarray, colors: int) -> np.ndarray:
    img = Image.fromarray(np.clip(rgb * 255, 0, 255).astype(np.uint8), "RGB")
    q = img.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    return np.array(q.convert("RGB")).astype(np.float32) / 255.0


def height_to_normal(hgt: np.ndarray, strength: float = 2.0) -> np.ndarray:
    gy, gx = np.gradient(hgt)
    n = np.dstack([-gx * strength, gy * strength, np.ones_like(hgt)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def save_set(
    prefix: str,
    albedo: np.ndarray,
    hgt: np.ndarray | None = None,
    rough: float = 0.84,
    colors: int = 12,
    emission: np.ndarray | None = None,
) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    alb = quantize(np.clip(albedo, 0, 1), colors)
    Image.fromarray((alb * 255).astype(np.uint8), "RGB").save(OUT / f"{prefix}_albedo.png")
    if hgt is not None:
        nrm = height_to_normal(hgt)
        Image.fromarray((nrm * 255).astype(np.uint8), "RGB").save(OUT / f"{prefix}_normal.png")
        r = np.clip(rough + (hgt - hgt.mean()) * -0.15, 0, 1)
        Image.fromarray((r * 255).astype(np.uint8), "L").save(OUT / f"{prefix}_roughness.png")
    if emission is not None:
        Image.fromarray((np.clip(emission, 0, 1) * 255).astype(np.uint8), "RGB").save(OUT / f"{prefix}_emission.png")
    print("wrote", prefix)


def _font(size: int) -> ImageFont.FreeTypeFont:
    for path, idx in [
        ("/System/Library/Fonts/Supplemental/Songti.ttc", 6),
        ("/System/Library/Fonts/Supplemental/Songti.ttc", 2),
        ("/System/Library/Fonts/STHeiti Medium.ttc", 0),
    ]:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size=size, index=idx)
            except Exception:
                continue
    return ImageFont.load_default()


def west_bluestone() -> None:
    """西大街与偏巷青石板：错缝长条青石 32x16 px (0.56 x 0.28 m)，带微苔石缝。"""
    h = w = 64
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    row = y // 16
    xs = (x + (row % 2) * 16) % 32
    seam = (y % 16 == 0) | (xs == 0)
    bid = row * 5 + (x + (row % 2) * 16) // 32
    tint = (np.sin(bid * 17.31) * 1234.5) % 1.0
    base = hx("#697074")
    col = base[None, None, :] * (0.87 + 0.14 * tint[..., None]) + (noise(h, w, 0.06) - 0.03)[..., None]
    # 石缝略偏青苔暗色，增加古巷质感
    moss = seam & (noise(h, w, 1.0) > 0.55)
    col[seam] = hx("#3E4345")
    col[moss] = hx("#4B5B4A")
    hgt = 0.72 - 0.55 * seam + noise(h, w, 0.14)
    save_set("ly_west_bluestone", col, hgt, rough=0.80, colors=14)


def west_dark_door() -> None:
    """暗市黑木铁钉门：深玄木竖板 + 熟铁横箍/门钉 + 青铜门环。"""
    h = w = 64
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    grain = np.sin(x * 1.4 + noise(h, w, 1.6)) * 0.5 + 0.5
    col = hx("#342C29")[None, None, :] * (0.84 + 0.22 * grain[..., None])
    plank = (x % 16 == 0)
    col[plank] *= 0.62
    strap = (y == 12) | (y == 13) | (y == 14) | (y == 48) | (y == 49) | (y == 50)
    col[strap] = hx("#2C3034")
    stud = ((x % 10 - 5) ** 2 + (y % 10 - 5) ** 2 <= 2) & ((y < 42) | (y > 52))
    col[stud] = hx("#585A56")
    # 铜门环（偏靠右侧门缝处）
    cx, cy = 44, 34
    d2 = (x - cx) ** 2 + (y - cy) ** 2
    ring = (d2 >= 18) & (d2 <= 32)
    plate = (x - cx) ** 2 + (y - (cy - 5)) ** 2 <= 10
    col[ring] = hx("#8E7A50")
    col[plate] = hx("#6E5D3E")
    hgt = 0.45 + 0.35 * strap + 0.5 * stud + 0.4 * ring - 0.3 * plank
    save_set("ly_west_dark_door", col, hgt, rough=0.68, colors=12)


def ghost_lantern() -> None:
    """暗市幽青鬼灯：青玉色灯纸 + 墨竹骨架，夜里幽幽亮起。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    rib = (y % 6 == 0)
    col = np.where(rib[..., None], hx("#1E3638")[None, None, :], hx("#4F9B96")[None, None, :])
    emis = np.where(rib[..., None], 0.08, 1.0) * hx("#3DE6DA")[None, None, :]
    save_set("ly_west_ghost_lantern_emissive", col, None, colors=6, emission=emis)


def plaque(
    prefix: str,
    text: str,
    w_m: float,
    h_m: float,
    bg: str = "#23303A",
    fg: str = "#D2AE5C",
    border: str = "#9C7A3E",
    emis_mul: float = 0.32,
) -> None:
    w, h = max(8, round(w_m * PX_PER_M)), max(8, round(h_m * PX_PER_M))
    img = Image.new("RGB", (w, h), tuple(int(c * 255) for c in hx(bg)))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, w - 1, h - 1], outline=tuple(int(c * 255) for c in hx(border)), width=2)
    n = len(text)
    size = int(min(h * 0.74, (w - 8) / n * 0.92))
    f = _font(size)
    mask = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mask)
    for i, ch in enumerate(text):
        cx, cy = 4 + (w - 8) * (i + 0.5) / n, h / 2
        md.text((cx, cy), ch, font=f, fill=255, anchor="mm")
    m = np.array(mask) > 110
    a = np.array(img).astype(np.float32) / 255.0
    a[m] = hx(fg)
    emis = np.zeros_like(a)
    emis[m] = hx(fg) * emis_mul
    save_set(prefix, a, None, colors=8, emission=emis)


def tree_bark() -> None:
    h = w = 32
    x = np.arange(w)[None, :].repeat(h, 0)
    y = np.arange(h)[:, None].repeat(w, 1)
    ridge = np.sin(x * 1.1 + np.sin(y * 0.4) * 1.4) * 0.5 + 0.5
    col = hx("#4B4035")[None, None, :] * (0.76 + 0.38 * ridge[..., None]) + (noise(h, w, 0.08) - 0.04)[..., None]
    save_set("ly_west_bark", col, ridge * 0.8, rough=0.92, colors=10)


def tree_foliage() -> None:
    """古树秋叶像素簇：32x32 RGBA 二值透明，国风低饱和暗赭金/苍绿混叶。"""
    OUT.mkdir(parents=True, exist_ok=True)
    h = w = 32
    img = np.zeros((h, w, 4), np.uint8)
    palette = [
        (78, 86, 56),
        (96, 100, 62),
        (134, 108, 62),
        (158, 124, 68),
        (114, 88, 52),
    ]
    yy, xx = np.mgrid[0:h, 0:w]
    centers = [(16, 15, 11), (10, 17, 7), (22, 17, 7), (15, 9, 6), (13, 21, 6), (20, 11, 6)]
    mask = np.zeros((h, w), dtype=bool)
    for cx, cy, r in centers:
        mask |= (xx - cx) ** 2 + (yy - cy) ** 2 <= r ** 2
    # 边缘咬出像素叶隙
    bite = RNG.random((h, w)) > 0.78
    dist_c = np.sqrt((xx - 16) ** 2 + (yy - 16) ** 2)
    mask &= ~(bite & (dist_c > 8.5))
    ys, xs = np.where(mask)
    for y, x in zip(ys, xs):
        shade = 0.0
        if y < 14:
            shade += 0.35
        if x < 15:
            shade += 0.25
        idx = int(np.clip(RNG.integers(0, 3) + (2 if shade > 0.3 else 0), 0, len(palette) - 1))
        img[y, x, :3] = palette[idx]
        img[y, x, 3] = 255
    Image.fromarray(img, "RGBA").save(OUT / "ly_west_foliage_albedo.png")
    print("wrote ly_west_foliage")


def main() -> None:
    west_bluestone()
    west_dark_door()
    ghost_lantern()
    plaque("ly_west_plaque_pawn", "恒通当", 1.26, 0.42, bg="#26282E", fg="#CFAF64", border="#8E7242")
    plaque("ly_west_plaque_grocer", "西坊杂货", 1.40, 0.42, bg="#473326", fg="#DFC58E", border="#8D6E48")
    plaque("ly_west_plaque_lane", "幽巷", 0.98, 0.42, bg="#3E4448", fg="#D5CCB6", border="#6F7470", emis_mul=0.12)
    plaque("ly_west_plaque_dark", "子夜", 0.98, 0.35, bg="#1C262B", fg="#58C4BE", border="#3B5D60", emis_mul=0.70)
    tree_bark()
    tree_foliage()


if __name__ == "__main__":
    main()
