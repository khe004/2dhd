#!/usr/bin/env python3
"""
Generate all 7 commercial HD-2D transparent pixel-art foliage & lotus PNGs:
  - lotus_flower.png (128x128)
  - lotus_bud.png (96x128)
  - lotus_pad.png (128x128)
  - willow_leaves.png (128x256)
  - bamboo_leaves.png (128x128)
  - shrub_leaves.png (128x128)
  - bush_fg.png (256x192)
All strictly binary alpha (0 or 255) with RGB=(0,0,0) on alpha=0 for zero fringe.
"""

from pathlib import Path
import math
import numpy as np
from PIL import Image, ImageDraw

OUT_DIR = Path("/Users/kaihe/projects/2dhd/assets_build/exports/textures")
TEST_DIR = Path("/Users/kaihe/projects/2dhd/assets_build/05_sprites_tex")


def finalize_rgba(arr: np.ndarray, outline_rgb=None) -> Image.Image:
    """Enforce strictly binary alpha (0 or 255), optional 1px outline, and zero RGB on transparent."""
    alpha = arr[:, :, 3]
    mask = alpha >= 128
    out = np.zeros_like(arr)
    out[mask] = arr[mask]
    out[mask, 3] = 255
    if outline_rgb is not None:
        padded = np.pad(mask, 1, mode="constant", constant_values=False)
        edge = (~mask) & (
            padded[:-2, 1:-1] | padded[2:, 1:-1] | padded[1:-1, :-2] | padded[1:-1, 2:]
        )
        out[edge] = (*outline_rgb, 255)
    return Image.fromarray(out, "RGBA")


def draw_line_px(arr: np.ndarray, x0, y0, x1, y1, color, width=1.0):
    h, w, _ = arr.shape
    steps = max(int(math.hypot(x1 - x0, y1 - y0) * 2), 1)
    r = width * 0.5
    for i in range(steps + 1):
        t = i / steps
        cx = x0 + (x1 - x0) * t
        cy = y0 + (y1 - y0) * t
        if width <= 1.2:
            xi, yi = int(round(cx)), int(round(cy))
            if 0 <= xi < w and 0 <= yi < h:
                arr[yi, xi] = (*color, 255)
        else:
            x_min = max(0, int(math.floor(cx - r)))
            x_max = min(w - 1, int(math.ceil(cx + r)))
            y_min = max(0, int(math.floor(cy - r)))
            y_max = min(h - 1, int(math.ceil(cy + r)))
            for yy in range(y_min, y_max + 1):
                for xx in range(x_min, x_max + 1):
                    if (xx - cx) ** 2 + (yy - cy) ** 2 <= r ** 2:
                        arr[yy, xx] = (*color, 255)


def draw_lotus_petal(arr: np.ndarray, cx, cy, angle_deg, length, width, c_base, c_mid, c_tip, c_edge):
    h, w, _ = arr.shape
    rad = math.radians(angle_deg)
    ux, uy = math.cos(rad), math.sin(rad)
    px, py = -uy, ux

    margin = int(length + width + 4)
    x0 = max(0, int(cx - margin))
    x1 = min(w - 1, int(cx + margin))
    y0 = max(0, int(cy - margin))
    y1 = min(h - 1, int(cy + margin))

    for y in range(y0, y1 + 1):
        dy = y - cy
        for x in range(x0, x1 + 1):
            dx = x - cx
            u = dx * ux + dy * uy
            v = dx * px + dy * py
            if u < -1.0 or u > length:
                continue
            t = np.clip(u / length, 0.0, 1.0)
            half_w = width * math.sin(math.pi * (t ** 0.72)) * (1.0 - 0.14 * t)
            if abs(v) <= half_w:
                edge_dist = half_w - abs(v)
                if edge_dist < 1.05 or t > 0.94:
                    col = c_edge
                elif t > 0.70:
                    col = c_tip
                elif t > 0.28:
                    col = c_mid
                else:
                    col = c_base
                if abs(v) < 0.7 and 0.18 < t < 0.85:
                    col = c_tip if t > 0.45 else c_mid
                arr[y, x] = (*col, 255)


def build_lotus_flower() -> Image.Image:
    w, h = 128, 128
    arr = np.zeros((h, w, 4), dtype=np.uint8)

    # Stem anchored cleanly at bottom
    draw_line_px(arr, 64, 100, 63, 126, (50, 98, 42), width=6.0)
    draw_line_px(arr, 63, 100, 62, 126, (86, 148, 64), width=2.4)

    # Calyx sepals
    draw_lotus_petal(arr, 64, 102, -148, 28, 11, (44, 82, 38), (64, 114, 52), (98, 156, 74), (32, 62, 26))
    draw_lotus_petal(arr, 64, 102, -32, 28, 11, (44, 82, 38), (64, 114, 52), (98, 156, 74), (32, 62, 26))

    DEEP = (176, 66, 106)
    ROSE = (226, 116, 154)
    PINK = (250, 176, 200)
    CREAM = (255, 236, 242)
    OUT = (116, 40, 68)

    # Back layer wide outer petals
    for ang, ln, wd in [(-160, 54, 16), (-126, 66, 18), (-90, 74, 19), (-54, 66, 18), (-20, 54, 16)]:
        draw_lotus_petal(arr, 64, 96, ang, ln, wd, DEEP, ROSE, PINK, OUT)

    # Mid layer glowing petals
    for ang, ln, wd in [(-142, 52, 16), (-109, 64, 17), (-71, 64, 17), (-38, 52, 16)]:
        draw_lotus_petal(arr, 64, 94, ang, ln, wd, ROSE, PINK, CREAM, DEEP)

    # Golden seed-pod receptacle & glowing stamens
    for y in range(52, 82):
        for x in range(46, 82):
            dx, dy = (x - 64) / 15.5, (y - 68) / 10.5
            if dx * dx + dy * dy <= 1.0:
                if y < 65:
                    col = (252, 222, 88)
                elif y < 71:
                    col = (224, 170, 44)
                else:
                    col = (172, 118, 26)
                arr[y, x] = (*col, 255)
    for sx in (55, 61, 67, 73):
        arr[62:64, sx:sx + 2] = (146, 94, 22, 255)
    for sx in (58, 64, 70):
        arr[66:68, sx:sx + 2] = (146, 94, 22, 255)
    for a_deg in range(-172, -4, 14):
        rad = math.radians(a_deg)
        x0, y0 = 64 + math.cos(rad) * 13, 68 + math.sin(rad) * 9
        x1, y1 = 64 + math.cos(rad) * 22, 64 + math.sin(rad) * 15
        draw_line_px(arr, x0, y0, x1, y1, (248, 206, 72), width=1.4)
        arr[int(round(y1)), int(round(x1))] = (255, 246, 168, 255)

    # Front foreground petals cupping the golden heart
    for ang, ln, wd in [(-118, 42, 15), (-90, 47, 16), (-62, 42, 15)]:
        draw_lotus_petal(arr, 64, 97, ang, ln, wd, ROSE, PINK, CREAM, DEEP)

    return finalize_rgba(arr, outline_rgb=(54, 24, 38))


def build_lotus_bud() -> Image.Image:
    w, h = 96, 128
    arr = np.zeros((h, w, 4), dtype=np.uint8)

    for t in np.linspace(0, 1, 80):
        x = 48 + math.sin(t * 2.2) * 3.0
        y = 74 + t * 51
        draw_line_px(arr, x, y, x, y, (48, 96, 42), width=4.8)
        draw_line_px(arr, x - 1, y, x - 1, y, (82, 140, 58), width=1.8)

    draw_lotus_petal(arr, 48, 76, -118, 22, 8, (42, 80, 36), (68, 120, 54), (104, 160, 74), (30, 58, 26))
    draw_lotus_petal(arr, 48, 76, -62, 22, 8, (42, 80, 36), (68, 120, 54), (104, 160, 74), (30, 58, 26))

    DEEP = (168, 58, 98)
    ROSE = (218, 108, 146)
    PINK = (248, 168, 194)
    CREAM = (255, 234, 240)
    OUT = (114, 38, 66)

    draw_lotus_petal(arr, 48, 76, -104, 48, 13, DEEP, ROSE, PINK, OUT)
    draw_lotus_petal(arr, 48, 76, -76, 48, 13, DEEP, ROSE, PINK, OUT)
    draw_lotus_petal(arr, 48, 76, -90, 56, 15, ROSE, PINK, CREAM, DEEP)
    draw_line_px(arr, 46, 36, 47, 68, (255, 242, 246), width=1.4)

    return finalize_rgba(arr, outline_rgb=(54, 24, 38))


def build_lotus_pad() -> Image.Image:
    w, h = 128, 128
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    cx, cy = 63, 64

    for y in range(4, h - 4):
        for x in range(4, w - 4):
            dx, dy = x - cx, y - cy
            dist = math.hypot(dx, dy)
            ang = math.atan2(dy, dx)
            if abs(ang) < 0.24 and dist > 7.0:
                continue
            max_r = 55.0 + 2.2 * math.sin(ang * 7.0) + 1.4 * math.cos(ang * 11.0)
            if dist <= max_r:
                sun = (-dx - dy) / 85.0
                edge_t = dist / max_r
                if edge_t > 0.93:
                    col = (34, 72, 28)
                elif edge_t > 0.85:
                    col = (52, 102, 40)
                elif sun > 0.25:
                    col = (118, 174, 74)
                elif sun > -0.15:
                    col = (84, 142, 54)
                else:
                    col = (58, 112, 42)
                arr[y, x] = (*col, 255)

    draw_line_px(arr, cx, cy, cx + 1, cy, (148, 196, 92), width=4.0)
    draw_line_px(arr, cx, cy, cx, cy, (46, 86, 36), width=1.6)

    for i in range(13):
        ang = 0.34 + i * (2 * math.pi - 0.68) / 12.0
        r_end = 47.0
        x1 = cx + math.cos(ang) * r_end
        y1 = cy + math.sin(ang) * r_end
        draw_line_px(arr, cx + math.cos(ang) * 5, cy + math.sin(ang) * 5, x1, y1, (132, 184, 82), width=1.2)
        for sign in (-1, 1):
            ang_b = ang + sign * 0.13
            xb = cx + math.cos(ang) * 32
            yb = cy + math.sin(ang) * 32
            xb2 = cx + math.cos(ang_b) * 50
            yb2 = cy + math.sin(ang_b) * 50
            draw_line_px(arr, xb, yb, xb2, yb2, (112, 166, 68), width=1.0)

    for dx, dy in ((42, 44), (48, 78), (78, 38)):
        arr[dy:dy + 2, dx:dx + 2] = (210, 242, 196, 255)
        arr[dy, dx] = (248, 255, 244, 255)

    return finalize_rgba(arr, outline_rgb=(24, 48, 20))


def build_willow_leaves() -> Image.Image:
    """
    128x256 arched cascading willow strands:
    Natural arched/tapered irregular top (NO flat horizontal bar!) and airy drooping tips.
    """
    w, h = 128, 256
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    rng = np.random.default_rng(108)

    strands = []
    xs = [12, 20, 28, 36, 44, 52, 58, 64, 70, 76, 84, 92, 100, 108, 116]
    for idx, x0 in enumerate(xs):
        arch = ((x0 - 64) / 56.0) ** 2
        y_start = int(10 + arch * 54 + rng.integers(-4, 7))
        y_end = int(202 + (1.0 - arch * 0.45) * 44 + rng.integers(-18, 12))
        y_end = min(y_end, 252)
        layer = idx % 3
        strands.append((x0, y_start, y_end, rng.uniform(2.5, 5.5), rng.uniform(0, 6.28), layer))

    for x0 in (32, 48, 62, 78, 96):
        arch = ((x0 - 64) / 56.0) ** 2
        y_start = int(18 + arch * 48 + rng.integers(0, 10))
        y_end = int(165 + rng.integers(-15, 25))
        strands.append((x0 + int(rng.integers(-2, 3)), y_start, y_end, rng.uniform(2.0, 4.5), rng.uniform(0, 6.28), 2))

    strands.sort(key=lambda s: s[5])

    palettes = {
        0: ((32, 58, 22), (46, 82, 30), (66, 110, 40)),
        1: ((50, 90, 32), (78, 132, 46), (110, 168, 60)),
        2: ((68, 114, 38), (116, 168, 56), (168, 210, 78)),
    }

    for x0, ys, ye, amp, ph, layer in strands:
        c_stem, c_leaf, c_hi = palettes[layer]
        prev_x, prev_y = None, None
        for y in range(ys, ye + 1):
            t = (y - ys) / max(1, ye - ys)
            sx = x0 + math.sin(t * 4.2 + ph) * amp * (0.4 + 0.6 * t)
            if prev_x is not None:
                draw_line_px(arr, prev_x, prev_y, sx, y, c_stem, width=1.4 if t < 0.7 else 1.0)
            prev_x, prev_y = sx, y

            if (y - ys) % 6 == 0 and 0.04 < t < 0.96:
                for side in (-1, 1):
                    if rng.random() < 0.22:
                        continue
                    leaf_len = rng.uniform(7.5, 11.5) * (1.0 - 0.35 * t)
                    ang = math.radians(90 - side * rng.uniform(22, 38))
                    lx1 = sx + math.cos(ang) * leaf_len
                    ly1 = y + math.sin(ang) * leaf_len
                    mx = (sx + lx1) * 0.5
                    my = (y + ly1) * 0.5
                    draw_line_px(arr, sx, y, mx, my, c_leaf, width=2.4)
                    draw_line_px(arr, mx, my, lx1, ly1, c_hi if layer == 2 else c_leaf, width=1.5)
                    arr[int(np.clip(round(ly1), 0, h - 1)), int(np.clip(round(lx1), 0, w - 1))] = (*c_hi, 255)
        if prev_x is not None:
            draw_line_px(arr, prev_x, ye, prev_x, min(h - 2, ye + 5), c_hi, width=1.3)

    return finalize_rgba(arr, outline_rgb=(22, 42, 16))


def draw_curved_bamboo_blade(arr: np.ndarray, x0, y0, angle_deg, droop_deg, length, max_w, c_dark, c_mid, c_hi):
    """Draw a slender gracefully arching Chinese bamboo blade with tapered tip."""
    h, w, _ = arr.shape
    steps = int(length * 3)
    for i in range(steps + 1):
        t = i / max(1, steps)
        # Curvature droops gently toward tip
        ang = math.radians(angle_deg + droop_deg * (t ** 1.35))
        # Integrate approximate position along arc
        avg_ang = math.radians(angle_deg + droop_deg * 0.45 * (t ** 1.35))
        cx = x0 + math.cos(avg_ang) * (length * t)
        cy = y0 + math.sin(avg_ang) * (length * t)
        # Slender lanceolate width profile peaking around t=0.30
        hw = max_w * (math.sin(math.pi * (t ** 0.58)) ** 0.9) * (1.0 - 0.15 * t)
        px, py = -math.sin(ang), math.cos(ang)
        n_samp = max(1, int(math.ceil(hw * 2.5)))
        for s in np.linspace(-hw, hw, n_samp * 2 + 1):
            xx = int(round(cx + px * s))
            yy = int(round(cy + py * s))
            if 0 <= xx < w and 0 <= yy < h:
                if abs(s) < 0.45 and 0.10 < t < 0.75:
                    col = c_hi
                elif s < 0:
                    col = c_mid
                else:
                    col = c_dark
                arr[yy, xx] = (*col, 255)


def build_bamboo_leaves() -> Image.Image:
    """128x128 graceful Chinese bamboo leaf sprays with drooping lanceolate blades."""
    w, h = 128, 128
    arr = np.zeros((h, w, 4), dtype=np.uint8)

    # Slender diagonal branching bamboo twigs rising from bottom-left/center
    twigs = [
        (30, 122, 52, 74), (52, 74, 72, 30),
        (52, 74, 24, 48), (52, 74, 92, 56),
        (72, 30, 102, 22), (38, 100, 84, 92),
    ]
    for x0, y0, x1, y1 in twigs:
        draw_line_px(arr, x0, y0, x1, y1, (64, 98, 40), width=1.4)

    tones = {
        0: ((34, 64, 24), (50, 92, 34), (72, 124, 46)),
        1: ((48, 88, 30), (74, 128, 44), (108, 166, 62)),
        2: ((64, 112, 38), (102, 158, 54), (148, 202, 80)),
    }

    # Natural drooping Chinese bamboo sprays (arching outward & gently downward at tips)
    sprays = [
        # Leftward drooping sprays (angle ~130..175 deg, droop negative -> curves downward)
        (38, 66, 0, [(145, -18, 32, 2.3), (165, -20, 36, 2.5), (125, -16, 28, 2.1)]),
        (28, 48, 1, [(155, -20, 34, 2.4), (178, -22, 30, 2.2), (132, -16, 30, 2.2), (112, -14, 24, 1.9)]),
        # Top central arching crown spray
        (68, 34, 2, [(-125, -16, 30, 2.2), (-155, -22, 34, 2.4), (-55, 16, 30, 2.2), (-20, 22, 36, 2.5), (10, 22, 34, 2.4)]),
        # Rightward drooping sprays (angle ~-25..+45 deg, droop positive -> curves downward)
        (92, 56, 2, [(-22, 20, 34, 2.4), (5, 22, 36, 2.5), (32, 18, 32, 2.3), (54, 12, 26, 2.0)]),
        (84, 92, 1, [(-15, 20, 32, 2.3), (14, 22, 34, 2.4), (42, 16, 28, 2.1)]),
        (56, 76, 2, [(135, -18, 32, 2.3), (108, -14, 28, 2.1), (42, 16, 30, 2.2), (15, 22, 34, 2.4)]),
        (100, 24, 1, [(-10, 20, 26, 2.0), (18, 20, 28, 2.1), (-38, 16, 22, 1.9)]),
    ]
    for ox, oy, tier, blades in sprays:
        c_d, c_m, c_h = tones[tier]
        for ang, drp, ln, wd in blades:
            draw_curved_bamboo_blade(arr, ox, oy, ang, drp, ln, wd, c_d, c_m, c_h)

    return finalize_rgba(arr, outline_rgb=(20, 38, 15))


def draw_leaf_cluster_fan(arr: np.ndarray, cx, cy, n_leaves, radius, leaf_w, c_dark, c_mid, c_hi, rng, full_circle=False):
    """Draw a natural leafy tuft of pointed oval leaves (replaces spherical circles!)."""
    for _ in range(n_leaves):
        ang = rng.uniform(0, 2 * math.pi) if full_circle else rng.uniform(-math.pi * 1.15, math.pi * 0.15)
        ln = radius * rng.uniform(0.75, 1.15)
        draw_curved_bamboo_blade(
            arr, cx, cy, math.degrees(ang), rng.uniform(-12, 12), ln, leaf_w, c_dark, c_mid, c_hi
        )


def build_shrub_leaves() -> Image.Image:
    """128x128 lush organic layered pixel-foliage tuft built from clustered pointed leaves."""
    w, h = 128, 128
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    rng = np.random.default_rng(77)

    # Layer 1: dense deep undergrowth core (full_circle eliminates interior pinhole gaps)
    for cx, cy in [(40, 108), (64, 108), (88, 108), (30, 94), (52, 92), (76, 92), (98, 94),
                   (40, 76), (64, 76), (88, 76)]:
        draw_leaf_cluster_fan(arr, cx, cy, 9, 18, 4.8, (22, 44, 18), (32, 62, 24), (44, 82, 32), rng, full_circle=True)

    # Layer 2: rich mid-emerald leaf fans
    for cx, cy in [(34, 92), (56, 88), (74, 88), (94, 94),
                   (40, 70), (64, 68), (88, 72), (52, 54), (76, 56)]:
        draw_leaf_cluster_fan(arr, cx, cy, 7, 16, 4.0, (34, 68, 26), (54, 100, 38), (76, 130, 48), rng)

    # Layer 3: sunlit upper crown leaf sprays
    for cx, cy in [(46, 58), (64, 46), (82, 58), (56, 38), (72, 42), (38, 76), (64, 68), (88, 76)]:
        draw_leaf_cluster_fan(arr, cx, cy, 6, 14, 3.5, (54, 98, 36), (88, 142, 50), (138, 186, 70), rng)

    arr[124:, :] = 0
    return finalize_rgba(arr, outline_rgb=(18, 34, 14))


def build_bush_fg() -> Image.Image:
    """256x192 dark green layered foreground shrub silhouette built from dense organic leaf tufts."""
    w, h = 256, 192
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    rng = np.random.default_rng(314)

    # Layer 1: dense dark pine-black core (full_circle eliminates interior pinhole gaps)
    base_pts = [
        (38, 176), (68, 176), (98, 176), (128, 176), (158, 176), (188, 176), (218, 176),
        (50, 152), (84, 148), (118, 144), (152, 146), (186, 152), (212, 162),
        (70, 124), (108, 114), (144, 116), (180, 126),
        (126, 90), (96, 98), (156, 98),
    ]
    for cx, cy in base_pts:
        draw_leaf_cluster_fan(arr, cx, cy, 10, 29, 6.6, (12, 26, 14), (18, 38, 20), (26, 52, 26), rng, full_circle=True)

    # Layer 2: mid dark-emerald leaf tufts
    mid_pts = [
        (44, 174), (80, 170), (116, 168), (152, 170), (188, 174), (214, 178),
        (56, 140), (92, 132), (128, 126), (164, 134), (198, 146),
        (84, 102), (128, 86), (168, 104),
    ]
    for cx, cy in mid_pts:
        draw_leaf_cluster_fan(arr, cx, cy, 8, 23, 5.2, (18, 38, 20), (28, 56, 26), (42, 80, 34), rng)

    # Layer 3: subtle rim-lit forest leaf sprays along upper crest (keeping dark foreground mood)
    top_pts = [
        (52, 124), (88, 94), (128, 72), (164, 92), (196, 126),
        (110, 82), (146, 80), (70, 110), (180, 112),
    ]
    for cx, cy in top_pts:
        draw_leaf_cluster_fan(arr, cx, cy, 7, 19, 4.2, (26, 52, 24), (44, 82, 34), (72, 118, 50), rng)

    return finalize_rgba(arr, outline_rgb=(10, 20, 12))


def build():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    TEST_DIR.mkdir(parents=True, exist_ok=True)

    builders = {
        "lotus_flower.png": build_lotus_flower,
        "lotus_bud.png": build_lotus_bud,
        "lotus_pad.png": build_lotus_pad,
        "willow_leaves.png": build_willow_leaves,
        "bamboo_leaves.png": build_bamboo_leaves,
        "shrub_leaves.png": build_shrub_leaves,
        "bush_fg.png": build_bush_fg,
    }
    imgs = {}
    for fname, fn in builders.items():
        im = fn()
        p = OUT_DIR / fname
        im.save(p, "PNG")
        imgs[fname] = im
        print(f"Saved {p} {im.size}")

    cw, ch = 900, 420
    bg = Image.new("RGBA", (cw, ch), (200, 205, 210, 255))
    draw = ImageDraw.Draw(bg)
    sq = 16
    for yy in range(0, ch, sq):
        for xx in range(0, cw, sq):
            if ((xx // sq) + (yy // sq)) % 2 == 1:
                draw.rectangle([xx, yy, xx + sq - 1, yy + sq - 1], fill=(168, 174, 182, 255))

    placements = [
        ("lotus_flower.png", 20, 30),
        ("lotus_bud.png", 170, 30),
        ("lotus_pad.png", 290, 30),
        ("bamboo_leaves.png", 440, 30),
        ("shrub_leaves.png", 590, 30),
        ("willow_leaves.png", 745, 20),
        ("bush_fg.png", 20, 195),
    ]
    for fname, px, py in placements:
        im = imgs[fname]
        bg.alpha_composite(im, (px, py))
        draw.text((px, py - 14), f"{fname} {im.size}", fill=(20, 25, 30, 255))

    test_out = TEST_DIR / "nature_test.png"
    bg.convert("RGB").save(test_out, "PNG")
    print(f"Saved test montage {test_out}")


if __name__ == "__main__":
    build()
