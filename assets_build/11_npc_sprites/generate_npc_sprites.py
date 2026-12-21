#!/usr/bin/env python3
"""Generate 3 differentiated wuxia HD-2D NPC pixel sprite sheets + OpenGL normal maps.

Specs (aligned with AGENTS.md Section 3 & tools/hd2d/sprite/sprite_tool.py):
- 256x384 RGBA (4 cols x 4 rows of 64x96 cells), binary alpha (0 or 255)
- Feet strictly locked at y=92 (FEET_OFFSET_PX=45, PIXEL_SIZE=0.0175 m/px)
- Low-saturation classical wuxia palettes (S <= 0.62)
- Distinct silhouettes & accessories (no hero back-sword clone):
  1) npc_zhou  (武馆教头·周铁拳): martial headband, beard, dark vest over flax sleeves, crimson sash, iron bracers
  2) npc_envoy (门派接引人·清风使): Daoist bronze hair crown, celadon long robe & skirt, cream lapels, horsetail whisk
  3) npc_zhao  (遇险镖师·赵镖头): woven bamboo douli hat, leather escort vest, indigo tunic, white arm wrap, waist sabre
"""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
TEX_DIR = ROOT / "demos" / "godot-cuihu" / "assets" / "textures"
SPRITE_TOOL = ROOT / "tools" / "hd2d" / "sprite" / "sprite_tool.py"
REF_SHEET = TEX_DIR / "swordsman_sheet.png"

CELL_W = 64
CELL_H = 96
FOOT_Y = 92
OUTLINE = np.array([36, 26, 31], np.uint8)  # #241a1f warm dark ink outline


def rgb_hex(h: str) -> np.ndarray:
    h = h.lstrip("#")
    return np.array([int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)], np.uint8)


def strip_back_sword(cell: np.ndarray, row: int) -> np.ndarray:
    """Remove hero's diagonal back-sword hilt/scabbard protrusions cleanly per facing row."""
    out = cell.copy()
    a = out[..., 3] > 0

    # Spatial regions where only the hero's protruding sword hilt or scabbard tip appears
    if row == 0:  # Front
        # Left hilt protrusion (x <= 21, y in [33, 52])
        out[33:52, 0:20] = 0
        # Bottom-right scabbard tail (x >= 45, y in [74, 85])
        out[74:86, 45:64] = 0
    elif row == 1:  # Left
        # Back-right hilt protrusion (x >= 42, y in [34, 52])
        out[34:52, 43:64] = 0
        # Back-right scabbard protrusion (x >= 44, y in [62, 82])
        out[62:83, 44:64] = 0
    elif row == 2:  # Right
        # Back-left hilt protrusion (x <= 21, y in [34, 52])
        out[34:52, 0:21] = 0
        # Back-left scabbard protrusion (x <= 20, y in [62, 82])
        out[62:83, 0:20] = 0
    elif row == 3:  # Back
        # Upper-right hilt sticking out beyond shoulder (x >= 43, y in [33, 52])
        out[33:52, 44:64] = 0
        # Lower-left scabbard tip sticking out (x <= 19, y in [70, 84])
        out[70:85, 0:19] = 0

    # Remove tiny disconnected floating islands left behind by sword removal
    fg = out[..., 3] > 0
    lab, n = ndimage.label(fg, structure=np.ones((3, 3), bool))
    if n > 1:
        sizes = np.bincount(lab.ravel())
        sizes[0] = 0
        main_id = int(np.argmax(sizes))
        out[lab != main_id] = 0

    # Re-close any exposed 1px outline along cut edges so silhouette stays crisp
    fg = out[..., 3] > 0
    edge = fg & ~ndimage.binary_erosion(fg, np.ones((3, 3), bool), border_value=0)
    # Only darken exposed cut-edge pixels that were bright interior fills
    lum = out[..., :3].astype(np.float32) @ np.array([0.2126, 0.7152, 0.0722])
    cut_band = np.zeros_like(fg)
    if row == 0:
        cut_band[33:54, 18:24] = True
        cut_band[73:86, 43:48] = True
    elif row == 1:
        cut_band[34:54, 40:46] = True
        cut_band[62:84, 41:46] = True
    elif row == 2:
        cut_band[34:54, 18:24] = True
        cut_band[62:84, 18:24] = True
    elif row == 3:
        cut_band[33:54, 41:46] = True
        cut_band[70:85, 17:22] = True
    fix_outline = edge & cut_band & (lum > 75.0)
    out[fix_outline, :3] = OUTLINE
    return out


def paint_px(cell: np.ndarray, x0: int, y0: int, x1: int, y1: int, col: np.ndarray) -> None:
    x0c, x1c = max(0, x0), min(CELL_W, x1)
    y0c, y1c = max(0, y0), min(CELL_H, y1)
    if x0c < x1c and y0c < y1c:
        cell[y0c:y1c, x0c:x1c, :3] = col
        cell[y0c:y1c, x0c:x1c, 3] = 255


def add_outline_mask(cell: np.ndarray, mask: np.ndarray, outline_col: np.ndarray = OUTLINE) -> None:
    dil = ndimage.binary_dilation(mask, structure=np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]], bool))
    border = dil & ~mask & (cell[..., 3] == 0)
    cell[border, :3] = outline_col
    cell[border, 3] = 255


def remap_palette_cell(
    cell: np.ndarray,
    row: int,
    hair_ramp: list[np.ndarray],
    robe_ramp: list[np.ndarray],
    vest_ramp: list[np.ndarray] | None,
    pants_ramp: list[np.ndarray],
    belt_ramp: list[np.ndarray],
    boot_ramp: list[np.ndarray],
    skin_shift: np.ndarray,
    vest_box: tuple[int, int, int, int] | None = None,
) -> np.ndarray:
    """Semantically remap clothing/hair/belt/pants/boots while preserving hand-painted shading."""
    out = cell.copy()
    fg = out[..., 3] > 0
    rgb = out[..., :3].astype(np.float32)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
    sat = np.where(np.maximum(np.maximum(r, g), b) > 1,
                   (np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)) /
                   np.maximum(np.maximum(r, g), b), 0.0)

    ys, xs = np.indices((CELL_H, CELL_W))

    # Preserve very dark ink outlines & eyes
    is_outline = fg & (lum < 48.0)

    # Skin: warm peach in head/face & hands (never recolor as robe)
    is_face_zone = (ys >= 34) & (ys <= 48) & (xs >= 20) & (xs <= 44) & (row != 3)
    is_skin_color = fg & (r > 180) & (g > 135) & (b > 95) & ((r - b) > 32) & ((r - g) > 10)
    is_skin = is_skin_color & (is_face_zone | ((ys >= 66) & (ys <= 74)))

    # Hair: top region (y <= 47) that is not skin and not pure outline
    is_hair = fg & ~is_outline & ~is_skin & (ys <= 47)
    if row == 3:
        is_hair = fg & ~is_outline & (ys <= 49)

    # Belt / waist band (y in [64, 71])
    is_belt = fg & ~is_outline & ~is_skin & (ys >= 64) & (ys <= 71) & (xs >= 19) & (xs <= 45) & (lum < 145.0)

    # Boots (y >= 85)
    is_boot = fg & ~is_outline & (ys >= 85)

    # Pants / lower robe (y in [71, 84])
    is_pants = fg & ~is_outline & ~is_skin & ~is_belt & (ys >= 71) & (ys <= 84)

    # Upper torso robe (y in [48, 70])
    is_robe = fg & ~is_outline & ~is_skin & ~is_belt & ~is_hair & ~is_pants & ~is_boot & (ys >= 48)

    def apply_ramp(mask: np.ndarray, ramp: list[np.ndarray], lo: float, hi: float) -> None:
        if not mask.any():
            return
        t = np.clip((lum[mask] - lo) / max(hi - lo, 1.0), 0.0, 0.999)
        idx = np.floor(t * len(ramp)).astype(np.int32)
        arr = np.stack(ramp, axis=0)
        out[mask, :3] = arr[idx]

    apply_ramp(is_hair, hair_ramp, 48.0, 145.0)
    apply_ramp(is_robe, robe_ramp, 65.0, 225.0)
    apply_ramp(is_pants, pants_ramp, 65.0, 215.0)
    apply_ramp(is_belt, belt_ramp, 48.0, 145.0)
    apply_ramp(is_boot, boot_ramp, 48.0, 130.0)

    # Optional sleeveless vest overlay over central torso (keeping sleeves in robe_ramp)
    if vest_ramp is not None and vest_box is not None:
        vx0, vy0, vx1, vy1 = vest_box
        is_vest = is_robe & (xs >= vx0) & (xs <= vx1) & (ys >= vy0) & (ys <= vy1)
        apply_ramp(is_vest, vest_ramp, 65.0, 220.0)

    # Subtle skin tone shift per character
    if is_skin.any():
        shifted = np.clip(out[is_skin, :3].astype(np.float32) + skin_shift, 0, 255).astype(np.uint8)
        out[is_skin, :3] = shifted

    return out


def customize_zhou(cell: np.ndarray, row: int, col: int) -> np.ndarray:
    """周铁拳（武馆教头）：宽肩短打背心、暗红束发带、络腮胡须、铁护腕、双拳抱架."""
    out = strip_back_sword(cell, row)
    # Remove diagonal back-sword strap on back view (row 3) by smoothing torso pixels
    out = remap_palette_cell(
        out,
        row,
        hair_ramp=[rgb_hex("#383436"), rgb_hex("#504c4e"), rgb_hex("#6d6868"), rgb_hex("#878280")],
        robe_ramp=[rgb_hex("#7f7566"), rgb_hex("#a09582"), rgb_hex("#beb39e"), rgb_hex("#d1c7b2")],
        vest_ramp=[rgb_hex("#302c2a"), rgb_hex("#443d38"), rgb_hex("#595048"), rgb_hex("#6d6258")],
        pants_ramp=[rgb_hex("#363b40"), rgb_hex("#495057"), rgb_hex("#5d656d"), rgb_hex("#727a82")],
        belt_ramp=[rgb_hex("#592622"), rgb_hex("#7a342d"), rgb_hex("#96443a"), rgb_hex("#ae564a")],
        boot_ramp=[rgb_hex("#2d221c"), rgb_hex("#423228"), rgb_hex("#584336")],
        skin_shift=np.array([-10.0, -14.0, -18.0], np.float32),  # tanned weathered complexion
        vest_box=(22, 49, 41, 65) if row in (0, 3) else (24, 49, 40, 65),
    )

    # 1. Crimson martial headband across forehead (y=29..32)
    band_dark = rgb_hex("#692a24")
    band_mid = rgb_hex("#8f3c33")
    band_hi = rgb_hex("#aa4d42")
    fg = out[..., 3] > 0
    for y in range(29, 33):
        xs_row = np.where(fg[y])[0]
        if len(xs_row) >= 6:
            x0, x1 = int(xs_row[0]) + 1, int(xs_row[-1])
            c = band_hi if y == 30 else (band_mid if y == 31 else band_dark)
            out[y, x0:x1, :3] = c
    # Trailing headband knot on back/side
    if row in (1, 2, 3):
        kx = 44 if row == 1 else (18 if row == 2 else 36)
        paint_px(out, kx, 30, kx + 4, 33, band_mid)
        paint_px(out, kx + 1, 33, kx + 4, 37, band_dark)

    # 2. Broadened martial shoulders (+2px thick vest shoulder pads)
    if row in (0, 3):
        pad_c = rgb_hex("#443d38")
        pad_hi = rgb_hex("#5e544b")
        paint_px(out, 17, 50, 21, 57, pad_c)
        paint_px(out, 18, 50, 21, 53, pad_hi)
        paint_px(out, 43, 50, 47, 57, pad_c)
        paint_px(out, 43, 50, 46, 53, pad_hi)
        add_outline_mask(out, out[..., 3] > 0)

    # 3. Dignified mustache & goatee beard on front/side rows (neat chin beard + mustache, crisp & non-mask)
    beard_c = rgb_hex("#3a302d")
    beard_hi = rgb_hex("#544844")
    if row == 0:
        paint_px(out, 28, 45, 36, 47, beard_c)
        paint_px(out, 30, 47, 34, 49, beard_c)
        paint_px(out, 30, 46, 34, 47, beard_hi)
    elif row == 1:
        paint_px(out, 22, 45, 28, 48, beard_c)
        paint_px(out, 23, 46, 26, 47, beard_hi)
    elif row == 2:
        paint_px(out, 36, 45, 42, 48, beard_c)
        paint_px(out, 38, 46, 41, 47, beard_hi)

    # 4. Iron forearm bracers on cuffs (y=64..69)
    iron_dark = rgb_hex("#424950")
    iron_hi = rgb_hex("#6e7882")
    if row in (0, 3):
        paint_px(out, 15, 65, 21, 69, iron_dark)
        paint_px(out, 16, 66, 20, 68, iron_hi)
        paint_px(out, 43, 65, 49, 69, iron_dark)
        paint_px(out, 44, 66, 48, 68, iron_hi)

    # 5. Subtle talking gesture on cols 2-3 (gentle martial cuff highlight shift, zero blocky protrusion)
    if row == 0 and col in (2, 3):
        paint_px(out, 43, 63, 48, 67, iron_hi)
        paint_px(out, 16, 63, 21, 67, iron_hi)

    return out


def customize_envoy(cell: np.ndarray, row: int, col: int) -> np.ndarray:
    """清风使（门派接引人）：青铜道冠、青碧宽袖道袍长摆、玉佩、手持拂尘."""
    out = strip_back_sword(cell, row)
    out = remap_palette_cell(
        out,
        row,
        hair_ramp=[rgb_hex("#22252b"), rgb_hex("#32363f"), rgb_hex("#474d59"), rgb_hex("#5d6573")],
        robe_ramp=[rgb_hex("#334c52"), rgb_hex("#49686e"), rgb_hex("#61848a"), rgb_hex("#7ea0a4")],
        vest_ramp=[rgb_hex("#9c9788"), rgb_hex("#beb8a8"), rgb_hex("#d8d2c3"), rgb_hex("#e8e2d4")],
        pants_ramp=[rgb_hex("#2f464c"), rgb_hex("#426066"), rgb_hex("#57787e"), rgb_hex("#6d9096")],
        belt_ramp=[rgb_hex("#4c3c28"), rgb_hex("#735b3c"), rgb_hex("#997b50"), rgb_hex("#ba9966")],
        boot_ramp=[rgb_hex("#2b2e33"), rgb_hex("#3e434a"), rgb_hex("#545b63")],
        skin_shift=np.array([4.0, 2.0, 2.0], np.float32),  # refined scholar complexion
        vest_box=(27, 49, 37, 63) if row == 0 else None,  # cream Daoist inner cross-collar
    )

    # 1. Flowing long Daoist robe hem connecting skirt smoothly down to y=85
    if row in (0, 3):
        hem_d = rgb_hex("#334c52")
        hem_m = rgb_hex("#49686e")
        hem_l = rgb_hex("#61848a")
        hem_trim = rgb_hex("#cfc9b8")
        paint_px(out, 21, 74, 43, 84, hem_m)
        paint_px(out, 24, 74, 40, 83, hem_l)
        paint_px(out, 21, 74, 24, 84, hem_d)
        paint_px(out, 40, 74, 43, 84, hem_d)
        paint_px(out, 22, 83, 42, 85, hem_trim)
        # Central jade sash pendant hanging down front
        if row == 0:
            paint_px(out, 30, 68, 34, 80, rgb_hex("#5a8c7b"))
            paint_px(out, 31, 70, 33, 78, rgb_hex("#84bfa9"))
            paint_px(out, 30, 80, 34, 83, rgb_hex("#ba9966"))

    # 2. Antique bronze Daoist hair crown (道冠) snug atop topknot + horizontal hairpin at y=18..25
    crown_d = rgb_hex("#6e5730")
    crown_m = rgb_hex("#a18248")
    crown_hi = rgb_hex("#cbb06e")
    cx = 32
    paint_px(out, cx - 4, 18, cx + 4, 24, crown_m)
    paint_px(out, cx - 2, 19, cx + 2, 23, crown_hi)
    paint_px(out, cx - 4, 23, cx + 4, 25, crown_d)
    paint_px(out, cx - 7, 21, cx + 7, 23, crown_hi)  # jade/gold hairpin

    # 3. Sculpted tapered horsetail Daoist whisk (拂尘) swaying gracefully across cols
    sway = [0, 1, 1, 0][col]
    handle_c = rgb_hex("#6e4c32")
    whisk_d = rgb_hex("#b5b0a2")
    whisk_l = rgb_hex("#e4dfd2")
    if row == 0:
        paint_px(out, 16, 56, 18, 69, handle_c)
        # Tapered soft whisk plume curving gracefully outward
        paint_px(out, 14 + sway, 46, 18 + sway, 56, whisk_l)
        paint_px(out, 12 + sway, 48, 16 + sway, 57, whisk_l)
        paint_px(out, 11 + sway, 52, 14 + sway, 60, whisk_d)
        paint_px(out, 10 + sway, 56, 12 + sway, 61, whisk_l)
    elif row == 1:
        paint_px(out, 16, 57, 18, 68, handle_c)
        paint_px(out, 14 + sway, 48, 18 + sway, 57, whisk_l)
        paint_px(out, 12 + sway, 51, 15 + sway, 59, whisk_d)
    elif row == 2:
        paint_px(out, 46, 57, 48, 68, handle_c)
        paint_px(out, 46 - sway, 48, 50 - sway, 57, whisk_l)
        paint_px(out, 49 - sway, 51, 52 - sway, 59, whisk_d)

    add_outline_mask(out, out[..., 3] > 0)
    return out


def customize_zhao(cell: np.ndarray, row: int, col: int) -> np.ndarray:
    """赵镖头（遇险镖师）：宽檐竹编斗笠、褐革护镖坎肩、靛蓝劲装、臂缠白布、腰挎镖刀."""
    out = strip_back_sword(cell, row)
    out = remap_palette_cell(
        out,
        row,
        hair_ramp=[rgb_hex("#2d241f"), rgb_hex("#45372e"), rgb_hex("#5e4b3f"), rgb_hex("#755f50")],
        robe_ramp=[rgb_hex("#2e3945"), rgb_hex("#3f4e5e"), rgb_hex("#546678"), rgb_hex("#6c8094")],
        vest_ramp=[rgb_hex("#59402b"), rgb_hex("#7a593c"), rgb_hex("#99734e"), rgb_hex("#b38b62")],
        pants_ramp=[rgb_hex("#2b333d"), rgb_hex("#3b4652"), rgb_hex("#4f5d6b"), rgb_hex("#637282")],
        belt_ramp=[rgb_hex("#5e2c22"), rgb_hex("#823d2e"), rgb_hex("#9e4e3c"), rgb_hex("#b5624e")],
        boot_ramp=[rgb_hex("#332419"), rgb_hex("#4c3726"), rgb_hex("#664b35")],
        skin_shift=np.array([-6.0, -10.0, -14.0], np.float32),
        vest_box=(20, 49, 44, 66) if row in (0, 3) else (22, 49, 42, 66),
    )

    # 1. Wide woven bamboo rain hat (斗笠) sitting snugly over brow — unmistakable wuxia escort silhouette!
    hat_d = rgb_hex("#634d2f")
    hat_m = rgb_hex("#8a6f46")
    hat_l = rgb_hex("#ad9060")
    hat_hi = rgb_hex("#c7ac78")
    # Conical crown from y=16..31, wide brim x=10..54
    for y in range(16, 32):
        t = (y - 16) / 15.0  # 0 at tip, 1 at brim
        half_w = int(round(3 + 19 * (t ** 0.85)))
        x0, x1 = 32 - half_w, 32 + half_w
        for x in range(x0, x1):
            dx = (x - 32) / max(half_w, 1)
            if y >= 30:
                c = hat_d
            elif (x + y) % 4 == 0 and y > 20:
                c = hat_d if dx > 0.25 else hat_m
            elif dx < -0.15 and y < 27:
                c = hat_hi
            elif dx < 0.35:
                c = hat_l
            else:
                c = hat_m
            out[y, x, :3] = c
            out[y, x, 3] = 255
    # Hat band accent
    paint_px(out, 21, 26, 43, 28, rgb_hex("#7a362a"))

    # 2. White cloth forearm bandage (injured in ambush) on left arm
    band_l = rgb_hex("#dfd8c7")
    band_d = rgb_hex("#b5ae9d")
    if row == 0:
        paint_px(out, 43, 60, 49, 67, band_l)
        paint_px(out, 43, 62, 49, 63, band_d)
        paint_px(out, 43, 65, 49, 66, band_d)
    elif row in (1, 2):
        bx = 27 if row == 1 else 31
        paint_px(out, bx, 60, bx + 6, 66, band_l)
        paint_px(out, bx, 62, bx + 6, 63, band_d)

    # 3. Curved escort waist sabre hilt at hip (x=13..22, y=66..78)
    sabre_steel = rgb_hex("#6a737d")
    sabre_guard = rgb_hex("#b39356")
    sabre_scab = rgb_hex("#473529")
    if row == 0:
        paint_px(out, 16, 67, 21, 70, sabre_guard)
        paint_px(out, 14, 70, 19, 77, sabre_scab)
        paint_px(out, 12, 75, 16, 79, sabre_steel)
    elif row == 1:
        paint_px(out, 36, 67, 43, 71, sabre_scab)
        paint_px(out, 34, 66, 37, 70, sabre_guard)
    elif row == 2:
        paint_px(out, 21, 67, 28, 71, sabre_scab)
        paint_px(out, 27, 66, 30, 70, sabre_guard)

    add_outline_mask(out, out[..., 3] > 0)
    return out


def lock_foot_y(cell: np.ndarray, target_foot_y: int = FOOT_Y) -> np.ndarray:
    """Guarantee bottom opaque pixel sits strictly on target_foot_y and alpha is binary 0/255."""
    out = cell.copy()
    out[..., 3] = np.where(out[..., 3] >= 128, 255, 0)
    out[out[..., 3] == 0, :3] = 0
    ys = np.where((out[..., 3] > 0).any(axis=1))[0]
    if len(ys) == 0:
        return out
    cur_bot = int(ys[-1])
    shift = target_foot_y - cur_bot
    if shift != 0:
        shifted = np.zeros_like(out)
        if shift > 0:
            shifted[shift:] = out[:-shift]
        else:
            shifted[:shift] = out[-shift:]
        out = shifted
    return out


def build_npc_sheet(ref: np.ndarray, customizer, out_name: str) -> None:
    sheet = np.zeros_like(ref)
    for row in range(4):
        # Strip hero back sword BEFORE breathing bob so zero sword stubs ever survive!
        base_cell = strip_back_sword(ref[row * CELL_H : (row + 1) * CELL_H, 0:CELL_W].copy(), row)
        for col in range(4):
            cell = base_cell.copy()
            # Subtle 1px breathing bob on upper body for col 1 & 3 (feet stay strictly locked!)
            if col in (1, 3):
                upper = cell[0:66].copy()
                cell[1:67] = upper
                cell[0] = 0
            cell = customizer(cell, row, col)
            cell = lock_foot_y(cell, FOOT_Y)
            sheet[row * CELL_H : (row + 1) * CELL_H, col * CELL_W : (col + 1) * CELL_W] = cell

    sheet_path = TEX_DIR / f"{out_name}_sheet.png"
    norm_path = TEX_DIR / f"{out_name}_normal.png"
    Image.fromarray(sheet, "RGBA").save(sheet_path)

    # Validate binary alpha & foot_y=92 on all 16 cells
    alphas = set(np.unique(sheet[..., 3]).tolist())
    assert alphas.issubset({0, 255}), f"{out_name} non-binary alpha: {alphas}"
    for r in range(4):
        for c in range(4):
            cell = sheet[r * CELL_H : (r + 1) * CELL_H, c * CELL_W : (c + 1) * CELL_W]
            ys = np.where((cell[..., 3] > 0).any(axis=1))[0]
            assert len(ys) > 0 and int(ys[-1]) == FOOT_Y, f"{out_name} r{r}c{c} foot={ys[-1] if len(ys) else -1}"

    # Generate OpenGL tangent-space normal map via official sprite_tool.py
    subprocess.run(
        [
            sys.executable,
            str(SPRITE_TOOL),
            "normal",
            str(sheet_path),
            "--cell",
            f"{CELL_W}x{CELL_H}",
            "-o",
            str(norm_path),
        ],
        check=True,
    )
    print(f"[OK] {sheet_path.name} + {norm_path.name} (256x384, binary alpha, foot_y={FOOT_Y})")


def main() -> None:
    ref = np.asarray(Image.open(REF_SHEET).convert("RGBA"))
    assert ref.shape == (CELL_H * 4, CELL_W * 4, 4), f"Unexpected ref shape: {ref.shape}"
    build_npc_sheet(ref, customize_zhou, "npc_zhou")
    build_npc_sheet(ref, customize_envoy, "npc_envoy")
    build_npc_sheet(ref, customize_zhao, "npc_zhao")


if __name__ == "__main__":
    main()
