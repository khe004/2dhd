#!/usr/bin/env python3
"""
Procedural pixel-art texture generator for 《翠湖小筑》 Godot 4.7 HD-2D Demo.
Generates crisp low-res pixel textures (with albedo, normal, roughness, and emission maps)
for uniform texel density and NEAREST filtering in Godot 4.7.
"""

import os
import math
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "textures")


def ensure_dir(path: str) -> None:
    os.makedirs(path, exist_ok=True)


def save_png(img: Image.Image, name: str) -> None:
    path = os.path.join(OUT_DIR, name)
    img.save(path, "PNG")


def height_to_normal(height: np.ndarray, strength: float = 2.2) -> Image.Image:
    """Convert a 2D float [0..1] heightmap (tileable) into a tangent-space RGB normal map."""
    h, w = height.shape
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx = -dx
    ny = -dy
    nz = np.ones_like(height)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nx /= norm
    ny /= norm
    nz /= norm
    rgb = np.stack([
        np.clip((nx * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((ny * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((nz * 0.5 + 0.5) * 255.0, 0, 255),
    ], axis=-1).astype(np.uint8)
    return Image.fromarray(rgb, "RGB")


def save_pbr_trio(name: str, rgb: np.ndarray, height: np.ndarray, rough: np.ndarray, normal_strength: float = 2.2) -> None:
    save_png(Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB"), f"{name}_albedo.png")
    save_png(height_to_normal(height, normal_strength), f"{name}_normal.png")
    r_img = Image.fromarray(np.clip(rough * 255.0, 0, 255).astype(np.uint8), "L")
    save_png(r_img, f"{name}_roughness.png")


def gen_wood_textures(rng: random.Random) -> None:
    """Generate warm timber planks (deck/pier/boat) and dark redwood pillars."""
    # 1. Deck / Pier planks (64x64)
    w, h = 64, 64
    rgb = np.zeros((h, w, 3), dtype=np.float32)
    height = np.ones((h, w), dtype=np.float32) * 0.65
    rough = np.ones((h, w), dtype=np.float32) * 0.78

    plank_h = 8
    for py in range(0, h, plank_h):
        shade = rng.uniform(-12, 12)
        base = np.array([138 + shade, 90 + shade * 0.7, 52 + shade * 0.45])
        joint_x = ((py // plank_h) * 23 + 11) % w
        for y in range(py, py + plank_h):
            ly = y - py
            for x in range(w):
                if ly == 0 or x == joint_x:
                    # Plank seam
                    rgb[y, x] = base * 0.42
                    height[y, x] = 0.15
                    rough[y, x] = 0.95
                elif ly == 1:
                    rgb[y, x] = base * 1.12
                    height[y, x] = 0.78
                else:
                    grain = math.sin(x * 0.35 + py * 1.7) * 5.0 + rng.uniform(-5, 5)
                    rgb[y, x] = base + np.array([grain, grain * 0.7, grain * 0.4])
                    height[y, x] = 0.65 + grain * 0.012
                    rough[y, x] = 0.72 + rng.uniform(-0.06, 0.06)
            # Nail dots near joints
            for nx in [(joint_x - 3) % w, (joint_x + 3) % w]:
                if py + 3 < h:
                    rgb[py + 3, nx] = [48, 32, 22]
                    rgb[py + 5, nx] = [48, 32, 22]
    save_pbr_trio("wood_plank", rgb, height, rough, 2.5)

    # 2. Redwood pillars / beams (64x64)
    rgb2 = np.zeros((h, w, 3), dtype=np.float32)
    h2 = np.ones((h, w), dtype=np.float32) * 0.6
    r2 = np.ones((h, w), dtype=np.float32) * 0.55
    for y in range(h):
        for x in range(w):
            streak = math.sin(x * 0.6 + math.sin(y * 0.15) * 2.0) * 7.0 + rng.uniform(-4, 4)
            rgb2[y, x] = [92 + streak, 44 + streak * 0.5, 28 + streak * 0.35]
            h2[y, x] = 0.6 + streak * 0.015
            r2[y, x] = 0.52 + rng.uniform(-0.05, 0.05)
    save_pbr_trio("wood_red", rgb2, h2, r2, 1.8)


def gen_roof_tiles(rng: random.Random) -> None:
    """Traditional Chinese dark charcoal-slate barrel roof tiles (青瓦) 64x64."""
    w, h = 64, 64
    rgb = np.zeros((h, w, 3), dtype=np.float32)
    height = np.zeros((h, w), dtype=np.float32)
    rough = np.ones((h, w), dtype=np.float32) * 0.62

    col_w = 8
    row_h = 8
    for y in range(h):
        ry = y % row_h
        row_idx = y // row_h
        for x in range(w):
            rx = x % col_w
            # Barrel curve across rx in [0..7]
            arch = math.sin((rx / (col_w - 1)) * math.pi)
            lip = 1.0 - (ry / row_h) * 0.35
            shadow = 0.45 if ry == row_h - 1 else (1.08 if ry == 0 else 1.0)
            noise = rng.uniform(-4, 4) + ((row_idx * 7 + (x // col_w) * 13) % 5 - 2) * 2.5
            # Deep slate-blue-charcoal tone matching reference roof
            base = np.array([46.0, 52.0, 58.0])
            col = base * (0.68 + 0.42 * arch) * shadow + np.array([noise, noise, noise * 1.1])
            if rx == 0 or rx == col_w - 1:
                col *= 0.72
                rough[y, x] = 0.78
            else:
                rough[y, x] = 0.48 + (1.0 - arch) * 0.25
            rgb[y, x] = col
            height[y, x] = np.clip(arch * lip * (0.45 if ry == row_h - 1 else 1.0), 0.0, 1.0)
    save_pbr_trio("roof_tile", rgb, height, rough, 3.0)


def gen_stone_and_cobble(rng: random.Random) -> None:
    """Grey dressed stone blocks (bridge/plinth/stairs) & cobblestone path."""
    w, h = 64, 64
    # 1. Dressed grey stone (64x64)
    rgb = np.zeros((h, w, 3), dtype=np.float32)
    height = np.ones((h, w), dtype=np.float32) * 0.7
    rough = np.ones((h, w), dtype=np.float32) * 0.85

    bh, bw = 16, 32
    for y in range(h):
        by = y // bh
        ly = y % bh
        offset = (by % 2) * (bw // 2)
        for x in range(w):
            bx = (x + offset) // bw
            lx = (x + offset) % bw
            block_var = (((bx * 31 + by * 17) % 11) - 5) * 2.8
            moss = max(0.0, math.sin(x * 0.25 + y * 0.31) * 0.5 + 0.2) if (by == 3 and ly > 10) else 0.0
            if ly == 0 or lx == 0:
                rgb[y, x] = [66, 68, 65]
                height[y, x] = 0.2
                rough[y, x] = 0.96
            elif ly == 1 or lx == 1:
                rgb[y, x] = np.array([150, 150, 143]) + block_var
                height[y, x] = 0.82
            else:
                grain = rng.uniform(-6, 6)
                c = np.array([128, 128, 122]) + block_var + grain
                if moss > 0.35:
                    c = c * 0.65 + np.array([64, 92, 52]) * 0.35
                rgb[y, x] = c
                height[y, x] = 0.7 + grain * 0.015
    save_pbr_trio("stone_block", rgb, height, rough, 2.4)

    # 2. Cobblestone path (64x64)
    rgb_c = np.zeros((h, w, 3), dtype=np.float32)
    h_c = np.ones((h, w), dtype=np.float32) * 0.25
    r_c = np.ones((h, w), dtype=np.float32) * 0.92
    # Dirt / moss mortar base
    for y in range(h):
        for x in range(w):
            n = rng.uniform(-8, 8)
            rgb_c[y, x] = [84 + n, 82 + n, 64 + n]
    # Scatter rounded cobblestones
    stones = []
    for gy in range(8):
        for gx in range(8):
            cx = gx * 8 + rng.randint(2, 5)
            cy = gy * 8 + rng.randint(2, 5)
            rx = rng.uniform(2.5, 3.6)
            ry = rng.uniform(2.3, 3.3)
            tint = rng.uniform(-16, 16)
            stones.append((cx, cy, rx, ry, tint))
    for y in range(h):
        for x in range(w):
            for cx, cy, rx, ry, tint in stones:
                dx = ((x - cx + w / 2) % w) - w / 2
                dy = ((y - cy + h / 2) % h) - h / 2
                d = (dx / rx) ** 2 + (dy / ry) ** 2
                if d < 1.0:
                    bevel = math.sqrt(max(0.0, 1.0 - d))
                    base = np.array([144 + tint, 140 + tint, 130 + tint])
                    rgb_c[y, x] = base * (0.72 + 0.34 * bevel) + rng.uniform(-3, 3)
                    h_c[y, x] = 0.35 + 0.55 * bevel
                    r_c[y, x] = 0.72
                    break
    save_pbr_trio("cobble", rgb_c, h_c, r_c, 2.8)


def gen_plaster_and_lattice(rng: random.Random) -> None:
    """White/cream weathered plaster wall + warm glowing lattice window."""
    w, h = 64, 64
    rgb = np.zeros((h, w, 3), dtype=np.float32)
    height = np.ones((h, w), dtype=np.float32) * 0.5
    rough = np.ones((h, w), dtype=np.float32) * 0.88
    for y in range(h):
        for x in range(w):
            n = rng.uniform(-5, 5)
            edge_tint = -12.0 if (y < 5 or y > h - 6) else 0.0
            rgb[y, x] = [208 + n + edge_tint, 198 + n + edge_tint, 178 + n + edge_tint]
            height[y, x] = 0.5 + n * 0.02
    save_pbr_trio("plaster", rgb, height, rough, 1.2)

    # Lattice window (64x64): dark wood frame & grid, warm paper panes glowing!
    lat_alb = np.zeros((h, w, 3), dtype=np.float32)
    lat_emi = np.zeros((h, w, 3), dtype=np.float32)
    for y in range(h):
        for x in range(w):
            border = (x < 4 or x >= w - 4 or y < 4 or y >= h - 4)
            mid_bar = (x % 16 < 2 or y % 16 < 2)
            sub_grid = (x % 8 == 0 or y % 8 == 0)
            if border or mid_bar:
                lat_alb[y, x] = [68, 36, 22]
                lat_emi[y, x] = [0, 0, 0]
            elif sub_grid:
                lat_alb[y, x] = [88, 48, 28]
                lat_emi[y, x] = [20, 10, 4]
            else:
                warm = 1.0 - 0.18 * (abs(y - h * 0.55) / (h * 0.5))
                n = rng.uniform(-6, 6)
                lat_alb[y, x] = [242 * warm + n, 185 * warm + n, 105 * warm + n]
                lat_emi[y, x] = [245 * warm, 165 * warm, 72 * warm]
    save_png(Image.fromarray(np.clip(lat_alb, 0, 255).astype(np.uint8), "RGB"), "lattice_albedo.png")
    save_png(Image.fromarray(np.clip(lat_emi, 0, 255).astype(np.uint8), "RGB"), "lattice_emission.png")


def gen_terrain_and_cliffs(rng: random.Random) -> None:
    """Lush mossy grass + stratified rock cliff texture."""
    w, h = 64, 64
    # 1. Grass
    rgb = np.zeros((h, w, 3), dtype=np.float32)
    height = np.ones((h, w), dtype=np.float32) * 0.5
    rough = np.ones((h, w), dtype=np.float32) * 0.9
    for y in range(h):
        for x in range(w):
            patch = math.sin(x * 0.22) * math.cos(y * 0.22) * 14.0
            blade = rng.uniform(-10, 10)
            rgb[y, x] = [74 + patch * 0.6 + blade * 0.6, 118 + patch + blade, 50 + patch * 0.4 + blade * 0.5]
            height[y, x] = 0.5 + blade * 0.03
    save_pbr_trio("grass", rgb, height, rough, 2.0)

    # 2. Cliff rock (64x64)
    rgb_r = np.zeros((h, w, 3), dtype=np.float32)
    h_r = np.ones((h, w), dtype=np.float32) * 0.5
    r_r = np.ones((h, w), dtype=np.float32) * 0.92
    for y in range(h):
        for x in range(w):
            strata = math.sin(y * 0.35 + math.sin(x * 0.2) * 1.4) * 16.0
            crack = -22.0 if (x + int(math.sin(y * 0.25) * 3)) % 21 == 0 else 0.0
            n = rng.uniform(-7, 7)
            rgb_r[y, x] = [78 + strata + crack + n, 82 + strata + crack + n, 76 + strata + crack + n]
            h_r[y, x] = np.clip(0.5 + (strata + crack) * 0.015, 0.0, 1.0)
    save_pbr_trio("cliff", rgb_r, h_r, r_r, 3.0)


def gen_plaque() -> None:
    """Black-gold pixel-art signboard reading 「翠湖小筑」 (128x40)."""
    w, h = 128, 40
    img = Image.new("RGB", (w, h), (32, 22, 16))
    draw = ImageDraw.Draw(img)
    # Gold border inlay & wood trim
    draw.rectangle([0, 0, w - 1, h - 1], outline=(76, 46, 26), width=3)
    draw.rectangle([4, 4, w - 5, h - 5], outline=(196, 154, 68), width=1)
    draw.rectangle([6, 6, w - 7, h - 7], fill=(24, 18, 14))

    font_path = "/System/Library/Fonts/Supplemental/Songti.ttc"
    try:
        font = ImageFont.truetype(font_path, 22, index=0)
    except Exception:
        font = ImageFont.load_default()

    # Render slightly crisp pixel calligraphy on small buffer or direct
    text = "翠湖小筑"
    # Draw each char spaced cleanly
    chars = list(text)
    spacing = 26
    start_x = 13
    for idx, ch in enumerate(chars):
        cx = start_x + idx * spacing
        # Subtle shadow
        draw.text((cx + 1, 8), ch, font=font, fill=(92, 66, 24))
        # Warm bright gold
        draw.text((cx, 7), ch, font=font, fill=(242, 206, 118))

    # Quantize slightly by downsampling to 96x30 and nearest-resizing back to crisp pixels?
    # Keeping at 96x30 directly gives authentic HD-2D pixel strokes!
    pixel_plaque = img.resize((96, 30), Image.Resampling.BILINEAR)
    save_png(pixel_plaque, "plaque_cuihu.png")


def gen_lantern_texture(rng: random.Random) -> None:
    """Warm red/amber Chinese paper lantern texture (32x32)."""
    w, h = 32, 32
    alb = np.zeros((h, w, 3), dtype=np.float32)
    emi = np.zeros((h, w, 3), dtype=np.float32)
    for y in range(h):
        for x in range(w):
            if y < 4 or y >= h - 4:
                # Top/bottom dark wood/gold cap
                alb[y, x] = [64, 34, 18]
                emi[y, x] = [0, 0, 0]
            else:
                rib_v = (x % 4 == 0)
                rib_h = (y % 5 == 0)
                glow = 1.0 - 0.30 * abs(y - h * 0.5) / (h * 0.45)
                if rib_v or rib_h:
                    alb[y, x] = [118, 22, 10]
                    emi[y, x] = [95 * glow, 22 * glow, 4 * glow]
                else:
                    alb[y, x] = [235, 74 * glow + 16, 18]
                    emi[y, x] = [255 * glow, 92 * glow, 18 * glow]
    save_png(Image.fromarray(np.clip(alb, 0, 255).astype(np.uint8), "RGB"), "lantern_albedo.png")
    save_png(Image.fromarray(np.clip(emi, 0, 255).astype(np.uint8), "RGB"), "lantern_emission.png")


def gen_foliage_textures(rng: random.Random) -> None:
    """Pixel-art foliage sprites: bamboo stalk, bamboo leaves, willow tendrils, lotus pad, lotus flower, dark FG bush."""
    # 1. Bamboo stalk (16x64)
    stalk = Image.new("RGB", (16, 64), (72, 116, 48))
    sp = stalk.load()
    for y in range(64):
        is_node = (y % 16 == 0 or y % 16 == 1)
        for x in range(16):
            shade = math.sin((x / 15.0) * math.pi)
            if is_node:
                c = (52, 82, 34) if y % 16 == 0 else (112, 152, 72)
            else:
                r = int(58 + 38 * shade)
                g = int(102 + 54 * shade)
                b = int(38 + 24 * shade)
                c = (r, g, b)
            sp[x, y] = c
    save_png(stalk, "bamboo_stalk.png")

    # 2. Bamboo leaf cluster card (64x64 RGBA)
    b_leaf = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    bd = ImageDraw.Draw(b_leaf)
    for _ in range(28):
        cx = rng.randint(12, 52)
        cy = rng.randint(10, 52)
        ang = rng.uniform(-1.1, 1.1) + (0.6 if cx > 32 else -0.6)
        length = rng.randint(12, 22)
        col = (rng.randint(62, 108), rng.randint(122, 168), rng.randint(44, 72), 255)
        pts = [
            (cx, cy),
            (cx + math.cos(ang - 0.25) * length * 0.5, cy + math.sin(ang - 0.25) * length * 0.5 + 3),
            (cx + math.cos(ang) * length, cy + math.sin(ang) * length + 6),
            (cx + math.cos(ang + 0.25) * length * 0.5, cy + math.sin(ang + 0.25) * length * 0.5 + 3),
        ]
        bd.polygon(pts, fill=col)
    save_png(b_leaf, "bamboo_leaves.png")

    # 3. Weeping willow curtain (64x96 RGBA) - vertical cascading bright lime/emerald willow tendrils
    willow = Image.new("RGBA", (64, 96), (0, 0, 0, 0))
    wp = willow.load()
    for sx in range(2, 62, 3):
        length = rng.randint(52, 92)
        sway = rng.uniform(-0.8, 0.8)
        for y in range(4, length):
            x = int(sx + math.sin(y * 0.08 + sx) * 1.4 + sway * (y / 96.0) * 3.0)
            if 1 <= x < 63:
                # Stem
                wp[x, y] = (86, 128, 42, 255)
                # Little willow leaflets alternating
                if y % 3 == 0:
                    lx = x + (1 if (y // 3) % 2 == 0 else -1)
                    if 0 <= lx < 64:
                        bright = 1.0 - (y / 110.0) * 0.25
                        wp[lx, y] = (int(128 * bright), int(166 * bright), int(62 * bright), 255)
                        if y + 1 < 96:
                            wp[lx, y + 1] = (int(104 * bright), int(146 * bright), int(48 * bright), 255)
    save_png(willow, "willow_leaves.png")

    # 4. Lotus pad (32x32 RGBA)
    pad = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    pp = pad.load()
    for y in range(32):
        for x in range(32):
            dx, dy = x - 15.5, y - 15.5
            r = math.hypot(dx, dy)
            ang = math.atan2(dy, dx)
            # Classic lotus leaf V-notch at angle ~0.2
            if r < 14.0 and not (-0.18 < ang < 0.25 and r > 2.0):
                edge = r > 12.6
                vein = abs(math.sin(ang * 7.0)) < 0.12 and r > 3.0
                if edge:
                    pp[x, y] = (62, 98, 42, 255)
                elif vein:
                    pp[x, y] = (128, 168, 76, 255)
                else:
                    pp[x, y] = (88, 138, 54, 255)
    save_png(pad, "lotus_pad.png")

    # 5. Lotus flower (32x32 RGBA)
    lotus = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lotus)
    # Outer petals
    petals = [
        (16, 24, 6, 15, (230, 138, 165, 255)),
        (16, 24, 26, 15, (230, 138, 165, 255)),
        (16, 24, 10, 10, (245, 168, 190, 255)),
        (16, 24, 22, 10, (245, 168, 190, 255)),
        (16, 23, 16, 6, (255, 206, 220, 255)),
    ]
    for x0, y0, x1, y1, col in petals:
        mx, my = (x0 + x1) * 0.5, (y0 + y1) * 0.5
        dx, dy = -(y1 - y0) * 0.28, (x1 - x0) * 0.28
        ld.polygon([(x0, y0), (mx + dx, my + dy), (x1, y1), (mx - dx, my - dy)], fill=col)
    ld.ellipse([13, 17, 19, 22], fill=(246, 208, 86, 255))
    save_png(lotus, "lotus_flower.png")

    # 6. Foreground dark bush card (64x64 RGBA)
    fg = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    fd = ImageDraw.Draw(fg)
    for _ in range(42):
        cx = rng.randint(10, 54)
        cy = rng.randint(14, 58)
        rx = rng.randint(5, 10)
        ry = rng.randint(4, 8)
        shade = rng.randint(24, 56)
        fd.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=(shade, shade + 24, shade - 4, 255))
    save_png(fg, "bush_fg.png")


def gen_fx_textures() -> None:
    """Soft radial glow & dust mote pixel sprites."""
    # Dust mote (16x16 RGBA)
    mote = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    mp = mote.load()
    for y in range(16):
        for x in range(16):
            d = math.hypot(x - 7.5, y - 7.5) / 7.5
            a = max(0.0, 1.0 - d) ** 2.2
            mp[x, y] = (255, 232, 160, int(a * 255))
    save_png(mote, "dust_mote.png")


def gen_swordsman_spritesheet() -> None:
    """
    Generate crisp pixel-art 4-directional walk spritesheet for the white-robed swordsman (白衣侠客).
    Grid: 4 columns (walk frames 0..3) x 4 rows (0=Down, 1=Left, 2=Right, 3=Up).
    Cell size: 32x48 -> Sheet size: 128x192.
    """
    cw, ch = 32, 48
    cols, rows = 4, 4
    sheet = Image.new("RGBA", (cw * cols, ch * rows), (0, 0, 0, 0))

    # Palette
    OUTLINE = (28, 24, 28, 255)
    HAIR = (42, 34, 32, 255)
    HAIR_HI = (68, 56, 52, 255)
    SKIN = (232, 196, 162, 255)
    SKIN_SH = (196, 152, 118, 255)
    ROBE = (236, 234, 224, 255)
    ROBE_SH = (182, 184, 178, 255)
    ROBE_DK = (132, 136, 134, 255)
    SASH = (58, 72, 86, 255)
    GOLD = (198, 164, 88, 255)
    BOOT = (48, 42, 40, 255)
    SWORD = (102, 110, 122, 255)
    HILT = (168, 132, 62, 255)

    def draw_swordsman(direction: int, frame: int) -> Image.Image:
        # direction: 0=down, 1=left, 2=right, 3=up
        cell = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        px = cell.load()

        bob = -1 if frame in (1, 3) else 0
        stride = 0
        if frame == 1:
            stride = -1
        elif frame == 3:
            stride = 1

        def plot(x: int, y: int, c: tuple) -> None:
            if 0 <= x < cw and 0 <= y < ch:
                px[x, y] = c

        def rect(x0: int, y0: int, x1: int, y1: int, c: tuple) -> None:
            for yy in range(y0, y1 + 1):
                for xx in range(x0, x1 + 1):
                    plot(xx, yy, c)

        cx = 15

        # 1. Sword scabbard behind torso/hip (classic wuxia diagonal)
        if direction in (0, 3):
            for i in range(16):
                sx = 8 + i
                sy = 33 - i + bob
                plot(sx, sy, SWORD)
                plot(sx, sy + 1, OUTLINE)
            plot(24, 17 + bob, HILT)
            plot(25, 16 + bob, HILT)
        elif direction == 1:
            for i in range(15):
                plot(9 + i, 28 - i // 2 + bob, SWORD)
            plot(24, 21 + bob, HILT)
        elif direction == 2:
            for i in range(15):
                plot(22 - i, 28 - i // 2 + bob, SWORD)
            plot(7, 21 + bob, HILT)

        # 2. Legs / Boots
        l_off = stride
        r_off = -stride
        if direction in (0, 3):
            # Left leg
            rect(cx - 3, 35 + l_off, cx - 1, 41 + l_off, ROBE_DK)
            rect(cx - 3, 41 + l_off, cx - 1, 43 + l_off, BOOT)
            # Right leg
            rect(cx + 1, 35 + r_off, cx + 3, 41 + r_off, ROBE_DK)
            rect(cx + 1, 41 + r_off, cx + 3, 43 + r_off, BOOT)
        else:
            rect(cx - 2 + stride * 2, 35, cx + stride * 2, 41, ROBE_DK)
            rect(cx - 2 + stride * 2, 41, cx + 1 + stride * 2, 43, BOOT)
            rect(cx - 1 - stride * 2, 35, cx + 1 - stride * 2, 41, ROBE_SH)
            rect(cx - 1 - stride * 2, 41, cx + 1 - stride * 2, 43, BOOT)

        # 3. White Robe & Tunic
        ty = 20 + bob
        rect(cx - 4, ty, cx + 4, ty + 14, ROBE)
        # Flowing hem
        rect(cx - 5, ty + 10, cx + 5, ty + 16, ROBE)
        rect(cx - 5, ty + 14, cx + 5, ty + 16, ROBE_SH)
        # Lapel & shadow fold
        if direction == 0:
            for k in range(6):
                plot(cx - 2 + k // 2, ty + k, ROBE_SH)
            rect(cx - 4, ty + 8, cx + 4, ty + 9, SASH)
            plot(cx, ty + 9, GOLD)
        elif direction == 3:
            rect(cx - 4, ty, cx + 4, ty + 15, ROBE_SH)
            rect(cx - 2, ty + 1, cx + 2, ty + 8, ROBE)
            rect(cx - 4, ty + 8, cx + 4, ty + 9, SASH)
        else:
            rect(cx - 3, ty + 8, cx + 3, ty + 9, SASH)
            if direction == 1:
                rect(cx + 1, ty + 1, cx + 3, ty + 13, ROBE_SH)
            else:
                rect(cx - 3, ty + 1, cx - 1, ty + 13, ROBE_SH)

        # 4. Arms / Sleeves
        arm_swing = stride
        if direction in (0, 3):
            rect(cx - 6, ty + 1 + arm_swing, cx - 5, ty + 9 + arm_swing, ROBE)
            plot(cx - 6, ty + 10 + arm_swing, SKIN)
            rect(cx + 5, ty + 1 - arm_swing, cx + 6, ty + 9 - arm_swing, ROBE_SH)
            plot(cx + 5, ty + 10 - arm_swing, SKIN_SH)
        else:
            rect(cx - 1 + arm_swing, ty + 2, cx + 2 + arm_swing, ty + 9, ROBE)
            plot(cx + arm_swing, ty + 10, SKIN)

        # 5. Head & Topknot (发髻) with tapered wuxia silhouette
        hy = 8 + bob
        # Hair topknot bun
        rect(cx - 2, hy - 3, cx + 2, hy, HAIR)
        plot(cx, hy - 3, HAIR_HI)
        plot(cx + 2, hy - 2, GOLD)  # Hairpin
        # Rounded head base
        rect(cx - 3, hy, cx + 3, hy + 1, HAIR)
        rect(cx - 4, hy + 1, cx + 4, hy + 8, HAIR)
        rect(cx - 3, hy + 9, cx + 3, hy + 10, HAIR)
        if direction == 0:
            rect(cx - 3, hy + 3, cx + 3, hy + 9, SKIN)
            rect(cx - 2, hy + 10, cx + 2, hy + 10, SKIN_SH)
            # Side hair wisps
            plot(cx - 3, hy + 4, HAIR)
            plot(cx + 3, hy + 4, HAIR)
            # Eyes
            plot(cx - 2, hy + 6, OUTLINE)
            plot(cx + 2, hy + 6, OUTLINE)
        elif direction == 1:
            rect(cx - 4, hy + 3, cx + 1, hy + 9, SKIN)
            rect(cx - 3, hy + 10, cx, hy + 10, SKIN_SH)
            plot(cx - 3, hy + 6, OUTLINE)
        elif direction == 2:
            rect(cx - 1, hy + 3, cx + 4, hy + 9, SKIN)
            rect(cx, hy + 10, cx + 3, hy + 10, SKIN_SH)
            plot(cx + 3, hy + 6, OUTLINE)
        else:
            # Back of head hair
            rect(cx - 4, hy + 1, cx + 4, hy + 9, HAIR)
            rect(cx - 2, hy + 2, cx + 2, hy + 5, HAIR_HI)
        # Small leather pouch / gourd at hip
        if direction in (0, 2):
            rect(cx + 4, ty + 9, cx + 5, ty + 11, HILT)
        elif direction == 1:
            rect(cx - 5, ty + 9, cx - 4, ty + 11, HILT)

        # 6. Crisp 1px dark outline around non-transparent silhouette
        outlined = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        opx = outlined.load()
        for y in range(ch):
            for x in range(cw):
                if px[x, y][3] > 0:
                    opx[x, y] = px[x, y]
                else:
                    # Check 4-neighbors
                    for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                        if 0 <= nx < cw and 0 <= ny < ch and px[nx, ny][3] > 0:
                            opx[x, y] = OUTLINE
                            break
        return outlined

    for r in range(rows):
        for c in range(cols):
            cell = draw_swordsman(r, c)
            sheet.paste(cell, (c * cw, r * ch))

    save_png(sheet, "swordsman_sheet.png")


def main() -> None:
    ensure_dir(OUT_DIR)
    rng = random.Random(20261216)
    gen_wood_textures(rng)
    gen_roof_tiles(rng)
    gen_stone_and_cobble(rng)
    gen_plaster_and_lattice(rng)
    gen_terrain_and_cliffs(rng)
    gen_plaque()
    gen_lantern_texture(rng)
    gen_foliage_textures(rng)
    gen_fx_textures()
    gen_swordsman_spritesheet()
    print(f"Generated all pixel textures in {OUT_DIR}")


if __name__ == "__main__":
    main()
