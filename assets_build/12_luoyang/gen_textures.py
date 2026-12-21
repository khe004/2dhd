#!/usr/bin/env python3
"""洛阳城（任务 #12）像素贴图生成。

全部按 0.0175 m/px（≈57 px/m）设计：平铺贴图 64 px = 1.12 m 一个周期；匾额 / 布告按实物尺寸 × 57 出图，
所以字也是同一像素颗粒（不用像茶楼匾额那样走豁免名单）。
色板取 docs/WORLD_MAP.md 第 4 节「中原腹地」：夯土褐 #8C7458 · 古瓦灰 #4A4F54 · 朱门 #964135 · 苍松 #4F6652，
整体低饱和（饱和度 ≤ 0.62），量化到 12~20 色、无抖动。

用法：python3 assets_build/12_luoyang/gen_textures.py   → 写到 assets_build/12_luoyang/textures/
"""
from __future__ import annotations

import os
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parent / "textures"
PX_PER_M = 1.0 / 0.0175
RNG = np.random.default_rng(12)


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
    return (n * 0.5 + 0.5)


def save_set(prefix: str, albedo: np.ndarray, hgt: np.ndarray | None = None, rough: float = 0.82,
             colors: int = 16, emission: np.ndarray | None = None) -> None:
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


# ---------------------------------------------------------------- 平铺材质
def rammed_earth() -> None:
    """夯土墙：横向夯层，每层约 0.18 m（10 px），层间深色缝，表面颗粒。"""
    h = w = 64
    y = np.arange(h)[:, None].repeat(w, 1)
    layer = (y // 10) % 2
    base = hx("#8C7458")
    col = base[None, None, :] * (0.92 + 0.08 * layer[..., None]) + (noise(h, w, 0.10) - 0.05)[..., None]
    seam = (y % 10 == 0)
    col[seam] *= 0.78
    hgt = 0.6 + 0.2 * layer - 0.4 * seam + noise(h, w, 0.25)
    save_set("ly_rammed_earth", col, hgt, rough=0.92, colors=12)


def grey_tile() -> None:
    """古瓦灰筒瓦：竖向瓦垄 8 px 一条（0.14 m），横向每 12 px 一道瓦头阴影。"""
    h = w = 64
    x = np.arange(w)[None, :].repeat(h, 0)
    y = np.arange(h)[:, None].repeat(w, 1)
    ridge = np.cos((x % 8) / 8.0 * 2 * np.pi) * 0.5 + 0.5
    row = (y % 12) / 12.0
    base = hx("#4A4F54")
    col = base[None, None, :] * (0.78 + 0.34 * ridge[..., None]) * (0.86 + 0.18 * row[..., None])
    col += (noise(h, w, 0.05) - 0.025)[..., None]
    hgt = ridge * 0.8 + row * 0.3
    save_set("ly_grey_tile", col, hgt, rough=0.7, colors=12)


def red_lacquer() -> None:
    """朱漆木：柱子、门框。竖向细木纹。"""
    h = w = 32
    x = np.arange(w)[None, :].repeat(h, 0)
    grain = np.sin(x * 1.7 + noise(h, w, 2.0)) * 0.5 + 0.5
    col = hx("#964135")[None, None, :] * (0.86 + 0.16 * grain[..., None])
    hgt = grain * 0.3
    save_set("ly_red_lacquer", col, hgt, rough=0.55, colors=10)


def dark_wood() -> None:
    """深栗木：梁枋、栏杆、布告板框。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    grain = np.sin(y * 1.3 + noise(h, w, 2.5)) * 0.5 + 0.5
    col = hx("#5A4433")[None, None, :] * (0.84 + 0.22 * grain[..., None])
    save_set("ly_dark_wood", col, grain * 0.4, rough=0.75, colors=10)


def stone() -> None:
    """青灰条石：台基、台阶、柱础。32x16 px 一块（0.56x0.28 m）错缝。"""
    h = w = 64
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    row = y // 16
    xs = (x + (row % 2) * 16) % 32
    seam = (y % 16 == 0) | (xs == 0)
    block_id = row * 7 + (x + (row % 2) * 16) // 32
    tint = (np.sin(block_id * 12.9898) * 43758.5453) % 1.0
    base = hx("#8B8A82")
    col = base[None, None, :] * (0.88 + 0.12 * tint[..., None]) + (noise(h, w, 0.06) - 0.03)[..., None]
    col[seam] *= 0.66
    hgt = 0.7 - 0.6 * seam + noise(h, w, 0.15)
    save_set("ly_stone", col, hgt, rough=0.86, colors=12)


def plaster() -> None:
    """粉墙：书院白墙，微黄、轻斑驳。"""
    h = w = 64
    col = hx("#D4D0C7")[None, None, :] * (0.94 + noise(h, w, 0.08)[..., None])
    blot = noise(h // 8, w // 8, 1.0)
    blot = np.kron(blot, np.ones((8, 8)))
    col *= (0.97 + 0.03 * blot[..., None])
    save_set("ly_plaster", col, noise(h, w, 0.2), rough=0.9, colors=10)


def door_red() -> None:
    """朱门：门板竖缝 + 铜门钉（每 10 px 一排）。64 px = 1.12 m。"""
    h = w = 64
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    col = hx("#8A3A30")[None, None, :] * (0.9 + noise(h, w, 0.1)[..., None])
    plank = (x % 16 == 0)
    col[plank] *= 0.7
    stud = ((x % 10) - 5) ** 2 + ((y % 10) - 5) ** 2 <= 2
    col[stud] = hx("#B08C4A")
    hgt = 0.4 + 0.5 * stud - 0.3 * plank
    save_set("ly_door_red", col, hgt, rough=0.5, colors=10)


def paving() -> None:
    """广场方砖：32x32 px（0.56 m）一块，青灰带黄。"""
    h = w = 64
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    seam = (y % 32 == 0) | (x % 32 == 0)
    bid = (y // 32) * 2 + (x // 32)
    tint = np.choose(bid, [0.0, 0.06, 0.03, 0.09])
    col = hx("#7E7A6E")[None, None, :] * (0.9 + tint[..., None]) + (noise(h, w, 0.07) - 0.035)[..., None]
    col[seam] *= 0.72
    hgt = 0.7 - 0.6 * seam + noise(h, w, 0.12)
    save_set("ly_paving", col, hgt, rough=0.88, colors=12)


def lattice() -> None:
    """书院 / 客栈窗格：米色窗纸 + 深木方格（8 px 一格），夜里窗纸发暖光。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    bar = (x % 8 < 2) | (y % 8 < 2)
    col = np.where(bar[..., None], hx("#4A3A2E")[None, None, :], hx("#D8CDB4")[None, None, :])
    emis = np.where(bar[..., None], 0.0, hx("#E0A860")[None, None, :])
    save_set("ly_lattice_emissive", col, bar.astype(np.float32) * 0.6, rough=0.8, colors=6, emission=emis)


def lantern() -> None:
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    rib = (y % 6 == 0)
    col = np.where(rib[..., None], hx("#6A2C24")[None, None, :], hx("#C24A3A")[None, None, :])
    emis = np.where(rib[..., None], 0.1, 1.0) * hx("#FF9A50")[None, None, :]
    save_set("ly_lantern_emissive", col, None, colors=6, emission=emis)


def cloth_banner() -> None:
    """客栈酒旗布：米黄布 + 朱红镶边，字单独画在匾额贴图里。"""
    h = w = 32
    col = hx("#CDBE9A")[None, None, :] * (0.92 + noise(h, w, 0.1)[..., None])
    save_set("ly_cloth", col, None, colors=8)


# ---------------------------------------------------------------- 文字贴图
def _font(size: int) -> ImageFont.FreeTypeFont:
    for path, idx in [("/System/Library/Fonts/Supplemental/Songti.ttc", 6),
                      ("/System/Library/Fonts/Supplemental/Songti.ttc", 2),
                      ("/System/Library/Fonts/STHeiti Medium.ttc", 0)]:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size=size, index=idx)
            except Exception:
                continue
    return ImageFont.load_default()


def plaque(prefix: str, text: str, w_m: float, h_m: float, vertical: bool = False,
           bg: str = "#23303A", fg: str = "#D2AE5C", border: str = "#9C7A3E") -> None:
    """匾额：按实物尺寸 × 57 px/m 出图，二值化文字（不抗锯齿），金字深底 + 一圈金边。"""
    w, h = max(8, round(w_m * PX_PER_M)), max(8, round(h_m * PX_PER_M))
    img = Image.new("RGB", (w, h), tuple(int(c * 255) for c in hx(bg)))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, w - 1, h - 1], outline=tuple(int(c * 255) for c in hx(border)), width=2)
    n = len(text)
    if vertical:
        size = int(min(w * 0.78, (h - 6) / n * 0.92))
    else:
        size = int(min(h * 0.74, (w - 8) / n * 0.92))
    f = _font(size)
    mask = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mask)
    for i, ch in enumerate(text):
        if vertical:
            cx, cy = w / 2, 3 + (h - 6) * (i + 0.5) / n
        else:
            cx, cy = 4 + (w - 8) * (i + 0.5) / n, h / 2
        md.text((cx, cy), ch, font=f, fill=255, anchor="mm")
    m = np.array(mask) > 110  # 二值化：像素字不发糊
    a = np.array(img).astype(np.float32) / 255.0
    a[m] = hx(fg)
    emis = np.zeros_like(a)
    emis[m] = hx(fg) * 0.35
    save_set(prefix, a, None, colors=8, emission=emis)


def notice_paper() -> None:
    """布告栏：木板上钉几张告示（横线代表字行），1.6 x 1.0 m。"""
    w, h = round(1.6 * PX_PER_M), round(1.0 * PX_PER_M)
    a = np.zeros((h, w, 3), np.float32) + hx("#5E4836")
    a += (noise(h, w, 0.06) - 0.03)[..., None]
    sheets = [(4, 5, 30, 40), (38, 3, 66, 30), (70, 8, 88, 52), (36, 34, 64, 54)]
    for x0, y0, x1, y1 in sheets:
        a[y0:y1, x0:x1] = hx("#D9CCAA")
        a[y0, x0:x1] = hx("#A89878")
        for yy in range(y0 + 5, y1 - 3, 4):
            seg = RNG.integers(x0 + 3, x0 + 6)
            a[yy, seg:x1 - 3] = hx("#3A3430")
        a[y0 + 1:y0 + 3, (x0 + x1) // 2] = hx("#8E3A30")  # 钉子 / 官印
    # 最大那张左上角画一个朱红「悬赏」印
    a[8:14, 6:12] = hx("#9A3A32")
    save_set("ly_notice_board", a, None, colors=10)


def main() -> None:
    rammed_earth(); grey_tile(); red_lacquer(); dark_wood(); stone(); plaster(); door_red(); paving()
    lattice(); lantern(); cloth_banner()
    plaque("ly_plaque_luoyang", "洛阳", 1.40, 0.62)
    plaque("ly_plaque_wuguan", "中州武馆", 2.10, 0.56)
    plaque("ly_plaque_shuyuan", "洛邑书院", 2.10, 0.56)
    plaque("ly_plaque_inn", "洛水客栈", 2.10, 0.56)
    plaque("ly_plaque_banner", "客栈", 0.56, 1.30, vertical=True, bg="#CDBE9A", fg="#7A2E28", border="#8E3A30")
    notice_paper()


if __name__ == "__main__":
    main()
