#!/usr/bin/env python3
"""洛阳第一批内景（任务 #19）专属像素 PBR 贴图生成。

严格遵守 assets_build/RULES.md 与全项目 0.0175 m/px (≈57.14 px/m) 像素密度标准：
- 平铺材质 64px = 1.12m、32px = 0.56m；
- 匾额、屏风画、封梯牌按实物尺寸 × 57.14 px/m 生成，无需豁免即天然 1.0x 命中 0.0175 m/px；
- 遵循中原低饱和国风色板（饱和度 <= 0.62，无抖动量化 8~16 色），与 12_luoyang 室外视觉无缝衔接。

用法：python3 assets_build/15_luoyang_interiors/gen_textures.py
"""
from __future__ import annotations

import os
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parent / "textures"
PX_PER_M = 1.0 / 0.0175
RNG = np.random.default_rng(1901)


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
    rough: float = 0.82,
    colors: int = 14,
    emission: np.ndarray | None = None,
) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    alb = quantize(np.clip(albedo, 0, 1), colors)
    Image.fromarray((alb * 255).astype(np.uint8), "RGB").save(OUT / f"{prefix}_albedo.png")
    if hgt is not None:
        nrm = height_to_normal(hgt)
        Image.fromarray((nrm * 255).astype(np.uint8), "RGB").save(OUT / f"{prefix}_normal.png")
        r = np.clip(rough + (hgt - hgt.mean()) * -0.15, 0.15, 0.98)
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


# ---------------------------------------------------------------- 1. 复用与内景平铺材质
def yard_flagstone() -> None:
    """武馆演武院青石板地面：64x64 px (1.12m)，32x16 错缝青石，带微暖秋尘与浅缝。"""
    h = w = 64
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    row = y // 16
    xs = (x + (row % 2) * 16) % 32
    seam = (y % 16 == 0) | (xs == 0)
    bid = (row * 5 + ((x + (row % 2) * 16) // 32)) % 4
    tint = np.choose(bid, [-0.04, 0.02, 0.05, -0.01])
    base = hx("#7B7A71")
    col = base[None, None, :] * (0.94 + tint[..., None]) + (noise(h, w, 0.07) - 0.035)[..., None]
    col[seam] *= 0.68
    hgt = 0.72 - 0.55 * seam + noise(h, w, 0.12)
    save_set("ly_int_yard_stone", col, hgt, rough=0.86, colors=12)


def inn_wood_floor() -> None:
    """客栈暖栗木地板：64x64 px (1.12m)，16px 宽木板横向拼接、错缝木栓与温润木纹。"""
    h = w = 64
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    plank = y // 16
    seam_h = (y % 16 == 0)
    seam_v = ((x + (plank % 2) * 32) % 64 == 0)
    seam = seam_h | seam_v
    grain = np.sin(y * 1.1 + np.sin(x * 0.25) * 1.4 + noise(h, w, 1.5)) * 0.5 + 0.5
    tint = np.choose(plank % 4, [0.95, 1.03, 0.91, 1.00])
    base = hx("#7A583D")
    col = base[None, None, :] * tint[..., None] * (0.88 + 0.18 * grain[..., None])
    col[seam] *= 0.65
    hgt = 0.55 + 0.20 * grain - 0.50 * seam
    save_set("ly_int_inn_floor", col, hgt, rough=0.72, colors=12)


def shuyuan_wood_floor() -> None:
    """书院清雅浅檀木地板：64x64 px (1.12m)，色泽较客栈更清朗温润。"""
    h = w = 64
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    plank = y // 16
    seam_h = (y % 16 == 0)
    seam_v = ((x + (plank % 2) * 32) % 64 == 0)
    seam = seam_h | seam_v
    grain = np.sin(y * 1.25 + noise(h, w, 1.2)) * 0.5 + 0.5
    tint = np.choose(plank % 4, [0.97, 1.02, 0.94, 1.00])
    base = hx("#92785A")
    col = base[None, None, :] * tint[..., None] * (0.90 + 0.14 * grain[..., None])
    col[seam] *= 0.72
    hgt = 0.58 + 0.18 * grain - 0.45 * seam
    save_set("ly_int_shuyuan_floor", col, hgt, rough=0.74, colors=12)


def warm_plaster_wall() -> None:
    """室内暖米粉墙：64x64 px (1.12m)，轻纸筋纹理与柔和明暗。"""
    h = w = 64
    base = hx("#CFC6B4")
    col = base[None, None, :] * (0.94 + noise(h, w, 0.08)[..., None])
    blot = np.kron(noise(8, 8, 1.0), np.ones((8, 8)))
    col *= (0.95 + 0.06 * blot[..., None])
    save_set("ly_int_warm_plaster", col, noise(h, w, 0.18), rough=0.90, colors=10)


def furniture_wood() -> None:
    """内景家具红栗木（桌椅/柜台/书架/楼梯/兵器架）：32x32 px (0.56m)。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    grain = np.sin(y * 1.45 + noise(h, w, 2.0)) * 0.5 + 0.5
    col = hx("#694A34")[None, None, :] * (0.84 + 0.22 * grain[..., None])
    save_set("ly_int_furniture_wood", col, grain * 0.35, rough=0.68, colors=10)


def scholar_wood() -> None:
    """书院浅胡桃木（书案/讲席/屏风框）：32x32 px (0.56m)。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    grain = np.sin(y * 1.35 + noise(h, w, 1.8)) * 0.5 + 0.5
    col = hx("#7F6246")[None, None, :] * (0.86 + 0.20 * grain[..., None])
    save_set("ly_int_scholar_wood", col, grain * 0.32, rough=0.70, colors=10)


def wine_jar_ceramic() -> None:
    """客栈青褐釉酒坛与红纸封口带：32x32 px (0.56m)。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    col = hx("#6B5142")[None, None, :] * (0.88 + 0.14 * (np.sin(y * 0.7) * 0.5 + 0.5)[..., None])
    col += (noise(h, w, 0.06) - 0.03)[..., None]
    # 中上部红纸酒标带
    band = (y >= 9) & (y <= 15)
    col[band] = hx("#9C4036") * (0.92 + noise(h, w, 0.10)[band, None])
    # 坛口麻绳与红封
    neck = (y <= 4)
    col[neck] = hx("#A64438")
    hgt = 0.5 + 0.2 * band.astype(np.float32) + noise(h, w, 0.15)
    save_set("ly_int_wine_jar", col, hgt, rough=0.48, colors=10)


def porcelain_tea() -> None:
    """青瓷茶壶碗盏 / 砚台墨皿：32x32 px (0.56m)。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    col = hx("#9BA89E")[None, None, :] * (0.90 + 0.12 * (y / 32.0)[..., None])
    col += (noise(h, w, 0.05) - 0.025)[..., None]
    save_set("ly_int_porcelain", col, noise(h, w, 0.10), rough=0.38, colors=8)


def steel_weapon() -> None:
    """兵器精铁刃与铜箍：32x32 px (0.56m)。"""
    h = w = 32
    x = np.arange(w)[None, :].repeat(h, 0)
    sheen = np.cos((x / 32.0) * np.pi * 2.0) * 0.5 + 0.5
    col = hx("#8D9398")[None, None, :] * (0.80 + 0.26 * sheen[..., None]) + (noise(h, w, 0.05) - 0.025)[..., None]
    save_set("ly_int_steel", col, sheen * 0.4, rough=0.36, colors=8)


def book_spines() -> None:
    """书院古籍书架书脊阵列：64x64 px (1.12m)，四层竖排线装古籍（靛青/赭褐/宣米/墨灰）。"""
    h = w = 64
    col = np.zeros((h, w, 3), np.float32) + hx("#3B2D22")
    hgt = np.zeros((h, w), np.float32) + 0.2
    palette = [hx("#485A68"), hx("#8C6E4E"), hx("#C2B89F"), hx("#5E4B3E"), hx("#627366"), hx("#7C443B")]
    # 每 16px 一排书格
    for row in range(4):
        y0 = row * 16
        # 底隔板 2px
        col[y0 + 14:y0 + 16, :] = hx("#523B29")
        hgt[y0 + 14:y0 + 16, :] = 0.85
        x = 1
        while x < w - 1:
            bw = int(RNG.integers(3, 6))
            bh = int(RNG.integers(10, 14))
            c = palette[int(RNG.integers(0, len(palette)))]
            top_y = y0 + 14 - bh
            x1 = min(w - 1, x + bw)
            col[top_y:y0 + 14, x:x1] = c * (0.88 + noise(bh, x1 - x, 0.16)[..., None])
            # 白色小书签条
            if bw >= 3 and bh >= 11:
                col[top_y + 2:top_y + 6, x + 1:x + 2] = hx("#D9D1BC")
            hgt[top_y:y0 + 14, x:x1] = 0.65
            x += bw + 1
    save_set("ly_int_books", col, hgt, rough=0.84, colors=14)


def paper_scroll() -> None:
    """宣纸书页与墨迹行文：32x32 px (0.56m)。"""
    h = w = 32
    col = np.zeros((h, w, 3), np.float32) + hx("#D8CEB4")
    col += (noise(h, w, 0.05) - 0.025)[..., None]
    for x in range(4, 28, 4):
        col[4:27, x] = hx("#45403B")
    # 朱红小印
    col[22:26, 4:8] = hx("#9C3E35")
    save_set("ly_int_paper", col, noise(h, w, 0.10), rough=0.88, colors=8)


def crimson_runner() -> None:
    """武馆/客栈朱红暗纹地毯与枪缨布：32x32 px (0.56m)。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    col = hx("#8E3C32")[None, None, :] * (0.90 + noise(h, w, 0.10)[..., None])
    border = (x < 3) | (x >= 29) | (y < 3) | (y >= 29)
    col[border] = hx("#B69352")
    save_set("ly_int_crimson_cloth", col, border.astype(np.float32) * 0.25, rough=0.88, colors=8)


def warm_lamp_paper() -> None:
    """室内暖光灯笼/油灯纸面（独立命名含 lantern_emissive，由 GlbLoader 保留发光材质）。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    rib = (y % 6 == 0)
    col = np.where(rib[..., None], hx("#6D2D24")[None, None, :], hx("#C8553E")[None, None, :])
    emis = np.where(rib[..., None], 0.15, 1.0) * hx("#FFA45A")[None, None, :]
    save_set("ly_int_lantern_emissive", col, None, colors=6, emission=emis)


def warm_window_lattice() -> None:
    """室内暖光木窗格（含 lattice_emissive，室内透出柔和秋日暖光）。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    bar = (x % 8 < 2) | (y % 8 < 2)
    col = np.where(bar[..., None], hx("#4F3D2E")[None, None, :], hx("#DFD4B8")[None, None, :])
    emis = np.where(bar[..., None], 0.0, hx("#E6B872")[None, None, :])
    save_set("ly_int_lattice_emissive", col, bar.astype(np.float32) * 0.6, rough=0.80, colors=6, emission=emis)


# ---------------------------------------------------------------- 2. 匾额与墨竹山水屏风（实物尺寸 × 57.14 px/m）
def plaque(
    prefix: str,
    text: str,
    w_m: float,
    h_m: float,
    bg: str = "#222E36",
    fg: str = "#D4B05E",
    border: str = "#9E7C40",
) -> None:
    w, h = max(16, round(w_m * PX_PER_M)), max(12, round(h_m * PX_PER_M))
    img = Image.new("RGB", (w, h), tuple(int(c * 255) for c in hx(bg)))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, w - 1, h - 1], outline=tuple(int(c * 255) for c in hx(border)), width=2)
    n = len(text)
    size = int(min(h * 0.72, (w - 8) / max(1, n) * 0.90))
    f = _font(size)
    mask = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mask)
    for i, ch in enumerate(text):
        cx = 4 + (w - 8) * (i + 0.5) / n
        cy = h / 2
        md.text((cx, cy), ch, font=f, fill=255, anchor="mm")
    m = np.array(mask) > 105
    a = np.array(img).astype(np.float32) / 255.0
    a[m] = hx(fg)
    emis = np.zeros_like(a)
    emis[m] = hx(fg) * 0.28
    save_set(prefix, a, None, colors=8, emission=emis)


def ink_bamboo_screen() -> None:
    """书院高台墨竹山水屏风画心：3.4m x 1.7m -> 194 x 97 px，完全满足 0.0175 m/px！"""
    w_m, h_m = 3.4, 1.7
    w, h = round(w_m * PX_PER_M), round(h_m * PX_PER_M)
    a = np.zeros((h, w, 3), np.float32) + hx("#D4C9AE")
    a += (noise(h, w, 0.05) - 0.025)[..., None]

    # 远山青黛叠嶂
    xs = np.arange(w, dtype=np.float32)
    mtn1 = (h * 0.62 - np.sin(xs * 0.045) * 14 - np.cos(xs * 0.11) * 7).astype(np.int32)
    mtn2 = (h * 0.76 - np.sin(xs * 0.065 + 1.2) * 10 - np.cos(xs * 0.15) * 5).astype(np.int32)
    for x in range(w):
        y1 = max(8, min(h - 4, int(mtn1[x])))
        y2 = max(12, min(h - 4, int(mtn2[x])))
        a[y1:y2, x] = hx("#86948F") * (0.94 + noise(max(1, y2 - y1), 1, 0.08))
        a[y2:h - 3, x] = hx("#64726E") * (0.94 + noise(max(1, h - 3 - y2), 1, 0.08))

    # 几竿墨竹与竹叶
    for bx in (26, 42, 152, 168):
        for yy in range(14, h - 6):
            dx = int(np.sin(yy * 0.06) * 2.0)
            cx = max(2, min(w - 3, bx + dx))
            a[yy, cx - 1:cx + 1] = hx("#3E4A44")
            if yy % 14 == 0:
                a[yy, cx - 2:cx + 2] = hx("#2D3531")
        # 竹叶簇
        for ly in (20, 34, 48):
            for side in (-1, 1):
                for k in range(1, 9):
                    lx = max(2, min(w - 2, bx + side * k))
                    ly2 = max(2, min(h - 2, ly + k // 2))
                    a[ly2:ly2 + 2, lx] = hx("#4B5B51")

    # 屏风四扇竖框分隔线与金边
    a[0:2, :] = hx("#5A4433")
    a[-2:, :] = hx("#5A4433")
    a[:, 0:2] = hx("#5A4433")
    a[:, -2:] = hx("#5A4433")
    for div in (w // 4, w // 2, 3 * w // 4):
        a[:, div - 1:div + 1] = hx("#5A4433")
    # 右上朱红落款印
    a[10:18, w - 18:w - 10] = hx("#9C3F35")
    save_set("ly_int_screen_art", a, None, rough=0.86, colors=12)


def main() -> None:
    yard_flagstone()
    inn_wood_floor()
    shuyuan_wood_floor()
    warm_plaster_wall()
    furniture_wood()
    scholar_wood()
    wine_jar_ceramic()
    porcelain_tea()
    steel_weapon()
    book_spines()
    paper_scroll()
    crimson_runner()
    warm_lamp_paper()
    warm_window_lattice()
    plaque("ly_int_plaque_yanwu", "演武堂", 1.80, 0.50)
    plaque("ly_int_plaque_inn", "洛水佳酿", 1.80, 0.48, bg="#38251C", fg="#D9B462", border="#A47D40")
    plaque("ly_int_plaque_shuyuan", "明德笃学", 1.90, 0.50, bg="#253034", fg="#D8BA6A", border="#9B8147")
    plaque("ly_int_sign_upstairs", "二楼修葺", 0.90, 0.34, bg="#4A3526", fg="#DFC58C", border="#8C683E")
    ink_bamboo_screen()


if __name__ == "__main__":
    main()
