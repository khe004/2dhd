#!/usr/bin/env python3
"""洛阳东市与街市生活（看板 #20）像素贴图生成脚本。

严格遵守 0.0175 m/px（≈57.14 px/m）基准与低饱和中原国风秋日色板（饱和度 <= 0.62，无抖动量化）。
输出到 assets_build/18_luoyang_east/textures/，与 12_luoyang/textures/ 隔离无冲突。
"""
from __future__ import annotations

import os
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parent / "textures"
PX_PER_M = 1.0 / 0.0175
RNG = np.random.default_rng(202620)


def hx(s: str) -> np.ndarray:
    s = s.lstrip("#")
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255.0


def noise(h: int, w: int, scale: float = 1.0) -> np.ndarray:
    return RNG.random((h, w)).astype(np.float32) * scale


def quantize(rgb: np.ndarray, colors: int) -> np.ndarray:
    img = Image.fromarray(np.clip(rgb * 255, 0, 255).astype(np.uint8), "RGB")
    q = img.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    return np.array(q.convert("RGB")).astype(np.float32) / 255.0


def clamp_sat(rgb: np.ndarray, max_sat: float = 0.58) -> np.ndarray:
    arr = np.clip(rgb, 0.0, 1.0)
    mx = arr.max(axis=2, keepdims=True)
    mn = arr.min(axis=2, keepdims=True)
    delta = mx - mn
    sat = np.where(mx > 1e-5, delta / np.maximum(mx, 1e-5), 0.0)
    scale = np.where(sat > max_sat, max_sat / np.maximum(sat, 1e-5), 1.0)
    return np.clip(mx - (mx - arr) * scale, 0.0, 1.0)


def height_to_normal(hgt: np.ndarray, strength: float = 2.0) -> np.ndarray:
    gy, gx = np.gradient(hgt)
    n = np.dstack([-gx * strength, gy * strength, np.ones_like(hgt)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def save_set(prefix: str, albedo: np.ndarray, hgt: np.ndarray | None = None, rough: float = 0.85,
             colors: int = 12, emission: np.ndarray | None = None) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    alb = quantize(clamp_sat(albedo, 0.58), colors)
    Image.fromarray((alb * 255).astype(np.uint8), "RGB").save(OUT / f"{prefix}_albedo.png")
    if hgt is not None:
        nrm = height_to_normal(hgt)
        Image.fromarray((nrm * 255).astype(np.uint8), "RGB").save(OUT / f"{prefix}_normal.png")
        r = np.clip(rough + (hgt - hgt.mean()) * -0.14, 0.08, 0.98)
        Image.fromarray((r * 255).astype(np.uint8), "L").save(OUT / f"{prefix}_roughness.png")
    if emission is not None:
        em = np.clip(emission, 0.0, 1.0)
        Image.fromarray((em * 255).astype(np.uint8), "RGB").save(OUT / f"{prefix}_emission.png")
    print("wrote", prefix, alb.shape[1], "x", alb.shape[0])


def make_awning(prefix: str, col_a: str, col_b: str, hem_col: str) -> None:
    """低饱和粗布条纹遮阳棚（64x64 = 1.12m），含编织微凹凸法线。"""
    h = w = 64
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    stripe = (x // 8) % 2
    col = np.where(stripe[..., None] == 0, hx(col_a)[None, None, :], hx(col_b)[None, None, :])
    weave = (((x + y) % 2) * 0.04 - 0.02)[..., None]
    col = col + weave + (noise(h, w, 0.05) - 0.025)[..., None]
    hem = y >= 56
    col[hem] = hx(hem_col)
    hgt = 0.5 + 0.14 * np.sin(x / 8.0 * np.pi) + weave[..., 0] * 2.0
    save_set(prefix, col, hgt, rough=0.92, colors=10)


def bamboo_weave() -> None:
    """编织竹篾：用于果蔬竹筐与摊位围挡。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    checker = ((x // 4) + (y // 4)) % 2
    col = np.where(checker[..., None] == 0, hx("#9C8356")[None, None, :], hx("#7A643F")[None, None, :])
    seam = (x % 4 == 0) | (y % 4 == 0)
    col[seam] *= 0.78
    col += (noise(h, w, 0.06) - 0.03)[..., None]
    hgt = 0.45 + 0.25 * checker - 0.25 * seam
    save_set("ly_east_bamboo", col, hgt, rough=0.86, colors=10)


def produce_pile() -> None:
    """秋日果蔬竹筐顶面：柿子、秋梨、青菜混合像素颗粒（低饱和）。"""
    h = w = 32
    col = np.zeros((h, w, 3), np.float32) + hx("#6A5838")
    palette = [hx("#A85B3C"), hx("#B4914B"), hx("#5E7648"), hx("#996A3A")]
    for i in range(42):
        cx = int(RNG.integers(2, w - 2))
        cy = int(RNG.integers(2, h - 2))
        rr = int(RNG.integers(2, 4))
        c = palette[int(RNG.integers(0, len(palette)))]
        yy, xx = np.ogrid[:h, :w]
        mask = (xx - cx) ** 2 + (yy - cy) ** 2 <= rr ** 2
        col[mask] = c * (0.9 + float(RNG.random()) * 0.16)
    save_set("ly_east_produce", col, noise(h, w, 0.35), rough=0.80, colors=12)


def steamer_top() -> None:
    """竹制蒸笼顶盖：编竹圈 + 热气微白边。"""
    h = w = 32
    yy, xx = np.ogrid[:h, :w]
    d = np.sqrt((xx - 15.5) ** 2 + (yy - 15.5) ** 2)
    col = np.zeros((h, w, 3), np.float32) + hx("#B49B6E")
    ring = (d > 11.0) & (d <= 14.5)
    inner = d <= 11.0
    col[ring] = hx("#8D7347")
    col[inner] = hx("#C2AB80")
    col[((yy % 4 == 0) & inner)] *= 0.86
    hgt = 0.5 + 0.3 * ring - 0.1 * (yy % 4 == 0)
    save_set("ly_east_steamer", col, hgt, rough=0.85, colors=10)


def silk_rolls() -> None:
    """绸布摊匹布：低饱和四色条纹布卷。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    band = (x // 8) % 4
    cols = [hx("#4E6878"), hx("#8E5248"), hx("#B5985E"), hx("#687C62")]
    col = np.zeros((h, w, 3), np.float32)
    for b in range(4):
        col[band == b] = cols[b]
    col += (np.sin(y * 1.1) * 0.04)[..., None]
    col[(x % 8 == 0)] *= 0.72
    hgt = 0.5 + 0.25 * np.sin((x % 8) / 8.0 * np.pi)
    save_set("ly_east_silk", col, hgt, rough=0.68, colors=12)


def scroll_art() -> None:
    """字画古玩摊挂轴：泛黄宣纸 + 水墨远山与题跋小印。"""
    h, w = 48, 28
    col = np.zeros((h, w, 3), np.float32) + hx("#CBC1A5")
    col += (noise(h, w, 0.05) - 0.025)[..., None]
    # 上下绫边
    col[:5, :] = hx("#5D6B68")
    col[-5:, :] = hx("#5D6B68")
    col[5:7, :] = hx("#9C824B")
    col[-7:-5, :] = hx("#9C824B")
    # 水墨山影
    for x in range(3, w - 3):
        peak = int(28 - 8 * np.sin(x * 0.28) - 4 * np.cos(x * 0.65))
        col[peak:36, x] = hx("#586162")
        peak2 = int(33 - 5 * np.sin(x * 0.35 + 1.2))
        col[peak2:39, x] = hx("#3E4547")
    # 题字竖行与朱印
    col[10:19, 20] = hx("#3A3632")
    col[10:16, 17] = hx("#3A3632")
    col[20:23, 19:22] = hx("#923E34")
    save_set("ly_east_scroll", col, None, rough=0.88, colors=10)


def teahouse_lattice() -> None:
    """茶楼二层暖窗格：深木框 + 温暖透光米黄窗纸。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    bar = (x % 8 < 2) | (y % 8 < 2)
    col = np.where(bar[..., None], hx("#443427")[None, None, :], hx("#DFCCA2")[None, None, :])
    emis = np.where(bar[..., None], 0.0, hx("#E8AE5C")[None, None, :]) * 0.72
    save_set("ly_east_lattice", col, bar.astype(np.float32) * 0.6, rough=0.78, colors=6, emission=emis)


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
           bg: str = "#1C2124", fg: str = "#CFA95A", border: str = "#9C7B3C",
           emission_mul: float = 0.30) -> None:
    """按实物尺寸 × 57.14 px/m 出图，二值化像素文字，严格 0.0175 m/px。"""
    w, h = max(12, round(w_m * PX_PER_M)), max(12, round(h_m * PX_PER_M))
    img = Image.new("RGB", (w, h), tuple(int(c * 255) for c in hx(bg)))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, w - 1, h - 1], outline=tuple(int(c * 255) for c in hx(border)), width=2)
    n = len(text)
    if vertical:
        size = int(min(w * 0.72, (h - 8) / n * 0.88))
    else:
        size = int(min(h * 0.70, (w - 10) / n * 0.90))
    f = _font(max(8, size))
    mask = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mask)
    for i, ch in enumerate(text):
        if vertical:
            cx, cy = w / 2, 4 + (h - 8) * (i + 0.5) / n
        else:
            cx, cy = 5 + (w - 10) * (i + 0.5) / n, h / 2
        md.text((cx, cy), ch, font=f, fill=255, anchor="mm")
    m = np.array(mask) > 105
    a = np.array(img).astype(np.float32) / 255.0
    a[m] = hx(fg)
    emis = np.zeros_like(a)
    if emission_mul > 0.0:
        emis[m] = hx(fg) * emission_mul
    save_set(prefix, a, None, colors=8, emission=emis if emission_mul > 0.0 else None)


def main() -> None:
    make_awning("ly_east_awning_fruit", "#627354", "#C4B99B", "#4C5840")
    make_awning("ly_east_awning_snack", "#8C5442", "#C9BCA0", "#5C362B")
    make_awning("ly_east_awning_curio", "#465864", "#BEBCAE", "#2F3D46")
    make_awning("ly_east_awning_silk", "#7A5260", "#CEC1A8", "#50363F")
    bamboo_weave()
    produce_pile()
    steamer_top()
    silk_rolls()
    scroll_art()
    teahouse_lattice()
    plaque("ly_east_plaque_teahouse", "清茗茶楼", 2.24, 0.52, vertical=False,
           bg="#1B1E20", fg="#D4B05E", border="#9F7E40", emission_mul=0.35)
    plaque("ly_east_flag_tea", "茗茶", 0.56, 1.12, vertical=True,
           bg="#CDBE96", fg="#3A291C", border="#6F4C36", emission_mul=0.0)
    plaque("ly_east_flag_snack", "茶点", 0.48, 0.90, vertical=True,
           bg="#864C3A", fg="#DFD2B4", border="#583226", emission_mul=0.0)
    plaque("ly_east_flag_curio", "古玩", 0.48, 0.90, vertical=True,
           bg="#3E4E5A", fg="#D4C7A6", border="#8F7642", emission_mul=0.0)


if __name__ == "__main__":
    main()
