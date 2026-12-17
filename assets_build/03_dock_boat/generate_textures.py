#!/usr/bin/env python3
"""Generate crisp HD-2D pixel-art PBR textures for 03_dock_boat assets.

All albedo/emission maps are crisp pixel-art sRGB PNGs; normal maps are tangent-space
XYZ (OpenGL +Y up) generated from pixel heightfields; roughness maps are grayscale Non-Color.
"""

import os
import numpy as np
from PIL import Image

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "textures")
os.makedirs(OUT_DIR, exist_ok=True)


def clamp_u8(arr):
    return np.clip(np.round(arr), 0, 255).astype(np.uint8)


def save_rgb(name, arr_u8):
    Image.fromarray(arr_u8, mode="RGB").save(os.path.join(OUT_DIR, name))


def save_gray(name, arr_u8):
    Image.fromarray(arr_u8, mode="L").save(os.path.join(OUT_DIR, name))


def height_to_normal(height_01, strength=2.6):
    """Convert 2D float heightmap [0..1] into OpenGL tangent-space normal RGB uint8."""
    # Wrap-friendly central differences
    gx = np.roll(height_01, -1, axis=1) - np.roll(height_01, 1, axis=1)
    gy = np.roll(height_01, -1, axis=0) - np.roll(height_01, 1, axis=0)
    # In image coords row increases downward (-Y in UV), so flip gy sign for +Y up
    nx = -gx * strength
    ny = gy * strength
    nz = np.ones_like(height_01)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
    nx /= norm
    ny /= norm
    nz /= norm
    rgb = np.stack([(nx * 0.5 + 0.5) * 255.0, (ny * 0.5 + 0.5) * 255.0, (nz * 0.5 + 0.5) * 255.0], axis=-1)
    return clamp_u8(rgb)


def pixel_hash(y, x, seed=0):
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def make_grid(h, w):
    yy, xx = np.mgrid[0:h, 0:w]
    return yy, xx


def gen_dock_plank():
    """128x128: 8 distinct horizontal plank strips (16px each) for UV band selection."""
    w, h = 128, 128
    yy, xx = make_grid(h, w)
    albedo = np.zeros((h, w, 3), dtype=np.float32)
    height = np.zeros((h, w), dtype=np.float32)
    rough = np.zeros((h, w), dtype=np.float32)

    # 8 subtle weathered cedar/oak plank base colors (warm sunlit golden-cedar matching reference)
    plank_palettes = [
        (164, 110, 65),
        (148, 96, 56),
        (174, 118, 70),
        (138, 89, 51),
        (168, 114, 67),
        (154, 102, 60),
        (178, 124, 75),
        (144, 94, 54),
    ]

    band_h = 16
    for y in range(h):
        band = y // band_h
        ly = y % band_h
        base = np.array(plank_palettes[band], dtype=np.float32)
        for x in range(w):
            # Longitudinal wood grain
            grain = np.sin((y * 0.85 + np.sin(x * 0.14 + band * 1.7) * 1.8) * 1.4) * 0.5 + 0.5
            n = pixel_hash(y, x, seed=10 + band)
            dither = (n - 0.5) * 14.0
            c = base + (grain - 0.5) * 18.0 + dither
            hv = 0.65 + grain * 0.14 + (n - 0.5) * 0.06
            rv = 0.78 - grain * 0.07 + (n - 0.5) * 0.06

            # Top bevel highlight & bottom dark seam
            if ly == 0 or ly == band_h - 1:
                c *= 0.52
                hv = 0.18
                rv = 0.94
            elif ly == 1:
                c *= 1.12
                hv = 0.82
                rv = 0.70
            elif ly == band_h - 2:
                c *= 0.82
                hv = 0.45

            # Staggered vertical plank end joint + nail dots
            joint_x = (band * 37 + 20) % w
            if x == joint_x or x == (joint_x + 1) % w:
                c *= 0.55
                hv = 0.22
                rv = 0.92
            for nx_off in (-4, 4):
                nx_pos = (joint_x + nx_off) % w
                if x == nx_pos and ly in (4, 11):
                    c = np.array([46, 32, 24], dtype=np.float32)
                    hv = 0.35
                    rv = 0.55

            # Occasional small wood knot
            kx = (band * 53 + 64) % w
            ky = 7 + (band % 3) - 1
            dist2 = (x - kx) ** 2 * 0.35 + (ly - ky) ** 2
            if dist2 < 4.5:
                c *= 0.76
                hv *= 0.85

            albedo[y, x] = c
            height[y, x] = hv
            rough[y, x] = rv

    save_rgb("dock_plank_albedo.png", clamp_u8(albedo))
    save_rgb("dock_plank_normal.png", height_to_normal(height, strength=2.4))
    save_gray("dock_plank_roughness.png", clamp_u8(rough * 255.0))


def gen_dock_piling_dark():
    """128x128: Vertical piling texture (row 0 = top Z=+0.75, row 127 = bottom Z=-1.10).
    PIL row 0 corresponds to UV V=1.0 (top), row 127 corresponds to UV V=0.0 (bottom).
    Includes dark oiled timber above waterline, mossy green-brown waterline band, and wet dark base.
    """
    w, h = 128, 128
    albedo = np.zeros((h, w, 3), dtype=np.float32)
    height = np.zeros((h, w), dtype=np.float32)
    rough = np.zeros((h, w), dtype=np.float32)

    dry_wood = np.array([86.0, 54.0, 33.0])
    moss_green = np.array([58.0, 78.0, 36.0])
    wet_wood = np.array([36.0, 26.0, 18.0])

    for y in range(h):
        # v=1.0 at top (y=0), v=0.0 at bottom (y=127)
        v = 1.0 - y / float(h - 1)
        for x in range(w):
            # Vertical bark/grain striations
            col_wave = np.sin(x * 0.45 + np.sin(y * 0.09) * 1.4) * 0.5 + 0.5
            n = pixel_hash(y, x, seed=21)
            grain = (col_wave - 0.5) * 20.0 + (n - 0.5) * 14.0

            # Mossy waterline transition around v in [0.42, 0.70] (approx Z in [-0.32, +0.20])
            moss_wobble = np.sin(x * 0.25) * 0.04 + (pixel_hash(y // 2, x // 2, seed=22) - 0.5) * 0.06
            v_adj = v + moss_wobble

            if v_adj >= 0.70:
                c = dry_wood + grain
                rv = 0.80 + (n - 0.5) * 0.08
                hv = 0.58 + col_wave * 0.22
            elif v_adj >= 0.44:
                # Blend dry -> moss -> wet
                t = (0.70 - v_adj) / 0.26  # 0 at top of moss, 1 at bottom
                moss_amt = np.sin(t * np.pi) * (0.65 + 0.35 * pixel_hash(y, x, seed=23))
                base = dry_wood * (1.0 - t * 0.65) + wet_wood * (t * 0.65)
                c = base * (1.0 - moss_amt) + (moss_green + (n - 0.5) * 22.0) * moss_amt + grain * 0.5
                rv = 0.52 + (1.0 - t) * 0.22
                hv = 0.52 + col_wave * 0.25 + moss_amt * 0.12
            else:
                c = wet_wood + grain * 0.45
                rv = 0.35 + (n - 0.5) * 0.08
                hv = 0.50 + col_wave * 0.18

            # Subtle horizontal timber check rings
            if y % 32 == 0 and v > 0.72:
                c *= 0.86
                hv *= 0.85

            albedo[y, x] = c
            height[y, x] = hv
            rough[y, x] = rv

    save_rgb("dock_piling_dark_albedo.png", clamp_u8(albedo))
    save_rgb("dock_piling_dark_normal.png", height_to_normal(height, strength=2.3))
    save_gray("dock_piling_dark_roughness.png", clamp_u8(rough * 255.0))


def gen_redwood_rail():
    """64x64: Warm dark mahogany/redwood matching teahouse columns & rails."""
    w, h = 64, 64
    albedo = np.zeros((h, w, 3), dtype=np.float32)
    height = np.zeros((h, w), dtype=np.float32)
    rough = np.zeros((h, w), dtype=np.float32)

    base = np.array([112.0, 44.0, 26.0])
    for y in range(h):
        for x in range(w):
            grain = np.sin(x * 0.42 + np.sin(y * 0.15) * 1.6) * 0.5 + 0.5
            n = pixel_hash(y, x, seed=31)
            c = base + (grain - 0.5) * 20.0 + (n - 0.5) * 10.0
            # Subtle lacquer edge sheen
            if x in (0, w - 1) or y in (0, h - 1):
                c *= 0.86
            albedo[y, x] = c
            height[y, x] = 0.55 + grain * 0.18 + (n - 0.5) * 0.05
            rough[y, x] = 0.56 - grain * 0.06 + (n - 0.5) * 0.05

    save_rgb("redwood_rail_albedo.png", clamp_u8(albedo))
    save_rgb("redwood_rail_normal.png", height_to_normal(height, strength=1.8))
    save_gray("redwood_rail_roughness.png", clamp_u8(rough * 255.0))


def gen_lantern_core():
    """64x64: Warm glowing oiled mulberry-paper lantern core + emission map."""
    w, h = 64, 64
    albedo = np.zeros((h, w, 3), dtype=np.float32)
    emis = np.zeros((h, w, 3), dtype=np.float32)

    for y in range(h):
        fy = (y / float(h - 1)) * 2.0 - 1.0
        for x in range(w):
            fx = (x / float(w - 1)) * 2.0 - 1.0
            r = np.sqrt(fx * fx * 0.75 + fy * fy * 0.65)
            glow = np.clip(1.18 - r * 0.58, 0.32, 1.0)
            n = pixel_hash(y, x, seed=41)
            # Subtle warm paper fiber texture
            fiber = (n - 0.5) * 0.08
            g = np.clip(glow + fiber, 0.25, 1.0)

            # Warm candle-amber center -> deep saffron edge
            col_center = np.array([255.0, 212.0, 118.0])
            col_edge = np.array([235.0, 118.0, 32.0])
            c = col_edge * (1.0 - g) + col_center * g
            albedo[y, x] = c
            emis[y, x] = c * (0.65 + 0.55 * g)

    save_rgb("lantern_core_albedo.png", clamp_u8(albedo))
    save_rgb("lantern_core_emission.png", clamp_u8(emis))


def gen_boat_wood():
    """128x128: Horizontal UV bands for sampan hull, waterline, gunwales, and oar/thwarts.
    PIL y=0..127 maps to V=1.0..0.0:
      - V in [0.00, 0.26] (y=95..127): dark wet waterline hull strakes
      - V in [0.26, 0.68] (y=41..94):  warm weathered golden-brown hull planks
      - V in [0.68, 0.85] (y=19..40):  dark oiled gunwale & ribs
      - V in [0.85, 1.00] (y=0..18):   lighter cedar thwart & oar wood
    """
    w, h = 128, 128
    albedo = np.zeros((h, w, 3), dtype=np.float32)
    height = np.zeros((h, w), dtype=np.float32)
    rough = np.zeros((h, w), dtype=np.float32)

    for y in range(h):
        v = 1.0 - y / float(h - 1)
        for x in range(w):
            grain = np.sin(y * 0.9 + np.sin(x * 0.16) * 1.5) * 0.5 + 0.5
            n = pixel_hash(y, x, seed=51)
            dither = (n - 0.5) * 12.0

            if v < 0.26:
                # Wet dark waterline hull with subtle algae tint near v=0.14..0.24
                wet_base = np.array([56.0, 42.0, 28.0])
                moss = np.array([52.0, 68.0, 34.0])
                moss_f = 0.35 if (0.13 < v < 0.23 and pixel_hash(y, x, seed=52) > 0.45) else 0.0
                c = wet_base * (1.0 - moss_f) + moss * moss_f + (grain - 0.5) * 12.0 + dither * 0.7
                rv = 0.38 + (n - 0.5) * 0.06
                hv = 0.55 + grain * 0.15
                if y % 8 == 0:
                    c *= 0.65
                    hv = 0.25
            elif v < 0.68:
                # Hull strakes (6 strake lines)
                strake_y = (y - 41) % 9
                base = np.array([138.0, 89.0, 49.0])
                if ((y - 41) // 9) % 2 == 1:
                    base = np.array([128.0, 81.0, 44.0])
                c = base + (grain - 0.5) * 18.0 + dither
                hv = 0.64 + grain * 0.14
                rv = 0.72 - grain * 0.06 + (n - 0.5) * 0.05
                if strake_y == 0:
                    c *= 0.56
                    hv = 0.20
                    rv = 0.90
                elif strake_y == 1:
                    c *= 1.10
                    hv = 0.80
            elif v < 0.85:
                # Dark gunwale & ribs
                base = np.array([82.0, 50.0, 29.0])
                c = base + (grain - 0.5) * 15.0 + dither * 0.8
                hv = 0.58 + grain * 0.16
                rv = 0.68 + (n - 0.5) * 0.06
            else:
                # Thwarts & oar
                base = np.array([162.0, 114.0, 68.0])
                c = base + (grain - 0.5) * 16.0 + dither * 0.8
                hv = 0.66 + grain * 0.14
                rv = 0.66 + (n - 0.5) * 0.06

            albedo[y, x] = c
            height[y, x] = hv
            rough[y, x] = rv

    save_rgb("boat_wood_albedo.png", clamp_u8(albedo))
    save_rgb("boat_wood_normal.png", height_to_normal(height, strength=2.2))
    save_gray("boat_wood_roughness.png", clamp_u8(rough * 255.0))


def gen_rope_hemp():
    """64x64: Twisted golden-tan hemp rope."""
    w, h = 64, 64
    albedo = np.zeros((h, w, 3), dtype=np.float32)
    height = np.zeros((h, w), dtype=np.float32)
    rough = np.zeros((h, w), dtype=np.float32)

    base = np.array([178.0, 144.0, 92.0])
    for y in range(h):
        for x in range(w):
            twist = np.sin((x + y * 1.5) * 0.78) * 0.5 + 0.5
            strand = np.sin((y - x * 0.2) * 1.2) * 0.5 + 0.5
            n = pixel_hash(y, x, seed=61)
            ridge = twist * 0.75 + strand * 0.25
            c = base * (0.68 + 0.42 * ridge) + (n - 0.5) * 16.0
            albedo[y, x] = c
            height[y, x] = 0.35 + ridge * 0.55 + (n - 0.5) * 0.06
            rough[y, x] = 0.90 - ridge * 0.08

    save_rgb("rope_hemp_albedo.png", clamp_u8(albedo))
    save_rgb("rope_hemp_normal.png", height_to_normal(height, strength=2.8))
    save_gray("rope_hemp_roughness.png", clamp_u8(rough * 255.0))


def gen_crate_wood():
    """64x64: Two-band crate atlas (top half: warm inner planks; bottom half: darker edge battens + nails)."""
    w, h = 64, 64
    albedo = np.zeros((h, w, 3), dtype=np.float32)
    height = np.zeros((h, w), dtype=np.float32)
    rough = np.zeros((h, w), dtype=np.float32)

    for y in range(h):
        v = 1.0 - y / float(h - 1)
        for x in range(w):
            grain = np.sin(y * 0.9 + np.sin(x * 0.22) * 1.4) * 0.5 + 0.5
            n = pixel_hash(y, x, seed=71)
            if v >= 0.45:
                # Inner crate planks (3 horizontal slats)
                slat_y = y % 12
                base = np.array([176.0, 126.0, 74.0])
                if (y // 12) % 2 == 1:
                    base = np.array([160.0, 112.0, 64.0])
                c = base + (grain - 0.5) * 18.0 + (n - 0.5) * 12.0
                hv = 0.64 + grain * 0.14
                rv = 0.78 + (n - 0.5) * 0.06
                if slat_y == 0 or slat_y == 11:
                    c *= 0.54
                    hv = 0.20
                    rv = 0.92
            else:
                # Darker corner battens & frame + iron nail dots
                base = np.array([108.0, 72.0, 42.0])
                c = base + (grain - 0.5) * 14.0 + (n - 0.5) * 10.0
                hv = 0.68 + grain * 0.12
                rv = 0.74 + (n - 0.5) * 0.05
                if x in (8, 55) and y in (42, 54):
                    c = np.array([48.0, 46.0, 48.0])
                    hv = 0.88
                    rv = 0.45

            albedo[y, x] = c
            height[y, x] = hv
            rough[y, x] = rv

    save_rgb("crate_wood_albedo.png", clamp_u8(albedo))
    save_rgb("crate_wood_normal.png", height_to_normal(height, strength=2.4))
    save_gray("crate_wood_roughness.png", clamp_u8(rough * 255.0))


def gen_barrel_textures():
    """128x128 oak barrel staves & lid + 64x64 forged iron hoop."""
    w, h = 128, 128
    albedo = np.zeros((h, w, 3), dtype=np.float32)
    height = np.zeros((h, w), dtype=np.float32)
    rough = np.zeros((h, w), dtype=np.float32)

    for y in range(h):
        v = 1.0 - y / float(h - 1)
        for x in range(w):
            n = pixel_hash(y, x, seed=81)
            # Vertical barrel staves (8px wide each -> 16 staves across U)
            stave_idx = x // 8
            sx = x % 8
            grain = np.sin(x * 0.75 + np.sin(y * 0.12 + stave_idx) * 1.4) * 0.5 + 0.5
            base = np.array([134.0, 86.0, 48.0])
            if stave_idx % 3 == 1:
                base = np.array([122.0, 77.0, 43.0])
            elif stave_idx % 3 == 2:
                base = np.array([144.0, 94.0, 53.0])

            # Slight aged wine/moisture darkening near top & bottom ends
            end_dark = 1.0 - 0.18 * np.exp(-((v - 0.12) ** 2) / 0.015) - 0.12 * np.exp(-((v - 0.90) ** 2) / 0.015)
            c = (base + (grain - 0.5) * 16.0 + (n - 0.5) * 10.0) * end_dark
            hv = 0.65 + grain * 0.14
            rv = 0.76 + (n - 0.5) * 0.06

            if sx == 0:
                c *= 0.50
                hv = 0.16
                rv = 0.92
            elif sx == 1:
                c *= 1.08
                hv = 0.80

            albedo[y, x] = c
            height[y, x] = hv
            rough[y, x] = rv

    save_rgb("barrel_oak_albedo.png", clamp_u8(albedo))
    save_rgb("barrel_oak_normal.png", height_to_normal(height, strength=2.4))
    save_gray("barrel_oak_roughness.png", clamp_u8(rough * 255.0))

    # Forged iron hoop 64x32
    hw, hh = 64, 32
    i_alb = np.zeros((hh, hw, 3), dtype=np.float32)
    i_h = np.zeros((hh, hw), dtype=np.float32)
    i_r = np.zeros((hh, hw), dtype=np.float32)
    for y in range(hh):
        for x in range(hw):
            n = pixel_hash(y, x, seed=82)
            base = np.array([58.0, 58.0, 62.0])
            # Subtle warm rust flecks
            if n > 0.82:
                base = np.array([76.0, 54.0, 44.0])
            c = base + (n - 0.5) * 14.0
            hv = 0.55 + (n - 0.5) * 0.10
            rv = 0.44 + (n - 0.5) * 0.12
            if y in (0, hh - 1):
                c *= 0.65
                hv = 0.30
            # Raised iron rivets every 16px
            rx = x % 16
            if (rx - 8) ** 2 + (y - hh // 2) ** 2 <= 4:
                c *= 1.25
                hv = 0.92
                rv = 0.34
            i_alb[y, x] = c
            i_h[y, x] = hv
            i_r[y, x] = rv

    save_rgb("iron_hoop_albedo.png", clamp_u8(i_alb))
    save_rgb("iron_hoop_normal.png", height_to_normal(i_h, strength=2.2))
    save_gray("iron_hoop_roughness.png", clamp_u8(i_r * 255.0))


def gen_fence_wood():
    """64x64: Rustic split-rail fence timber with subtle mossy base at V < 0.18."""
    w, h = 64, 64
    albedo = np.zeros((h, w, 3), dtype=np.float32)
    height = np.zeros((h, w), dtype=np.float32)
    rough = np.zeros((h, w), dtype=np.float32)

    base = np.array([116.0, 84.0, 56.0])
    moss = np.array([68.0, 86.0, 44.0])
    for y in range(h):
        v = 1.0 - y / float(h - 1)
        for x in range(w):
            grain = np.sin(x * 0.55 + np.sin(y * 0.18) * 1.6) * 0.5 + 0.5
            n = pixel_hash(y, x, seed=91)
            c = base + (grain - 0.5) * 22.0 + (n - 0.5) * 14.0
            if v < 0.20 and pixel_hash(y, x, seed=92) > 0.35:
                t = (0.20 - v) / 0.20
                c = c * (1.0 - t * 0.65) + moss * (t * 0.65)
            albedo[y, x] = c
            height[y, x] = 0.52 + grain * 0.28 + (n - 0.5) * 0.08
            rough[y, x] = 0.84 - grain * 0.06 + (n - 0.5) * 0.06

    save_rgb("fence_wood_albedo.png", clamp_u8(albedo))
    save_rgb("fence_wood_normal.png", height_to_normal(height, strength=2.6))
    save_gray("fence_wood_roughness.png", clamp_u8(rough * 255.0))


if __name__ == "__main__":
    gen_dock_plank()
    gen_dock_piling_dark()
    gen_redwood_rail()
    gen_lantern_core()
    gen_boat_wood()
    gen_rope_hemp()
    gen_crate_wood()
    gen_barrel_textures()
    gen_fence_wood()
    print(f"Generated textures in {OUT_DIR}: {len(os.listdir(OUT_DIR))} files")
