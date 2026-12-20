#!/usr/bin/env python3
"""
v8 Battle Asset Industrial Pipeline (Route C / Route 1):
Produces all battle UI & combat character assets for the Cuihu HD-2D v8 turn-based
grid combat system (逸剑风云决 style):

  1. wood_dummy_sheet.png      (256x384, 4x4 grid, 64x96 cell, binary alpha {0,255}, foot_y=92, base-locked X)
     wood_dummy_normal.png     (256x384, OpenGL tangent-space normal map, +X right +Y up +Z out, bg=128,128,255)
  2. portrait_swordsman.png    (256x256, RGBA transparent outer, antique bronze-gold double diamond frame)
     portrait_dummy.png        (256x256, RGBA transparent outer, antique bronze-gold double diamond frame)
  3. 6 x 64x64 RGBA wuxia skill icons (4x supersampled -> Lanczos 64x64, unified dark-lacquer bronze badge):
     - icon_skill_1_basic.png    (青锋直刺)
     - icon_skill_2_pierce.png   (游龙穿云)
     - icon_skill_3_sweep.png    (翠湖横扫)
     - icon_skill_4_ult.png      (翠湖剑阵)
     - icon_skill_5_qinggong.png (踏雪无痕)
     - icon_skill_6_qi.png       (运功聚气)
  4. QA board: files/battle-v8-assets-board.png
  5. Exports to assets_build/exports/battle_v8/ AND demos/godot-cuihu/assets/textures/
"""

from __future__ import annotations

from collections import deque
import json
import math
from pathlib import Path
import shutil
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage

ROOT = Path("/Users/kaihe/projects/2dhd")
WORK_DIR = ROOT / "assets_build/09_battle_v8"
RAW_DIR = WORK_DIR / "raw"
EXPORT_DIR = ROOT / "assets_build/exports/battle_v8"
GODOT_TEX_DIR = ROOT / "demos/godot-cuihu/assets/textures"
SWORDSMAN_SHEET = GODOT_TEX_DIR / "swordsman_sheet.png"
QA_BOARD_PATH = ROOT / "files/battle-v8-assets-board.png"

DUMMY_RAW = RAW_DIR / "wood_dummy_raw.jpg"
PORTRAIT_SW_RAW = RAW_DIR / "portrait_swordsman_raw.jpg"
PORTRAIT_DM_RAW = RAW_DIR / "portrait_dummy_raw.jpg"

CELL_W = 64
CELL_H = 96
ROWS = 4
COLS = 4
ROW_LABELS = ["front", "left", "right", "back"]
COL_LABELS = ["idle", "hit_light", "hit_heavy", "broken"]
FOOT_Y = 92
NATIVE_STEP = 5.20  # Exact 832/160 = 1248/240 = 5.20 verified via FFT + min-gradient search
TARGET_STANDING_H = 72.0  # Matches swordsman_sheet.png (74px) within 70-74px


# =============================================================================
# 1. Shared Pixel-Art Cleaning Helpers (aligned with v5 process_action_sheets.py)
# =============================================================================

def extract_fullsheet_fg_mask(rgb_u8: np.ndarray) -> np.ndarray:
    """4-border flood-fill magenta (#FF00FF) removal + enclosed pure-magenta hole removal."""
    h, w, _ = rgb_u8.shape
    rgb = rgb_u8.astype(np.float32)
    mag_score = 0.5 * (rgb[:, :, 0] + rgb[:, :, 2]) - rgb[:, :, 1]
    bg_dist = np.linalg.norm(rgb - np.array([255.0, 0.0, 255.0], dtype=np.float32), axis=2)

    is_bg_cand = (mag_score > 58.0) | (bg_dist < 118.0)
    bg_mask = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()

    for x in range(w):
        for y in (0, h - 1):
            if is_bg_cand[y, x] and not bg_mask[y, x]:
                bg_mask[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg_cand[y, x] and not bg_mask[y, x]:
                bg_mask[y, x] = True
                q.append((y, x))

    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not bg_mask[ny, nx] and is_bg_cand[ny, nx]:
                bg_mask[ny, nx] = True
                q.append((ny, nx))

    pure_mag_hole = (mag_score > 96.0) & (bg_dist < 95.0)
    bg_mask |= pure_mag_hole
    hole_halo = ndimage.binary_dilation(pure_mag_hole, iterations=1) & (mag_score > 48.0)
    bg_mask |= hole_halo

    fg = ~bg_mask
    lab, ncomp = ndimage.label(fg, structure=np.ones((3, 3), dtype=bool))
    if ncomp > 0:
        sizes = np.bincount(lab.ravel())
        sizes[0] = 0
        keep = sizes >= 120
        fg = keep[lab]
    return fg


def clean_cell_edges_and_despill(cell_rgb_u8: np.ndarray, cell_fg: np.ndarray) -> np.ndarray:
    """Strip magenta JPEG halo on silhouette edge while preserving dark brown wood outlines & red target."""
    h, w, _ = cell_rgb_u8.shape
    rgb = cell_rgb_u8.astype(np.float32).copy()
    fg = cell_fg.copy()

    mag_score = 0.5 * (rgb[:, :, 0] + rgb[:, :, 2]) - rgb[:, :, 1]
    bg_dist = np.linalg.norm(rgb - np.array([255.0, 0.0, 255.0], dtype=np.float32), axis=2)

    # Trim strongly magenta outer halo pixels (never touch genuine red bullseye: R >> B!)
    for _ in range(2):
        er = ndimage.binary_erosion(fg, structure=np.ones((3, 3), dtype=bool), border_value=0)
        edge = fg & (~er)
        is_red_target = (rgb[:, :, 0] > rgb[:, :, 2] + 35.0) & (rgb[:, :, 0] > 95.0)
        halo = edge & (~is_red_target) & ((mag_score > 28.0) | (bg_dist < 148.0))
        if not np.any(halo):
            break
        fg[halo] = False

    # Despill subtle magenta tint on outermost 2px silhouette ring (keep warm wood brown: R >= G >= B)
    er2 = ndimage.binary_erosion(fg, structure=np.ones((3, 3), dtype=bool), border_value=0)
    edge1 = fg & (~er2)
    er3 = ndimage.binary_erosion(er2, structure=np.ones((3, 3), dtype=bool), border_value=0)
    edge2 = er2 & (~er3)

    # Pull blue down aggressively whenever B > G + 4 on edge (wood & dark outlines never have strong blue-purple)
    spill1 = edge1 & ((mag_score > 6.0) | (rgb[:, :, 2] > rgb[:, :, 1] + 4.0))
    if np.any(spill1):
        g = rgb[spill1, 1]
        rgb[spill1, 2] = np.minimum(rgb[spill1, 2], g + 2.0)
        # Only pull R down toward G+12 if not genuinely warm red-brown
        is_warm = (rgb[spill1, 0] > rgb[spill1, 2] + 22.0)
        r_cap = np.where(is_warm, rgb[spill1, 0], np.minimum(rgb[spill1, 0], g + 10.0))
        rgb[spill1, 0] = r_cap

    spill2 = edge2 & (mag_score > 16.0) & (rgb[:, :, 2] > rgb[:, :, 1] + 6.0)
    if np.any(spill2):
        g = rgb[spill2, 1]
        rgb[spill2, 2] = np.minimum(rgb[spill2, 2], g + 4.0)

    # Neutralize any pink-dark outline anywhere inside sprite
    lum = 0.2126 * rgb[:, :, 0] + 0.7152 * rgb[:, :, 1] + 0.0722 * rgb[:, :, 2]
    pink_outline = fg & (lum < 85.0) & (mag_score > 12.0) & (rgb[:, :, 2] > rgb[:, :, 1] + 5.0)
    if np.any(pink_outline):
        g = rgb[pink_outline, 1]
        rgb[pink_outline, 0] = np.minimum(rgb[pink_outline, 0], g + 10.0)
        rgb[pink_outline, 2] = np.minimum(rgb[pink_outline, 2], g + 4.0)

    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[fg, :3] = np.clip(np.round(rgb[fg]), 0, 255).astype(np.uint8)
    out[fg, 3] = 255
    return out


def find_runs_with_merge(proj_bool: np.ndarray, expected_count: int, max_merge_gap: int = 8) -> list[tuple[int, int]]:
    runs: list[list[int]] = []
    in_r = False
    start = 0
    for i, v in enumerate(proj_bool):
        if v and not in_r:
            start = i
            in_r = True
        elif not v and in_r:
            runs.append([start, i - 1])
            in_r = False
    if in_r:
        runs.append([start, len(proj_bool) - 1])

    merged: list[list[int]] = []
    for r in runs:
        if merged and (r[0] - merged[-1][1] - 1) <= max_merge_gap:
            merged[-1][1] = r[1]
        else:
            merged.append(r)

    while len(merged) > expected_count:
        gaps = [merged[i + 1][0] - merged[i][1] - 1 for i in range(len(merged) - 1)]
        idx = int(np.argmin(gaps))
        merged[idx][1] = merged[idx + 1][1]
        merged.pop(idx + 1)

    return [(a, b) for a, b in merged]


def segment_cells_valley(fg_full: np.ndarray, rows: int, cols: int) -> list[list[tuple[int, int, int, int]]]:
    h, w = fg_full.shape
    y_runs = find_runs_with_merge(fg_full.sum(axis=1) > 0, rows, max_merge_gap=10)
    assert len(y_runs) == rows, f"Expected {rows} rows, got {len(y_runs)}"
    y_bounds = [0] + [(y_runs[r][1] + y_runs[r + 1][0]) // 2 + 1 for r in range(rows - 1)] + [h]

    grid = []
    for r in range(rows):
        ry0, ry1 = y_bounds[r], y_bounds[r + 1]
        x_runs = find_runs_with_merge(fg_full[ry0:ry1].sum(axis=0) > 0, cols, max_merge_gap=14)
        assert len(x_runs) == cols, f"Row {r}: expected {cols} cols, got {len(x_runs)}"
        x_bounds = [0] + [(x_runs[c][1] + x_runs[c + 1][0]) // 2 + 1 for c in range(cols - 1)] + [w]
        row_boxes = []
        for c in range(cols):
            cx0, cx1 = x_bounds[c], x_bounds[c + 1]
            ys, xs = np.where(fg_full[ry0:ry1, cx0:cx1])
            pad = 4
            by0 = max(ry0, ry0 + int(ys.min()) - pad)
            by1 = min(ry1, ry0 + int(ys.max()) + 1 + pad)
            bx0 = max(cx0, cx0 + int(xs.min()) - pad)
            bx1 = min(cx1, cx0 + int(xs.max()) + 1 + pad)
            row_boxes.append((by0, by1, bx0, bx1))
        grid.append(row_boxes)
    return grid


def find_optimal_grid_phase(cell_rgb: np.ndarray, cell_fg: np.ndarray, step: float) -> tuple[float, float]:
    rgb = cell_rgb.astype(np.float32)
    h, w, _ = rgb.shape
    gx = np.mean(np.abs(np.diff(rgb, axis=1, prepend=rgb[:, :1])), axis=2)
    gy = np.mean(np.abs(np.diff(rgb, axis=0, prepend=rgb[:1, :])), axis=2)
    mask = ndimage.binary_dilation(cell_fg, iterations=1)
    gx_1d = np.sum(gx * mask, axis=0) / (np.sum(mask, axis=0) + 1e-6)
    gy_1d = np.sum(gy * mask, axis=1) / (np.sum(mask, axis=1) + 1e-6)

    best_px, best_ex = 0.0, 1e18
    for px in np.linspace(0.0, step - 0.05, 32):
        xs = np.round(px + np.arange(0, int((w - px) / step)) * step).astype(int)
        xs = xs[(xs >= 1) & (xs < w - 1)]
        if len(xs):
            e = float(np.mean(gx_1d[xs]))
            if e < best_ex:
                best_ex, best_px = e, float(px)

    best_py, best_ey = 0.0, 1e18
    for py in np.linspace(0.0, step - 0.05, 32):
        ys = np.round(py + np.arange(0, int((h - py) / step)) * step).astype(int)
        ys = ys[(ys >= 1) & (ys < h - 1)]
        if len(ys):
            e = float(np.mean(gy_1d[ys]))
            if e < best_ey:
                best_ey, best_py = e, float(py)

    return best_px, best_py


def sample_phase_locked_native(fg_rgba: np.ndarray, px: float, py: float, step: float) -> np.ndarray:
    h, w, _ = fg_rgba.shape
    ys = np.round(py + np.arange(0, int((h - py) / step) + 1) * step).astype(int)
    xs = np.round(px + np.arange(0, int((w - px) / step) + 1) * step).astype(int)
    ys = ys[(ys >= 0) & (ys < h)]
    xs = xs[(xs >= 0) & (xs < w)]
    grid = fg_rgba[np.ix_(ys, xs)].copy()
    oy, ox = np.where(grid[:, :, 3] > 0)
    return grid[oy.min():oy.max() + 1, ox.min():ox.max() + 1]


def epix_scale2x_rgba(img: np.ndarray) -> np.ndarray:
    h, w, c = img.shape
    out = np.zeros((h * 2, w * 2, c), dtype=np.uint8)
    p = np.pad(img, ((1, 1), (1, 1), (0, 0)), mode="constant", constant_values=0)
    P, A, B, C, D = p[1:-1, 1:-1], p[0:-2, 1:-1], p[1:-1, 2:], p[1:-1, 0:-2], p[2:, 1:-1]

    def eq(x, y):
        both_t = (x[:, :, 3] == 0) & (y[:, :, 3] == 0)
        both_o = (
            (x[:, :, 3] > 0) & (y[:, :, 3] > 0)
            & (np.sum(np.abs(x[:, :, :3].astype(np.int16) - y[:, :, :3].astype(np.int16)), axis=2) <= 18)
        )
        return both_t | both_o

    cond = (~eq(C, B)) & (~eq(A, D))
    out[0::2, 0::2] = np.where((cond & eq(C, A))[:, :, None], A, P)
    out[0::2, 1::2] = np.where((cond & eq(A, B))[:, :, None], B, P)
    out[1::2, 0::2] = np.where((cond & eq(C, D))[:, :, None], C, P)
    out[1::2, 1::2] = np.where((cond & eq(D, B))[:, :, None], D, P)
    return out


def resample_epx_to_scale(sprite: np.ndarray, scale: float) -> np.ndarray:
    sh, sw, _ = sprite.shape
    new_h = max(1, int(round(sh * scale)))
    new_w = max(1, int(round(sw * scale)))
    out_fg = np.zeros((new_h, new_w, 4), dtype=np.uint8)
    for dy in range(new_h):
        sy = min(sh - 1, int((dy + 0.5) * sh / new_h))
        for dx in range(new_w):
            sx = min(sw - 1, int((dx + 0.5) * sw / new_w))
            if sprite[sy, sx, 3] > 0:
                out_fg[dy, dx] = sprite[sy, sx]

    # Remove tiny isolated specks
    lab, n = ndimage.label(out_fg[:, :, 3] > 0, structure=np.ones((3, 3), dtype=bool))
    if n > 1:
        sz = np.bincount(lab.ravel())
        sz[0] = 0
        out_fg[sz[lab] < max(10, int(sz.max() * 0.04))] = 0

    oy, ox = np.where(out_fg[:, :, 3] > 0)
    return out_fg[oy.min():oy.max() + 1, ox.min():ox.max() + 1]


def compute_dummy_base_center_x(sprite_rgba: np.ndarray) -> float:
    """
    Anchor the wooden dummy's horizontal X strictly on its planted CROSS BASE (bottom ~16% of height),
    so hit-recoil and heavy-lean animations pivot naturally over the stationary cross base!
    """
    ys, xs = np.where(sprite_rgba[:, :, 3] > 0)
    ymax = int(ys.max())
    ymin = int(ys.min())
    # Bottom ~11px of a 72px dummy = planted cross-base arms (independent of trunk lean)
    band_h = max(8, int(round((ymax - ymin + 1) * 0.145)))
    base_mask = ys >= (ymax - band_h + 1)
    bxs = xs[base_mask]
    mid_x = 0.5 * (float(bxs.min()) + float(bxs.max()))
    com_x = float(np.mean(bxs))
    return 0.65 * mid_x + 0.35 * com_x


def place_in_cell(cropped: np.ndarray, cell_w: int = CELL_W) -> tuple[np.ndarray, dict]:
    fh, fw, _ = cropped.shape
    base_cx = compute_dummy_base_center_x(cropped)
    target_cx = cell_w // 2
    dst_x0 = int(round(target_cx - base_cx))
    dst_y1 = FOOT_Y + 1
    dst_y0 = dst_y1 - fh

    clipped = dst_x0 < 1 or (dst_x0 + fw) > (cell_w - 1) or dst_y0 < 1
    cell = np.zeros((CELL_H, cell_w, 4), dtype=np.uint8)

    sy0 = max(0, 1 - dst_y0)
    sx0 = max(0, 0 - dst_x0)
    dy0 = max(1, dst_y0)
    dx0 = max(0, dst_x0)
    ch_copy = min(fh - sy0, dst_y1 - dy0)
    cw_copy = min(fw - sx0, cell_w - dx0)
    if ch_copy > 0 and cw_copy > 0:
        cell[dy0:dy0 + ch_copy, dx0:dx0 + cw_copy] = cropped[sy0:sy0 + ch_copy, sx0:sx0 + cw_copy]

    oy, ox = np.where(cell[:, :, 3] > 0)
    final_base_cx = compute_dummy_base_center_x(cell)
    meta = {
        "h": int(oy.max() - oy.min() + 1),
        "w": int(ox.max() - ox.min() + 1),
        "y_min": int(oy.min()),
        "y_max": int(oy.max()),
        "x_min": int(ox.min()),
        "x_max": int(ox.max()),
        "base_cx": round(final_base_cx, 2),
        "target_cx": target_cx,
        "clipped": clipped,
        "margin_left": int(ox.min()),
        "margin_right": int(cell_w - 1 - ox.max()),
        "margin_top": int(oy.min()),
    }
    return cell, meta


def nearest_palette_redmean(px_f32: np.ndarray, pal_u8: np.ndarray) -> np.ndarray:
    pal = pal_u8.astype(np.float32)
    out = np.empty((len(px_f32), 3), dtype=np.uint8)
    for i in range(0, len(px_f32), 8192):
        px = px_f32[i:i + 8192]
        rmean = 0.5 * (px[:, None, 0] + pal[None, :, 0])
        dr = px[:, None, 0] - pal[None, :, 0]
        dg = px[:, None, 1] - pal[None, :, 1]
        db = px[:, None, 2] - pal[None, :, 2]
        d2 = (2.0 + rmean / 256.0) * dr * dr + 4.0 * dg * dg + (2.0 + (255.0 - rmean) / 256.0) * db * db
        out[i:i + 8192] = pal_u8[np.argmin(d2, axis=1)]
    return out


def quantize_dummy_palette(sheet: np.ndarray, max_colors: int = 28) -> tuple[np.ndarray, np.ndarray]:
    """
    Build a cohesive, zero-magenta pixel-art palette specifically for the wooden dummy
    (dark outline browns, warm timber grains, hemp rope beige-tan, iron collar slate, red bullseye target).
    """
    mask = sheet[:, :, 3] > 0
    rgb_px = sheet[mask, :3]
    # Remove any residual cool-magenta hue before fitting palette
    f = rgb_px.astype(np.float32)
    mag = 0.5 * (f[:, 0] + f[:, 2]) - f[:, 1]
    bad = (mag > 12.0) & (f[:, 2] > f[:, 1] + 4.0)
    if np.any(bad):
        f[bad, 2] = np.minimum(f[bad, 2], f[bad, 1] + 2.0)
        f[bad, 0] = np.minimum(f[bad, 0], f[bad, 1] + 10.0)
    clean_px = np.clip(np.round(f), 0, 255).astype(np.uint8)

    # Fit palette using PIL median-cut (fast, deterministic, preserves dark outlines & red target)
    sq_n = int(math.ceil(math.sqrt(len(clean_px))))
    buf = np.zeros((sq_n * sq_n, 3), dtype=np.uint8)
    buf[:len(clean_px)] = clean_px
    buf[len(clean_px):] = clean_px[0]
    pal_img = Image.fromarray(buf.reshape(sq_n, sq_n, 3), "RGB").quantize(
        colors=max_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE
    )
    pal_raw = np.array(pal_img.getpalette()[:max_colors * 3], dtype=np.uint8).reshape(-1, 3)

    # Guarantee crisp dark brown outline & vivid red target accent survive quantization
    forced_anchors = np.array([
        [44, 26, 20],    # crisp dark ink-brown outline (matches swordsman outline tone)
        [176, 56, 40],   # weathered red bullseye lacquer
        [136, 42, 30],   # shaded red bullseye
    ], dtype=np.uint8)
    # Replace closest entries if not already well represented
    pal_list = pal_raw.tolist()
    for anc in forced_anchors:
        dists = np.linalg.norm(np.array(pal_list, dtype=np.float32) - anc.astype(np.float32), axis=1)
        if dists.min() > 26.0:
            pal_list[int(np.argmin(dists))] = anc.tolist()
    pal_u8 = np.unique(np.array(pal_list, dtype=np.uint8), axis=0)

    # Re-ensure zero magenta inside palette itself
    pf = pal_u8.astype(np.float32)
    pmag = 0.5 * (pf[:, 0] + pf[:, 2]) - pf[:, 1]
    keep_p = ~((pmag > 18.0) & (pf[:, 2] > pf[:, 1] + 5.0))
    pal_u8 = pal_u8[keep_p]

    out = np.zeros_like(sheet)
    out[mask, :3] = nearest_palette_redmean(f, pal_u8)
    out[mask, 3] = 255
    used = np.unique(out[mask, :3], axis=0)
    return out, used


def generate_tangent_normal_sheet(sheet_rgba: np.ndarray) -> np.ndarray:
    """OpenGL tangent-space pixel normal map (+X right, +Y up, +Z out, bg=(128,128,255))."""
    sh, sw, _ = sheet_rgba.shape
    out_norm = np.zeros((sh, sw, 3), dtype=np.uint8)
    out_norm[:, :] = [128, 128, 255]

    for r in range(ROWS):
        for c in range(COLS):
            y0, y1 = r * CELL_H, (r + 1) * CELL_H
            x0, x1 = c * CELL_W, (c + 1) * CELL_W
            cell = sheet_rgba[y0:y1, x0:x1]
            mask = cell[:, :, 3] > 0
            if not np.any(mask):
                continue

            rgb = cell[:, :, :3].astype(np.float32) / 255.0
            dist = ndimage.distance_transform_edt(mask).astype(np.float32)
            max_d = max(float(dist.max()), 1.0)
            # Cylindrical wood trunk dome + crisp rope/grain micro-relief
            vol = np.sqrt(np.clip(dist / max_d, 0.0, 1.0)) * 4.8
            vol = ndimage.gaussian_filter(vol, sigma=1.0)
            lum = 0.2126 * rgb[:, :, 0] + 0.7152 * rgb[:, :, 1] + 0.0722 * rgb[:, :, 2]
            lum_h = ndimage.gaussian_filter(lum, sigma=0.5) * 1.85
            height = np.where(mask, vol + lum_h, 0.0)

            gy, gx = np.gradient(height)
            nx = -gx * 1.15
            ny = gy * 1.15
            nz = np.ones_like(height) * 1.12
            nlen = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
            nx /= nlen
            ny /= nlen
            nz /= nlen

            cell_n = np.zeros((CELL_H, CELL_W, 3), dtype=np.uint8)
            cell_n[:, :] = [128, 128, 255]
            cell_n[mask, 0] = np.clip((nx[mask] * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
            cell_n[mask, 1] = np.clip((ny[mask] * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
            cell_n[mask, 2] = np.clip((nz[mask] * 0.5 + 0.5) * 255.0, 128, 255).astype(np.uint8)
            out_norm[y0:y1, x0:x1] = cell_n
    return out_norm


def process_wood_dummy() -> dict:
    raw_rgb = np.array(Image.open(DUMMY_RAW).convert("RGB"))
    fg_full = extract_fullsheet_fg_mask(raw_rgb)
    boxes = segment_cells_valley(fg_full, ROWS, COLS)

    epx_cells = []
    for r in range(ROWS):
        for c in range(COLS):
            by0, by1, bx0, bx1 = boxes[r][c]
            cell_rgb = raw_rgb[by0:by1, bx0:bx1]
            cell_fg = fg_full[by0:by1, bx0:bx1]
            cleaned = clean_cell_edges_and_despill(cell_rgb, cell_fg)
            px, py = find_optimal_grid_phase(cell_rgb, cleaned[:, :, 3] > 0, NATIVE_STEP)
            nat = sample_phase_locked_native(cleaned, px, py, NATIVE_STEP)
            epx = epix_scale2x_rgba(nat)
            epx_cells.append((r, c, epx, (by0, by1, bx0, bx1)))

    # Uniform scale anchored to Col 0 upright standing height = 72px (matching swordsman 74px)
    col0_hs = [e.shape[0] for rr, cc, e, _ in epx_cells if cc == 0]
    ref_h = float(np.median(col0_hs))
    uniform_scale = TARGET_STANDING_H / ref_h

    sheet_raw = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), dtype=np.uint8)
    frame_metas = []
    for r, c, epx, raw_box in epx_cells:
        cr = resample_epx_to_scale(epx, uniform_scale)
        cell, meta = place_in_cell(cr, CELL_W)
        meta.update({
            "id": f"dummy_{ROW_LABELS[r]}_{COL_LABELS[c]}",
            "row": r,
            "col": c,
            "dir": ROW_LABELS[r],
            "state": COL_LABELS[c],
            "raw_box_yxhw": [raw_box[0], raw_box[2], raw_box[1] - raw_box[0], raw_box[3] - raw_box[2]],
        })
        sheet_raw[r * CELL_H:(r + 1) * CELL_H, c * CELL_W:(c + 1) * CELL_W] = cell
        frame_metas.append(meta)

    sheet, used_pal = quantize_dummy_palette(sheet_raw, max_colors=28)
    normal = generate_tangent_normal_sheet(sheet)

    # Strict QA assertions
    assert sheet.shape == (384, 256, 4), f"Bad sheet shape: {sheet.shape}"
    assert normal.shape == (384, 256, 3), f"Bad normal shape: {normal.shape}"
    alpha = sheet[:, :, 3]
    uniq_a = set(np.unique(alpha).tolist())
    assert uniq_a == {0, 255}, f"Non-binary alpha: {uniq_a}"
    assert np.all(sheet[alpha == 0][:, :3] == 0), "Non-zero RGB in transparent pixels!"

    op = sheet[alpha == 255][:, :3].astype(np.float32)
    # True magenta requires BOTH R > G and B > G (excludes genuine red bullseye lacquer where B <= G!)
    true_mag = np.minimum(op[:, 0], op[:, 2]) - op[:, 1]
    b_over_g = op[:, 2] - op[:, 1]
    mag_gt10 = int(np.sum(true_mag > 10.0))
    mag_gt20 = int(np.sum(true_mag > 20.0))
    b_gt6 = int(np.sum(b_over_g > 6.0))
    assert mag_gt10 == 0 and b_gt6 == 0, f"Found true magenta pixels: min(R,B)-G>10={mag_gt10}, B-G>6={b_gt6}!"
    assert np.all(normal[alpha == 0] == np.array([128, 128, 255])), "Normal background not neutral!"
    assert np.all(normal[alpha == 255][:, 2] >= 128), "Normal Z < 0 detected!"

    for m in frame_metas:
        assert not m["clipped"], f"CLIPPED: {m}"
        assert m["y_max"] == FOOT_Y, f"foot_y mismatch: {m}"

    col0_final_hs = [m["h"] for m in frame_metas if m["col"] == 0]
    all_hs = [m["h"] for m in frame_metas]
    all_ws = [m["w"] for m in frame_metas]
    row_jitters = {}
    for r in range(ROWS):
        cxs = [m["base_cx"] for m in frame_metas if m["row"] == r]
        row_jitters[ROW_LABELS[r]] = round(max(cxs) - min(cxs), 2)
    cx_errs = [abs(m["base_cx"] - CELL_W // 2) for m in frame_metas]

    qa = {
        "size": [256, 384],
        "grid": [4, 4],
        "cell_size": [64, 96],
        "binary_alpha": True,
        "zero_rgb_when_alpha0": True,
        "used_colors": int(len(used_pal)),
        "magenta_spill_gt10": mag_gt10,
        "magenta_spill_gt20": mag_gt20,
        "blue_over_green_gt6": b_gt6,
        "col0_standing_h_range": [min(col0_final_hs), max(col0_final_hs)],
        "all_frames_h_range": [min(all_hs), max(all_hs)],
        "all_frames_w_range": [min(all_ws), max(all_ws)],
        "min_margin_lr": min(min(m["margin_left"], m["margin_right"]) for m in frame_metas),
        "min_margin_top": min(m["margin_top"] for m in frame_metas),
        "max_base_cx_err": round(max(cx_errs), 2),
        "row_base_cx_jitter": row_jitters,
        "foot_y_all_92": True,
        "zero_clipping": True,
        "normal_neutral_bg_ok": True,
        "normal_z_positive": True,
        "uniform_scale": round(uniform_scale, 5),
        "native_step": NATIVE_STEP,
    }

    Image.fromarray(sheet, "RGBA").save(EXPORT_DIR / "wood_dummy_sheet.png", optimize=True)
    Image.fromarray(normal, "RGB").save(EXPORT_DIR / "wood_dummy_normal.png", optimize=True)
    print("[wood_dummy] PASS |", json.dumps(qa, ensure_ascii=False))
    return {"sheet": sheet, "normal": normal, "palette": used_pal, "qa": qa, "frames": frame_metas}


# =============================================================================
# 2. Ornate Antique Bronze-Gold Diamond Portraits (256x256 RGBA)
# =============================================================================

def build_diamond_portrait(
    raw_path: Path,
    out_name: str,
    crop_box: tuple[float, float, float, float],
    inner_glow_tint: tuple[int, int, int],
    head_offset_y: float = 0.0,
) -> dict:
    """
    Create a crisp 256x256 transparent-background diamond-framed wuxia bust portrait.
    Rendered at 4x supersampling (1024x1024) -> Lanczos downsampled to 256x256.
    """
    S = 1024
    cx, cy = S / 2.0, S / 2.0
    R_outer = 492.0  # -> 123px at 256x256 (leaves 5px clean transparent border around every tip)
    R_gold_hi = 480.0
    R_gold_lo = 462.0
    R_inner_hi = 442.0
    R_inner_lo = 434.0
    R_clip = 434.0

    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    dx = xx - (cx - 0.5)
    dy = yy - (cy - 0.5)
    d_man = np.abs(dx) + np.abs(dy)  # L1 distance defines perfect 45-deg diamond

    # Source portrait scaled & placed on extended matching slate backdrop
    raw = Image.open(raw_path).convert("RGB")
    rw, rh = raw.size
    x0, y0, x1, y1 = [int(round(v * (rw if i % 2 == 0 else rh))) for i, v in enumerate(crop_box)]
    # Pad safely out-of-bounds with the exact raw border slate median [30, 35, 39]
    arr_raw = np.array(raw)
    border = np.concatenate([
        arr_raw[:24, :, :].reshape(-1, 3),
        arr_raw[-24:, :, :].reshape(-1, 3),
        arr_raw[:, :24, :].reshape(-1, 3),
        arr_raw[:, -24:, :].reshape(-1, 3),
    ], axis=0)
    bg_med = np.median(border, axis=0).astype(np.uint8)

    cw, ch = x1 - x0, y1 - y0
    crop_canvas = Image.new("RGB", (cw, ch), tuple(int(c) for c in bg_med))
    sx0, sy0 = max(0, x0), max(0, y0)
    sx1, sy1 = min(rw, x1), min(rh, y1)
    crop_canvas.paste(raw.crop((sx0, sy0, sx1, sy1)), (sx0 - x0, sy0 - y0))
    portrait_sq = crop_canvas.resize((S, S), Image.Resampling.LANCZOS)
    if head_offset_y != 0.0:
        shifted = Image.new("RGB", (S, S), tuple(int(c) for c in bg_med))
        shifted.paste(portrait_sq, (0, int(round(head_offset_y * S))))
        portrait_sq = shifted
    p_arr = np.array(portrait_sq, dtype=np.float32)

    # Subtle radial ink-wash backdrop lift behind the head (only on dark background pixels)
    bg_dist = np.linalg.norm(p_arr - bg_med.astype(np.float32), axis=2)
    is_bg_soft = np.clip(1.0 - (bg_dist - 8.0) / 26.0, 0.0, 1.0)
    # Upper-center glow + lower rich dark ink vignette
    grad_r = np.sqrt((dx / 430.0) ** 2 + ((dy + 70.0) / 430.0) ** 2)
    glow = np.clip(1.0 - grad_r * 0.92, 0.0, 1.0) ** 1.6
    vign = np.clip(1.0 - (d_man / R_clip) ** 2.3 * 0.48, 0.42, 1.0)
    # Deep ink-slate backdrop tint + gentle glow
    base_bg = np.zeros_like(p_arr)
    base_bg[:, :, 0] = 17.0 + glow * inner_glow_tint[0] * 0.45
    base_bg[:, :, 1] = 22.0 + glow * inner_glow_tint[1] * 0.45
    base_bg[:, :, 2] = 28.0 + glow * inner_glow_tint[2] * 0.48
    p_graded = p_arr * (1.0 - is_bg_soft[:, :, None] * 0.85) + base_bg * (is_bg_soft[:, :, None] * 0.85)
    # Soft bottom corner darkening inside diamond for classic portrait depth
    p_graded *= (0.76 + 0.24 * vign[:, :, None])
    # Gentle edge feathering near the inner frame
    inner_ao = np.clip((R_clip - d_man) / 26.0, 0.0, 1.0)
    p_graded *= (0.62 + 0.38 * inner_ao[:, :, None])

    # Build antique bronze-gold metallic shader across the double diamond frame
    # Directional light from top-left (-0.65, -0.75)
    nx_f = np.sign(dx)
    ny_f = np.sign(dy)
    light_dir = np.clip((nx_f * -0.45 + ny_f * -0.55) * 0.5 + 0.5, 0.0, 1.0)
    # Subtle fine vertical-angle sheen
    sheen = np.clip(1.0 - np.abs(dx - dy * 0.7) / 680.0, 0.0, 1.0) * 0.35
    metal_t = np.clip(light_dir * 0.85 + sheen * 0.45, 0.0, 1.0)
    gold_dark = np.array([104.0, 74.0, 34.0], dtype=np.float32)
    gold_mid = np.array([196.0, 156.0, 86.0], dtype=np.float32)
    gold_hi = np.array([244.0, 214.0, 142.0], dtype=np.float32)

    gold_col = np.where(
        metal_t[:, :, None] < 0.5,
        gold_dark + (gold_mid - gold_dark) * (metal_t[:, :, None] * 2.0),
        gold_mid + (gold_hi - gold_mid) * ((metal_t[:, :, None] - 0.5) * 2.0),
    )

    # Outer frame bevel highlight on center ridge of thick band
    band_mid = 0.5 * (R_gold_hi + R_gold_lo)
    band_ridge = np.clip(1.0 - np.abs(d_man - band_mid) / ((R_gold_hi - R_gold_lo) * 0.55), 0.0, 1.0)
    gold_outer_col = gold_col * (0.78 + 0.32 * band_ridge[:, :, None])
    gold_inner_col = gold_col * 0.92 + np.array([18.0, 12.0, 4.0], dtype=np.float32)

    # Composite layers back-to-front with smooth 1.5px anti-aliased L1 edges
    canvas = np.zeros((S, S, 4), dtype=np.float32)

    def blend(mask_f: np.ndarray, rgb_layer_255: np.ndarray):
        a = np.clip(mask_f, 0.0, 1.0)
        rgb01 = np.clip(rgb_layer_255, 0.0, 255.0) / 255.0
        canvas[:, :, :3] = canvas[:, :, :3] * (1.0 - a[:, :, None]) + rgb01 * a[:, :, None]
        canvas[:, :, 3] = np.clip(canvas[:, :, 3] + a * (1.0 - canvas[:, :, 3]), 0.0, 1.0)

    aa = 2.0
    # 1) Dark outer ink border (R_outer = 492 -> 480)
    m_outer_ink = np.clip((R_outer - d_man) / aa, 0.0, 1.0)
    blend(m_outer_ink, np.full((S, S, 3), [28.0, 20.0, 14.0], dtype=np.float32))
    # 2) Outer antique bronze-gold band
    m_gold_outer = np.clip((R_gold_hi - d_man) / aa, 0.0, 1.0)
    blend(m_gold_outer, np.clip(gold_outer_col, 0, 255))
    # 3) Dark recessed channel between double lines
    m_recess = np.clip((R_gold_lo - d_man) / aa, 0.0, 1.0)
    blend(m_recess, np.full((S, S, 3), [24.0, 20.0, 18.0], dtype=np.float32))
    # 4) Inner fine gold line
    m_gold_inner = np.clip((R_inner_hi - d_man) / aa, 0.0, 1.0)
    blend(m_gold_inner, np.clip(gold_inner_col, 0, 255))
    # 5) Portrait image clipped inside R_inner_lo
    m_clip = np.clip((R_clip - d_man) / aa, 0.0, 1.0)
    blend(m_clip, np.clip(p_graded, 0, 255))

    img = Image.fromarray(np.clip(canvas * 255.0, 0, 255).astype(np.uint8), "RGBA")
    draw = ImageDraw.Draw(img)

    # 6) Subtle ornate corner diamond studs at N/S/E/W vertices
    stud_r_pos = 468.0
    stud_sz = 16.0
    for vx, vy in [
        (cx, cy - stud_r_pos),
        (cx, cy + stud_r_pos),
        (cx - stud_r_pos, cy),
        (cx + stud_r_pos, cy),
    ]:
        pts_outer = [(vx, vy - stud_sz - 5), (vx + stud_sz + 5, vy), (vx, vy + stud_sz + 5), (vx - stud_sz - 5, vy)]
        pts_mid = [(vx, vy - stud_sz), (vx + stud_sz, vy), (vx, vy + stud_sz), (vx - stud_sz, vy)]
        pts_hi = [(vx, vy - stud_sz * 0.45), (vx + stud_sz * 0.45, vy), (vx, vy + stud_sz * 0.45), (vx - stud_sz * 0.45, vy)]
        draw.polygon(pts_outer, fill=(32, 22, 14, 255))
        draw.polygon(pts_mid, fill=(214, 174, 100, 255))
        draw.polygon(pts_hi, fill=(252, 232, 168, 255))

    # Downsample sharply to 256x256
    out = img.resize((256, 256), Image.Resampling.LANCZOS)
    out_arr = np.array(out)
    # Clean near-zero stray alpha pixels outside outer diamond
    out_arr[out_arr[:, :, 3] < 4] = 0
    out_img = Image.fromarray(out_arr, "RGBA")
    out_img.save(EXPORT_DIR / out_name, optimize=True)

    a = out_arr[:, :, 3]
    corners_transparent = bool(a[0, 0] == 0 and a[0, -1] == 0 and a[-1, 0] == 0 and a[-1, -1] == 0)
    assert corners_transparent, f"{out_name}: corners not transparent!"
    assert out_img.size == (256, 256)
    print(f"[{out_name}] PASS | size=256x256 corners_alpha0={corners_transparent} opaque_ratio={float((a>200).mean()):.3f}")
    return {"image": out_img, "name": out_name}


# =============================================================================
# 3. Six Unified Wuxia Skill Icons (64x64 RGBA, 4x supersampled from 256x256)
# =============================================================================

def make_icon_badge(accent_rgb: tuple[int, int, int], bg_top: tuple[int, int, int], bg_bot: tuple[int, int, int]) -> tuple[Image.Image, Image.Image]:
    """
    Unified chamfered-octagonal dark-lacquer badge with antique bronze-gold double rim.
    Returns (base_image_256, inner_mask_256).
    """
    S = 256
    c = 34  # chamfer size
    m = 8   # outer transparent margin
    outer_poly = [(m + c, m), (S - m - c, m), (S - m, m + c), (S - m, S - m - c),
                  (S - m - c, S - m), (m + c, S - m), (m, S - m - c), (m, m + c)]
    m2 = 14
    c2 = 30
    gold_poly = [(m2 + c2, m2), (S - m2 - c2, m2), (S - m2, m2 + c2), (S - m2, S - m2 - c2),
                 (S - m2 - c2, S - m2), (m2 + c2, S - m2), (m2, S - m2 - c2), (m2, m2 + c2)]
    m3 = 22
    c3 = 26
    inner_poly = [(m3 + c3, m3), (S - m3 - c3, m3), (S - m3, m3 + c3), (S - m3, S - m3 - c3),
                  (S - m3 - c3, S - m3), (m3 + c3, S - m3), (m3, S - m3 - c3), (m3, m3 + c3)]

    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Dark outer silhouette outline
    d.polygon(outer_poly, fill=(24, 18, 14, 255))

    # Metallic antique bronze border gradient
    gold_mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(gold_mask).polygon(gold_poly, fill=255)
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    t = np.clip(1.0 - (xx * 0.45 + yy * 0.55) / S, 0.0, 1.0)
    grad = np.zeros((S, S, 4), dtype=np.uint8)
    grad[:, :, 0] = np.clip(112 + t * 126, 0, 255).astype(np.uint8)
    grad[:, :, 1] = np.clip(82 + t * 108, 0, 255).astype(np.uint8)
    grad[:, :, 2] = np.clip(38 + t * 72, 0, 255).astype(np.uint8)
    grad[:, :, 3] = 255
    img.paste(Image.fromarray(grad, "RGBA"), (0, 0), gold_mask)

    # Recessed dark inner rim
    d.polygon(inner_poly, fill=(14, 16, 20, 255))

    # Rich radial + vertical inner background matching skill element
    inner_mask = Image.new("L", (S, S), 0)
    m4 = 25
    c4 = 24
    art_poly = [(m4 + c4, m4), (S - m4 - c4, m4), (S - m4, m4 + c4), (S - m4, S - m4 - c4),
                (S - m4 - c4, S - m4), (m4 + c4, S - m4), (m4, S - m4 - c4), (m4, m4 + c4)]
    ImageDraw.Draw(inner_mask).polygon(art_poly, fill=255)

    r_dist = np.sqrt(((xx - S / 2.0) / 108.0) ** 2 + ((yy - S / 2.0) / 108.0) ** 2)
    glow = np.clip(1.0 - r_dist * 0.85, 0.0, 1.0) ** 1.8
    vy = yy / float(S - 1)
    bg = np.zeros((S, S, 4), dtype=np.uint8)
    for ch in range(3):
        base_c = bg_top[ch] * (1.0 - vy) + bg_bot[ch] * vy
        bg[:, :, ch] = np.clip(base_c + glow * accent_rgb[ch] * 0.44, 0, 255).astype(np.uint8)
    bg[:, :, 3] = 255
    img.paste(Image.fromarray(bg, "RGBA"), (0, 0), inner_mask)

    # Crisp corner rivets on bronze frame
    for rx, ry in [(34, 34), (S - 34, 34), (34, S - 34), (S - 34, S - 34)]:
        d.ellipse([rx - 4, ry - 4, rx + 4, ry + 4], fill=(246, 222, 152, 230), outline=(54, 36, 18, 255))

    return img, inner_mask


def apply_glow_and_composite(base: Image.Image, inner_mask: Image.Image, art: Image.Image, glow_blur: float = 10.0, glow_strength: float = 0.85) -> Image.Image:
    """Clip emblem art to badge interior with rich luminous outer halo."""
    glow = art.filter(ImageFilter.GaussianBlur(glow_blur))
    g_arr = np.array(glow, dtype=np.float32)
    g_arr[:, :, 3] = np.clip(g_arr[:, :, 3] * glow_strength, 0, 255)
    glow_layer = Image.fromarray(g_arr.astype(np.uint8), "RGBA")

    clipped = Image.new("RGBA", base.size, (0, 0, 0, 0))
    clipped.alpha_composite(glow_layer)
    clipped.alpha_composite(art)
    # Apply inner mask cleanly so glow never muddies the bronze outer border
    m_arr = np.array(inner_mask, dtype=np.float32) / 255.0
    c_arr = np.array(clipped, dtype=np.float32)
    c_arr[:, :, 3] *= m_arr
    base.alpha_composite(Image.fromarray(c_arr.astype(np.uint8), "RGBA"))

    # Add subtle crisp top-left inner bevel glint
    d = ImageDraw.Draw(base)
    d.line([(49, 27), (207, 27)], fill=(255, 240, 200, 75), width=2)
    d.line([(27, 49), (27, 207)], fill=(255, 240, 200, 55), width=2)
    return base.resize((64, 64), Image.Resampling.LANCZOS)


def draw_jian_sword(
    draw: ImageDraw.ImageDraw,
    cx: float, cy: float,
    angle_deg: float,
    blade_len: float = 118.0,
    blade_w: float = 13.0,
    handle_len: float = 42.0,
    blade_light: tuple[int, int, int, int] = (232, 248, 255, 255),
    blade_dark: tuple[int, int, int, int] = (128, 178, 206, 255),
    guard_col: tuple[int, int, int, int] = (224, 182, 92, 255),
    hilt_col: tuple[int, int, int, int] = (92, 58, 42, 255),
    tassel: bool = False,
    outline: tuple[int, int, int, int] = (14, 22, 32, 255),
):
    """Draw a crisp classical Chinese straight Jian sword centered at guard pivot (cx, cy)."""
    rad = math.radians(angle_deg)
    ux, uy = math.cos(rad), math.sin(rad)
    px, py = -uy, ux

    def pt(along: float, perp: float) -> tuple[float, float]:
        return (cx + ux * along + px * perp, cy + uy * along + py * perp)

    # Full outline blade
    tip = pt(blade_len, 0)
    b_l1 = pt(0, -blade_w)
    b_l2 = pt(blade_len * 0.78, -blade_w * 0.76)
    b_r1 = pt(0, blade_w)
    b_r2 = pt(blade_len * 0.78, blade_w * 0.76)
    draw.polygon([b_l1, b_l2, tip, b_r2, b_r1], fill=outline)
    # Lit upper half of blade
    draw.polygon([pt(2, -blade_w + 3), pt(blade_len * 0.77, -blade_w * 0.76 + 2.5), pt(blade_len - 4, 0), pt(2, 0)], fill=blade_light)
    # Shaded lower half of blade
    draw.polygon([pt(2, 0), pt(blade_len - 4, 0), pt(blade_len * 0.77, blade_w * 0.76 - 2.5), pt(2, blade_w - 3)], fill=blade_dark)
    # Crisp white center fuller ridge
    draw.line([pt(6, 0), pt(blade_len - 10, 0)], fill=(255, 255, 255, 235), width=2)

    # Handle
    draw.polygon([pt(0, -6.5), pt(-handle_len, -5.5), pt(-handle_len, 5.5), pt(0, 6.5)], fill=hilt_col, outline=outline)
    for k in range(1, 5):
        a = -handle_len * k / 5.0
        draw.line([pt(a, -5), pt(a, 5)], fill=(214, 178, 118, 220), width=2)

    # Classic swept cloud-wing Jian guard
    g_pts = [pt(10, 0), pt(3, -24), pt(-8, -28), pt(-9, -10), pt(-10, 0), pt(-9, 10), pt(-8, 28), pt(3, 24)]
    draw.polygon(g_pts, fill=guard_col, outline=outline)
    draw.line([pt(6, 0), pt(-4, -22)], fill=(255, 238, 180, 220), width=2)

    # Pommel
    pc = pt(-handle_len - 5, 0)
    draw.ellipse([pc[0] - 9, pc[1] - 9, pc[0] + 9, pc[1] + 9], fill=guard_col, outline=outline, width=2)
    draw.ellipse([pc[0] - 4, pc[1] - 4, pc[0] + 4, pc[1] + 4], fill=(255, 238, 180, 255))

    if tassel:
        t0 = pt(-handle_len - 12, 0)
        t1 = (t0[0] - 10, t0[1] + 22)
        t2 = (t0[0] + 2, t0[1] + 38)
        draw.line([t0, t1, t2], fill=(204, 52, 46, 255), width=5)
        draw.ellipse([t2[0] - 5, t2[1] - 4, t2[0] + 5, t2[1] + 6], fill=(224, 68, 52, 255))


def draw_star(draw: ImageDraw.ImageDraw, x: float, y: float, r_out: float, r_in: float, col: tuple[int, int, int, int]):
    pts = []
    for i in range(8):
        ang = i * math.pi / 4.0
        r = r_out if i % 2 == 0 else r_in
        pts.append((x + math.cos(ang) * r, y + math.sin(ang) * r))
    draw.polygon(pts, fill=col)


def build_skill_icons() -> list[dict]:
    icons_out = []

    # 1. 青锋直刺 (Azure Edge Thrust)
    base, mask = make_icon_badge((82, 226, 245), (14, 34, 52), (10, 22, 34))
    art = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)
    # Speed wind streaks along thrust vector
    d.line([(42, 206), (178, 70)], fill=(78, 228, 248, 180), width=14)
    d.line([(62, 214), (192, 84)], fill=(140, 244, 255, 190), width=8)
    d.line([(36, 184), (156, 64)], fill=(116, 232, 248, 150), width=6)
    # Sharp thrust shockwave chevron rings near blade tip
    d.arc([120, 46, 208, 134], start=190, end=275, fill=(210, 252, 255, 220), width=7)
    d.arc([100, 66, 188, 154], start=185, end=260, fill=(108, 232, 250, 175), width=5)
    # Straight Jian sword piercing diagonally top-right
    draw_jian_sword(d, 96, 160, -45.0, blade_len=136, blade_w=13, handle_len=44, tassel=True)
    # Bright cyan-white piercing tip flare
    draw_star(d, 194, 62, 32, 6, (255, 255, 255, 255))
    draw_star(d, 194, 62, 20, 5, (140, 248, 255, 245))
    ic1 = apply_glow_and_composite(base, mask, art, glow_blur=8.0, glow_strength=0.9)
    ic1.save(EXPORT_DIR / "icon_skill_1_basic.png", optimize=True)
    icons_out.append({"file": "icon_skill_1_basic.png", "title": "青锋直刺", "image": ic1})

    # 2. 游龙穿云 (Wandering Dragon Piercing Clouds)
    base, mask = make_icon_badge((54, 238, 204), (12, 40, 46), (10, 24, 34))
    art = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)
    # Stylized auspicious clouds at bottom-left and top-right
    for cx0, cy0, rad, col in [
        (76, 182, 26, (216, 238, 244, 190)),
        (104, 190, 20, (186, 224, 236, 175)),
        (56, 194, 18, (172, 214, 228, 170)),
        (168, 146, 24, (206, 236, 244, 185)),
        (194, 152, 18, (176, 218, 230, 170)),
    ]:
        d.ellipse([cx0 - rad, cy0 - rad * 0.68, cx0 + rad, cy0 + rad * 0.68], fill=col)
    # Sweeping jade-cyan dragon energy coil spiraling around a diagonal lance thrust
    pts_outer, pts_mid, pts_core = [], [], []
    for i in range(60):
        t = i / 59.0
        bx = 42 + t * 168
        by = 198 - t * 136
        wave = math.sin(t * math.pi * 2.45 - 0.5) * 32.0 * (0.45 + 0.55 * math.sin(t * math.pi))
        pts_outer.append((bx - wave * 0.62, by - wave * 0.78))
        pts_mid.append((bx - wave * 0.55, by - wave * 0.70))
        pts_core.append((bx - wave * 0.50, by - wave * 0.64))
    d.line(pts_outer, fill=(28, 194, 168, 220), width=22, joint="curve")
    d.line(pts_mid, fill=(98, 248, 222, 245), width=12, joint="curve")
    d.line(pts_core, fill=(238, 255, 252, 255), width=4, joint="curve")
    # Piercing sword-qi spear core
    d.line([(44, 206), (206, 56)], fill=(236, 255, 255, 255), width=11)
    d.line([(54, 200), (206, 56)], fill=(255, 255, 255, 255), width=4)
    # Dragon head crest & whiskers near top-right (larger, clearer silhouette at 64x64)
    hx, hy = 182, 78
    # Flowing dragon mane/horn spines
    d.polygon([(hx - 8, hy - 14), (hx - 30, hy - 34), (hx - 4, hy - 22)], fill=(214, 255, 244, 255))
    d.polygon([(hx - 14, hy + 2), (hx - 38, hy - 10), (hx - 10, hy - 8)], fill=(72, 232, 208, 255))
    # Sculpted dragon jaw & snout pointing upper-right
    d.polygon([(hx + 32, hy - 20), (hx + 2, hy - 28), (hx - 20, hy - 10), (hx - 10, hy + 10), (hx + 18, hy + 8)],
              fill=(86, 248, 222, 255), outline=(10, 62, 62, 255))
    d.polygon([(hx + 28, hy - 18), (hx + 2, hy - 22), (hx - 8, hy - 8), (hx + 12, hy - 4)], fill=(230, 255, 250, 255))
    # Glowing amber dragon eye
    d.ellipse([hx - 4, hy - 17, hx + 6, hy - 7], fill=(255, 224, 96, 255), outline=(16, 48, 48, 255))
    # Sweeping whisker curve
    d.line([(hx + 18, hy - 2), (hx + 34, hy + 14), (hx + 24, hy + 28)], fill=(224, 255, 250, 230), width=4, joint="curve")
    draw_star(d, 208, 56, 24, 5, (255, 255, 255, 245))
    ic2 = apply_glow_and_composite(base, mask, art, glow_blur=9.0, glow_strength=0.9)
    ic2.save(EXPORT_DIR / "icon_skill_2_pierce.png", optimize=True)
    icons_out.append({"file": "icon_skill_2_pierce.png", "title": "游龙穿云", "image": ic2})

    # 3. 翠湖横扫 (Cuihu Lake Sweep)
    base, mask = make_icon_badge((58, 218, 152), (12, 42, 36), (8, 24, 24))
    art = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)
    # Bold horizontal sweeping emerald-jade crescent slash arc (180 deg)
    arc_outer, arc_inner = [], []
    for i in range(44):
        t = i / 43.0
        ang = math.radians(192 + t * 156)
        rx_o, ry_o = 98.0, 62.0
        thickness = 40.0 * math.sin(t * math.pi) ** 0.80
        arc_outer.append((128 + math.cos(ang) * rx_o, 148 + math.sin(ang) * ry_o))
        arc_inner.append((128 + math.cos(ang) * (rx_o - thickness), 148 + math.sin(ang) * (ry_o - thickness * 0.72)))
    crescent = arc_outer + arc_inner[::-1]
    d.polygon(crescent, fill=(32, 194, 142, 238))
    # Bright inner rim of water-blade crescent
    arc_in2 = []
    for i in range(44):
        t = i / 43.0
        ang = math.radians(196 + t * 148)
        th2 = 18.0 * math.sin(t * math.pi) ** 0.82
        arc_in2.append((128 + math.cos(ang) * (96 - th2), 148 + math.sin(ang) * (60 - th2 * 0.72)))
    d.polygon(arc_outer[2:-2] + arc_in2[::-1][2:-2], fill=(154, 252, 214, 255))
    d.line(arc_outer[3:-3], fill=(242, 255, 248, 255), width=6, joint="curve")
    # Secondary outer water ripple ribbon
    d.arc([24, 90, 232, 218], start=194, end=346, fill=(76, 232, 186, 175), width=5)
    # Horizontal sweeping Jian blade cutting along the crescent
    draw_jian_sword(d, 74, 140, -10.0, blade_len=130, blade_w=12.5, handle_len=36,
                    blade_light=(235, 255, 246, 255), blade_dark=(78, 178, 148, 255))
    # Splash droplets of Cuihu lake mist
    for sx, sy, sr in [(62, 102, 7), (86, 84, 5), (176, 78, 6), (200, 100, 8), (144, 68, 5), (192, 172, 6), (66, 182, 5)]:
        d.ellipse([sx - sr, sy - sr, sx + sr, sy + sr], fill=(212, 255, 238, 235))
    draw_star(d, 206, 118, 20, 4, (255, 255, 255, 240))
    ic3 = apply_glow_and_composite(base, mask, art, glow_blur=8.5, glow_strength=0.9)
    ic3.save(EXPORT_DIR / "icon_skill_3_sweep.png", optimize=True)
    icons_out.append({"file": "icon_skill_3_sweep.png", "title": "翠湖横扫", "image": ic3})

    # 4. 翠湖剑阵 (Cuihu Sword Formation — Ultimate!)
    base, mask = make_icon_badge((250, 208, 86), (22, 34, 48), (14, 20, 32))
    art = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)
    # Luminous golden Bagua / formation rings
    d.ellipse([44, 44, 212, 212], outline=(248, 204, 88, 220), width=7)
    d.ellipse([58, 58, 198, 198], outline=(98, 246, 218, 205), width=4)
    # Inscribed geometric octagram lines
    oct_pts = [(128 + math.cos(i * math.pi / 4.0) * 76, 128 + math.sin(i * math.pi / 4.0) * 76) for i in range(8)]
    d.polygon([oct_pts[0], oct_pts[2], oct_pts[4], oct_pts[6]], outline=(248, 214, 114, 175), width=3)
    d.polygon([oct_pts[1], oct_pts[3], oct_pts[5], oct_pts[7]], outline=(248, 214, 114, 175), width=3)
    # Central glowing lotus/qi core
    d.ellipse([96, 96, 160, 160], fill=(48, 196, 178, 130))
    d.ellipse([108, 108, 148, 148], fill=(255, 228, 126, 215))
    # 5 symmetrical spirit swords fanned outward/upward!
    for ang_deg, dist, b_len, b_w, b_col_l, b_col_d in [
        (-138, 42, 72, 8.5, (206, 255, 244, 255), (72, 186, 174, 255)),
        (-114, 44, 82, 9.5, (226, 255, 248, 255), (96, 214, 196, 255)),
        (-66,  44, 82, 9.5, (226, 255, 248, 255), (96, 214, 196, 255)),
        (-42,  42, 72, 8.5, (206, 255, 244, 255), (72, 186, 174, 255)),
        (-90,  26, 98, 11.5, (255, 246, 196, 255), (236, 184, 72, 255)),  # hero golden center sword
    ]:
        rad = math.radians(ang_deg)
        sx = 128 + math.cos(rad) * (dist - 12)
        sy = 158 + math.sin(rad) * (dist - 12)
        draw_jian_sword(d, sx, sy, ang_deg, blade_len=b_len, blade_w=b_w, handle_len=24,
                        blade_light=b_col_l, blade_dark=b_col_d,
                        guard_col=(246, 206, 98, 255))
    draw_star(d, 128, 128, 30, 7, (255, 252, 224, 255))
    ic4 = apply_glow_and_composite(base, mask, art, glow_blur=9.0, glow_strength=0.95)
    ic4.save(EXPORT_DIR / "icon_skill_4_ult.png", optimize=True)
    icons_out.append({"file": "icon_skill_4_ult.png", "title": "翠湖剑阵", "image": ic4})

    # 5. 踏雪无痕 (Treading Snow Without Trace)
    base, mask = make_icon_badge((132, 210, 255), (22, 38, 62), (16, 26, 46))
    art = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)
    # Flowing frost-wind ribbons sweeping diagonally upward-right
    for y_off, w, alpha in [(0, 14, 235), (22, 9, 185), (-20, 7, 165)]:
        pts = [(40 + i * 3.6, 188 - i * 1.9 + y_off + math.sin(i * 0.14) * 18.0) for i in range(48)]
        d.line(pts, fill=(196, 238, 255, alpha), width=w, joint="curve")
    # Stylized snow-ripple rings under light stepping boot
    d.ellipse([54, 158, 146, 196], outline=(168, 228, 255, 200), width=5)
    d.ellipse([72, 166, 128, 188], outline=(238, 250, 255, 230), width=4)
    # Graceful Chinese wuxia leaping cloud-sole boot (云履) with flowing ankle ribbon
    ribbon_pts = [(112, 114), (82, 108), (58, 118), (44, 110)]
    d.line(ribbon_pts, fill=(116, 206, 255, 225), width=8, joint="curve")
    d.line([(114, 112), (82, 106), (60, 116)], fill=(230, 248, 255, 235), width=3, joint="curve")
    # Boot silhouette tilted gently upward (mid-stride qinggong!)
    boot_upper = [(112, 92), (144, 86), (148, 120), (168, 128), (190, 122), (194, 136), (174, 152), (124, 156), (104, 142)]
    d.polygon(boot_upper, fill=(238, 246, 255, 255), outline=(22, 42, 72, 255))
    # Dark indigo ankle cuff & sash wrap
    d.polygon([(110, 92), (145, 86), (147, 106), (110, 112)], fill=(44, 78, 118, 255), outline=(20, 36, 62, 255))
    d.line([(112, 106), (146, 100)], fill=(140, 214, 255, 255), width=3)
    # Upturned cloud-sole trim (classic Chinese wuxia shoe)
    d.polygon([(105, 140), (126, 148), (172, 144), (192, 128), (195, 138), (174, 156), (122, 160), (103, 148)],
              fill=(54, 88, 128, 255), outline=(18, 34, 58, 255))
    # Crisp 6-pointed drifting snowflakes
    for fx, fy, fr in [(68, 92, 18), (182, 76, 15), (142, 62, 10), (74, 138, 9)]:
        for k in range(3):
            a = k * math.pi / 3.0
            d.line([(fx - math.cos(a) * fr, fy - math.sin(a) * fr),
                    (fx + math.cos(a) * fr, fy + math.sin(a) * fr)],
                   fill=(242, 252, 255, 250), width=max(3, int(fr * 0.24)))
            d.ellipse([fx - 3, fy - 3, fx + 3, fy + 3], fill=(255, 255, 255, 255))
    ic5 = apply_glow_and_composite(base, mask, art, glow_blur=8.0, glow_strength=0.85)
    ic5.save(EXPORT_DIR / "icon_skill_5_qinggong.png", optimize=True)
    icons_out.append({"file": "icon_skill_5_qinggong.png", "title": "踏雪无痕", "image": ic5})

    # 6. 运功聚气 (Channeling Inner Qi)
    base, mask = make_icon_badge((255, 188, 62), (48, 30, 16), (26, 16, 12))
    art = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(art)
    # Layered golden lotus petals cradling the dan-tian qi core (prominent & legible at 64x64)
    for ang_deg, col in [
        (-62, (214, 124, 30, 235)),
        (62, (214, 124, 30, 235)),
        (-34, (242, 168, 46, 248)),
        (34, (242, 168, 46, 248)),
        (0, (255, 214, 96, 255)),
    ]:
        rad = math.radians(ang_deg)
        tip_x = 128 + math.sin(rad) * 76
        tip_y = 198 - math.cos(rad) * 52
        l_x = 128 + math.sin(rad - 0.56) * 34
        l_y = 198 - math.cos(rad - 0.56) * 24
        r_x = 128 + math.sin(rad + 0.56) * 34
        r_y = 198 - math.cos(rad + 0.56) * 24
        d.polygon([(128, 206), (l_x, l_y), (tip_x, tip_y), (r_x, r_y)], fill=col, outline=(78, 38, 12, 240))
    # Spiraling golden inner-qi meridian ribbons converging into core
    for phase in (0.0, math.pi * 2 / 3, math.pi * 4 / 3):
        pts = []
        for i in range(44):
            t = i / 43.0
            rad_sp = 78.0 * (1.0 - t * 0.78)
            ang = phase + t * math.pi * 2.15
            pts.append((128 + math.cos(ang) * rad_sp, 118 + math.sin(ang) * rad_sp * 0.86))
        d.line(pts, fill=(255, 198, 66, 220), width=11, joint="curve")
        d.line(pts[6:], fill=(255, 244, 184, 245), width=4, joint="curve")
    # Glowing dan-tian core orb
    d.ellipse([86, 76, 170, 160], fill=(255, 166, 36, 150))
    d.ellipse([98, 88, 158, 148], fill=(255, 214, 92, 245))
    d.ellipse([108, 98, 148, 138], fill=(255, 250, 222, 255))
    draw_star(d, 128, 118, 28, 6, (255, 255, 240, 255))
    # Rising golden embers
    for ex, ey, er in [(84, 72, 6), (174, 66, 5), (128, 52, 6), (68, 118, 4), (190, 124, 5)]:
        d.ellipse([ex - er, ey - er, ex + er, ey + er], fill=(255, 236, 154, 240))
    ic6 = apply_glow_and_composite(base, mask, art, glow_blur=9.5, glow_strength=0.95)
    ic6.save(EXPORT_DIR / "icon_skill_6_qi.png", optimize=True)
    icons_out.append({"file": "icon_skill_6_qi.png", "title": "运功聚气", "image": ic6})

    print(f"[skill_icons] PASS | 6 icons exported at 64x64 RGBA")
    return icons_out


# =============================================================================
# 4. Comprehensive QA Preview Board (files/battle-v8-assets-board.png)
# =============================================================================

def load_font(size: int):
    for fp in [
        "/System/Library/Fonts/PingFang.ttc",
        "/System/Library/Fonts/STHeiti Medium.ttc",
        "/System/Library/Fonts/Hiragino Sans GB.ttc",
        "/System/Library/Fonts/Menlo.ttc",
    ]:
        p = Path(fp)
        if p.exists():
            try:
                return ImageFont.truetype(str(p), size=size)
            except Exception:
                continue
    return ImageFont.load_default()


def build_qa_board(dummy_res: dict, p_sw: dict, p_dm: dict, icons: list[dict]):
    W, H = 2048, 1460
    board = Image.new("RGBA", (W, H), (18, 22, 30, 255))
    draw = ImageDraw.Draw(board)
    f_title = load_font(22)
    f_sub = load_font(16)
    f_sm = load_font(13)

    qa = dummy_res["qa"]
    sh = dummy_res["sheet"]
    nrm = dummy_res["normal"]
    sw_sh = np.array(Image.open(SWORDSMAN_SHEET).convert("RGBA"))

    # Header bar
    draw.rectangle([0, 0, W, 56], fill=(12, 16, 24, 255))
    draw.text(
        (24, 15),
        f"v8 战斗美术资产综合质检板  |  木人桩 {qa['size'][0]}x{qa['size'][1]} ({qa['used_colors']}色, 二值Alpha, 0品红, foot_y=92)  |  菱形头像 256x256  |  古风招式图标 64x64 x6",
        fill=(246, 222, 160, 255), font=f_title,
    )

    def draw_dummy_panel(x0: int, y0: int, bg_col: tuple[int, int, int, int], title: str, scale: int = 2):
        tw, th = sh.shape[1] * scale, sh.shape[0] * scale
        draw.text((x0, y0 - 26), title, fill=(224, 232, 244, 255), font=f_sub)
        draw.rectangle([x0 - 2, y0 - 2, x0 + tw + 1, y0 + th + 1], fill=bg_col, outline=(88, 104, 130, 255), width=2)
        sp_img = Image.fromarray(sh, "RGBA").resize((tw, th), Image.Resampling.NEAREST)
        board.alpha_composite(sp_img, (x0, y0))
        # Subtle grid + foot_y=92 red line + center x=32 green line
        for r in range(ROWS):
            ry = y0 + r * CELL_H * scale
            if r > 0:
                draw.line([(x0, ry), (x0 + tw, ry)], fill=(120, 135, 160, 120), width=1)
            fy = y0 + (r * CELL_H + FOOT_Y) * scale
            draw.line([(x0, fy), (x0 + tw, fy)], fill=(238, 48, 48, 210), width=1)
            lbl_col = (240, 245, 255, 210) if bg_col[0] < 100 else (36, 42, 54, 210)
            draw.text((x0 + 5, ry + 4), ROW_LABELS[r].upper(), fill=lbl_col, font=f_sm)
        for c in range(COLS):
            cx_g = x0 + c * CELL_W * scale
            if c > 0:
                draw.line([(cx_g, y0), (cx_g, y0 + th)], fill=(120, 135, 160, 120), width=1)
            cx_m = x0 + (c * CELL_W + CELL_W // 2) * scale
            draw.line([(cx_m, y0), (cx_m, y0 + th)], fill=(36, 198, 86, 175), width=1)
            draw.text((cx_g + 4, y0 + th + 5), COL_LABELS[c], fill=(175, 190, 212, 255), font=f_sm)

    # Row 1: Dark BG, Light BG, Normal Map (each 512x768 @2x)
    draw_dummy_panel(26, 98, (22, 28, 38, 255), "1. 练功木人桩 16帧 — 深色背景 (@2x, 红线 foot_y=92, 绿线 x=32)", 2)
    draw_dummy_panel(566, 98, (226, 232, 240, 255), "2. 练功木人桩 16帧 — 浅色背景 (@2x, 检验0品红溢色/暗轮廓)", 2)

    nx0, ny0 = 1106, 98
    ntw, nth = nrm.shape[1] * 2, nrm.shape[0] * 2
    draw.text((nx0, ny0 - 26), "3. OpenGL 切线法线图 (+X右 +Y上 +Z出, 背景 128,128,255)", fill=(224, 232, 244, 255), font=f_sub)
    draw.rectangle([nx0 - 2, ny0 - 2, nx0 + ntw + 1, ny0 + nth + 1], outline=(88, 104, 130, 255), width=2)
    board.alpha_composite(Image.fromarray(nrm, "RGB").convert("RGBA").resize((ntw, nth), Image.Resampling.NEAREST), (nx0, ny0))

    # Row 1 Right Column: QA Metrics Summary + Palette Swatches
    qx0, qy0 = 1646, 98
    qw, qh = 376, 768
    draw.text((qx0, qy0 - 26), "4. QA 核心指标与木桩色板", fill=(246, 222, 160, 255), font=f_sub)
    draw.rectangle([qx0, qy0, qx0 + qw, qy0 + qh], fill=(24, 30, 42, 255), outline=(88, 104, 130, 255), width=2)
    lines = [
        f"图集尺寸: 256 x 384 (4x4, 单格 64x96)",
        f"Alpha 值域: {{0, 255}} 纯二值 (PASS)",
        f"透明像素 RGB=0: PASS",
        f"品红溢色 (>10 / B-G>6): {qa['magenta_spill_gt10']} / {qa['blue_over_green_gt6']}",
        f"颜色数: {qa['used_colors']} 色 (无抖动锁定)",
        f"站立高 (Col 0): {qa['col0_standing_h_range']} px",
        f"全帧高范围: {qa['all_frames_h_range']} px",
        f"全帧宽范围: {qa['all_frames_w_range']} px",
        f"最小左右边距: {qa['min_margin_lr']} px (0裁边)",
        f"最小顶部边距: {qa['min_margin_top']} px (0裁边)",
        f"foot_y=92 锁底: 16/16 PASS",
        f"底座 X 偏移最大误差: {qa['max_base_cx_err']} px",
        f"同向底座抖动 (px):",
        f"  front={qa['row_base_cx_jitter']['front']}  left={qa['row_base_cx_jitter']['left']}",
        f"  right={qa['row_base_cx_jitter']['right']}  back={qa['row_base_cx_jitter']['back']}",
        f"法线中性背景/Z>=0: PASS",
        f"采样步长: {qa['native_step']} px -> 统一缩放",
    ]
    ty = qy0 + 18
    for ln in lines:
        draw.text((qx0 + 18, ty), ln, fill=(216, 226, 240, 255), font=f_sub)
        ty += 28
    draw.text((qx0 + 18, ty + 14), f"木人桩色板 ({len(dummy_res['palette'])} 色):", fill=(246, 222, 160, 255), font=f_sub)
    pal = dummy_res["palette"]
    lum_ord = np.argsort(0.2126 * pal[:, 0] + 0.7152 * pal[:, 1] + 0.0722 * pal[:, 2])
    sy_base = ty + 48
    for idx, col in enumerate(pal[lum_ord]):
        sr, sc = divmod(idx, 7)
        sx = qx0 + 18 + sc * 48
        sy = sy_base + sr * 48
        draw.rectangle([sx, sy, sx + 42, sy + 42], fill=(int(col[0]), int(col[1]), int(col[2]), 255), outline=(64, 72, 86, 255))

    # Row 2 Left: 1:1 Scale Side-by-Side (Swordsman vs Dummy @3x, shared y=92 ground line!)
    lx0, ly0 = 26, 922
    lw, lh = 660, 496
    draw.text((lx0, ly0 - 28), "5. 侠客 vs 木人桩 1:1 比例同框对比 (@3x, 共享 foot_y=92 地面线)", fill=(246, 222, 160, 255), font=f_sub)
    draw.rectangle([lx0, ly0, lx0 + lw, ly0 + lh], fill=(32, 42, 54, 255), outline=(88, 104, 130, 255), width=2)
    # Subtle snow-courtyard floor band under foot_y
    floor_y = ly0 + 112 + FOOT_Y * 3
    draw.rectangle([lx0 + 2, floor_y, lx0 + lw - 2, ly0 + lh - 2], fill=(56, 66, 78, 255))
    # Compare: Swordsman Right c0, Dummy Left c0 (face-off!), Dummy Front c0, Dummy Left c2 (heavy hit), Dummy Left c3 (broken)
    slots = [
        ("侠客 右朝向\n(74px)", sw_sh[2 * 96:3 * 96, 0:64], 102),
        ("木桩 左立\n(72px)", sh[1 * 96:2 * 96, 0:64], 246),
        ("木桩 前立\n(72px)", sh[0:96, 0:64], 366),
        ("木桩 重击\n(lean)", sh[1 * 96:2 * 96, 2 * 64:3 * 64], 478),
        ("木桩 破损\n(broken)", sh[1 * 96:2 * 96, 3 * 64:4 * 64], 586),
    ]
    for lbl, arr, scx in slots:
        sp = Image.fromarray(arr, "RGBA").resize((64 * 3, 96 * 3), Image.Resampling.NEAREST)
        board.alpha_composite(sp, (lx0 + scx - 96, ly0 + 112))
        draw.line([(lx0 + scx, ly0 + 60), (lx0 + scx, floor_y + 20)], fill=(38, 200, 88, 110), width=1)
        draw.text((lx0 + scx - 36, floor_y + 28), lbl, fill=(224, 232, 244, 255), font=f_sm)
    draw.line([(lx0 + 20, floor_y), (lx0 + lw - 20, floor_y)], fill=(240, 56, 56, 225), width=2)
    draw.line([(lx0 + 20, ly0 + 112 + (FOOT_Y - 74) * 3), (lx0 + lw - 20, ly0 + 112 + (FOOT_Y - 74) * 3)], fill=(86, 178, 255, 170), width=1)
    draw.text((lx0 + 24, ly0 + 112 + (FOOT_Y - 74) * 3 - 20), "侠客顶线 (h=74px)", fill=(120, 200, 255, 255), font=f_sm)

    # Row 2 Center: Two Diamond Portraits (256x256 actual size on dark & light backdrop)
    px0, py0 = 716, 922
    pw, ph = 620, 496
    draw.text((px0, py0 - 28), "6. 古风菱形头像 (256x256 RGBA, 透明外框 + 古铜金双线框)", fill=(246, 222, 160, 255), font=f_sub)
    draw.rectangle([px0, py0, px0 + pw, py0 + ph], fill=(24, 30, 42, 255), outline=(88, 104, 130, 255), width=2)
    # Dark half + Light checkerboard preview strips behind portrait tips to prove clean transparency
    draw.rectangle([px0 + 16, py0 + 20, px0 + 306, py0 + 340], fill=(18, 22, 30, 255), outline=(58, 70, 92, 255))
    draw.rectangle([px0 + 314, py0 + 20, px0 + 604, py0 + 340], fill=(208, 214, 222, 255), outline=(120, 132, 150, 255))
    board.alpha_composite(p_sw["image"], (px0 + 34, py0 + 48))
    board.alpha_composite(p_dm["image"], (px0 + 332, py0 + 48))
    draw.text((px0 + 82, py0 + 312), "portrait_swordsman (暗底)", fill=(224, 232, 244, 255), font=f_sm)
    draw.text((px0 + 390, py0 + 312), "portrait_dummy (浅底)", fill=(34, 42, 56, 255), font=f_sm)
    # Small 128x128 HUD size previews at bottom
    p_sw_sm = p_sw["image"].resize((112, 112), Image.Resampling.LANCZOS)
    p_dm_sm = p_dm["image"].resize((112, 112), Image.Resampling.LANCZOS)
    draw.rectangle([px0 + 16, py0 + 354, px0 + 604, py0 + 482], fill=(20, 26, 36, 255), outline=(58, 70, 92, 255))
    board.alpha_composite(p_sw_sm, (px0 + 110, py0 + 362))
    draw.text((px0 + 236, py0 + 402), "VS  (HUD 实装缩略)", fill=(246, 222, 160, 255), font=f_sub)
    board.alpha_composite(p_dm_sm, (px0 + 398, py0 + 362))

    # Row 2 Right: 6 Wuxia Skill Icons (shown at 2x 128x128 AND actual 1x 64x64!)
    ix0, iy0 = 1366, 922
    iw, ih = 656, 496
    draw.text((ix0, iy0 - 28), "7. 6 枚国风武侠招式图标 (上方 2x=128px, 下方 1x=64px 实战尺寸)", fill=(246, 222, 160, 255), font=f_sub)
    draw.rectangle([ix0, iy0, ix0 + iw, iy0 + ih], fill=(22, 26, 36, 255), outline=(88, 104, 130, 255), width=2)
    for idx, ic in enumerate(icons):
        rr, cc = divmod(idx, 3)
        gx = ix0 + 34 + cc * 204
        gy = iy0 + 20 + rr * 176
        big = ic["image"].resize((128, 128), Image.Resampling.NEAREST)
        board.alpha_composite(big, (gx + 26, gy))
        draw.text((gx + 54, gy + 132), ic["title"], fill=(246, 224, 172, 255), font=f_sub)
        draw.text((gx + 16, gy + 152), ic["file"].replace("icon_", "").replace(".png", ""), fill=(168, 182, 204, 255), font=f_sm)

    # Actual 1x 64x64 hotbar strip along the bottom of panel 7
    hb_y = iy0 + 382
    draw.rectangle([ix0 + 18, hb_y, ix0 + iw - 18, hb_y + 96], fill=(14, 18, 26, 255), outline=(146, 114, 62, 255), width=2)
    draw.text((ix0 + 30, hb_y + 6), "1:1 战斗底栏实战模拟 (64x64):", fill=(214, 194, 146, 255), font=f_sm)
    for idx, ic in enumerate(icons):
        board.alpha_composite(ic["image"], (ix0 + 78 + idx * 86, hb_y + 24))

    QA_BOARD_PATH.parent.mkdir(parents=True, exist_ok=True)
    board.save(QA_BOARD_PATH, optimize=True)
    print(f"[qa_board] Saved {QA_BOARD_PATH} ({QA_BOARD_PATH.stat().st_size / 1024:.1f} KB)")


def export_to_godot():
    GODOT_TEX_DIR.mkdir(parents=True, exist_ok=True)
    files = [
        "wood_dummy_sheet.png",
        "wood_dummy_normal.png",
        "portrait_swordsman.png",
        "portrait_dummy.png",
        "icon_skill_1_basic.png",
        "icon_skill_2_pierce.png",
        "icon_skill_3_sweep.png",
        "icon_skill_4_ult.png",
        "icon_skill_5_qinggong.png",
        "icon_skill_6_qi.png",
    ]
    for fn in files:
        shutil.copy2(EXPORT_DIR / fn, GODOT_TEX_DIR / fn)
    print(f"[godot_export] Copied {len(files)} PNGs -> {GODOT_TEX_DIR}")


def main():
    EXPORT_DIR.mkdir(parents=True, exist_ok=True)
    dummy_res = process_wood_dummy()

    # Crop boxes calibrated to frame head + shoulders heroically inside the 45-deg diamond
    # Raw swordsman subj: y=[77,986], x=[136,834] (cx=485) -> hair bun top well below N vertex!
    p_sw = build_diamond_portrait(
        PORTRAIT_SW_RAW,
        "portrait_swordsman.png",
        crop_box=(-0.07, -0.07, 1.01, 1.01),
        inner_glow_tint=(86, 152, 168),
        head_offset_y=0.035,
    )
    # Raw dummy subj: y=[71,969], x=[184,754] (cx=469) -> head + wooden arms centered heroically!
    p_dm = build_diamond_portrait(
        PORTRAIT_DM_RAW,
        "portrait_dummy.png",
        crop_box=(-0.05, -0.03, 0.99, 1.01),
        inner_glow_tint=(176, 118, 62),
        head_offset_y=0.045,
    )

    icons = build_skill_icons()

    # Write manifest json
    manifest = {
        "schema": "battle_v8_assets",
        "wood_dummy": {
            "sheet": "wood_dummy_sheet.png",
            "normal": "wood_dummy_normal.png",
            "size": [256, 384],
            "grid": [4, 4],
            "cell_size": [64, 96],
            "foot_y": FOOT_Y,
            "anchor_x": CELL_W // 2,
            "rows": ROW_LABELS,
            "cols": COL_LABELS,
            "qa": dummy_res["qa"],
            "frames": dummy_res["frames"],
        },
        "portraits": {
            "swordsman": "portrait_swordsman.png",
            "dummy": "portrait_dummy.png",
            "size": [256, 256],
            "format": "RGBA diamond frame, transparent outer",
        },
        "skill_icons": [
            {"file": ic["file"], "title": ic["title"], "size": [64, 64]}
            for ic in icons
        ],
    }
    manifest_text = json.dumps(manifest, indent=2, ensure_ascii=False)
    (EXPORT_DIR / "battle_v8_assets.json").write_text(manifest_text, encoding="utf-8")
    (WORK_DIR / "battle_v8_assets.json").write_text(manifest_text, encoding="utf-8")

    build_qa_board(dummy_res, p_sw, p_dm, icons)
    export_to_godot()


if __name__ == "__main__":
    main()
