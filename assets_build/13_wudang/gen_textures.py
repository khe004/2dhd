#!/usr/bin/env python3
"""Generate low-saturation Jingxiang/Wudang pixel-art PBR textures.

Palette grounded in docs/WORLD_MAP.md section 4 (荆襄江汉低饱和色板):
  黛青 #4D656C  云白 #D6DCD8  青石 #626A6C  丹木 #7D5840
All textures authored cleanly near 0.0175 m/px for HD-2D consistency.
Uses Pillow (+ macOS system Chinese font for crisp gold-on-black plaques).
"""
import math
import os
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT_DIR = Path(__file__).resolve().parent / "textures"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


DAI_QING = hex_rgb("#4D656C")     # 黛青
YUN_BAI = hex_rgb("#D6DCD8")      # 云白
QING_SHI = hex_rgb("#626A6C")     # 青石
DAN_MU = hex_rgb("#7D5840")       # 丹木
BRONZE = hex_rgb("#94784A")       # 古铜
PINE_GREEN = hex_rgb("#3F5D52")   # 苍松
DARK_INK = hex_rgb("#1E2428")     # 墨黑
GOLD = hex_rgb("#D8B86A")         # 匾额泥金


def hash_noise(h: int, w: int, seed: int = 1) -> np.ndarray:
    yy, xx = np.mgrid[0:h, 0:w]
    n = np.sin(xx * 12.9898 + yy * 78.233 + seed * 37.719) * 43758.5453
    return n - np.floor(n)


def height_to_normal(height: np.ndarray, strength: float = 2.6) -> Image.Image:
    """OpenGL tangent-space normal map (+Y up)."""
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5
    nx = -dx * strength
    ny = dy * strength  # OpenGL +Y up
    nz = np.ones_like(height)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    rgb = np.stack([(nx / norm) * 0.5 + 0.5, (ny / norm) * 0.5 + 0.5, (nz / norm) * 0.5 + 0.5], axis=-1)
    return Image.fromarray(np.clip(rgb * 255.0 + 0.5, 0, 255).astype(np.uint8), "RGB")


def save_pbr(name: str, rgb: np.ndarray, height: np.ndarray, rough: np.ndarray, norm_strength: float = 2.6) -> None:
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB").save(OUT_DIR / f"{name}_albedo.png")
    height_to_normal(height, norm_strength).save(OUT_DIR / f"{name}_normal.png")
    r_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(r_u8, "L").convert("RGB").save(OUT_DIR / f"{name}_roughness.png")


def gen_roof_tile() -> None:
    # 黛青 traditional barrel & pan tiles (128x128)
    w = h = 128
    yy, xx = np.mgrid[0:h, 0:w]
    n = hash_noise(h, w, 11)
    col_w = 8
    row_h = 16
    u_col = (xx % col_w) / float(col_w)
    row_idx = yy // row_h
    v_row = (yy % row_h) / float(row_h)
    # Rounded ridge per column
    ridge = np.sin(u_col * math.pi)
    overlap = np.clip(1.0 - v_row * 0.32, 0.55, 1.0)
    seam = np.where((yy % row_h == 0) | (xx % col_w == 0), -0.32, 0.0)
    # Slight tile-to-tile tone variation
    cell_var = (hash_noise(h // row_h + 1, w // col_w + 1, 23)[row_idx, xx // col_w] - 0.5) * 0.14
    ht = ridge * 0.65 + overlap * 0.25 + seam + n * 0.06
    shade = 0.72 + ridge * 0.30 + seam * 0.65 + cell_var + (n - 0.5) * 0.08
    base = np.array(DAI_QING, dtype=np.float32)
    rgb = base[None, None, :] * shade[..., None]
    # Subtle pale mineral dust/lichen on ridges
    dust = (ridge > 0.85) & (n > 0.78)
    rgb[dust] = rgb[dust] * 0.72 + np.array([175, 186, 184]) * 0.28
    rough = np.clip(0.70 - ridge * 0.14 + (n - 0.5) * 0.12 - seam * 0.25, 0.42, 0.94)
    save_pbr("wd_roof_tile", rgb, ht, rough, norm_strength=3.6)


def gen_bluestone() -> None:
    # 青石 ashlar blocks with subtle moss flecks (128x128)
    w = h = 128
    yy, xx = np.mgrid[0:h, 0:w]
    n = hash_noise(h, w, 17)
    n2 = hash_noise(h // 2, w // 2, 19)
    n2 = np.repeat(np.repeat(n2, 2, axis=0), 2, axis=1)
    row_h = 16
    row = yy // row_h
    shift = (row % 2) * 16
    bx = (xx + shift) % 32
    by = yy % row_h
    mortar = (bx == 0) | (by == 0)
    bevel = (bx == 1) | (by == 1)
    cell_var = (hash_noise(16, 16, 31)[row % 16, ((xx + shift) // 32) % 16] - 0.5) * 0.18
    shade = 0.90 + cell_var + (n - 0.5) * 0.10 + (n2 - 0.5) * 0.08
    shade = np.where(mortar, 0.50, np.where(bevel, shade * 1.07, shade))
    base = np.array(QING_SHI, dtype=np.float32)
    rgb = base[None, None, :] * shade[..., None]
    # Sparse cool cyan moss near mortar joints
    moss = ((by <= 2) | (by >= row_h - 2)) & (n2 > 0.72)
    rgb[moss] = rgb[moss] * 0.62 + np.array([76, 102, 92]) * 0.38
    ht = np.where(mortar, 0.10, 0.72 + cell_var * 0.4 + n * 0.08)
    rough = np.where(mortar, 0.96, np.clip(0.84 + (n - 0.5) * 0.14, 0.66, 0.96))
    save_pbr("wd_bluestone", rgb, ht, rough, norm_strength=3.0)


def gen_white_stone() -> None:
    # 云白 carved limestone/marble slabs (128x128)
    w = h = 128
    yy, xx = np.mgrid[0:h, 0:w]
    n = hash_noise(h, w, 41)
    n2 = hash_noise(h // 4, w // 4, 43)
    n2 = np.repeat(np.repeat(n2, 4, axis=0), 4, axis=1)
    bx = xx % 32
    by = yy % 32
    mortar = (bx == 0) | (by == 0)
    vein = np.abs(np.sin((xx * 0.11 + yy * 0.07) + n2 * 2.2)) < 0.07
    shade = 0.92 + (n - 0.5) * 0.06 + (n2 - 0.5) * 0.07
    shade = np.where(mortar, 0.62, np.where(vein, shade * 0.90, shade))
    base = np.array(YUN_BAI, dtype=np.float32)
    rgb = base[None, None, :] * shade[..., None]
    ht = np.where(mortar, 0.20, 0.80 + (n - 0.5) * 0.06)
    rough = np.where(mortar, 0.95, np.clip(0.76 + (n - 0.5) * 0.12, 0.58, 0.92))
    save_pbr("wd_white_stone", rgb, ht, rough, norm_strength=2.2)


def gen_plaster() -> None:
    # 云白 weathered temple lime plaster wall (128x128)
    w = h = 128
    yy, xx = np.mgrid[0:h, 0:w]
    n = hash_noise(h, w, 53)
    streak = hash_noise(1, w, 59)[0, xx]
    damp = np.clip((yy / float(h) - 0.62) / 0.38, 0.0, 1.0)
    shade = 0.93 + (n - 0.5) * 0.06 + (streak - 0.5) * 0.05 - damp * 0.14
    base = np.array(YUN_BAI, dtype=np.float32) * np.array([0.96, 0.97, 0.95])
    rgb = base[None, None, :] * shade[..., None]
    ht = 0.5 + (n - 0.5) * 0.12 + (streak - 0.5) * 0.05
    rough = np.clip(0.88 + (n - 0.5) * 0.08 + damp * 0.05, 0.78, 0.97)
    save_pbr("wd_plaster", rgb, ht, rough, norm_strength=1.5)


def gen_timber() -> None:
    # 丹木 dark vermilion-brown lacquered wood grain (128x128)
    w = h = 128
    yy, xx = np.mgrid[0:h, 0:w]
    n = hash_noise(h, w, 61)
    grain = np.sin(xx * 0.55 + np.sin(yy * 0.09) * 1.4) * 0.5 + 0.5
    plank = (xx % 16 == 0)
    shade = 0.80 + grain * 0.24 + (n - 0.5) * 0.10
    shade = np.where(plank, 0.48, shade)
    base = np.array(DAN_MU, dtype=np.float32)
    rgb = base[None, None, :] * shade[..., None]
    ht = np.where(plank, 0.15, 0.55 + grain * 0.28 + n * 0.06)
    rough = np.where(plank, 0.92, np.clip(0.68 + (1.0 - grain) * 0.18 + (n - 0.5) * 0.08, 0.52, 0.90))
    save_pbr("wd_timber", rgb, ht, rough, norm_strength=2.2)


def gen_bronze() -> None:
    # 古铜 antique Taoist bronze with subtle verdigris patina (128x128)
    w = h = 128
    yy, xx = np.mgrid[0:h, 0:w]
    n = hash_noise(h, w, 71)
    # Decorative horizontal Bagua / fret band stripes
    band = ((yy > 40) & (yy < 46)) | ((yy > 82) & (yy < 88))
    fret = ((yy >= 48) & (yy <= 80)) & (((xx // 8 + yy // 8) % 2 == 0) & ((yy % 16 < 4) | (xx % 16 < 3)))
    shade = 0.82 + (n - 0.5) * 0.18
    shade = np.where(band | fret, shade * 1.24, shade)
    base = np.array(BRONZE, dtype=np.float32)
    rgb = base[None, None, :] * shade[..., None]
    # Patina verdigris hints
    patina = (n > 0.78) & (~band)
    rgb[patina] = rgb[patina] * 0.60 + np.array([78, 114, 102]) * 0.40
    ht = np.where(band | fret, 0.88, 0.50 + (n - 0.5) * 0.10)
    rough = np.where(patina, 0.74, np.clip(0.36 + (n - 0.5) * 0.14, 0.22, 0.62))
    save_pbr("wd_bronze_metal", rgb, ht, rough, norm_strength=2.8)


def gen_taiji_floor() -> None:
    # 256x256 octagonal white-stone & dark-slate Yin-Yang Taiji medallion
    size = 256
    cx = cy = size * 0.5
    yy, xx = np.mgrid[0:size, 0:size]
    dx = (xx + 0.5 - cx) / (size * 0.5)
    dy = (yy + 0.5 - cy) / (size * 0.5)
    r = np.sqrt(dx * dx + dy * dy)
    n = hash_noise(size, size, 83)

    # Start with radial cloud-white stone paving
    ang = np.arctan2(dy, dx)
    base_rgb = np.zeros((size, size, 3), dtype=np.float32)
    base_rgb[:] = np.array(YUN_BAI, dtype=np.float32) * 0.90
    ht = np.full((size, size), 0.72, dtype=np.float32)

    # Stone grid joints outside inner medallion
    grid_j = ((xx % 16 == 0) | (yy % 16 == 0)) & (r > 0.62)
    base_rgb[grid_j] *= 0.68
    ht[grid_j] = 0.28

    # Concentric dark slate border rings
    outer_ring = (r >= 0.86) & (r <= 0.94)
    bagua_ring = (r >= 0.60) & (r <= 0.85)
    inner_border = (r >= 0.56) & (r < 0.60)
    base_rgb[outer_ring] = np.array(QING_SHI, dtype=np.float32) * 0.72
    base_rgb[bagua_ring] = np.array(YUN_BAI, dtype=np.float32) * 0.80
    base_rgb[inner_border] = np.array(DARK_INK, dtype=np.float32) * 1.45
    ht[inner_border] = 0.35

    # Eight Bagua trigrams (simplified crisp 3-bar inlays around ring r in [0.64, 0.81])
    trigrams = [
        (1, 1, 1), (0, 1, 1), (1, 0, 1), (0, 0, 1),
        (0, 0, 0), (1, 0, 0), (0, 1, 0), (1, 1, 0),
    ]
    for i, bars in enumerate(trigrams):
        theta = i * (math.pi / 4.0)
        ca, sa = math.cos(theta), math.sin(theta)
        # Rotate coords into trigram local frame (u=radial, v=tangential)
        u = dx * ca + dy * sa
        v = -dx * sa + dy * ca
        for b_idx, solid in enumerate(bars):
            u0 = 0.65 + b_idx * 0.055
            u1 = u0 + 0.030
            in_band = (u >= u0) & (u <= u1) & (np.abs(v) <= 0.13)
            if not solid:
                in_band = in_band & (np.abs(v) >= 0.025)
            base_rgb[in_band] = np.array(DAI_QING, dtype=np.float32) * 0.76
            ht[in_band] = 0.48

    # Yin-Yang Taiji inside r < 0.56 (rotated slightly for pleasing classic dynamic flow)
    in_tj = r < 0.56
    rad_tj = 0.56
    half_tj = rad_tj * 0.5
    # Upper swirl center (0, -half_tj), lower swirl center (0, +half_tj)
    d_top = np.sqrt(dx * dx + (dy + half_tj) ** 2)
    d_bot = np.sqrt(dx * dx + (dy - half_tj) ** 2)
    is_yin = dx < 0.0
    is_yin = np.where(d_top < half_tj, False, is_yin)  # white lobe curves into top
    is_yin = np.where(d_bot < half_tj, True, is_yin)   # dark lobe curves into bottom
    # Fish eyes
    eye_r = rad_tj * 0.14
    is_yin = np.where(d_top < eye_r, True, is_yin)     # dark eye in white lobe
    is_yin = np.where(d_bot < eye_r, False, is_yin)    # white eye in dark lobe

    yang_col = np.array(YUN_BAI, dtype=np.float32) * 0.96
    yin_col = np.array(DAI_QING, dtype=np.float32) * 0.62
    base_rgb = np.where((in_tj & is_yin)[..., None], yin_col, base_rgb)
    base_rgb = np.where((in_tj & (~is_yin))[..., None], yang_col, base_rgb)
    ht = np.where(in_tj & is_yin, 0.66, np.where(in_tj, 0.76, ht))

    # Crisp pixel grain & slight stone variation
    base_rgb = base_rgb * (0.93 + (n[..., None] - 0.5) * 0.10)
    # Thin brass inlay hairline right on medallion border
    brass_line = (r >= 0.55) & (r < 0.57)
    base_rgb[brass_line] = np.array(BRONZE, dtype=np.float32) * 0.95

    rough = np.clip(0.74 + (n - 0.5) * 0.14 + (is_yin & in_tj) * (-0.12), 0.45, 0.94)
    save_pbr("wd_taiji_floor", base_rgb, ht, rough, norm_strength=2.2)


def gen_lattice_emissive() -> None:
    # Warm glowing Taoist geometric lattice window (64x64)
    w = h = 64
    yy, xx = np.mgrid[0:h, 0:w]
    n = hash_noise(h, w, 97)
    # Wooden mullion grid + inner diamond frame
    frame = (xx < 4) | (xx >= w - 4) | (yy < 4) | (yy >= h - 4)
    mullion = (xx % 16 < 2) | (yy % 16 < 2)
    diag = (np.abs((xx % 16) - (yy % 16)) <= 1) | (np.abs((xx % 16) - (15 - (yy % 16))) <= 1)
    is_wood = frame | mullion | diag
    paper_rgb = np.array([228, 198, 140], dtype=np.float32) * (0.92 + (n[..., None] - 0.5) * 0.12)
    wood_rgb = np.array(DAN_MU, dtype=np.float32) * 0.65
    rgb = np.where(is_wood[..., None], wood_rgb, paper_rgb)
    em = np.where(is_wood[..., None], np.zeros(3), np.array([240, 178, 92], dtype=np.float32) * (0.85 + 0.15 * n[..., None]))
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB").save(OUT_DIR / "wd_lattice_emissive_albedo.png")
    Image.fromarray(np.clip(em, 0, 255).astype(np.uint8), "RGB").save(OUT_DIR / "wd_lattice_emissive_emission.png")


def gen_lantern_emissive() -> None:
    # Warm palace lantern paper (32x32)
    w = h = 32
    yy, xx = np.mgrid[0:h, 0:w]
    n = hash_noise(h, w, 101)
    rib = (xx % 8 == 0) | (yy < 3) | (yy >= h - 3)
    paper = np.array([235, 182, 102], dtype=np.float32) * (0.90 + 0.12 * np.sin(yy / float(h) * math.pi)[..., None])
    wood = np.array(DAN_MU, dtype=np.float32) * 0.55
    rgb = np.where(rib[..., None], wood, paper * (0.95 + (n[..., None] - 0.5) * 0.08))
    em = np.where(rib[..., None], np.zeros(3), np.array([250, 168, 72], dtype=np.float32) * 0.90)
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB").save(OUT_DIR / "wd_lantern_emissive_albedo.png")
    Image.fromarray(np.clip(em, 0, 255).astype(np.uint8), "RGB").save(OUT_DIR / "wd_lantern_emissive_emission.png")


def gen_ember_emission() -> None:
    w = h = 32
    yy, xx = np.mgrid[0:h, 0:w]
    n = hash_noise(h, w, 109)
    glow = np.clip(1.0 - np.sqrt(((xx - 15.5) / 15.0) ** 2 + ((yy - 15.5) / 15.0) ** 2), 0.0, 1.0)
    col = np.zeros((h, w, 3), dtype=np.float32)
    col[..., 0] = glow * (220 + 35 * n)
    col[..., 1] = (glow ** 1.6) * (115 + 45 * n)
    col[..., 2] = (glow ** 2.4) * 38
    Image.fromarray(np.clip(col, 0, 255).astype(np.uint8), "RGB").save(OUT_DIR / "wd_ember_emission.png")


def _load_cjk_font(size: int) -> ImageFont.FreeTypeFont:
    candidates = [
        "/System/Library/Fonts/STHeiti Medium.ttc",
        "/System/Library/Fonts/PingFang.ttc",
        "/System/Library/Fonts/Hiragino Sans GB.ttc",
        "/Library/Fonts/Songti.ttc",
        "/System/Library/Fonts/Supplemental/Songti.ttc",
    ]
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                pass
    return ImageFont.load_default()


def gen_plaque(filename: str, text: str, bg_hex: str = "#161B1F") -> None:
    w, h = 256, 96
    im = Image.new("RGB", (w, h), hex_rgb(bg_hex))
    dr = ImageDraw.Draw(im)
    # Ornate antique brass double border
    dr.rectangle([3, 3, w - 4, h - 4], outline=BRONZE, width=4)
    dr.rectangle([10, 10, w - 11, h - 11], outline=GOLD, width=2)
    # Corner fret squares
    for cx, cy in [(14, 14), (w - 22, 14), (14, h - 22), (w - 22, h - 22)]:
        dr.rectangle([cx, cy, cx + 8, cy + 8], outline=GOLD, width=2)
    font = _load_cjk_font(56)
    bbox = dr.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (w - tw) // 2 - bbox[0]
    ty = (h - th) // 2 - bbox[1] - 2
    # Subtle carved shadow behind gold lettering
    dr.text((tx + 2, ty + 2), text, fill=(10, 10, 10), font=font)
    dr.text((tx, ty), text, fill=GOLD, font=font)
    # Slight pixel quantization so it looks authentically HD-2D
    small = im.resize((128, 48), Image.NEAREST).resize((w, h), Image.NEAREST)
    small.save(OUT_DIR / filename)


def gen_pine_bark() -> None:
    w = h = 64
    yy, xx = np.mgrid[0:h, 0:w]
    n = hash_noise(h, w, 127)
    # Flaky vertical plates of ancient Wudang cliff pine
    plate = np.sin(xx * 0.72 + np.sin(yy * 0.25) * 0.9) * 0.5 + 0.5
    crack = (np.abs(np.sin(yy * 0.35 + xx * 0.08)) < 0.09) | (plate < 0.20)
    base = np.array([76, 62, 54], dtype=np.float32)
    shade = np.where(crack, 0.45, 0.78 + plate * 0.32 + (n - 0.5) * 0.14)
    rgb = base[None, None, :] * shade[..., None]
    ht = np.where(crack, 0.12, 0.65 + plate * 0.25)
    rough = np.clip(0.88 + (n - 0.5) * 0.10, 0.72, 0.98)
    save_pbr("wd_pine_bark", rgb, ht, rough, norm_strength=3.0)


def gen_pine_leaves() -> None:
    # 128x128 RGBA binary-alpha crisp layered pine needle pad (苍松低饱和青绿)
    w = h = 128
    yy, xx = np.mgrid[0:h, 0:w]
    n = hash_noise(h, w, 139)
    rgb = np.zeros((h, w, 3), dtype=np.float32)
    alpha = np.zeros((h, w), dtype=np.uint8)
    # Radial fans of pine needle clusters inside a soft cloud-pad silhouette
    centers = [
        (64, 62, 34), (40, 72, 26), (88, 72, 26),
        (48, 46, 24), (80, 46, 24), (64, 34, 22),
        (26, 62, 18), (102, 62, 18), (64, 84, 22),
    ]
    for cx, cy, rad in centers:
        dx = xx - cx
        dy = yy - cy
        dist = np.sqrt(dx * dx + dy * dy)
        ang = np.arctan2(dy, dx)
        spikes = np.sin(ang * 11.0 + cx * 0.2) * 3.5 + np.cos(ang * 17.0 - cy * 0.1) * 2.0
        mask = dist <= (rad + spikes)
        # Lighter tips, deeper inner shadow
        t = np.clip(dist / max(rad, 1.0), 0.0, 1.0)
        col = np.array(PINE_GREEN, dtype=np.float32)[None, None, :] * (0.68 + 0.44 * t[..., None] + (n[..., None] - 0.5) * 0.14)
        # Slight teal-grey cool top highlight matching Jingxiang palette
        rgb = np.where(mask[..., None], col, rgb)
        alpha = np.where(mask, 255, alpha)
    # Crisp pixel clusters (2px grid) for authentic pixel-art leaf silhouette
    rgba = np.concatenate([np.clip(rgb, 0, 255).astype(np.uint8), alpha[..., None]], axis=-1)
    im = Image.fromarray(rgba, "RGBA")
    im = im.resize((64, 64), Image.NEAREST).resize((128, 128), Image.NEAREST)
    # Enforce strictly binary alpha
    arr = np.asarray(im).copy()
    arr[..., 3] = np.where(arr[..., 3] >= 128, 255, 0).astype(np.uint8)
    Image.fromarray(arr, "RGBA").save(OUT_DIR / "wd_pine_leaves.png")


def gen_banner() -> None:
    # Weathered Taoist pennant (64x128, cloud-white cloth with Daiqing border & Taiji mark)
    w, h = 64, 128
    im = Image.new("RGB", (w, h), hex_rgb("#C9D1CD"))
    dr = ImageDraw.Draw(im)
    dr.rectangle([0, 0, 5, h - 1], fill=DAI_QING)
    dr.rectangle([w - 6, 0, w - 1, h - 1], fill=DAI_QING)
    dr.rectangle([0, 0, w - 1, 7], fill=DAN_MU)
    dr.rectangle([0, h - 12, w - 1, h - 1], fill=DAI_QING)
    # Subtle Taiji emblem centered on banner
    cx, cy, r = 32, 48, 16
    dr.ellipse([cx - r, cy - r, cx + r, cy + r], fill=YUN_BAI, outline=DAI_QING, width=2)
    dr.pieslice([cx - r, cy - r, cx + r, cy + r], start=90, end=270, fill=DAI_QING)
    dr.ellipse([cx - r // 2, cy - r, cx + r // 2, cy], fill=YUN_BAI)
    dr.ellipse([cx - r // 2, cy, cx + r // 2, cy + r], fill=DAI_QING)
    dr.ellipse([cx - 3, cy - r // 2 - 3, cx + 3, cy - r // 2 + 3], fill=DAI_QING)
    dr.ellipse([cx - 3, cy + r // 2 - 3, cx + 3, cy + r // 2 + 3], fill=YUN_BAI)
    # Decorative vertical stripes below emblem
    for x in [20, 32, 44]:
        dr.line([x, 76, x, 108], fill=DAN_MU, width=2)
    arr = np.asarray(im).astype(np.float32)
    n = hash_noise(h, w, 151)
    arr *= (0.91 + (n[..., None] - 0.5) * 0.14)
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB").save(OUT_DIR / "wd_banner_albedo.png")


def gen_herb_shelf() -> None:
    # Dark wood apothecary drawers & celadon herb jars (128x128)
    w = h = 128
    im = Image.new("RGB", (w, h), hex_rgb("#4C382B"))
    dr = ImageDraw.Draw(im)
    # 4 rows x 4 cols cubbies
    for r in range(4):
        for c in range(4):
            x0, y0 = c * 32 + 3, r * 32 + 3
            x1, y1 = c * 32 + 28, r * 32 + 28
            dr.rectangle([x0, y0, x1, y1], fill=hex_rgb("#31241C"), outline=DAN_MU, width=2)
            if r < 2:
                # Celadon or warm clay medicine jars
                jar_col = hex_rgb("#6E8B84") if (r + c) % 2 == 0 else hex_rgb("#8C6F52")
                dr.rectangle([x0 + 6, y0 + 8, x1 - 6, y1 - 2], fill=jar_col)
                dr.rectangle([x0 + 8, y0 + 4, x1 - 8, y0 + 8], fill=hex_rgb("#3E2D22"))
                dr.rectangle([x0 + 10, y0 + 12, x1 - 10, y0 + 18], fill=hex_rgb("#C9C4B4"))
            else:
                # Wooden drawers with brass ring pull
                dr.rectangle([x0 + 1, y0 + 1, x1 - 1, y1 - 1], fill=hex_rgb("#6D4E39"))
                dr.rectangle([x0 + 10, y0 + 10, x1 - 10, y0 + 14], fill=BRONZE)
    rgb = np.asarray(im).astype(np.float32)
    ht = np.full((h, w), 0.6, dtype=np.float32)
    rough = np.full((h, w), 0.78, dtype=np.float32)
    save_pbr("wd_herb_shelf", rgb, ht, rough, norm_strength=1.8)


def main() -> None:
    gen_roof_tile()
    gen_bluestone()
    gen_white_stone()
    gen_plaster()
    gen_timber()
    gen_bronze()
    gen_taiji_floor()
    gen_lattice_emissive()
    gen_lantern_emissive()
    gen_ember_emission()
    gen_plaque("wd_plaque_yuxu_albedo.png", "玉虚宫")
    gen_plaque("wd_plaque_gate_albedo.png", "武当山")
    gen_pine_bark()
    gen_pine_leaves()
    gen_banner()
    gen_herb_shelf()
    print(f"Generated {len(list(OUT_DIR.glob('*.png')))} textures in {OUT_DIR}")


if __name__ == "__main__":
    main()
