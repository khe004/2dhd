#!/usr/bin/env python3
"""Generate crisp HD-2D pixel-art PBR textures for 04_nature assets.

Outputs PNGs into /Users/kaihe/projects/2dhd/assets_build/04_nature/textures/.
All foliage alpha textures use strictly binary alpha (0 or 255) for clean
alpha-cutout shadows in Blender, Godot 4.7, and Three.js without white fringes.
"""

import math
import os
import random
import numpy as np
from PIL import Image

OUT_DIR = "/Users/kaihe/projects/2dhd/assets_build/04_nature/textures"
os.makedirs(OUT_DIR, exist_ok=True)


def hash2d(x: int, y: int, seed: int = 0) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / 16777216.0


def value_noise(u: float, v: float, period_u: int, period_v: int, seed: int = 0) -> float:
    x = u * period_u
    y = v * period_v
    x0 = int(math.floor(x))
    y0 = int(math.floor(y))
    fx = x - x0
    fy = y - y0
    sx = fx * fx * (3.0 - 2.0 * fx)
    sy = fy * fy * (3.0 - 2.0 * fy)
    x1 = (x0 + 1) % period_u
    y1 = (y0 + 1) % period_v
    x0m = x0 % period_u
    y0m = y0 % period_v
    n00 = hash2d(x0m, y0m, seed)
    n10 = hash2d(x1, y0m, seed)
    n01 = hash2d(x0m, y1, seed)
    n11 = hash2d(x1, y1, seed)
    nx0 = n00 * (1.0 - sx) + n10 * sx
    nx1 = n01 * (1.0 - sx) + n11 * sx
    return nx0 * (1.0 - sy) + nx1 * sy


def height_to_normal(height: np.ndarray, strength: float = 2.6) -> np.ndarray:
    """Tileable Sobel-like normal map from scalar height [0..1] in (H, W) -> RGB uint8."""
    h, w = height.shape
    dh_dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    dh_dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx = -dh_dx
    ny = dh_dy  # OpenGL +Y up normal convention (matches Godot & Three.js & Blender NormalMap)
    nz = np.ones_like(height)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nx *= inv_len
    ny *= inv_len
    nz *= inv_len
    rgb = np.stack([
        np.clip((nx * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((ny * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((nz * 0.5 + 0.5) * 255.0, 0, 255),
    ], axis=-1).astype(np.uint8)
    return rgb


def save_rgb(name: str, arr: np.ndarray):
    Image.fromarray(arr, mode="RGB").save(os.path.join(OUT_DIR, name))


def save_rgba(name: str, arr: np.ndarray):
    # Fill RGB of transparent pixels with neighboring dark foliage color to avoid mip/edge bleed
    alpha = arr[:, :, 3]
    out = arr.copy()
    mask = alpha == 0
    out[mask, 0] = 36
    out[mask, 1] = 58
    out[mask, 2] = 28
    Image.fromarray(out, mode="RGBA").save(os.path.join(OUT_DIR, name))


def draw_pixel_ellipse(buf: np.ndarray, cx: float, cy: float, rx: float, ry: float, angle: float, col):
    h, w, _ = buf.shape
    ca = math.cos(angle)
    sa = math.sin(angle)
    r_max = int(max(rx, ry) + 2)
    x0 = max(0, int(cx - r_max))
    x1 = min(w - 1, int(cx + r_max))
    y0 = max(0, int(cy - r_max))
    y1 = min(h - 1, int(cy + r_max))
    for py in range(y0, y1 + 1):
        dy = py - cy
        for px in range(x0, x1 + 1):
            dx = px - cx
            lx = dx * ca + dy * sa
            ly = -dx * sa + dy * ca
            if (lx / rx) ** 2 + (ly / ry) ** 2 <= 1.0:
                buf[py, px] = col


def draw_lance_leaf(buf: np.ndarray, x0: float, y0: float, x1: float, y1: float, half_w: float,
                    col_dark, col_mid, col_hi, curve: float = 0.0):
    """Draw a crisp pointed pixel-art leaf (bamboo or willow) with midrib highlight."""
    h, w, _ = buf.shape
    dx = x1 - x0
    dy = y1 - y0
    length = math.hypot(dx, dy)
    if length < 1.0:
        return
    ux, uy = dx / length, dy / length
    nx, ny = -uy, ux
    min_x = max(0, int(min(x0, x1) - half_w - abs(curve) - 2))
    max_x = min(w - 1, int(max(x0, x1) + half_w + abs(curve) + 2))
    min_y = max(0, int(min(y0, y1) - half_w - abs(curve) - 2))
    max_y = min(h - 1, int(max(y0, y1) + half_w + abs(curve) + 2))
    for py in range(min_y, max_y + 1):
        for px in range(min_x, max_x + 1):
            rx = px - x0
            ry = py - y0
            t = (rx * ux + ry * uy) / length
            if t < 0.0 or t > 1.0:
                continue
            lat = rx * nx + ry * ny - curve * math.sin(t * math.pi)
            # Pointed lanceolate profile
            profile = math.sin(t * math.pi) ** 0.72 * (1.0 - 0.25 * t)
            w_at_t = half_w * profile
            if abs(lat) <= w_at_t:
                # Choose shade based on lateral & t position
                if t > 0.72 or (lat > w_at_t * 0.45):
                    col = col_dark
                elif lat < -w_at_t * 0.15 and t < 0.65:
                    col = col_hi
                else:
                    col = col_mid
                buf[py, px] = col


def generate_willow_leaves():
    """128x256 arched cascading willow strands with natural irregular dome top (NO flat edge)."""
    w, h = 128, 256
    buf = np.zeros((h, w, 4), dtype=np.uint8)

    # Palette (rich warm sunlit chartreuse -> willow jade -> deep olive shadow)
    pal = {
        "hi2": (176, 212, 92, 255),
        "hi1": (146, 188, 72, 255),
        "mid1": (106, 152, 52, 255),
        "mid2": (80, 126, 42, 255),
        "dark1": (54, 92, 32, 255),
        "dark2": (38, 66, 24, 255),
        "stem": (88, 102, 46, 255),
    }

    rng = random.Random(4204)

    # 1. Upper dome crown tufts: arched organic cluster of dense pointed leaflets (NO smooth blobs!)
    for i in range(56):
        u = (i / 55.0) * 2.0 - 1.0  # -1..1
        cx = 64.0 + u * 45.0 + rng.uniform(-3.0, 3.0)
        # Dome profile: center sits near y=16, edges drop smoothly down to y=54
        cy = 16.0 + (u * u) * 38.0 + rng.uniform(-3.0, 10.0)
        for k in range(5):
            ang = math.pi * 0.5 + u * 0.6 + rng.uniform(-0.75, 0.75)
            l_len = rng.uniform(7.0, 12.0)
            lx0 = cx + rng.uniform(-3.0, 3.0)
            ly0 = cy + rng.uniform(-2.0, 2.0)
            lx1 = lx0 + math.cos(ang) * l_len
            ly1 = ly0 + math.sin(ang) * l_len
            if cy < 30:
                c_hi, c_mid, c_dk = pal["hi2"], pal["hi1"], pal["mid1"]
            else:
                c_hi, c_mid, c_dk = pal["hi1"], pal["mid1"], pal["mid2"]
            draw_lance_leaf(
                buf, lx0, ly0, lx1, ly1, half_w=rng.uniform(2.0, 2.8),
                col_dark=c_dk, col_mid=c_mid, col_hi=c_hi, curve=rng.uniform(-0.8, 0.8)
            )

    # 2. 15 cascading willow tendrils of varied length & gentle sway
    strand_specs = [
        (14, 52, 168, -0.35),
        (22, 38, 198, -0.25),
        (30, 28, 224, -0.18),
        (38, 20, 240, -0.10),
        (46, 15, 246, -0.06),
        (54, 12, 232, 0.04),
        (62, 10, 250, 0.02),
        (70, 12, 238, 0.06),
        (78, 15, 245, 0.10),
        (86, 22, 226, 0.14),
        (94, 30, 212, 0.22),
        (102, 40, 188, 0.28),
        (110, 50, 162, 0.36),
        (42, 24, 190, -0.04),
        (82, 26, 184, 0.08),
    ]

    for idx, (sx, y_start, y_end, sway) in enumerate(strand_specs):
        # Step down the strand drawing stem and alternating slender willow leaflets
        y = float(y_start)
        step_idx = 0
        while y < y_end:
            t = (y - y_start) / max(1.0, y_end - y_start)
            cx = sx + math.sin(t * math.pi * 1.4 + idx * 0.7) * 3.5 + sway * t * 14.0
            px = int(round(cx))
            py = int(round(y))
            if 1 <= px < w - 1 and 1 <= py < h - 1:
                buf[py, px] = pal["stem"]
            # Alternating pairs of narrow drooping leaflets
            side = -1 if (step_idx % 2 == 0) else 1
            for s in (side,):
                leaf_len = rng.uniform(7.0, 11.5) * (1.0 - 0.28 * t)
                lx1 = cx + s * rng.uniform(3.2, 5.2)
                ly1 = y + leaf_len
                if t < 0.28:
                    c_hi, c_mid, c_dk = pal["hi2"], pal["hi1"], pal["mid1"]
                elif t < 0.65:
                    c_hi, c_mid, c_dk = pal["hi1"], pal["mid1"], pal["mid2"]
                else:
                    c_hi, c_mid, c_dk = pal["mid1"], pal["mid2"], pal["dark1"]
                if idx in (13, 14):
                    c_hi, c_mid, c_dk = pal["mid2"], pal["dark1"], pal["dark2"]
                draw_lance_leaf(
                    buf, cx, y, lx1, ly1, half_w=1.85,
                    col_dark=c_dk, col_mid=c_mid, col_hi=c_hi, curve=s * 0.8
                )
            y += rng.uniform(3.6, 5.0)
            step_idx += 1

    # Add pixel outline darkness on lower undersides for crisp HD-2D separation
    alpha = buf[:, :, 3] > 0
    for py in range(1, h - 1):
        for px in range(1, w - 1):
            if alpha[py, px] and not alpha[py + 1, px] and py > 48:
                # Darken bottom pixel tip slightly
                buf[py, px, 0] = max(20, int(buf[py, px, 0] * 0.78))
                buf[py, px, 1] = max(32, int(buf[py, px, 1] * 0.80))
                buf[py, px, 2] = max(14, int(buf[py, px, 2] * 0.78))

    save_rgba("willow_leaves.png", buf)


def generate_bamboo_leaves():
    """128x128 crisp Chinese bamboo leaf spray clusters."""
    w, h = 128, 128
    buf = np.zeros((h, w, 4), dtype=np.uint8)
    pal = {
        "hi2": (172, 212, 88, 255),
        "hi1": (132, 182, 66, 255),
        "mid": (86, 146, 52, 255),
        "dk1": (54, 106, 40, 255),
        "dk2": (36, 74, 28, 255),
        "twig": (78, 104, 42, 255),
    }
    rng = random.Random(7704)

    # Central twig & branching nodes
    twigs = [
        ((64, 118), (64, 28)),
        ((64, 92), (34, 52)),
        ((64, 80), (96, 44)),
        ((64, 60), (38, 28)),
        ((64, 52), (92, 22)),
    ]
    for (x0, y0), (x1, y1) in twigs:
        steps = int(math.hypot(x1 - x0, y1 - y0))
        for s in range(steps + 1):
            t = s / max(1, steps)
            px = int(round(x0 + (x1 - x0) * t))
            py = int(round(y0 + (y1 - y0) * t))
            if 0 <= px < w and 0 <= py < h:
                buf[py, px] = pal["twig"]

    # Crisp sprays of 4-6 pointed lanceolate bamboo leaves fanning from each twig tip/node
    clusters = [
        (64, 24, -math.pi * 0.5, 6, 30, True),
        (32, 48, -math.pi * 0.78, 5, 28, False),
        (96, 40, -math.pi * 0.22, 6, 28, True),
        (38, 26, -math.pi * 0.68, 5, 26, True),
        (92, 20, -math.pi * 0.32, 5, 26, True),
        (46, 70, -math.pi * 0.84, 5, 25, False),
        (82, 66, -math.pi * 0.16, 5, 25, False),
        (64, 52, -math.pi * 0.52, 5, 26, False),
        (54, 90, -math.pi * 0.86, 4, 22, False),
        (76, 86, -math.pi * 0.14, 4, 22, False),
    ]

    for (cx, cy, base_ang, count, base_len, sunlit) in clusters:
        for k in range(count):
            spread = (k - (count - 1) * 0.5) * 0.38 + rng.uniform(-0.08, 0.08)
            ang = base_ang + spread
            # Droop outer leaves slightly downward for Chinese ink-bamboo grace
            ang += 0.22 * abs(k - (count - 1) * 0.5) * (1 if math.cos(ang) >= 0 else -1)
            length = base_len * rng.uniform(0.78, 1.12)
            lx1 = cx + math.cos(ang) * length
            ly1 = cy + math.sin(ang) * length + 4.0  # slight gravity arch
            if sunlit:
                c_hi, c_mid, c_dk = pal["hi2"], pal["hi1"], pal["mid"]
            else:
                c_hi, c_mid, c_dk = pal["hi1"], pal["mid"], pal["dk1"]
            if k == 0 or k == count - 1:
                c_mid, c_dk = pal["dk1"], pal["dk2"]
            draw_lance_leaf(
                buf, cx, cy, lx1, ly1, half_w=rng.uniform(2.6, 3.6),
                col_dark=c_dk, col_mid=c_mid, col_hi=c_hi,
                curve=rng.uniform(-2.0, 2.0)
            )

    save_rgba("bamboo_leaves.png", buf)


def generate_shrub_leaves():
    """128x128 lush layered organic pixel foliage tuft (irregular leaf silhouette, NOT a circle)."""
    w, h = 128, 128
    buf = np.zeros((h, w, 4), dtype=np.uint8)
    pal = [
        (32, 54, 24, 255),   # 0 deep shadow
        (46, 80, 32, 255),   # 1 shadow
        (68, 114, 42, 255),  # 2 mid dark
        (94, 146, 52, 255),  # 3 mid
        (126, 178, 66, 255), # 4 bright
        (164, 206, 84, 255), # 5 sunlit highlight
    ]
    rng = random.Random(9904)

    # Build irregular multi-lobed organic silhouette from overlapping leaf sub-clusters + dense core
    lobes = []
    # Base skirt lobes (wider, darker)
    for i in range(9):
        u = (i / 8.0) * 2.0 - 1.0
        lobes.append((64 + u * 44 + rng.uniform(-3, 3), 94 + abs(u) * 8, rng.uniform(12, 16), 1))
    # Inner fill lobes (eliminates hollow crescent gap)
    for i in range(7):
        u = (i / 6.0) * 2.0 - 1.0
        lobes.append((64 + u * 30 + rng.uniform(-3, 3), 78 + abs(u) * 6, rng.uniform(12, 16), 1))
    # Mid body lobes
    for i in range(9):
        u = (i / 8.0) * 2.0 - 1.0
        lobes.append((64 + u * 36 + rng.uniform(-4, 4), 62 + (u * u) * 12, rng.uniform(11, 15), 2))
    # Upper crown lobes (irregular scalloped dome)
    for i in range(7):
        u = (i / 6.0) * 2.0 - 1.0
        lobes.append((64 + u * 26 + rng.uniform(-4, 4), 40 + (u * u) * 16, rng.uniform(9, 14), 3))

    # Paint pixel-leaf clusters inside each lobe
    for (lx, ly, lr, tier) in lobes:
        # Inner dark backing cluster
        draw_pixel_ellipse(buf, lx, ly + 3, lr * 0.92, lr * 0.78, 0.0, pal[max(0, tier - 1)])
        # Individual jagged leaf petals protruding around the lobe edge
        n_leaves = 14
        for j in range(n_leaves):
            ang = (j / n_leaves) * math.tau + rng.uniform(-0.2, 0.2)
            dist = lr * rng.uniform(0.35, 0.85)
            px = lx + math.cos(ang) * dist
            py = ly + math.sin(ang) * dist * 0.85
            tip_x = px + math.cos(ang) * rng.uniform(5.0, 9.5)
            tip_y = py + math.sin(ang) * rng.uniform(4.5, 8.5)
            # Lighting bias: top-left brighter, bottom darker
            shade = tier + (1 if py < 62 else 0) + (1 if px < 64 and py < 56 else 0)
            shade = max(1, min(4, shade))
            draw_lance_leaf(
                buf, px, py, tip_x, tip_y, half_w=rng.uniform(2.8, 4.0),
                col_dark=pal[shade - 1], col_mid=pal[shade], col_hi=pal[min(5, shade + 1)],
                curve=rng.uniform(-1.0, 1.0)
            )

    # Crisp top sunlit leaf accents
    for _ in range(28):
        px = rng.uniform(34, 92)
        py = rng.uniform(28, 72)
        if buf[int(py), int(px), 3] > 0:
            ang = rng.uniform(-2.6, -0.5)
            draw_lance_leaf(
                buf, px, py, px + math.cos(ang) * 7.5, py + math.sin(ang) * 7.5,
                half_w=2.5, col_dark=pal[3], col_mid=pal[4], col_hi=pal[5], curve=0.5
            )

    # Trim flat bottom cleanly slightly above y=122 so roots/base sit cleanly
    buf[122:, :, 3] = 0
    save_rgba("shrub_leaves.png", buf)


def generate_willow_bark():
    """128x128 gnarled furrowed willow bark albedo + normal + roughness."""
    w, h = 128, 128
    height = np.zeros((h, w), dtype=np.float32)
    albedo = np.zeros((h, w, 3), dtype=np.uint8)
    rough = np.zeros((h, w), dtype=np.uint8)

    for py in range(h):
        v = py / h
        for px in range(w):
            u = px / w
            # Gnarled twisted vertical ridges
            warp = value_noise(u, v, 4, 4, 11) * 0.14
            ridge = abs(math.sin((u + warp) * math.tau * 5.0)) ** 0.7
            fine = value_noise(u, v, 16, 16, 23) * 0.35 + value_noise(u, v, 32, 32, 37) * 0.15
            ht = np.clip(ridge * 0.72 + fine * 0.40 - 0.12, 0.0, 1.0)
            height[py, px] = ht

            # Quantized 5-step pixel bark palette (deep crevice -> warm sepia -> weathered grey-brown + dithered moss)
            moss_mask = value_noise(u, v, 8, 8, 99) + value_noise(u, v, 24, 24, 103) * 0.25
            if ht < 0.24:
                col = (44, 32, 24)
            elif ht < 0.44:
                col = (68, 50, 36)
            elif ht < 0.66:
                col = (94, 70, 50)
            elif ht < 0.84:
                col = (118, 92, 66)
            else:
                col = (136, 108, 78)
            if moss_mask > 0.88 and ht < 0.62:
                col = (62, 78, 40) if ht > 0.34 else (44, 58, 30)
            albedo[py, px] = col
            rough[py, px] = int(np.clip((0.94 - ht * 0.16) * 255.0, 180, 248))

    save_rgb("willow_bark_albedo.png", albedo)
    save_rgb("willow_bark_normal.png", height_to_normal(height, strength=3.4))
    Image.fromarray(rough, mode="L").save(os.path.join(OUT_DIR, "willow_bark_roughness.png"))


def generate_bamboo_stalk():
    """64x128 jointed bamboo culm texture with vertical fiber streaks + node seam."""
    w, h = 64, 128
    height = np.zeros((h, w), dtype=np.float32)
    albedo = np.zeros((h, w, 3), dtype=np.uint8)
    rough = np.zeros((h, w), dtype=np.uint8)

    for py in range(h):
        v = py / h
        # Node band at bottom/top edge (v near 0.06 and 0.94) so UV repeats cleanly per internode
        node_dist = min(abs(v - 0.06), abs(v - 0.94))
        for px in range(w):
            u = px / w
            fiber = value_noise(u, v, 24, 6, 51) * 0.5 + value_noise(u, v, 48, 12, 57) * 0.3
            ht = 0.55 + fiber * 0.2
            if node_dist < 0.025:
                ht = 0.95
                col = (62, 82, 34)  # dark joint groove
                r_val = 0.68
            elif node_dist < 0.055:
                ht = 0.78
                col = (154, 178, 92)  # pale wax collar at node
                r_val = 0.52
            else:
                if fiber < 0.32:
                    col = (82, 126, 46)
                elif fiber < 0.56:
                    col = (106, 152, 58)
                else:
                    col = (128, 174, 70)
                r_val = 0.44 + fiber * 0.14
            height[py, px] = ht
            albedo[py, px] = col
            rough[py, px] = int(np.clip(r_val * 255.0, 90, 210))

    save_rgb("bamboo_stalk_albedo.png", albedo)
    save_rgb("bamboo_stalk_normal.png", height_to_normal(height, strength=2.2))
    Image.fromarray(rough, mode="L").save(os.path.join(OUT_DIR, "bamboo_stalk_roughness.png"))


def generate_cliff_textures():
    """128x128 craggy Chinese rock strata + 128x128 lush mossy grass cap."""
    w, h = 128, 128
    height = np.zeros((h, w), dtype=np.float32)
    albedo = np.zeros((h, w, 3), dtype=np.uint8)
    rough = np.zeros((h, w), dtype=np.uint8)

    # Irregular anisotropic vertical/diagonal Chinese cliff rock strata (no masonry grid!)
    for py in range(h):
        v = py / h
        for px in range(w):
            u = px / w
            # Multi-scale domain warp breaks up any periodic symmetry
            w_u = value_noise(u, v, 4, 4, 101) * 0.22 + value_noise(u, v, 12, 8, 103) * 0.08
            w_v = value_noise(u, v, 4, 4, 105) * 0.18 + value_noise(u, v, 8, 12, 109) * 0.06
            # Irregular vertical rock ridges & fissures (anisotropic fBm)
            ridge1 = 1.0 - abs(value_noise(u + w_u, v * 0.4 + w_v * 0.3, 8, 4, 141) * 2.0 - 1.0)
            ridge2 = 1.0 - abs(value_noise(u + w_u * 0.6, v * 0.7 + w_v * 0.5, 16, 6, 149) * 2.0 - 1.0)
            strata = value_noise(u * 0.5 + w_u * 0.3, v + w_v, 4, 10, 157)
            fine = value_noise(u, v, 28, 18, 163) * 0.28 + value_noise(u, v, 56, 36, 167) * 0.16
            ht = np.clip((ridge1 ** 1.6) * 0.46 + (ridge2 ** 1.3) * 0.26 + strata * 0.22 + fine - 0.14, 0.0, 1.0)
            height[py, px] = ht

            moss = value_noise(u, v, 7, 5, 131) + value_noise(u, v, 20, 14, 137) * 0.3
            if ht < 0.20:
                col = (36, 40, 40)
            elif ht < 0.38:
                col = (58, 64, 62)
            elif ht < 0.58:
                col = (82, 88, 84)
            elif ht < 0.78:
                col = (106, 114, 106)
            else:
                col = (130, 136, 126)
            if moss > 0.90 and ht < 0.56:
                col = (60, 82, 44) if ht > 0.30 else (44, 62, 32)
            albedo[py, px] = col
            rough[py, px] = int(np.clip((0.95 - ht * 0.12) * 255.0, 195, 248))

    save_rgb("cliff_rock_albedo.png", albedo)
    save_rgb("cliff_rock_normal.png", height_to_normal(height, strength=3.6))
    Image.fromarray(rough, mode="L").save(os.path.join(OUT_DIR, "cliff_rock_roughness.png"))

    # Moss / grass cap texture
    m_height = np.zeros((h, w), dtype=np.float32)
    m_albedo = np.zeros((h, w, 3), dtype=np.uint8)
    m_rough = np.zeros((h, w), dtype=np.uint8)
    for py in range(h):
        v = py / h
        for px in range(w):
            u = px / w
            n1 = value_noise(u, v, 10, 10, 201)
            n2 = value_noise(u, v, 24, 24, 211)
            n3 = value_noise(u, v, 48, 48, 223)
            ht = np.clip(n1 * 0.45 + n2 * 0.35 + n3 * 0.25, 0.0, 1.0)
            m_height[py, px] = ht
            if ht < 0.28:
                col = (44, 72, 30)
            elif ht < 0.50:
                col = (64, 102, 40)
            elif ht < 0.72:
                col = (88, 132, 50)
            else:
                col = (116, 160, 62)
            m_albedo[py, px] = col
            m_rough[py, px] = int(np.clip((0.94 - ht * 0.08) * 255.0, 210, 248))

    save_rgb("cliff_moss_albedo.png", m_albedo)
    save_rgb("cliff_moss_normal.png", height_to_normal(m_height, strength=2.4))
    Image.fromarray(m_rough, mode="L").save(os.path.join(OUT_DIR, "cliff_moss_roughness.png"))


if __name__ == "__main__":
    generate_willow_leaves()
    generate_bamboo_leaves()
    generate_shrub_leaves()
    generate_willow_bark()
    generate_bamboo_stalk()
    generate_cliff_textures()
    print("Generated 04_nature textures in:", OUT_DIR)
