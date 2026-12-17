#!/usr/bin/env python3
"""
Generate commercial HD-2D plaque_cuihu.png (256x80):
Carved dark-mahogany & gilded-trim wooden signboard with razor-sharp gold calligraphy '翠湖小筑'.
"""

from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT_PATH = Path("/Users/kaihe/projects/2dhd/assets_build/exports/textures/plaque_cuihu.png")
TEST_CANDIDATES_PATH = Path("/Users/kaihe/projects/2dhd/assets_build/05_sprites_tex/plaque_candidates.png")

FONT_CANDIDATES = [
    ("WeibeiSC-Bold", "/System/Library/AssetsV2/com_apple_MobileAsset_Font8/04cf228b25a7ceefda732ebbb9d1a42c0e095528.asset/AssetData/WeibeiSC-Bold.otf", 0),
    ("Kaiti-Bold", "/System/Library/AssetsV2/com_apple_MobileAsset_Font8/88d6cc32a907955efa1d014207889413890573be.asset/AssetData/Kaiti.ttc", 2),
    ("Baoli", "/System/Library/AssetsV2/com_apple_MobileAsset_Font8/70875a1270987c17cfd6f40cd3d755ec04d03b33.asset/AssetData/Baoli.ttc", 0),
    ("Xingkai", "/System/Library/AssetsV2/com_apple_MobileAsset_Font8/13b8ce423f920875b28b551f9406bf1014e0a656.asset/AssetData/Xingkai.ttc", 0),
]


def draw_plaque(font_path: str, font_idx: int, font_size: int = 44) -> Image.Image:
    w, h = 256, 80
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    arr[:, :, 3] = 255

    # 1. Outer dark carved mahogany frame (x=0..255, y=0..79)
    # Base wood tone
    arr[:, :] = (56, 32, 20, 255)
    # Subtle wood grain on outer border
    rng = np.random.default_rng(42)
    grain = rng.integers(-5, 6, size=(h, w))
    for y in range(h):
        row_shift = int(2 * np.sin(y * 0.4))
        for x in range(w):
            v = grain[y, (x + row_shift) % w]
            arr[y, x, 0] = np.clip(56 + v, 0, 255)
            arr[y, x, 1] = np.clip(32 + v // 2, 0, 255)
            arr[y, x, 2] = np.clip(20 + v // 3, 0, 255)

    # Outer 3D carved bevel molding
    # Top & Left sunlit edge
    arr[0, :] = (108, 68, 42, 255)
    arr[1, 1:-1] = (88, 52, 32, 255)
    arr[:, 0] = (104, 64, 40, 255)
    arr[1:-1, 1] = (84, 50, 30, 255)
    # Bottom & Right deep shadow edge
    arr[-1, :] = (24, 12, 8, 255)
    arr[-2, 1:-1] = (34, 18, 12, 255)
    arr[:, -1] = (24, 12, 8, 255)
    arr[1:-1, -2] = (34, 18, 12, 255)

    # Recessed dark channel around gold trim (frame thickness = 8px)
    arr[6:h - 6, 6:w - 6] = (28, 16, 10, 255)
    # Inner carved gold fillet (2px wide at margin 7..8)
    GOLD_H = (244, 206, 104, 255)
    GOLD_M = (196, 148, 56, 255)
    GOLD_D = (128, 88, 28, 255)
    arr[7, 7:w - 7] = GOLD_H
    arr[7:h - 7, 7] = GOLD_H
    arr[8, 8:w - 8] = GOLD_M
    arr[8:h - 8, 8] = GOLD_M
    arr[h - 8, 7:w - 7] = GOLD_D
    arr[7:h - 7, w - 8] = GOLD_D
    arr[h - 9, 8:w - 8] = GOLD_M
    arr[8:h - 8, w - 9] = GOLD_M

    # Inner dark-lacquer ebony signboard panel (margin 11..w-11, 11..h-11)
    arr[10, 10:w - 10] = (14, 9, 7, 255)
    arr[h - 11, 10:w - 10] = (44, 28, 18, 255)
    for y in range(11, h - 11):
        # Subtle dark lacquer vertical gradient + faint horizontal grain
        t = (y - 11) / max(1, (h - 22))
        base_r = int(20 + 8 * np.sin(t * np.pi))
        base_g = int(14 + 5 * np.sin(t * np.pi))
        base_b = int(11 + 4 * np.sin(t * np.pi))
        for x in range(11, w - 11):
            g = int(rng.integers(-2, 3)) if (x + y * 3) % 7 == 0 else 0
            arr[y, x] = (
                np.clip(base_r + g, 8, 40),
                np.clip(base_g + g, 6, 30),
                np.clip(base_b + g, 5, 24),
                255,
            )

    # Traditional corner carved gold brackets (回纹/角花) on the 4 inner corners
    for cx0, cy0, sx, sy in ((11, 11, 1, 1), (w - 12, 11, -1, 1), (11, h - 12, 1, -1), (w - 12, h - 12, -1, -1)):
        pts = [
            (0, 0), (1, 0), (2, 0), (3, 0), (4, 0), (5, 0), (6, 0),
            (0, 1), (0, 2), (0, 3), (0, 4), (0, 5), (0, 6),
            (2, 2), (3, 2), (4, 2), (2, 3), (2, 4),
            (4, 3), (3, 4),
        ]
        for dx, dy in pts:
            col = GOLD_H if (dx + dy) <= 4 else GOLD_M
            arr[cy0 + sy * dy, cx0 + sx * dx] = col

    # Traditional carved bead molding dots along top and bottom wood frame
    for bx in range(18, w - 18, 12):
        for by in (3, h - 4):
            arr[by, bx - 1:bx + 2] = (86, 52, 30, 255)
            arr[by, bx] = (122, 78, 44, 255)
    # Side vertical brass stud accents on outer wood frame
    for bx in (4, w - 5):
        for by in (16, 40, h - 17):
            arr[by - 1:by + 2, bx - 1:bx + 2] = GOLD_D
            arr[by, bx] = GOLD_H

    # 2. Render crisp gold calligraphy '翠湖小筑'
    font = ImageFont.truetype(font_path, font_size, index=font_idx)
    chars = ["翠", "湖", "小", "筑"]
    mask_full = Image.new("L", (w, h), 0)
    mdraw = ImageDraw.Draw(mask_full)

    centers_x = [50, 102, 154, 206]
    center_y = 40
    for ch, cx in zip(chars, centers_x):
        f_ch = font if ch != "小" else ImageFont.truetype(font_path, font_size + 3, index=font_idx)
        bbox = mdraw.textbbox((0, 0), ch, font=f_ch)
        tw = bbox[2] - bbox[0]
        th = bbox[3] - bbox[1]
        tx = cx - tw // 2 - bbox[0]
        ty = center_y - th // 2 - bbox[1]
        mdraw.text((tx, ty), ch, fill=255, font=f_ch)

    m = np.array(mask_full, dtype=np.float32) / 255.0
    # Crisp pixel-art quantization threshold (plump legible strokes at 1280x720)
    solid = m >= 0.34
    # Slightly thicker carved shadow under-layer (+1px right, +2px down)
    shadow = np.zeros_like(solid)
    shadow[2:, 1:] |= solid[:-2, :-1]
    shadow[1:, 1:] |= solid[:-1, :-1]
    shadow &= ~solid

    # Embossed highlight on top-left interior edge of gold strokes
    interior_top = solid.copy()
    interior_top[1:, :] &= ~solid[:-1, :]
    interior_bot = solid.copy()
    interior_bot[:-1, :] &= ~solid[1:, :]

    # Paint carved dark-bronze shadow
    arr[shadow] = (64, 40, 12, 255)

    # Paint rich metallic gold gradient across glyph height
    ys, xs = np.where(solid)
    for y, x in zip(ys, xs):
        # Vertical metallic sheen
        gt = np.clip((y - 18) / 44.0, 0.0, 1.0)
        if interior_top[y, x]:
            arr[y, x] = (255, 240, 168, 255)
        elif interior_bot[y, x]:
            arr[y, x] = (188, 134, 40, 255)
        else:
            r = int(252 - gt * 34)
            g = int(218 - gt * 46)
            b = int(102 - gt * 36)
            arr[y, x] = (r, g, b, 255)

    return Image.fromarray(arr, "RGBA")


def build():
    # Generate comparison sheet of font candidates so we visually verify the best calligraphy
    panels = []
    chosen_img = None
    for name, fpath, idx in FONT_CANDIDATES:
        if not Path(fpath).exists():
            continue
        im = draw_plaque(fpath, idx, font_size=44 if "Weibei" in name or "Baoli" in name else 46)
        panels.append((name, im))
        if name == "WeibeiSC-Bold":
            chosen_img = im

    # Save candidate sheet at 2x scale
    comp = Image.new("RGB", (256 * 2 + 20, len(panels) * (80 * 2 + 24) + 10), (30, 32, 36))
    draw = ImageDraw.Draw(comp)
    for i, (name, im) in enumerate(panels):
        y0 = 10 + i * (160 + 24)
        draw.text((10, y0), name, fill=(230, 230, 230))
        comp.paste(im.resize((512, 160), Image.Resampling.NEAREST).convert("RGB"), (10, y0 + 16))
    TEST_CANDIDATES_PATH.parent.mkdir(parents=True, exist_ok=True)
    comp.save(TEST_CANDIDATES_PATH, "PNG")

    if chosen_img is None:
        chosen_img = panels[0][1]
    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    chosen_img.save(OUT_PATH, "PNG")
    print(f"Saved {OUT_PATH} ({chosen_img.size}) and {TEST_CANDIDATES_PATH}")


if __name__ == "__main__":
    build()
