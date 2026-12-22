#!/usr/bin/env python3
"""Generate crisp HD-2D pixel-art PBR & alpha-cutout textures for Task #41 Shared Foliage Library.

Design rules:
- Exact 0.0175 m/px world texel scale compatibility (card/tile sizes match pixel dimensions).
- Strict binary alpha (0 or 255 only) on all leaf/flower/grass/fern cards, RGB bleed-filled on alpha==0.
- Guofeng low-saturation ink-jade / aged-bark / muted-crimson / ochre palette (HSV sat <= 0.56).
- Deterministic procedural generation (zero external assets, 100% original).
- OpenGL +Y up tangent normal maps and grayscale roughness maps for bark PBR materials.
"""

from __future__ import annotations

import math
import os
import random
from pathlib import Path
import numpy as np
from PIL import Image

OUT_DIR = Path(__file__).resolve().parent / "textures"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def hash2d(x: int, y: int, seed: int = 0) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / 16777216.0


def value_noise(u: float, v: float, pu: int, pv: int, seed: int = 0) -> float:
    x = u * pu
    y = v * pv
    x0 = int(math.floor(x))
    y0 = int(math.floor(y))
    fx = x - x0
    fy = y - y0
    sx = fx * fx * (3.0 - 2.0 * fx)
    sy = fy * fy * (3.0 - 2.0 * fy)
    x0m = x0 % pu
    x1m = (x0 + 1) % pu
    y0m = y0 % pv
    y1m = (y0 + 1) % pv
    n00 = hash2d(x0m, y0m, seed)
    n10 = hash2d(x1m, y0m, seed)
    n01 = hash2d(x0m, y1m, seed)
    n11 = hash2d(x1m, y1m, seed)
    return (n00 * (1.0 - sx) + n10 * sx) * (1.0 - sy) + (n01 * (1.0 - sx) + n11 * sx) * sy


def clamp_sat_guofeng(rgb_arr: np.ndarray, alpha_mask: np.ndarray | None = None, max_sat: float = 0.56) -> np.ndarray:
    im = Image.fromarray(np.clip(rgb_arr, 0, 255).astype(np.uint8), "RGB")
    hsv = np.asarray(im.convert("HSV")).astype(np.float32)
    hsv[..., 1] = np.minimum(hsv[..., 1], max_sat * 255.0)
    out = np.asarray(Image.fromarray(np.clip(hsv + 0.5, 0, 255).astype(np.uint8), "HSV").convert("RGB"))
    if alpha_mask is not None:
        out = np.where(alpha_mask[..., None], out, rgb_arr)
    return out


def height_to_normal(height: np.ndarray, strength: float = 2.6) -> np.ndarray:
    dh_dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    dh_dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx = -dh_dx
    ny = dh_dy  # OpenGL +Y up
    nz = np.ones_like(height)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgb = np.stack([
        np.clip((nx * inv_len * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((ny * inv_len * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((nz * inv_len * 0.5 + 0.5) * 255.0, 0, 255),
    ], axis=-1).astype(np.uint8)
    return rgb


def save_rgb(name: str, arr: np.ndarray, max_sat: float = 0.56) -> None:
    arr = clamp_sat_guofeng(arr, max_sat=max_sat)
    Image.fromarray(arr.astype(np.uint8), "RGB").save(OUT_DIR / name, optimize=True)


def save_gray(name: str, arr: np.ndarray) -> None:
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "L").save(OUT_DIR / name, optimize=True)


def save_normal(name: str, arr: np.ndarray) -> None:
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB").save(OUT_DIR / name, optimize=True)


def save_rgba_binary(name: str, buf: np.ndarray, fill_rgb: tuple[int, int, int], max_sat: float = 0.56) -> None:
    out = buf.copy()
    alpha = (out[..., 3] >= 128).astype(np.uint8) * 255
    vis = alpha > 0
    rgb = clamp_sat_guofeng(out[..., :3], alpha_mask=vis, max_sat=max_sat)
    # Fill RGB of transparent pixels with neighboring dark color (avoid white border bleed)
    rgb[~vis] = np.array(fill_rgb, dtype=np.uint8)
    out[..., :3] = rgb
    out[..., 3] = alpha
    Image.fromarray(out.astype(np.uint8), "RGBA").save(OUT_DIR / name, optimize=True)


def set_px(buf: np.ndarray, x: int, y: int, col: tuple[int, int, int]) -> None:
    h, w, _ = buf.shape
    if 0 <= x < w and 0 <= y < h:
        buf[y, x, 0] = col[0]
        buf[y, x, 1] = col[1]
        buf[y, x, 2] = col[2]
        buf[y, x, 3] = 255


def draw_line(buf: np.ndarray, x0: float, y0: float, x1: float, y1: float, col: tuple[int, int, int], thickness: float = 1.0) -> None:
    dist = max(1, int(math.hypot(x1 - x0, y1 - y0) * 1.5))
    r = max(0, int(round((thickness - 1.0) * 0.5)))
    for i in range(dist + 1):
        t = i / dist
        px = int(round(x0 + (x1 - x0) * t))
        py = int(round(y0 + (y1 - y0) * t))
        if r == 0:
            set_px(buf, px, py, col)
        else:
            for dy in range(-r, r + 1):
                for dx in range(-r, r + 1):
                    if dx * dx + dy * dy <= r * r + 0.35:
                        set_px(buf, px + dx, py + dy, col)


def draw_curve(buf: np.ndarray, p0, p1, p2, col, thickness: float = 1.0) -> None:
    steps = max(8, int((math.hypot(p1[0] - p0[0], p1[1] - p0[1]) + math.hypot(p2[0] - p1[0], p2[1] - p1[1])) * 1.6))
    for i in range(steps + 1):
        t = i / steps
        mt = 1.0 - t
        x = mt * mt * p0[0] + 2 * mt * t * p1[0] + t * t * p2[0]
        y = mt * mt * p0[1] + 2 * mt * t * p1[1] + t * t * p2[1]
        r = (thickness - 1.0) * 0.5
        if r <= 0.15:
            set_px(buf, int(round(x)), int(round(y)), col)
        else:
            ri = int(math.ceil(r))
            for dy in range(-ri, ri + 1):
                for dx in range(-ri, ri + 1):
                    if dx * dx + dy * dy <= r * r + 0.25:
                        set_px(buf, int(round(x)) + dx, int(round(y)) + dy, col)


def draw_ellipse(buf: np.ndarray, cx: float, cy: float, rx: float, ry: float, angle: float, col: tuple[int, int, int]) -> None:
    h, w, _ = buf.shape
    ca = math.cos(angle)
    sa = math.sin(angle)
    rm = int(max(rx, ry) + 2)
    for py in range(max(0, int(cy - rm)), min(h, int(cy + rm) + 1)):
        dy = py - cy
        for px in range(max(0, int(cx - rm)), min(w, int(cx + rm) + 1)):
            dx = px - cx
            lx = dx * ca + dy * sa
            ly = -dx * sa + dy * ca
            if (lx / max(rx, 0.01)) ** 2 + (ly / max(ry, 0.01)) ** 2 <= 1.0:
                set_px(buf, px, py, col)


def draw_lance_leaf(
    buf: np.ndarray,
    x0: float,
    y0: float,
    x1: float,
    y1: float,
    half_w: float,
    col_dark: tuple[int, int, int],
    col_mid: tuple[int, int, int],
    col_hi: tuple[int, int, int],
    curve: float = 0.0,
) -> None:
    h, w, _ = buf.shape
    dx = x1 - x0
    dy = y1 - y0
    length = math.hypot(dx, dy)
    if length < 1.0:
        return
    ux, uy = dx / length, dy / length
    nx, ny = -uy, ux
    pad = int(half_w + abs(curve) + 2)
    for py in range(max(0, int(min(y0, y1) - pad)), min(h, int(max(y0, y1) + pad) + 1)):
        for px in range(max(0, int(min(x0, x1) - pad)), min(w, int(max(x0, x1) + pad) + 1)):
            rx = px - x0
            ry = py - y0
            t = (rx * ux + ry * uy) / length
            if t < 0.0 or t > 1.0:
                continue
            center_off = math.sin(t * math.pi) * curve
            s = (rx * nx + ry * ny) - center_off
            profile = math.sin(t * math.pi) ** 0.72 * (1.0 - 0.16 * t)
            hw = half_w * profile
            if abs(s) <= hw and hw > 0.25:
                if abs(s) < max(0.55, hw * 0.22) and 0.12 < t < 0.88:
                    col = col_hi if t > 0.35 else col_mid
                elif s < -hw * 0.35 or t < 0.20:
                    col = col_dark
                else:
                    col = col_mid
                set_px(buf, px, py, col)


# ---------------------------------------------------------------------------
# 1. Bark PBR Texture Sets (tileable, OpenGL normals)
# ---------------------------------------------------------------------------

def gen_bark_set(
    prefix: str,
    size: int,
    palette: list[tuple[int, int, int]],
    moss_col: tuple[int, int, int] | None,
    seed: int,
    style: str = "furrowed",
    rough_base: float = 0.88,
    normal_strength: float = 3.2,
) -> None:
    albedo = np.zeros((size, size, 3), dtype=np.uint8)
    height = np.zeros((size, size), dtype=np.float32)
    rough = np.zeros((size, size), dtype=np.float32)

    for y in range(size):
        v = y / size
        for x in range(size):
            u = x / size
            if style == "plated":
                # Chinese pine vertically-elongated scaly bark (never brick-like!)
                warp = (value_noise(u, v, 5, 3, seed + 1) - 0.5) * 0.24
                w_v = (value_noise(u, v, 3, 6, seed + 4) - 0.5) * 0.14
                cell_x = (u + warp * 0.55) * 8.0
                col_idx = math.floor(cell_x)
                cell_y = (v + w_v + (col_idx * 0.37) + math.sin(col_idx * 1.9) * 0.22) * 3.0
                fx = abs((cell_x % 1.0) - 0.5) * 2.0
                fy = abs((cell_y % 1.0) - 0.5) * 2.0
                edge_j = (value_noise(u, v, 14, 10, seed + 6) - 0.5) * 0.22
                d_edge = max(fx + edge_j * 0.5, fy * 0.92 + edge_j * 0.4)
                plate = max(0.0, 1.0 - max(0.0, d_edge) ** 3.2)
                fissure = 1.0 if d_edge > 0.84 else (0.5 if d_edge > 0.72 else 0.0)
                grain = value_noise(u, v, 20, 6, seed + 2) * 0.34 + hash2d(x, y, seed + 3) * 0.08
                h_val = (0.24 + 0.54 * plate + grain * 0.26) * (1.0 - 0.62 * fissure)
            elif style == "interlaced":
                # Weeping willow diamond-interlaced furrows
                w1 = math.sin((u * 8.0 + v * 3.0 + value_noise(u, v, 4, 4, seed + 1) * 1.4) * math.pi * 2.0)
                w2 = math.sin((u * 8.0 - v * 3.0 + value_noise(u, v, 4, 4, seed + 2) * 1.2) * math.pi * 2.0)
                ridge = 0.5 + 0.28 * w1 + 0.22 * w2
                fine = value_noise(u, v, 20, 10, seed + 3) * 0.20 + hash2d(x, y, seed + 4) * 0.08
                h_val = 0.18 + 0.62 * max(0.0, ridge) + fine
            elif style == "smooth_lichen":
                # Maple bark with subtle vertical grooves and pale lichen flecks
                stripe = value_noise(u, v, 12, 3, seed + 1) * 0.52 + value_noise(u, v, 24, 6, seed + 2) * 0.25
                crack = 1.0 if value_noise(u, v, 16, 4, seed + 5) < 0.20 else 0.0
                h_val = (0.45 + stripe * 0.42 + hash2d(x, y, seed + 3) * 0.08) * (1.0 - 0.45 * crack)
            else:
                # Fir vertical straight furrows
                ridge = abs(math.sin((u * 9.0 + value_noise(u, v, 6, 4, seed + 1) * 0.45) * math.pi))
                fine = value_noise(u, v, 18, 6, seed + 2) * 0.25 + hash2d(x, y, seed + 3) * 0.10
                h_val = 0.16 + 0.64 * (ridge ** 0.7) + fine

            h_val = max(0.0, min(1.0, h_val))
            height[y, x] = h_val
            idx = int(h_val * (len(palette) - 0.01))
            col = palette[max(0, min(len(palette) - 1, idx))]

            # Optional moss/lichen flecks
            if moss_col is not None:
                m_noise = value_noise(u, v, 5, 5, seed + 17)
                if style == "smooth_lichen":
                    if m_noise > 0.72 and hash2d(x, y, seed + 19) > 0.42:
                        col = moss_col
                else:
                    if m_noise > 0.68 and h_val > 0.34 and hash2d(x, y, seed + 21) > 0.45:
                        col = moss_col

            albedo[y, x] = col
            rough[y, x] = max(0.65, min(0.98, rough_base + (0.5 - h_val) * 0.16))

    save_rgb(f"{prefix}_albedo.png", albedo, max_sat=0.42)
    save_normal(f"{prefix}_normal.png", height_to_normal(height, strength=normal_strength))
    save_gray(f"{prefix}_roughness.png", rough * 255.0)


# ---------------------------------------------------------------------------
# 2. Evergreen Conifer Needle Cards (Pine & Fir)
# ---------------------------------------------------------------------------

def gen_pine_needles_top(name: str = "fol_pine_needles_albedo.png", size: int = 64, seed: int = 101) -> None:
    """Crisp circular-irregular pine cloud pad (needle rosettes radiating from dark twigs)."""
    rng = random.Random(seed)
    buf = np.zeros((size, size, 4), dtype=np.uint8)
    cx, cy = size * 0.5, size * 0.5

    # Palette: Guofeng deep ink-pine jade (zero yellow-neon!)
    c_twig = (68, 52, 42)
    c_deep = (28, 50, 44)
    c_dark = (38, 66, 54)
    c_mid = (52, 86, 68)
    c_sage = (70, 108, 82)
    c_tip = (92, 128, 98)

    # radiating woody branchlet spokes
    hubs = [(cx, cy)]
    for i in range(6):
        ang = (i / 6.0) * math.tau + rng.uniform(-0.22, 0.22)
        dist = rng.uniform(size * 0.14, size * 0.26)
        hx = cx + math.cos(ang) * dist
        hy = cy + math.sin(ang) * dist
        hubs.append((hx, hy))
        draw_line(buf, cx, cy, hx, hy, c_twig, 2.0)

    # Pass 1: deep shadow needle fans
    for hx, hy in hubs:
        n_needles = rng.randint(15, 22)
        for j in range(n_needles):
            ang = (j / n_needles) * math.tau + rng.uniform(-0.2, 0.2)
            rad = rng.uniform(size * 0.12, size * 0.23)
            nx = hx + math.cos(ang) * rad
            ny = hy + math.sin(ang) * rad
            draw_line(buf, hx, hy, nx, ny, c_deep, 2.2)

    # Pass 2: mid-tone layered radiating needles
    for hx, hy in hubs:
        n_needles = rng.randint(16, 22)
        for j in range(n_needles):
            ang = (j / n_needles) * math.tau + rng.uniform(-0.18, 0.18)
            rad = rng.uniform(size * 0.10, size * 0.22)
            nx = hx + math.cos(ang) * rad
            ny = hy + math.sin(ang) * rad
            col = c_dark if (j % 3 == 0) else c_mid
            draw_line(buf, hx + math.cos(ang) * 1.5, hy + math.sin(ang) * 1.5, nx, ny, col, 1.5)

    # Pass 3: crisp outer highlight tufts (give classic cloud-pad painterly shimmer)
    for hx, hy in hubs:
        for j in range(10):
            ang = rng.uniform(-math.pi, math.pi)
            r0 = rng.uniform(size * 0.05, size * 0.12)
            r1 = r0 + rng.uniform(size * 0.07, size * 0.12)
            col = c_tip if math.sin(ang) < -0.15 else c_sage
            draw_line(
                buf,
                hx + math.cos(ang) * r0,
                hy + math.sin(ang) * r0,
                hx + math.cos(ang) * r1,
                hy + math.sin(ang) * r1,
                col,
                1.0,
            )

    save_rgba_binary(name, buf, c_deep, max_sat=0.46)


def gen_pine_needles_spray(name: str = "fol_pine_needles_b_albedo.png", size: int = 64, seed: int = 109) -> None:
    """Horizontal side-profile arched pine bough spray (adds rich layered thickness in 3/4 view)."""
    rng = random.Random(seed)
    buf = np.zeros((size, size, 4), dtype=np.uint8)
    c_twig = (72, 54, 42)
    c_deep = (26, 48, 42)
    c_dark = (38, 68, 54)
    c_mid = (52, 88, 68)
    c_sage = (74, 112, 84)
    c_tip = (98, 134, 100)

    # Central horizontal spine curving gently upward at ends
    draw_curve(buf, (4, size * 0.62), (size * 0.5, size * 0.54), (size - 5, size * 0.58), c_twig, 2.2)

    clusters = [(12, 36), (22, 31), (32, 29), (42, 31), (52, 36), (26, 39), (38, 39)]
    for cx, cy in clusters:
        draw_line(buf, cx, size * 0.57, cx, cy, c_twig, 1.5)
        for pass_idx, (n_cnt, col_a, col_b, lw, r_min, r_max) in enumerate([
            (13, c_deep, c_dark, 2.2, 7.0, 12.0),
            (11, c_dark, c_mid, 1.5, 6.0, 13.0),
            (8, c_sage, c_tip, 1.0, 5.0, 12.0),
        ]):
            for j in range(n_cnt):
                # Fan upward & outward (classic Chinese pine needle fan!)
                ang = -math.pi * rng.uniform(0.08, 0.92)
                if pass_idx == 0 and rng.random() < 0.25:
                    ang = -ang * 0.35
                rad = rng.uniform(r_min, r_max)
                col = col_a if rng.random() < 0.5 else col_b
                draw_line(buf, cx, cy, cx + math.cos(ang) * rad, cy + math.sin(ang) * rad, col, lw)

    save_rgba_binary(name, buf, c_deep, max_sat=0.46)


def gen_fir_needles(name: str = "fol_fir_needles_albedo.png", size: int = 64, seed: int = 205) -> None:
    """Feathered triangular downward-arching cedar/fir spray frond attached at top-center (v_blender=1 -> y=0)."""
    rng = random.Random(seed)
    buf = np.zeros((size, size, 4), dtype=np.uint8)
    c_twig = (72, 54, 44)
    c_deep = (24, 48, 44)
    c_dark = (36, 68, 60)
    c_mid = (52, 92, 76)
    c_sage = (74, 118, 94)
    c_tip = (98, 142, 114)

    # Tapered triangular feathered silhouette with airy gaps between side sprays
    draw_line(buf, size * 0.5, 2, size * 0.5, size - 5, c_twig, 1.8)

    rows = 7
    for i in range(rows):
        t = i / (rows - 1)
        # Wider near attachment (top), gracefully tapering to sharp point at bottom tip
        y = 5 + t * (size - 15)
        span = (1.0 - t * 0.78) * (size * 0.45) * (0.94 + 0.10 * math.sin(t * math.pi))
        for side in (-1, 1):
            ang = math.pi * (0.5 - side * (0.48 - 0.16 * t))
            tx = size * 0.5 + math.cos(ang) * span
            ty = y + math.sin(ang) * span * 0.52 + 3.0
            draw_line(buf, size * 0.5, y, tx, ty, c_deep, 2.0)
            segs = max(3, int(span * 0.34))
            for k in range(segs):
                kt = (k + 0.25) / max(1, segs)
                bx = size * 0.5 + (tx - size * 0.5) * kt
                by = y + (ty - y) * kt
                nlen = (1.0 - kt * 0.45) * rng.uniform(4.2, 6.8)
                for s2 in (-1, 1):
                    nang = ang + s2 * rng.uniform(0.55, 0.85)
                    col = c_deep if kt < 0.22 else (c_dark if k % 2 == 0 else c_mid)
                    draw_line(buf, bx, by, bx + math.cos(nang) * nlen, by + math.sin(nang) * nlen, col, 1.3)
                if kt > 0.38:
                    col_hi = c_tip if kt > 0.72 else c_sage
                    draw_line(buf, bx, by, bx + math.cos(ang) * (nlen * 0.85), by + math.sin(ang) * (nlen * 0.85), col_hi, 1.0)

    # Pointed terminal spray
    for s2 in (-1, 0, 1):
        draw_line(buf, size * 0.5, size - 11, size * 0.5 + s2 * 4.0, size - 2, c_sage if s2 != 0 else c_tip, 1.3)
    save_rgba_binary(name, buf, c_deep, max_sat=0.44)


# ---------------------------------------------------------------------------
# 3. Red Maple Leaf Cluster Card
# ---------------------------------------------------------------------------

def draw_maple_leaf(buf: np.ndarray, cx: float, cy: float, radius: float, rot: float, palette: tuple) -> None:
    """Draw a crisp full-bodied 5-lobed serrated Chinese maple leaf pixel silhouette."""
    c_dark, c_mid, c_hi = palette
    lobes = [(-1.38, 0.68), (-0.70, 0.92), (0.0, 1.06), (0.70, 0.92), (1.38, 0.68)]
    h, w, _ = buf.shape
    rm = int(radius * 1.3 + 2)
    for py in range(max(0, int(cy - rm)), min(h, int(cy + rm) + 1)):
        for px in range(max(0, int(cx - rm)), min(w, int(cx + rm) + 1)):
            dx = px - cx
            dy = py - cy
            d = math.hypot(dx, dy)
            if d > radius * 1.15:
                continue
            ang = math.atan2(dy, dx) - rot
            while ang > math.pi:
                ang -= math.tau
            while ang < -math.pi:
                ang += math.tau
            env = radius * 0.34
            for la, ls in lobes:
                diff = abs(ang - la)
                if diff < 0.52:
                    w_lobe = (1.0 - diff / 0.52) ** 1.05
                    env = max(env, radius * (0.36 + 0.72 * ls * w_lobe))
            if d <= env:
                if d < radius * 0.30:
                    col = c_dark
                elif d > env * 0.62 and math.sin(ang + rot) < 0.25:
                    col = c_hi
                else:
                    col = c_mid
                set_px(buf, px, py, col)


def gen_maple_leaves(name: str = "fol_maple_leaves_albedo.png", size: int = 64, seed: int = 307) -> None:
    rng = random.Random(seed)
    buf = np.zeros((size, size, 4), dtype=np.uint8)
    c_twig = (72, 48, 42)
    palettes = [
        ((82, 34, 32), (130, 52, 44), (168, 76, 56)),   # deep garnet crimson
        ((98, 42, 36), (154, 68, 48), (192, 98, 64)),   # sunlit vermilion
        ((94, 48, 34), (150, 84, 52), (186, 118, 72)),  # warm russet ochre
    ]
    cx, cy = size * 0.5, size * 0.5
    draw_line(buf, cx, size * 0.80, cx, cy, c_twig, 1.5)
    draw_line(buf, cx, cy + 4, cx - 12, cy - 8, c_twig, 1.2)
    draw_line(buf, cx, cy + 4, cx + 12, cy - 8, c_twig, 1.2)

    centers_back = [
        (19, 37, 11.5, -2.0), (45, 36, 11.5, -1.0), (32, 42, 12.0, -1.57),
        (16, 23, 11.0, -2.3), (48, 23, 11.0, -0.8), (32, 22, 12.5, -1.57),
        (24, 28, 11.0, -1.8), (40, 28, 11.0, -1.3),
    ]
    for lx, ly, rad, rot in centers_back:
        draw_maple_leaf(buf, lx, ly, rad, rot + rng.uniform(-0.3, 0.3), palettes[0])

    centers_front = [
        (23, 29, 10.5, -2.1), (41, 29, 10.5, -1.05), (32, 15, 11.0, -1.57),
        (15, 33, 9.5, -2.4), (49, 33, 9.5, -0.7), (32, 31, 11.2, -1.45),
        (25, 45, 9.0, -1.9), (40, 44, 9.0, -1.2), (22, 17, 9.0, -1.9), (42, 17, 9.0, -1.2),
        (32, 24, 9.5, -1.57),
    ]
    for i, (lx, ly, rad, rot) in enumerate(centers_front):
        pal = palettes[1] if i % 3 != 0 else palettes[2]
        draw_maple_leaf(buf, lx, ly, rad, rot + rng.uniform(-0.35, 0.35), pal)

    save_rgba_binary(name, buf, (74, 34, 32), max_sat=0.58)


# ---------------------------------------------------------------------------
# 4. Weeping Willow Curtain Card (y=0 = branch top = Godot UV.y=0 locked!)
# ---------------------------------------------------------------------------

def gen_willow_curtain(name: str = "fol_willow_leaves_albedo.png", w: int = 64, h: int = 112, seed: int = 409) -> None:
    """Weeping willow curtain with jagged organic arched upper edge (zero flat horizontal top bar!)."""
    rng = random.Random(seed)
    buf = np.zeros((h, w, 4), dtype=np.uint8)
    c_stem = (84, 96, 62)
    c_dark = (46, 78, 56)
    c_mid = (72, 112, 76)
    c_hi = (104, 144, 96)

    # 8 graceful drooping whips whose START heights form a ragged organic arch (never a straight top line!)
    whips = [
        (6,  20, 86, -2.2),
        (14, 13, 98,  1.6),
        (22,  8, 108, -1.3),
        (30,  4, 105,  1.9),
        (37,  9, 109, -1.6),
        (44, 12, 99,  1.3),
        (51, 17, 90, -2.0),
        (57, 23, 76,  1.8),
    ]
    for x0, start_y, end_y, sway in whips:
        # Irregular wispy upward-then-arching crown shoots at each whip's origin
        for s_idx in range(3):
            ox = x0 + (s_idx - 1) * 2.5 + rng.uniform(-1.0, 1.0)
            oy = start_y + rng.uniform(1.0, 5.5)
            ang = math.radians(-90 + (s_idx - 1) * 32 + rng.uniform(-12, 12))
            slen = rng.uniform(5.5, 9.5)
            draw_lance_leaf(buf, ox, oy, ox + math.cos(ang) * slen, oy + math.sin(ang) * slen, 1.65, c_dark, c_mid, c_hi)

        p0 = (x0, start_y)
        p1 = (x0 + sway * 1.6, start_y + (end_y - start_y) * 0.46)
        p2 = (x0 + sway * 0.8, end_y)
        draw_curve(buf, p0, p1, p2, c_stem, 1.1)

        # Paired slender pointed willow leaves hanging down along each whip
        n_pairs = max(6, int((end_y - start_y) / 6.0))
        for k in range(n_pairs):
            t = (k + 0.35) / n_pairs
            mt = 1.0 - t
            bx = mt * mt * p0[0] + 2 * mt * t * p1[0] + t * t * p2[0]
            by = mt * mt * p0[1] + 2 * mt * t * p1[1] + t * t * p2[1]
            taper = 1.0 - 0.34 * t
            for side in (-1, 1):
                llen = rng.uniform(7.5, 11.8) * taper
                lx = bx + side * rng.uniform(3.2, 5.4) * taper
                ly = by + llen
                col_d, col_m, col_h = (c_dark, c_mid, c_hi) if rng.random() > 0.25 else (c_dark, c_dark, c_mid)
                draw_lance_leaf(buf, bx, by, lx, ly, 1.65 * taper, col_d, col_m, col_h, curve=side * 0.9)

    save_rgba_binary(name, buf, c_dark, max_sat=0.48)


def gen_willow_crown(name: str = "fol_willow_crown_albedo.png", size: int = 64, seed: int = 443) -> None:
    """Rounded feathery willow dome spray card (covers bough shoulders & curtain hang points organically)."""
    rng = random.Random(seed)
    buf = np.zeros((size, size, 4), dtype=np.uint8)
    c_twig = (78, 82, 56)
    c_dark = (44, 76, 54)
    c_mid = (70, 110, 74)
    c_hi = (104, 144, 96)

    cx, cy = size * 0.5, size * 0.52
    for i in range(5):
        ang = math.radians(-160 + i * 35)
        draw_line(buf, cx, cy + 4, cx + math.cos(ang) * 18, cy + math.sin(ang) * 14, c_twig, 1.3)

    # Organic feathered oval mass (strictly zero straight edge anywhere near canvas borders!)
    for pass_idx, (cnt, r_scale, lw_lo, lw_hi) in enumerate([
        (36, 0.38, 2.2, 3.0),
        (38, 0.36, 1.8, 2.5),
        (28, 0.32, 1.3, 1.9),
    ]):
        for _ in range(cnt):
            ang = rng.uniform(0.0, math.tau)
            rr = rng.uniform(0.10, 1.0) ** 0.72
            px = cx + math.cos(ang) * (size * r_scale * rr)
            py = cy + math.sin(ang) * (size * (r_scale * 0.80) * rr)
            # Point leaves gently arching outward & downward like real willow crown sprays
            lang = ang * 0.45 + math.pi * 0.5 + rng.uniform(-0.8, 0.8) if math.sin(ang) > -0.2 else ang + rng.uniform(-0.45, 0.45)
            llen = rng.uniform(8.0, 14.0)
            tx = px + math.cos(lang) * llen
            ty = py + math.sin(lang) * llen
            # Clamp slightly inside margin so card border is NEVER touched
            if 2 <= tx <= size - 3 and 2 <= ty <= size - 3:
                col_pair = (c_dark, c_dark, c_mid) if pass_idx == 0 else ((c_dark, c_mid, c_hi) if pass_idx == 1 else (c_mid, c_hi, c_hi))
                draw_lance_leaf(buf, px, py, tx, ty, rng.uniform(lw_lo, lw_hi), col_pair[0], col_pair[1], col_pair[2], curve=rng.uniform(-1.5, 1.5))

    save_rgba_binary(name, buf, c_dark, max_sat=0.48)


# ---------------------------------------------------------------------------
# 5. Shrubs & Berry Shrub Leaf Cards (48x48)
# ---------------------------------------------------------------------------

def gen_shrub_card(name: str, with_berries: bool = False, size: int = 48, seed: int = 503) -> None:
    rng = random.Random(seed)
    buf = np.zeros((size, size, 4), dtype=np.uint8)
    c_twig = (76, 56, 42)
    c_deep = (34, 58, 44)
    c_dark = (46, 78, 56)
    c_mid = (66, 102, 70)
    c_hi = (92, 128, 86)

    cx, cy = size * 0.5, size - 5
    for ang_deg in (-52, -26, 0, 26, 52):
        ang = math.radians(ang_deg - 90)
        ex = cx + math.cos(ang) * rng.uniform(18, 28)
        ey = cy + math.sin(ang) * rng.uniform(22, 34)
        draw_line(buf, cx, cy, ex, ey, c_twig, 1.3)

    # Layer 1: deep silhouette leaves (fuller organic cluster)
    for _ in range(28):
        lx = rng.uniform(8, size - 8)
        ly = rng.uniform(8, size - 8)
        if math.hypot(lx - size * 0.5, (ly - size * 0.56) * 1.05) > size * 0.46:
            continue
        ang = rng.uniform(-math.pi, math.pi)
        draw_ellipse(buf, lx, ly, rng.uniform(4.6, 6.8), rng.uniform(3.0, 4.4), ang, c_deep)

    # Layer 2: mid & bright leaf fans
    for i in range(34):
        lx = rng.uniform(7, size - 7)
        ly = rng.uniform(8, size - 8)
        if math.hypot(lx - size * 0.5, (ly - size * 0.53) * 1.05) > size * 0.44:
            continue
        ang = math.atan2(ly - cy, lx - cx) + rng.uniform(-0.4, 0.4)
        tx = lx + math.cos(ang) * rng.uniform(5.8, 9.2)
        ty = ly + math.sin(ang) * rng.uniform(5.8, 9.2)
        draw_lance_leaf(buf, lx, ly, tx, ty, rng.uniform(2.3, 3.3), c_dark, c_mid, c_hi)

    if with_berries:
        c_b_dark = (118, 42, 40)
        c_b_mid = (158, 56, 52)
        c_b_hi = (190, 96, 84)
        clusters = [(17, 20), (31, 18), (24, 28), (15, 31), (33, 29)]
        for bx, by in clusters:
            for j in range(4):
                ox = bx + rng.uniform(-2.6, 2.6)
                oy = by + rng.uniform(-2.4, 2.4)
                draw_ellipse(buf, ox, oy, 1.8, 1.8, 0.0, c_b_dark)
                draw_ellipse(buf, ox, oy - 0.3, 1.3, 1.3, 0.0, c_b_mid)
                set_px(buf, int(round(ox - 0.5)), int(round(oy - 0.7)), c_b_hi)

    save_rgba_binary(name, buf, c_deep, max_sat=0.52)


# ---------------------------------------------------------------------------
# 6. Wildflowers (32x32), Tall Grass (48x48), Reed (32x96), Ferns (48x48 & 32x32)
# ---------------------------------------------------------------------------

def gen_wildflower_card(name: str, flower_palette: tuple, size: int = 32, seed: int = 607) -> None:
    rng = random.Random(seed)
    buf = np.zeros((size, size, 4), dtype=np.uint8)
    c_leaf_d = (40, 72, 48)
    c_leaf_m = (64, 102, 66)
    c_leaf_h = (92, 128, 86)
    c_p_dark, c_p_mid, c_p_hi, c_center = flower_palette

    base_y = size - 1
    # Basal grass blades fanning from bottom center
    for i in range(7):
        x0 = size * 0.5 + (i - 3) * 1.8
        tip_x = x0 + (i - 3) * 3.0 + rng.uniform(-1.5, 1.5)
        tip_y = rng.uniform(12, 22)
        draw_lance_leaf(buf, x0, base_y, tip_x, tip_y, 1.4, c_leaf_d, c_leaf_m, c_leaf_h, curve=(i - 3) * 0.5)

    # Slender flower stems + blossoms
    stems = [(10, 12), (16, 7), (22, 11), (13, 18), (20, 17)]
    for sx, sy in stems:
        bx = size * 0.5 + (sx - size * 0.5) * 0.32
        draw_curve(buf, (bx, base_y), ((bx + sx) * 0.5, (base_y + sy) * 0.54), (sx, sy), c_leaf_d, 1.1)
        # 5-petal rosette blossom
        for k in range(5):
            ang = (k / 5.0) * math.tau + rng.uniform(-0.15, 0.15)
            px = sx + math.cos(ang) * 2.3
            py = sy + math.sin(ang) * 2.0
            draw_ellipse(buf, px, py, 1.65, 1.4, ang, c_p_dark)
            draw_ellipse(buf, px, py - 0.3, 1.3, 1.1, ang, c_p_mid if k % 2 == 0 else c_p_hi)
        draw_ellipse(buf, sx, sy, 1.2, 1.1, 0.0, c_center)

    save_rgba_binary(name, buf, c_leaf_d, max_sat=0.52)


def gen_tallgrass_clump(name: str = "fol_tallgrass_clump_albedo.png", size: int = 48, seed: int = 701) -> None:
    rng = random.Random(seed)
    buf = np.zeros((size, size, 4), dtype=np.uint8)
    c_base = (34, 58, 44)
    c_dark = (48, 82, 56)
    c_mid = (72, 108, 72)
    c_hi = (104, 134, 92)
    c_tip = (138, 144, 102)

    base_y = size - 1
    blades = [
        (16, 6, 15, 1.6), (20, 8, 9, 1.7), (23, 4, 4, 1.8), (26, 7, -3, 1.7),
        (29, 9, -9, 1.6), (32, 12, -16, 1.5), (18, 14, 11, 1.5), (24, 13, 1, 1.6),
        (28, 15, -7, 1.5), (22, 19, 6, 1.4), (25, 21, -4, 1.4), (14, 22, 11, 1.4),
        (33, 22, -11, 1.4),
    ]
    for bx, tip_y, lean, hw in blades:
        tx = bx - lean
        p0 = (bx, base_y)
        p1 = (bx - lean * 0.35, (base_y + tip_y) * 0.5)
        p2 = (tx, tip_y)
        steps = 44
        for i in range(steps + 1):
            t = i / steps
            mt = 1.0 - t
            cx = mt * mt * p0[0] + 2 * mt * t * p1[0] + t * t * p2[0]
            cy = mt * mt * p0[1] + 2 * mt * t * p1[1] + t * t * p2[1]
            cur_w = max(0.35, hw * (1.0 - t * 0.92))
            if t < 0.22:
                col = c_base
            elif t < 0.48:
                col = c_dark
            elif t < 0.74:
                col = c_mid
            elif t < 0.90:
                col = c_hi
            else:
                col = c_tip
            ri = int(math.ceil(cur_w))
            for dx in range(-ri, ri + 1):
                if abs(dx) <= cur_w:
                    set_px(buf, int(round(cx)) + dx, int(round(cy)), col)

    save_rgba_binary(name, buf, c_base, max_sat=0.46)


def gen_reed_card(name: str = "fol_tallgrass_reed_albedo.png", w: int = 32, h: int = 96, seed: int = 733) -> None:
    rng = random.Random(seed)
    buf = np.zeros((h, w, 4), dtype=np.uint8)
    c_stalk_d = (56, 78, 52)
    c_stalk_m = (82, 108, 70)
    c_leaf_h = (112, 134, 92)
    c_plume_d = (146, 134, 114)
    c_plume_m = (182, 168, 144)
    c_plume_h = (212, 200, 178)

    stalks = [(10, 22, -3.0), (16, 8, 1.5), (22, 18, 3.2), (14, 34, -2.0)]
    for bx, top_y, lean in stalks:
        p0 = (bx, h - 1)
        p1 = (bx + lean * 0.4, (h + top_y) * 0.48)
        p2 = (bx + lean, top_y)
        draw_curve(buf, p0, p1, p2, c_stalk_d, 1.6)
        draw_curve(buf, (p0[0] + 0.5, p0[1]), (p1[0] + 0.5, p1[1]), p2, c_stalk_m, 1.0)

        # Sweeping reed side leaves
        for kt in (0.28, 0.46, 0.64):
            mt = 1.0 - kt
            lx = mt * mt * p0[0] + 2 * mt * kt * p1[0] + kt * kt * p2[0]
            ly = mt * mt * p0[1] + 2 * mt * kt * p1[1] + kt * kt * p2[1]
            side = -1 if (int(kt * 10 + bx) % 2 == 0) else 1
            draw_lance_leaf(
                buf, lx, ly,
                lx + side * rng.uniform(7.0, 11.0),
                ly - rng.uniform(10.0, 15.0),
                1.3, c_stalk_d, c_stalk_m, c_leaf_h, curve=side * 2.2
            )

        # Graceful tapered feathery reed plume tassel (芦花, gently swept by breeze)
        drift = 1.0 if lean >= 0 else -1.0
        plume_len = 16.0
        for j in range(14):
            jt = j / 13.0  # 0=tip, 1=base
            py = top_y - 3 + jt * plume_len
            px = p2[0] + drift * (1.0 - jt) * 3.8
            spread = 0.8 + (jt ** 0.7) * (1.0 - jt * 0.55) * 4.8
            col = c_plume_h if jt < 0.35 else (c_plume_m if jt < 0.75 else c_plume_d)
            draw_line(buf, px, py + 2.0, px + drift * spread * 1.35, py - 2.6, col, 1.15)
            draw_line(buf, px, py + 1.8, px - drift * spread * 0.55, py - 2.0, c_plume_m if jt < 0.6 else c_plume_d, 1.0)

    save_rgba_binary(name, buf, c_stalk_d, max_sat=0.40)


def gen_fern_frond(name: str, size: int = 48, n_pinnae: int = 9, seed: int = 809) -> None:
    """Crisp symmetrical pinnate mountain fern frond attached at bottom-center."""
    buf = np.zeros((size, size, 4), dtype=np.uint8)
    c_stem = (48, 72, 46)
    c_dark = (36, 68, 48)
    c_mid = (58, 98, 66)
    c_hi = (88, 126, 84)

    cx = size * 0.5
    # Central rachis stem
    draw_line(buf, cx, size - 1, cx, 3, c_stem, max(1.0, size / 36.0))

    for i in range(n_pinnae):
        t = i / max(1, n_pinnae - 1)
        y = (size - 5) - t * (size - 10)
        # Widest near lower-middle, gracefully tapering to tip
        env = math.sin((0.12 + 0.88 * (1.0 - t)) * math.pi * 0.58)
        span = env * (size * 0.42) * (1.0 - 0.16 * (1.0 - t) ** 2)
        hw = max(1.15, (size / 22.0) * (1.0 - t * 0.45))
        for side in (-1, 1):
            tx = cx + side * span
            ty = y - span * 0.30
            draw_lance_leaf(buf, cx, y, tx, ty, hw, c_dark, c_mid, c_hi, curve=-side * 0.6)

    # Terminal tip leaflet
    draw_lance_leaf(buf, cx, 9, cx, 2, max(1.1, size / 28.0), c_dark, c_mid, c_hi)
    save_rgba_binary(name, buf, c_dark, max_sat=0.48)


def main() -> None:
    # 1. Bark PBR sets
    gen_bark_set(
        "fol_pine_bark", 64,
        palette=[(46, 38, 34), (66, 52, 44), (88, 68, 56), (108, 84, 68), (124, 98, 78)],
        moss_col=(62, 82, 58), seed=11, style="plated", rough_base=0.90, normal_strength=3.6,
    )
    gen_bark_set(
        "fol_fir_bark", 64,
        palette=[(44, 42, 40), (62, 56, 52), (82, 74, 66), (98, 88, 78), (112, 102, 90)],
        moss_col=(56, 78, 62), seed=23, style="furrowed", rough_base=0.91, normal_strength=3.2,
    )
    gen_bark_set(
        "fol_maple_bark", 64,
        palette=[(56, 48, 44), (78, 68, 62), (98, 88, 80), (116, 104, 94), (132, 120, 108)],
        moss_col=(114, 126, 106), seed=37, style="smooth_lichen", rough_base=0.84, normal_strength=2.2,
    )
    gen_bark_set(
        "fol_willow_bark", 64,
        palette=[(44, 42, 34), (62, 58, 46), (82, 76, 60), (98, 92, 72), (114, 106, 84)],
        moss_col=(64, 86, 54), seed=53, style="interlaced", rough_base=0.90, normal_strength=3.5,
    )
    gen_bark_set(
        "fol_shrub_bark", 32,
        palette=[(48, 38, 32), (68, 54, 44), (86, 68, 56), (102, 82, 66)],
        moss_col=None, seed=71, style="furrowed", rough_base=0.90, normal_strength=2.4,
    )

    # 2. Tree foliage cards (strict binary alpha 0/255)
    gen_pine_needles_top("fol_pine_needles_albedo.png", 64, 101)
    gen_pine_needles_spray("fol_pine_needles_b_albedo.png", 64, 109)
    gen_fir_needles("fol_fir_needles_albedo.png", 64, 205)
    gen_maple_leaves("fol_maple_leaves_albedo.png", 64, 307)
    gen_willow_curtain("fol_willow_leaves_albedo.png", 64, 112, 409)

    # 3. Shrub cards
    gen_shrub_card("fol_shrub_leaves_albedo.png", with_berries=False, size=48, seed=503)
    gen_shrub_card("fol_shrub_berry_leaves_albedo.png", with_berries=True, size=48, seed=521)

    # 4. Groundcover cards
    gen_wildflower_card(
        "fol_wildflower_white_albedo.png",
        flower_palette=((176, 174, 166), (212, 208, 198), (234, 232, 224), (176, 138, 68)),
        size=32, seed=607,
    )
    gen_wildflower_card(
        "fol_wildflower_gold_albedo.png",
        flower_palette=((148, 104, 42), (186, 140, 56), (214, 172, 82), (118, 76, 36)),
        size=32, seed=619,
    )
    gen_tallgrass_clump("fol_tallgrass_clump_albedo.png", 48, 701)
    gen_reed_card("fol_tallgrass_reed_albedo.png", 32, 96, 733)
    gen_fern_frond("fol_fern_broad_albedo.png", 48, 9, 809)
    gen_fern_frond("fol_fern_small_albedo.png", 32, 7, 823)

    # Verify strict binary alpha & max sat across all generated PNGs
    issues = []
    files = sorted(OUT_DIR.glob("*.png"))
    for p in files:
        im = Image.open(p)
        if im.mode == "RGBA":
            a = np.asarray(im.getchannel("A"))
            uniq = set(np.unique(a).tolist())
            if not uniq.issubset({0, 255}):
                issues.append(f"{p.name}: non-binary alpha {uniq}")
            vis = a > 0
            hsv = np.asarray(im.convert("RGB").convert("HSV"))
            max_s = float(hsv[..., 1][vis].max()) / 255.0 if vis.any() else 0.0
        elif p.name.endswith("_albedo.png"):
            hsv = np.asarray(im.convert("RGB").convert("HSV"))
            max_s = float(hsv[..., 1].max()) / 255.0
        else:
            max_s = 0.0
        if p.name.endswith("_albedo.png") and max_s > 0.62:
            issues.append(f"{p.name}: max_sat={max_s:.3f} > 0.62")
    print(f"Generated {len(files)} textures in {OUT_DIR}")
    if issues:
        raise SystemExit("Texture audit FAILED:\n" + "\n".join(issues))
    print("Texture audit PASS (binary alpha 0/255, sat <= 0.62)")


if __name__ == "__main__":
    main()
