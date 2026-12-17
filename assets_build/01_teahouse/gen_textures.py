#!/usr/bin/env python3
"""Generate upgraded HD-2D pixel-art PBR textures for 01_teahouse.

Run with system python3 (has Pillow + numpy) prior to Blender build.
Produces crisp pixel-art sRGB albedo/emission maps and Non-Color tangent-space
normal & roughness maps stored in assets_build/01_teahouse/textures/.
"""

import math
import os
import random
from PIL import Image, ImageDraw, ImageFont

from config import TEX_DIR


def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else (hi if v > hi else v)


def hash2(x, y, seed=0):
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def height_to_normal(height_grid, w, h, strength=2.2):
    """Convert periodic 2D height field [0..1] to OpenGL tangent-space Normal map RGB."""
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        ym = (y - 1) % h
        yp = (y + 1) % h
        for x in range(w):
            xm = (x - 1) % w
            xp = (x + 1) % w
            dx = (height_grid[y][xp] - height_grid[y][xm]) * strength
            dy = (height_grid[yp][x] - height_grid[ym][x]) * strength
            nx = -dx
            ny = dy  # OpenGL +Y up normal convention (image Y goes down)
            nz = 1.0
            inv = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            r = int(clamp((nx * inv) * 0.5 + 0.5) * 255)
            g = int(clamp((ny * inv) * 0.5 + 0.5) * 255)
            b = int(clamp((nz * inv) * 0.5 + 0.5) * 255)
            px[x, y] = (r, g, b)
    return img


def save_gray(grid, w, h, path):
    img = Image.new("L", (w, h))
    px = img.load()
    for y in range(h):
        for x in range(w):
            px[x, y] = int(clamp(grid[y][x]) * 255)
    img.save(path)


def gen_stone(prefix, base_rgb, dark=False):
    """128x128 crisp pixel ashlar granite blocks with mortar bevels & subtle moss patina."""
    w, h = 128, 128
    albedo = Image.new("RGB", (w, h))
    apx = albedo.load()
    hgrid = [[0.5] * w for _ in range(h)]
    rgrid = [[0.82] * w for _ in range(h)]

    row_h = 32
    seed = 77 if dark else 11
    for y in range(h):
        row = y // row_h
        ry = y % row_h
        offset = (row % 2) * 32
        for x in range(w):
            sx = (x + offset) % w
            col = sx // 64
            rx = sx % 64
            block_id = row * 7 + col * 13
            # Per-block slight hue/value variation
            bv = (hash2(block_id, row, seed) - 0.5) * 0.14
            # Coarse pixel grain (2px dithered granite speckle)
            g1 = (hash2(x, y, seed + 3) - 0.5) * 0.08
            g2 = (hash2(x // 2, y // 2, seed + 5) - 0.5) * 0.07

            # Mortar seam & beveled stone edge
            is_mortar = (ry <= 1 or ry == row_h - 1 or rx <= 1 or rx == 63)
            is_top_bevel = (ry == 2 and rx > 1 and rx < 63)
            is_bot_bevel = (ry == row_h - 2 and rx > 1 and rx < 63)
            is_left_bevel = (rx == 2 and ry > 1 and ry < row_h - 1)
            is_right_bevel = (rx == 62 and ry > 1 and ry < row_h - 1)

            if is_mortar:
                shade = 0.44 + g1 * 0.3
                hv = 0.08
                rv = 0.94
            else:
                shade = 1.0 + bv + g1 + g2
                hv = 0.65 + g2 * 0.35 + g1 * 0.2
                rv = 0.78 + (0.06 if dark else 0.02) + g2 * 0.15
                if is_top_bevel or is_left_bevel:
                    shade += 0.13
                    hv = 0.84
                elif is_bot_bevel or is_right_bevel:
                    shade -= 0.14
                    hv = 0.42

            r = base_rgb[0] * shade
            g = base_rgb[1] * shade
            b = base_rgb[2] * shade

            # Subtle organic moss/lichen tint near bottom joints of light stone
            if not dark and ry >= row_h - 5 and hash2(x // 3, row * 5 + y // 3, 99) > 0.62:
                m = 0.24 if not is_mortar else 0.35
                r = r * (1.0 - m) + 0.30 * m
                g = g * (1.0 - m) + 0.42 * m
                b = b * (1.0 - m) + 0.26 * m
                rv = min(0.95, rv + 0.08)

            apx[x, y] = (int(clamp(r) * 255), int(clamp(g) * 255), int(clamp(b) * 255))
            hgrid[y][x] = clamp(hv)
            rgrid[y][x] = clamp(rv)

    albedo.save(os.path.join(TEX_DIR, f"{prefix}_albedo.png"))
    height_to_normal(hgrid, w, h, strength=2.6).save(os.path.join(TEX_DIR, f"{prefix}_normal.png"))
    save_gray(rgrid, w, h, os.path.join(TEX_DIR, f"{prefix}_roughness.png"))


def gen_redwood():
    """128x128 warm roasted chestnut-mahogany Chinese timber grain (matches reference warmth)."""
    w, h = 128, 128
    albedo = Image.new("RGB", (w, h))
    apx = albedo.load()
    hgrid = [[0.5] * w for _ in range(h)]
    rgrid = [[0.64] * w for _ in range(h)]

    # Rich warm dark walnut-mahogany base matching the reference teahouse columns & beams
    base = (0.37, 0.21, 0.125)
    for y in range(h):
        for x in range(w):
            # Vertical wood grain fibers with organic wave
            wave = math.sin(y * 0.12 + x * 0.08) * 1.6 + math.sin(y * 0.05 - x * 0.04) * 2.0
            gx = int(x + wave) % w
            streak = (hash2(gx, y // 6, 31) - 0.5) * 0.22
            fine = (hash2(x, y // 2, 37) - 0.5) * 0.10
            ring = math.sin((x + wave) * 0.48) * 0.06
            shade = 1.0 + streak + fine + ring

            # Subtle timber joint crease every 64px vertically for subtle pixel structure
            if x % 64 == 0:
                shade *= 0.84
                hv = 0.35
            else:
                hv = 0.55 + streak * 0.45 + ring * 0.3

            r = base[0] * shade
            g = base[1] * shade * (0.97 + ring * 0.15)
            b = base[2] * shade * 0.96
            apx[x, y] = (int(clamp(r) * 255), int(clamp(g) * 255), int(clamp(b) * 255))
            hgrid[y][x] = clamp(hv)
            rgrid[y][x] = clamp(0.62 - streak * 0.18 + fine * 0.12, 0.45, 0.80)

    albedo.save(os.path.join(TEX_DIR, "redwood_albedo.png"))
    height_to_normal(hgrid, w, h, strength=1.8).save(os.path.join(TEX_DIR, "redwood_normal.png"))
    save_gray(rgrid, w, h, os.path.join(TEX_DIR, "redwood_roughness.png"))


def gen_wood_plank():
    """128x128 planked dark hardwood for interior floor & soffits."""
    w, h = 128, 128
    albedo = Image.new("RGB", (w, h))
    apx = albedo.load()
    hgrid = [[0.5] * w for _ in range(h)]
    rgrid = [[0.68] * w for _ in range(h)]

    base = (0.43, 0.28, 0.165)
    plank_h = 16
    for y in range(h):
        row = y // plank_h
        ry = y % plank_h
        joint_x = (row * 47 + 19) % w
        pv = (hash2(row, 1, 51) - 0.5) * 0.16
        for x in range(w):
            grain = (hash2(x // 4, y, 53) - 0.5) * 0.14 + (hash2(x, y, 59) - 0.5) * 0.06
            is_seam = (ry == 0 or x == joint_x)
            is_nail = ((x == (joint_x + 3) % w or x == (joint_x - 3) % w) and ry in (4, plank_h - 4))
            if is_seam:
                shade = 0.36
                hv = 0.12
                rv = 0.90
            elif is_nail:
                shade = 0.24
                hv = 0.25
                rv = 0.50
            else:
                shade = 1.0 + pv + grain
                if ry == 1:
                    shade += 0.09
                elif ry == plank_h - 1:
                    shade -= 0.09
                hv = 0.62 + grain * 0.35
                rv = 0.66 - grain * 0.14
            apx[x, y] = (
                int(clamp(base[0] * shade) * 255),
                int(clamp(base[1] * shade) * 255),
                int(clamp(base[2] * shade) * 255),
            )
            hgrid[y][x] = clamp(hv)
            rgrid[y][x] = clamp(rv)

    albedo.save(os.path.join(TEX_DIR, "wood_plank_albedo.png"))
    height_to_normal(hgrid, w, h, strength=2.0).save(os.path.join(TEX_DIR, "wood_plank_normal.png"))
    save_gray(rgrid, w, h, os.path.join(TEX_DIR, "wood_plank_roughness.png"))


def gen_plaster():
    """128x128 warm aged cream-ivory lime stucco plaster (walls, gable triangles, teapot)."""
    w, h = 128, 128
    albedo = Image.new("RGB", (w, h))
    apx = albedo.load()
    hgrid = [[0.5] * w for _ in range(h)]
    rgrid = [[0.88] * w for _ in range(h)]

    base = (0.85, 0.80, 0.70)
    for y in range(h):
        for x in range(w):
            # Subtle warm stucco mottling + crisp pixel grit
            m1 = (hash2(x // 4, y // 4, 71) - 0.5) * 0.08
            m2 = (hash2(x // 2, y // 2, 73) - 0.5) * 0.05
            m3 = (hash2(x, y, 79) - 0.5) * 0.035
            shade = 1.0 + m1 + m2 + m3
            apx[x, y] = (
                int(clamp(base[0] * shade) * 255),
                int(clamp(base[1] * shade * 0.995) * 255),
                int(clamp(base[2] * shade * 0.985) * 255),
            )
            hgrid[y][x] = clamp(0.55 + m1 * 0.9 + m2 * 0.6 + m3 * 0.4)
            rgrid[y][x] = clamp(0.86 + m2 * 0.3, 0.78, 0.95)

    albedo.save(os.path.join(TEX_DIR, "plaster_albedo.png"))
    height_to_normal(hgrid, w, h, strength=1.5).save(os.path.join(TEX_DIR, "plaster_normal.png"))
    save_gray(rgrid, w, h, os.path.join(TEX_DIR, "plaster_roughness.png"))


def gen_roof_tile():
    """128x128 dark blue-slate glazed Chinese clay tiles with crisp horizontal overlap courses.

    Designed for real 3D tube-tile geometry: horizontal overlap shadow bands every 16px along V
    plus subtle vertical glaze tone shifts along U and weathered slate micro-grain.
    """
    w, h = 128, 128
    albedo = Image.new("RGB", (w, h))
    apx = albedo.load()
    hgrid = [[0.5] * w for _ in range(h)]
    rgrid = [[0.54] * w for _ in range(h)]

    # Authentic dark charcoal-indigo slate clay (matches reference roof!)
    base = (0.21, 0.24, 0.28)
    course_h = 16
    for y in range(h):
        course = y // course_h
        cy = y % course_h
        for x in range(w):
            col = x // 16
            cx = x % 16
            tv = (hash2(col, course, 101) - 0.5) * 0.16
            grain = (hash2(x, y, 103) - 0.5) * 0.08 + (hash2(x // 2, y // 2, 107) - 0.5) * 0.06
            # Subtle tile curvature shading across 16px U period + strong horizontal lap along V
            u_arch = math.sin((cx + 0.5) / 16.0 * math.pi)
            if cy == 0 or cy == 1:
                # Deep shadow under overlapping clay tile lip
                shade = 0.42 + grain * 0.3
                hv = 0.12
                rv = 0.80
            elif cy == course_h - 1:
                # Bright sunlit glazed clay bevel lip at bottom of tile
                shade = 1.24 + tv + grain * 0.5 + u_arch * 0.16
                hv = 0.92
                rv = 0.40
            elif cy == course_h - 2:
                shade = 1.12 + tv + grain * 0.6 + u_arch * 0.12
                hv = 0.80
                rv = 0.46
            else:
                grad = cy / float(course_h)
                shade = 0.86 + grad * 0.22 + tv + grain + (u_arch - 0.5) * 0.18
                hv = 0.45 + grad * 0.30 + u_arch * 0.15
                rv = 0.54 - grad * 0.08 + grain * 0.25

            # Subtle silver-grey weathered kiln patina specks
            if hash2(x // 2, y // 2, 109) > 0.93 and cy > 2:
                shade += 0.14
                rv += 0.10

            apx[x, y] = (
                int(clamp(base[0] * shade) * 255),
                int(clamp(base[1] * shade) * 255),
                int(clamp(base[2] * shade * 1.04) * 255),
            )
            hgrid[y][x] = clamp(hv)
            rgrid[y][x] = clamp(rv, 0.36, 0.85)

    albedo.save(os.path.join(TEX_DIR, "roof_tile_albedo.png"))
    height_to_normal(hgrid, w, h, strength=2.8).save(os.path.join(TEX_DIR, "roof_tile_normal.png"))
    save_gray(rgrid, w, h, os.path.join(TEX_DIR, "roof_tile_roughness.png"))


def gen_lattice_paper():
    """64x64 warm glowing Xuan rice paper texture sitting behind real 3D wooden lattice muntins."""
    w, h = 64, 64
    albedo = Image.new("RGB", (w, h))
    emiss = Image.new("RGB", (w, h))
    apx = albedo.load()
    epx = emiss.load()

    for y in range(h):
        ny = (y + 0.5) / h * 2.0 - 1.0
        for x in range(w):
            nx = (x + 0.5) / w * 2.0 - 1.0
            dist = math.sqrt(nx * nx * 0.75 + ny * ny * 0.75)
            glow = clamp(1.08 - dist * 0.36, 0.58, 1.05)
            # Subtle Xuan paper horizontal/vertical fine mulberry fibers
            fiber = (hash2(x // 2, y, 131) - 0.5) * 0.08 + (hash2(x, y // 3, 137) - 0.5) * 0.06
            # Slight warm shadow right along outer 2px border where wooden frame meets paper
            edge_ao = 0.74 if (x < 2 or x >= w - 2 or y < 2 or y >= h - 2) else 1.0

            val = glow * edge_ao + fiber
            ar = clamp(0.96 * val)
            ag = clamp(0.76 * val * (0.96 + glow * 0.06))
            ab = clamp(0.42 * val * (0.88 + glow * 0.14))
            apx[x, y] = (int(ar * 255), int(ag * 255), int(ab * 255))

            er = clamp(1.00 * val)
            eg = clamp(0.70 * val)
            eb = clamp(0.28 * val)
            epx[x, y] = (int(er * 255), int(eg * 255), int(eb * 255))

    albedo.save(os.path.join(TEX_DIR, "lattice_albedo.png"))
    emiss.save(os.path.join(TEX_DIR, "lattice_emission.png"))


def gen_lantern_silk():
    """64x64 warm glowing palace lantern silk with golden-amber heart and fine horizontal bamboo rings."""
    w, h = 64, 64
    albedo = Image.new("RGB", (w, h))
    emiss = Image.new("RGB", (w, h))
    apx = albedo.load()
    epx = emiss.load()

    for y in range(h):
        v = (y + 0.5) / h  # 0 top .. 1 bottom
        # Equatorial hot golden core -> rich vermilion orange near caps
        center_hot = math.exp(-((v - 0.52) / 0.34) ** 2)
        cap_fade = 1.0 - 0.42 * (abs(v - 0.5) * 2.0) ** 2.4
        # Delicate horizontal bamboo hoop shadow every 8px
        hoop = 0.86 if (y % 8 == 0) else 1.0
        for x in range(w):
            weave = (hash2(x, y, 151) - 0.5) * 0.06
            # Subtle vertical rib shadow aligned to 8 ribs around circumference
            rib_s = 0.90 if (x % 8 == 0) else 1.0
            k = cap_fade * hoop * rib_s + weave

            r = clamp((0.92 + 0.08 * center_hot) * k)
            g = clamp((0.20 + 0.42 * center_hot) * k)
            b = clamp((0.03 + 0.12 * center_hot) * k)
            apx[x, y] = (int(r * 255), int(g * 255), int(b * 255))

            er = clamp((1.00) * k)
            eg = clamp((0.24 + 0.40 * center_hot) * k)
            eb = clamp((0.03 + 0.10 * center_hot) * k)
            epx[x, y] = (int(er * 255), int(eg * 255), int(eb * 255))

    albedo.save(os.path.join(TEX_DIR, "lantern_albedo.png"))
    emiss.save(os.path.join(TEX_DIR, "lantern_emission.png"))


def _find_chinese_font(size):
    candidates = [
        ("/System/Library/Fonts/Supplemental/Songti.ttc", 6),  # STSong Bold / Black
        ("/System/Library/Fonts/Supplemental/Songti.ttc", 2),  # Songti SC Bold
        ("/System/Library/Fonts/Supplemental/Songti.ttc", 0),
        ("/System/Library/Fonts/STHeiti Medium.ttc", 0),
    ]
    for path, idx in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size=size, index=idx)
            except Exception:
                continue
    return ImageFont.load_default()


def gen_plaque_cuihu():
    """256x80 ultra-crisp dark-lacquer signboard with gilded inner border and gold calligraphy '翠湖小筑'."""
    w, h = 256, 80
    albedo = Image.new("RGB", (w, h))
    emiss = Image.new("RGB", (w, h))
    apx = albedo.load()
    epx = emiss.load()

    # 1. Deep ebony-mahogany lacquer grain background
    for y in range(h):
        for x in range(w):
            grain = (hash2(x // 3, y, 211) - 0.5) * 0.025 + (hash2(x, y, 223) - 0.5) * 0.015
            # Subtle inner dark vignette
            dx = abs((x / (w - 1)) * 2.0 - 1.0)
            dy = abs((y / (h - 1)) * 2.0 - 1.0)
            vig = 1.0 - 0.22 * max(dx * dx, dy * dy)
            r = clamp((0.105 + grain) * vig)
            g = clamp((0.072 + grain * 0.8) * vig)
            b = clamp((0.048 + grain * 0.6) * vig)
            apx[x, y] = (int(r * 255), int(g * 255), int(b * 255))
            epx[x, y] = (0, 0, 0)

    # 2. Ornate double gilded frame & Chinese corner fretwork (回纹)
    adraw = ImageDraw.Draw(albedo)
    edraw = ImageDraw.Draw(emiss)
    gold_bright = (232, 188, 92)
    gold_mid = (182, 138, 56)
    gold_dark = (118, 84, 34)
    gold_emit = (165, 126, 48)

    # Outer dark wood margin -> beveled gold inner trim
    adraw.rectangle([3, 3, w - 4, h - 4], outline=gold_dark, width=2)
    adraw.rectangle([5, 5, w - 6, h - 6], outline=gold_bright, width=2)
    adraw.rectangle([9, 9, w - 10, h - 10], outline=gold_mid, width=1)
    edraw.rectangle([5, 5, w - 6, h - 6], outline=(90, 68, 26), width=1)

    # Corner square fret accents (回纹角饰)
    for cx, cy in [(12, 12), (w - 20, 12), (12, h - 20), (w - 20, h - 20)]:
        adraw.rectangle([cx, cy, cx + 7, cy + 7], outline=gold_bright, width=1)
        adraw.rectangle([cx + 2, cy + 2, cx + 5, cy + 5], outline=gold_mid, width=1)
        edraw.rectangle([cx, cy, cx + 7, cy + 7], outline=(95, 72, 28), width=1)

    # 3. Crisp pixel-art bold Song calligraphy '翠湖小筑'
    # Render crisp character mask at 1x resolution then threshold/anti-alias gently for HD-2D crispness
    font = _find_chinese_font(44)
    chars = list("翠湖小筑")
    mask = Image.new("L", (w, h), 0)
    mdraw = ImageDraw.Draw(mask)

    # Evenly space 4 characters across interior width [26 .. w-26]
    xs = [52, 102, 154, 204]
    cy_center = h // 2 - 1
    for ch, cx in zip(chars, xs):
        bbox = mdraw.textbbox((0, 0), ch, font=font)
        cw = bbox[2] - bbox[0]
        ch_h = bbox[3] - bbox[1]
        tx = int(cx - cw / 2 - bbox[0])
        ty = int(cy_center - ch_h / 2 - bbox[1])
        # Bold double-stamp (+1px horizontal) so strokes stay super legible at distance
        mdraw.text((tx, ty), ch, fill=255, font=font)
        mdraw.text((tx + 1, ty), ch, fill=255, font=font)

    mpx = mask.load()
    # Apply carved drop shadow + metallic gold gradient + subtle highlight along upper stroke edge
    for y in range(2, h - 2):
        for x in range(2, w - 2):
            v = mpx[x, y]
            # Drop shadow 1-2px below/right
            if v < 110 and mpx[x - 1, y - 1] >= 120:
                apx[x, y] = (14, 9, 5)
                continue
            if v >= 105:
                # Quantize slightly for crisp HD-2D pixel feel while preserving stroke curves
                top_edge = (mpx[x, y - 1] < 105)
                bot_edge = (mpx[x, y + 1] < 105)
                # Warm vertical metallic gold gradient
                gy = clamp((y - 16) / 48.0)
                shimmer = (hash2(x, y, 257) - 0.5) * 0.08
                if top_edge:
                    r, g, b = 252, 224, 134
                elif bot_edge:
                    r, g, b = 186, 136, 46
                else:
                    r = int(clamp((0.97 - gy * 0.11 + shimmer)) * 255)
                    g = int(clamp((0.82 - gy * 0.16 + shimmer)) * 255)
                    b = int(clamp((0.39 - gy * 0.14 + shimmer * 0.6)) * 255)
                apx[x, y] = (r, g, b)
                # Warm golden emission so calligraphy stays crisp & readable even in eave shadow
                epx[x, y] = (
                    int(clamp(r / 255.0 * 0.92) * 255),
                    int(clamp(g / 255.0 * 0.86) * 255),
                    int(clamp(b / 255.0 * 0.72) * 255),
                )

    albedo.save(os.path.join(TEX_DIR, "plaque_cuihu_albedo.png"))
    emiss.save(os.path.join(TEX_DIR, "plaque_cuihu_emission.png"))


def main():
    os.makedirs(TEX_DIR, exist_ok=True)
    gen_stone("stone_block", (0.56, 0.57, 0.54), dark=False)
    gen_stone("stone_dark", (0.41, 0.43, 0.43), dark=True)
    gen_redwood()
    gen_wood_plank()
    gen_plaster()
    gen_roof_tile()
    gen_lattice_paper()
    gen_lantern_silk()
    gen_plaque_cuihu()
    print(f"[gen_textures] Generated all pixel PBR textures into {TEX_DIR}")


if __name__ == "__main__":
    main()
