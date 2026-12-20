#!/usr/bin/env python3
"""
Route 1 / Route C v5 Industrial Pixel-Art Action Pipeline:
Cleans, normalizes, anchors, palette-locks, and generates OpenGL tangent normal maps
for the white-robed swordsman multi-action pack:
  - swordsman_run_sheet.png     / swordsman_run_normal.png     (4x4, 64x96 or 80x96)
  - swordsman_combat_sheet.png  / swordsman_combat_normal.png  (4x4, 128x96 = 512x384)
  - swordsman_sit_sheet.png     / swordsman_sit_normal.png     (4x3, 64x96  = 256x288)
  - swordsman_channel_sheet.png / swordsman_channel_normal.png (4x4, 80x96  = 320x384)

Strict invariants:
  - Exact 4-border flood-fill magenta removal + interior pure-magenta loop removal
  - 1px halo trim + 1px despill preserving dark brown outlines
  - Valley / connected-component segmentation (NEVER hard W/4 cuts!)
  - Preserves detached sword qi spark fragments belonging to combat cell
  - Phase-locked native pixel grid sampling + EPX Scale2x + crisp nearest resampling
  - Head-proportion-locked UNIFORM scale per sheet (never stretches crouch/sit to 74px!)
  - Torso/head centroid X centering (excludes outstretched sword blades & cyan slash qi!)
  - Pure binary alpha {0, 255}, RGB=(0,0,0) wherever alpha==0
  - Walk 42-color anchor palette + minimal dedicated accent colors (blade/qi/celadon/slate)
  - OpenGL tangent normal map (+X right, +Y up, +Z out, bg=(128,128,255), alpha aligned)
"""

from __future__ import annotations

from collections import deque
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = Path("/Users/kaihe/projects/2dhd")
RAW_DIR = ROOT / "assets_build/08_char_actions_v5/raw"
WALK_SHEET = ROOT / "demos/godot-cuihu/assets/textures/swordsman_sheet.png"
WALK_NORMAL = ROOT / "demos/godot-cuihu/assets/textures/swordsman_normal.png"

EXPORT_DIR = ROOT / "assets_build/exports/char_actions_v5"
GODOT_TEX_DIR = ROOT / "demos/godot-cuihu/assets/textures"
PREVIEW_JPG = ROOT / "assets_build/previews/char_v5_actions_board.jpg"
WORK_DIR = ROOT / "assets_build/08_char_actions_v5"

FOOT_Y = 92
CELL_H = 96

# Minimal accent colors strictly for features absent in Walk's 42-color robe/skin/hair palette
SLATE_TROUSER_ACCENTS = [
    (116, 120, 128),  # muted slate trouser shadow
    (148, 152, 160),  # muted slate trouser mid
]
COMBAT_BLADE_QI_ACCENTS = [
    (112, 128, 148),  # crisp dark steel blade edge (high readability on light & dark bgs)
    (158, 174, 194),  # mid steel blade
    (178, 205, 219),  # outer cyan qi
    (195, 223, 230),  # mid cyan qi
    (227, 245, 249),  # bright cyan-white qi
    (250, 252, 252),  # core qi highlight
]
SIT_CELADON_ACCENTS = [
    (120, 136, 124),  # celadon rim shadow
    (156, 180, 152),  # celadon glaze mid
    (196, 218, 186),  # celadon highlight
]

ACTION_SPECS = {
    "run": {
        "raw": RAW_DIR / "swordsman_run_raw.jpg",
        "sheet_name": "swordsman_run_sheet.png",
        "normal_name": "swordsman_run_normal.png",
        "rows": 4,
        "cols": 4,
        "row_labels": ["front", "left", "right", "back"],
        "cell_w": 80,  # 80x96 guarantees generous zero-clipping margins for forward lean + flowing ribbons + kicked boots
        "native_step": 5.20,
        "accents": SLATE_TROUSER_ACCENTS,
        "preserve_small_sparks": False,
        "is_combat": False,
        # Head-proportion-locked scale matched to Walk (natural leaning height ~68-72px, never stretched to 74px!)
        "ref_row_col": (0, 0),
        "target_standing_h": None,
    },
    "combat": {
        "raw": RAW_DIR / "swordsman_combat_raw.jpg",
        "sheet_name": "swordsman_combat_sheet.png",
        "normal_name": "swordsman_combat_normal.png",
        "rows": 4,
        "cols": 4,
        "row_labels": ["front", "left", "right", "back"],
        "cell_w": 128,
        "native_step": 4.26,
        "accents": SLATE_TROUSER_ACCENTS + COMBAT_BLADE_QI_ACCENTS,
        "preserve_small_sparks": True,
        "is_combat": True,
        "ref_row_col": (0, 0),
        "target_standing_h": 74.0,
    },
    "sit": {
        "raw": RAW_DIR / "swordsman_sit_raw.jpg",
        "sheet_name": "swordsman_sit_sheet.png",
        "normal_name": "swordsman_sit_normal.png",
        "rows": 3,
        "cols": 4,
        "row_labels": ["right", "left", "front"],
        "cell_w": 64,
        "native_step": 3.60,
        "accents": SLATE_TROUSER_ACCENTS + SIT_CELADON_ACCENTS,
        "preserve_small_sparks": False,
        "is_combat": False,
        "ref_row_col": (2, 0),  # front row is row 2 in sit sheet
        "target_standing_h": None,  # calibrated strictly by Walk head height & head width!
    },
    "channel": {
        "raw": RAW_DIR / "swordsman_channel_raw.jpg",
        "sheet_name": "swordsman_channel_sheet.png",
        "normal_name": "swordsman_channel_normal.png",
        "rows": 4,
        "cols": 4,
        "row_labels": ["front", "left", "right", "back"],
        "cell_w": 80,  # 80x96 = 320x384 guarantees generous zero-clipping margins for flaring sleeves, billowing robe & flying ribbons
        "native_step": 4.155,
        "accents": SLATE_TROUSER_ACCENTS,
        "preserve_small_sparks": False,
        "is_combat": False,
        # Head-proportion-locked scale matched to Walk (horse-stance channeling sits naturally at ~68-72px, never big-head!)
        "ref_row_col": (0, 0),
        "target_standing_h": None,
    },
}


def load_walk_palette() -> np.ndarray:
    im = np.array(Image.open(WALK_SHEET).convert("RGBA"))
    mask = im[:, :, 3] > 0
    cols = np.unique(im[mask, :3], axis=0)
    assert len(cols) == 42, f"Expected 42 walk colors, got {len(cols)}"
    return cols.astype(np.uint8)


def extract_fullsheet_fg_mask(rgb_u8: np.ndarray, preserve_small_sparks: bool = False) -> np.ndarray:
    """
    Border flood-fill magenta (#FF00FF) removal + enclosed pure-magenta hole removal
    (handles arm gaps, between legs, and inside looping slash arcs).
    """
    h, w, _ = rgb_u8.shape
    rgb = rgb_u8.astype(np.float32)
    mag_score = 0.5 * (rgb[:, :, 0] + rgb[:, :, 2]) - rgb[:, :, 1]
    bg_dist = np.linalg.norm(rgb - np.array([255.0, 0.0, 255.0], dtype=np.float32), axis=2)

    # Candidate magenta background pixels for border flood-fill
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

    # Also remove strictly enclosed pure-magenta holes (under arms, between legs, inside slash loops)
    pure_mag_hole = (mag_score > 100.0) & (bg_dist < 90.0)
    bg_mask |= pure_mag_hole

    # Also dilate interior holes 1px ONLY into strong magenta bleed so holes have clean outlines
    hole_halo = ndimage.binary_dilation(pure_mag_hole, iterations=1) & (mag_score > 50.0)
    bg_mask |= hole_halo

    fg = ~bg_mask

    # Filter out pure JPEG magenta specks outside sprites (while preserving cyan combat sparks!)
    lab, ncomp = ndimage.label(fg, structure=np.ones((3, 3), dtype=bool))
    if ncomp > 0:
        sizes = np.bincount(lab.ravel())
        sizes[0] = 0
        keep = np.zeros(ncomp + 1, dtype=bool)
        for cid in range(1, ncomp + 1):
            sz = sizes[cid]
            if sz >= 120:
                keep[cid] = True
            elif preserve_small_sparks and sz >= 2:
                # Keep small detached combat qi spark only if cyan/white, NOT pink/magenta noise
                comp_px = rgb[lab == cid]
                mean_mag = float(np.mean(0.5 * (comp_px[:, 0] + comp_px[:, 2]) - comp_px[:, 1]))
                mean_cyan = float(np.mean(comp_px[:, 2] - comp_px[:, 0]))
                mean_lum = float(np.mean(comp_px))
                if mean_mag < 8.0 and (mean_cyan >= -5.0 or mean_lum > 180.0):
                    keep[cid] = True
        fg = keep[lab]

    return fg


def clean_cell_edges_and_despill(cell_rgb_u8: np.ndarray, cell_fg: np.ndarray) -> np.ndarray:
    """
    Strip genuine magenta JPEG halo on silhouette edge while preserving dark brown outlines,
    and clamp residual magenta tint on the outermost 1px rim.
    """
    h, w, _ = cell_rgb_u8.shape
    rgb = cell_rgb_u8.astype(np.float32).copy()
    fg = cell_fg.copy()

    mag_score = 0.5 * (rgb[:, :, 0] + rgb[:, :, 2]) - rgb[:, :, 1]
    bg_dist = np.linalg.norm(rgb - np.array([255.0, 0.0, 255.0], dtype=np.float32), axis=2)

    # Pass 1: trim strongly magenta-contaminated outer pixels
    for _ in range(2):
        er = ndimage.binary_erosion(fg, structure=np.ones((3, 3), dtype=bool), border_value=0)
        edge = fg & (~er)
        halo = edge & ((mag_score > 28.0) | (bg_dist < 148.0))
        # Do NOT trim bright neutral/cyan pixels
        is_cyan_or_white = (rgb[:, :, 1] > 185) & (rgb[:, :, 2] > 195) & (mag_score < 22)
        halo = halo & (~is_cyan_or_white)
        if not np.any(halo):
            break
        fg[halo] = False

    # Pass 2: despill subtle magenta tint on remaining outermost 2px silhouette ring
    er2 = ndimage.binary_erosion(fg, structure=np.ones((3, 3), dtype=bool), border_value=0)
    edge1 = fg & (~er2)
    er3 = ndimage.binary_erosion(er2, structure=np.ones((3, 3), dtype=bool), border_value=0)
    edge2 = er2 & (~er3)

    spill1 = edge1 & (mag_score > 5.0)
    if np.any(spill1):
        g = rgb[spill1, 1]
        # Shift R & B down toward G (dark outlines stay dark brown/neutral, never pink!)
        rgb[spill1, 0] = np.minimum(rgb[spill1, 0], g + 7.0)
        rgb[spill1, 2] = np.minimum(rgb[spill1, 2], g + 5.0)

    spill2 = edge2 & (mag_score > 14.0)
    if np.any(spill2):
        g = rgb[spill2, 1]
        rgb[spill2, 0] = np.minimum(rgb[spill2, 0], g + 12.0)
        rgb[spill2, 2] = np.minimum(rgb[spill2, 2], g + 10.0)

    # Extra safety: any dark outline pixel anywhere with B > R + 6 & R > G + 6 becomes neutral dark brown
    lum = 0.2126 * rgb[:, :, 0] + 0.7152 * rgb[:, :, 1] + 0.0722 * rgb[:, :, 2]
    pink_outline = fg & (lum < 85.0) & (mag_score > 12.0)
    if np.any(pink_outline):
        g = rgb[pink_outline, 1]
        rgb[pink_outline, 0] = np.minimum(rgb[pink_outline, 0], g + 10.0)
        rgb[pink_outline, 2] = np.minimum(rgb[pink_outline, 2], g + 6.0)

    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[fg, :3] = np.clip(np.round(rgb[fg]), 0, 255).astype(np.uint8)
    out[fg, 3] = 255
    return out


def find_runs_with_merge(proj_bool: np.ndarray, expected_count: int, max_merge_gap: int = 8) -> list[tuple[int, int]]:
    """Find contiguous foreground runs, merging tiny internal gaps (e.g. detached slash sparks)."""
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

    # First merge tiny gaps
    merged: list[list[int]] = []
    for r in runs:
        if merged and (r[0] - merged[-1][1] - 1) <= max_merge_gap:
            merged[-1][1] = r[1]
        else:
            merged.append(r)

    # If still more than expected, greedily merge smallest gap until len == expected_count
    while len(merged) > expected_count:
        gaps = [merged[i + 1][0] - merged[i][1] - 1 for i in range(len(merged) - 1)]
        idx = int(np.argmin(gaps))
        merged[idx][1] = merged[idx + 1][1]
        merged.pop(idx + 1)

    return [(a, b) for a, b in merged]


def segment_cells_valley(
    rgb_u8: np.ndarray, fg_full: np.ndarray, rows: int, cols: int
) -> list[list[tuple[int, int, int, int]]]:
    """
    Valley & connected-region segmentation: guarantees ZERO clipping of outstretched sword tips
    or detached slash arc sparks. Returns cell raw bboxes (y0, y1, x0, x1) inclusive-exclusive.
    """
    h, w = fg_full.shape
    y_runs = find_runs_with_merge(fg_full.sum(axis=1) > 0, rows, max_merge_gap=10)
    assert len(y_runs) == rows, f"Expected {rows} row runs, got {len(y_runs)}: {y_runs}"

    # Compute row mid-valley boundaries so full vertical pad is preserved
    y_bounds = [0]
    for r in range(rows - 1):
        y_bounds.append((y_runs[r][1] + y_runs[r + 1][0]) // 2 + 1)
    y_bounds.append(h)

    grid: list[list[tuple[int, int, int, int]]] = []
    for r in range(rows):
        ry0, ry1 = y_bounds[r], y_bounds[r + 1]
        row_fg = fg_full[ry0:ry1, :]
        x_runs = find_runs_with_merge(row_fg.sum(axis=0) > 0, cols, max_merge_gap=14)
        assert len(x_runs) == cols, f"Row {r}: expected {cols} col runs, got {len(x_runs)}: {x_runs}"

        x_bounds = [0]
        for c in range(cols - 1):
            x_bounds.append((x_runs[c][1] + x_runs[c + 1][0]) // 2 + 1)
        x_bounds.append(w)

        row_boxes = []
        for c in range(cols):
            cx0, cx1 = x_bounds[c], x_bounds[c + 1]
            # Tighten around fg with 4px breathing pad (for grid phase sampling)
            sub_fg = fg_full[ry0:ry1, cx0:cx1]
            ys, xs = np.where(sub_fg)
            assert len(ys) > 0, f"Empty cell r{r}c{c}"
            pad = 4
            by0 = max(ry0, ry0 + int(ys.min()) - pad)
            by1 = min(ry1, ry0 + int(ys.max()) + 1 + pad)
            bx0 = max(cx0, cx0 + int(xs.min()) - pad)
            bx1 = min(cx1, cx0 + int(xs.max()) + 1 + pad)
            row_boxes.append((by0, by1, bx0, bx1))
        grid.append(row_boxes)
    return grid


def find_optimal_grid_phase(cell_rgb: np.ndarray, cell_fg: np.ndarray, step: float) -> tuple[float, float]:
    """Find sub-pixel grid phase (px, py) in [0, step) where sample centers minimize FG gradient."""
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
        if len(xs) == 0:
            continue
        e = float(np.mean(gx_1d[xs]))
        if e < best_ex:
            best_ex, best_px = e, float(px)

    best_py, best_ey = 0.0, 1e18
    for py in np.linspace(0.0, step - 0.05, 32):
        ys = np.round(py + np.arange(0, int((h - py) / step)) * step).astype(int)
        ys = ys[(ys >= 1) & (ys < h - 1)]
        if len(ys) == 0:
            continue
        e = float(np.mean(gy_1d[ys]))
        if e < best_ey:
            best_ey, best_py = e, float(py)

    return best_px, best_py


def sample_phase_locked_native(fg_rgba: np.ndarray, px: float, py: float, step: float) -> np.ndarray:
    """Sample cell at phase-locked native pixel centers without mixel blending."""
    h, w, _ = fg_rgba.shape
    ys = np.round(py + np.arange(0, int((h - py) / step) + 1) * step).astype(int)
    xs = np.round(px + np.arange(0, int((w - px) / step) + 1) * step).astype(int)
    ys = ys[(ys >= 0) & (ys < h)]
    xs = xs[(xs >= 0) & (xs < w)]

    grid = fg_rgba[np.ix_(ys, xs)].copy()
    oy, ox = np.where(grid[:, :, 3] > 0)
    return grid[oy.min():oy.max() + 1, ox.min():ox.max() + 1]


def epix_scale2x_rgba(img: np.ndarray) -> np.ndarray:
    """Scale2x / EPX pixel-art 2x upscaler: resolves diagonal contours cleanly."""
    h, w, c = img.shape
    out = np.zeros((h * 2, w * 2, c), dtype=np.uint8)
    p = np.pad(img, ((1, 1), (1, 1), (0, 0)), mode="constant", constant_values=0)
    P = p[1:-1, 1:-1]
    A = p[0:-2, 1:-1]
    B = p[1:-1, 2:]
    C = p[1:-1, 0:-2]
    D = p[2:, 1:-1]

    def eq(x, y):
        both_t = (x[:, :, 3] == 0) & (y[:, :, 3] == 0)
        both_o = (
            (x[:, :, 3] > 0)
            & (y[:, :, 3] > 0)
            & (np.sum(np.abs(x[:, :, :3].astype(np.int16) - y[:, :, :3].astype(np.int16)), axis=2) <= 18)
        )
        return both_t | both_o

    cond = (~eq(C, B)) & (~eq(A, D))
    E0 = np.where((cond & eq(C, A))[:, :, None], A, P)
    E1 = np.where((cond & eq(A, B))[:, :, None], B, P)
    E2 = np.where((cond & eq(C, D))[:, :, None], C, P)
    E3 = np.where((cond & eq(D, B))[:, :, None], D, P)

    out[0::2, 0::2] = E0
    out[0::2, 1::2] = E1
    out[1::2, 0::2] = E2
    out[1::2, 1::2] = E3
    return out


def compute_core_body_mask(sprite_rgba: np.ndarray) -> np.ndarray:
    """
    Identify core character body (head + hair + robe + boots), STRICTLY EXCLUDING
    cool steel sword blades and cyan/white slash qi arcs!
    """
    alpha = sprite_rgba[:, :, 3] > 0
    rgb = sprite_rgba[:, :, :3].astype(np.float32)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    # Exclude cyan/steel sword & slash qi
    is_qi_or_blade = (b > r + 10.0) & (g > r + 2.0)
    # Also exclude pure bright white slash glow separated from warm white robe (robe has R >= B)
    is_cool_white = (r > 210.0) & (g > 225.0) & (b > 228.0) & (b >= r + 3.0)
    body = alpha & (~is_qi_or_blade) & (~is_cool_white)
    # Keep the largest connected component (the swordsman's body itself!)
    lab, n = ndimage.label(body, structure=np.ones((3, 3), dtype=bool))
    if n > 1:
        sz = np.bincount(lab.ravel())
        sz[0] = 0
        body = lab == int(np.argmax(sz))
    return body if np.any(body) else alpha


def compute_head_torso_center_x(sprite_rgba: np.ndarray, is_side: bool = False) -> float:
    """
    Compute robust horizontal center X of the character's HEAD + UPPER TORSO,
    immune to outstretched swords, cyan slash arcs, fluttering headband ribbons, or diagonal scabbards!
    """
    body = compute_core_body_mask(sprite_rgba)
    ys, xs = np.where(body)
    y0, y1 = int(ys.min()), int(ys.max())
    bh = y1 - y0 + 1
    rgb = sprite_rgba[:, :, :3].astype(np.float32)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]

    # Priority 1: Face skin centroid inside top 42% of body (rock-solid head center in front/side views!)
    # For front/back views, hair+upper-body median X is exact symmetry axis.
    # For side views, hair bun sticks out back so use face+front-of-head & torso!
    top_band = np.zeros_like(body)
    top_band[y0:y0 + int(bh * 0.44), :] = True
    skin = (
        body
        & top_band
        & (r > 190.0)
        & (g > 135.0)
        & (r > g)
        & (g > b)
        & ((r - b) > 35.0)
        & ((r - g) < 82.0)
    )
    lab, n = ndimage.label(skin)
    has_face = False
    face_cx = None
    if n > 0:
        sz = np.bincount(lab.ravel())
        sz[0] = 0
        if sz.max() >= 15:
            fys, fxs = np.where(lab == int(np.argmax(sz)))
            face_cx = float(np.mean(fxs))
            has_face = True

    # Core head+torso band (skip top bun peak, skip fluttering lower legs/sword tips)
    ht_y0 = y0 + int(bh * 0.14)
    ht_y1 = y0 + int(bh * 0.62)
    ht_band = body[ht_y0:ht_y1, :]
    # For each row inside head+torso, take horizontal median of pixels within main dense body
    row_centers = []
    for ry in range(ht_band.shape[0]):
        rxs = np.where(ht_band[ry])[0]
        if len(rxs) >= 8:
            # Trim extreme protruding arms/ribbons by keeping central 80% of pixel span
            lo, hi = np.percentile(rxs, [12, 88])
            core = rxs[(rxs >= lo) & (rxs <= hi)]
            if len(core):
                row_centers.append(float(np.median(core)))
    torso_cx = float(np.median(row_centers)) if row_centers else float(np.mean(xs))

    # Blend carefully:
    # - In front/back combat, torso_cx is dead-center between shoulders and hips even when arms thrust out!
    # - In side combat, torso_cx is slightly pulled backward by ponytail/scabbard, so anchoring closer to head
    #   (weighted toward upper chest & face) keeps head super steady!
    if has_face and is_side:
        # In side view face is ~3-4px ahead of head center; blend face slightly back toward torso center
        return 0.65 * torso_cx + 0.35 * face_cx
    elif has_face:
        return 0.72 * torso_cx + 0.28 * face_cx
    return torso_cx


def measure_head_metrics_on_sprite(rgba: np.ndarray) -> dict:
    """Measure head_h (top of bun to chin outline) and head_w (median hair width at face level)."""
    body = compute_core_body_mask(rgba)
    ys, _ = np.where(body)
    top, bot = int(ys.min()), int(ys.max())
    fh = bot - top + 1
    rgb = rgba[top:top + int(fh * 0.52), :, :3].astype(np.float32)
    sm = body[top:top + int(fh * 0.52), :]
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]

    skin = sm & (r > 195) & (g > 145) & (b > 105) & (r - b > 35) & (r - g < 80) & (g - b > 8)
    lab, n = ndimage.label(skin[:int(fh * 0.44)])
    if n == 0:
        return {"tot_h": fh, "head_h": int(fh * 0.42), "head_w": 0}
    sz = np.bincount(lab.ravel())
    sz[0] = 0
    fys, fxs = np.where(lab == int(np.argmax(sz)))
    fy0, fy1, fx0, fx1 = int(fys.min()), int(fys.max()), int(fxs.min()), int(fxs.max())

    # Scan horizontal continuous hair+face span on face rows
    row_ws = []
    for dy in range(fy0, fy1 + 1):
        row = sm[dy]
        lx = fx0
        while lx > 0 and row[lx - 1]:
            lx -= 1
        rx = fx1
        while rx < len(row) - 1 and row[rx + 1]:
            rx += 1
        row_ws.append(rx - lx + 1)
    head_w = int(np.median(row_ws))

    # Chin y: walk down from fy1 to dark chin outline
    cx = (fx0 + fx1) // 2
    chin_y = fy1
    while chin_y < rgb.shape[0] - 1 and np.mean(rgb[chin_y, max(0, cx - 2):cx + 3]) > 95:
        chin_y += 1
    head_h = chin_y + 1
    return {"tot_h": fh, "head_h": head_h, "head_w": head_w, "face_w": fx1 - fx0 + 1, "face_h": fy1 - fy0 + 1}


def resample_epx_to_scale(sprite: np.ndarray, scale: float, preserve_small_sparks: bool) -> np.ndarray:
    """Nearest-centroid resampling of Scale2x sprite by exact uniform float scale."""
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

    # Remove only isolated 1px debris (keep detached qi sparks on combat sheet!)
    mask = out_fg[:, :, 3] > 0
    lab, n = ndimage.label(mask, structure=np.ones((3, 3), dtype=bool))
    if n > 1:
        sz = np.bincount(lab.ravel())
        sz[0] = 0
        min_keep = 2 if preserve_small_sparks else max(10, int(sz.max() * 0.03))
        keep = np.zeros(n + 1, dtype=bool)
        for cid in range(1, n + 1):
            if sz[cid] >= min_keep:
                keep[cid] = True
        out_fg[~keep[lab]] = 0

    oy, ox = np.where(out_fg[:, :, 3] > 0)
    return out_fg[oy.min():oy.max() + 1, ox.min():ox.max() + 1]


def place_in_cell(
    cropped: np.ndarray, cell_w: int, is_side: bool = False
) -> tuple[np.ndarray, dict]:
    """Place resampled sprite into (CELL_H, cell_w) locked to y=FOOT_Y (92) and centered on torso/head X."""
    fh, fw, _ = cropped.shape
    cx = compute_head_torso_center_x(cropped, is_side=is_side)
    target_cx = cell_w // 2
    dst_x0 = int(round(target_cx - cx))
    dst_y1 = FOOT_Y + 1
    dst_y0 = dst_y1 - fh

    clipped = False
    if dst_x0 < 1 or dst_x0 + fw > cell_w - 1 or dst_y0 < 1:
        clipped = True

    cell = np.zeros((CELL_H, cell_w, 4), dtype=np.uint8)
    # Copy safely (if clipped, caller will inspect & widen cell_w!)
    sy0 = max(0, 1 - dst_y0)
    sx0 = max(0, 0 - dst_x0)
    dy0 = max(1, dst_y0)
    dx0 = max(0, dst_x0)
    ch_copy = min(fh - sy0, dst_y1 - dy0)
    cw_copy = min(fw - sx0, cell_w - dx0)
    if ch_copy > 0 and cw_copy > 0:
        cell[dy0:dy0 + ch_copy, dx0:dx0 + cw_copy] = cropped[sy0:sy0 + ch_copy, sx0:sx0 + cw_copy]

    oy, ox = np.where(cell[:, :, 3] > 0)
    final_cx = compute_head_torso_center_x(cell, is_side=is_side)
    meta = {
        "h": int(oy.max() - oy.min() + 1),
        "w": int(ox.max() - ox.min() + 1),
        "y_min": int(oy.min()),
        "y_max": int(oy.max()),
        "x_min": int(ox.min()),
        "x_max": int(ox.max()),
        "body_cx": round(final_cx, 2),
        "target_cx": target_cx,
        "clipped": clipped,
        "margin_left": int(ox.min()),
        "margin_right": int(cell_w - 1 - ox.max()),
    }
    return cell, meta


def nearest_palette_redmean(px_f32: np.ndarray, pal_u8: np.ndarray) -> np.ndarray:
    """Nearest color lookup in perceptual Redmean weighted RGB space."""
    if len(px_f32) == 0:
        return np.zeros((0, 3), dtype=np.uint8)
    pal = pal_u8.astype(np.float32)
    out_rgb = np.empty((len(px_f32), 3), dtype=np.uint8)
    chunk = 8192
    for i in range(0, len(px_f32), chunk):
        px = px_f32[i:i + chunk]
        rmean = 0.5 * (px[:, None, 0] + pal[None, :, 0])
        dr = px[:, None, 0] - pal[None, :, 0]
        dg = px[:, None, 1] - pal[None, :, 1]
        db = px[:, None, 2] - pal[None, :, 2]
        d2 = (2.0 + rmean / 256.0) * dr * dr + 4.0 * dg * dg + (2.0 + (255.0 - rmean) / 256.0) * db * db
        out_rgb[i:i + chunk] = pal_u8[np.argmin(d2, axis=1)]
    return out_rgb


def quantize_to_anchor_palette(
    sheet: np.ndarray, walk_pal: np.ndarray, action_name: str
) -> np.ndarray:
    """
    Hue-gated anchor palette quantization (zero dithering, ZERO color leak onto Walk robe/collar!):
    - Character body (robe, collar, skin, hair, belt, boots, scabbard) snaps STRICTLY to Walk's 42 colors.
    - Slate trouser accents ONLY match genuine cool-gray pixels (b > r + 3).
    - Combat steel/cyan accents ONLY match genuine cool blade/qi pixels (b > r + 6 or bright cool white).
    - Sit celadon accents ONLY match genuine greenish teacup pixels (g > r + 4 and g >= b - 3).
    """
    out = np.zeros_like(sheet)
    mask = sheet[:, :, 3] > 0
    op = sheet[mask, :3].astype(np.float32)
    r, g, b = op[:, 0], op[:, 1], op[:, 2]

    # Default: every character pixel snaps strictly to Walk's exact 42-color palette
    out_rgb = nearest_palette_redmean(op, walk_pal)

    # Gate 1: Genuine cool-slate trouser pixels (lower contrast neutral blue-gray)
    slate_pal = np.array(SLATE_TROUSER_ACCENTS, dtype=np.uint8)
    is_slate = (b >= r + 3.0) & (np.abs(g - r) < 18.0) & (g >= 75.0) & (g <= 178.0)
    if np.any(is_slate):
        out_rgb[is_slate] = nearest_palette_redmean(op[is_slate], np.vstack([walk_pal, slate_pal]))

    # Gate 2: Combat steel blade & cyan slash qi ONLY
    if action_name == "combat":
        qi_pal = np.array(COMBAT_BLADE_QI_ACCENTS, dtype=np.uint8)
        is_qi = ((b >= r + 6.0) & (g >= r + 1.0)) | ((g >= 218.0) & (b >= 224.0) & (b >= r + 1.0))
        if np.any(is_qi):
            out_rgb[is_qi] = nearest_palette_redmean(op[is_qi], qi_pal)

    # Gate 3: Sit celadon teacup ONLY
    if action_name == "sit":
        cup_pal = np.array(SIT_CELADON_ACCENTS, dtype=np.uint8)
        is_cup = (g >= r + 4.5) & (g >= b - 3.0) & (g >= 100.0) & (r >= 85.0)
        if np.any(is_cup):
            out_rgb[is_cup] = nearest_palette_redmean(op[is_cup], cup_pal)

    out[mask, :3] = out_rgb
    out[mask, 3] = 255
    return out


def generate_tangent_normal_sheet(
    sheet_rgba: np.ndarray, rows: int, cols: int, cell_w: int, is_combat: bool = False
) -> np.ndarray:
    """
    OpenGL tangent-space pixel normal map (+X right, +Y up, +Z out, bg=(128,128,255)):
    - Character body gets Route C cylindrical EDT dome + luminance fold relief.
    - Combat cyan slash qi gets gentler flat-luminous bevel so it catches light crisply without dark seams.
    """
    sh, sw, _ = sheet_rgba.shape
    out_norm = np.zeros((sh, sw, 3), dtype=np.uint8)
    out_norm[:, :] = [128, 128, 255]

    for r in range(rows):
        for c in range(cols):
            y0, y1 = r * CELL_H, (r + 1) * CELL_H
            x0, x1 = c * cell_w, (c + 1) * cell_w
            cell = sheet_rgba[y0:y1, x0:x1]
            mask = cell[:, :, 3] > 0
            if not np.any(mask):
                continue

            rgb = cell[:, :, :3].astype(np.float32) / 255.0
            # Detect slash qi pixels on combat sheet so qi arc stays crisp and luminous
            if is_combat:
                is_qi = mask & (rgb[:, :, 2] > rgb[:, :, 0] + 0.08) & (rgb[:, :, 1] > rgb[:, :, 0] + 0.03)
                body_mask = mask & (~is_qi)
            else:
                is_qi = np.zeros_like(mask)
                body_mask = mask

            # Distance transform on body for solid torso/head dome
            dist_body = ndimage.distance_transform_edt(body_mask if np.any(body_mask) else mask).astype(np.float32)
            max_d = max(float(dist_body.max()), 1.0)
            vol_body = np.sqrt(np.clip(dist_body / max_d, 0.0, 1.0)) * 4.4
            vol_body = ndimage.gaussian_filter(vol_body, sigma=1.05)

            lum = 0.2126 * rgb[:, :, 0] + 0.7152 * rgb[:, :, 1] + 0.0722 * rgb[:, :, 2]
            lum_h = ndimage.gaussian_filter(lum, sigma=0.55) * 1.50

            if is_combat and np.any(is_qi):
                dist_qi = ndimage.distance_transform_edt(is_qi).astype(np.float32)
                vol_qi = np.sqrt(np.clip(dist_qi / max(float(dist_qi.max()), 1.0), 0.0, 1.0)) * 1.1
                vol_qi = ndimage.gaussian_filter(vol_qi, sigma=0.7)
                height = np.where(body_mask, vol_body + lum_h, np.where(is_qi, vol_qi + lum * 0.4, 0.0))
            else:
                height = np.where(mask, vol_body + lum_h, 0.0)

            gy, gx = np.gradient(height)
            # OpenGL tangent space: +X right, +Y up, +Z toward viewer
            nx = -gx * 1.05
            ny = gy * 1.05
            nz = np.ones_like(height) * 1.15
            # Soften tilt on glowing qi arcs
            if is_combat and np.any(is_qi):
                nx = np.where(is_qi, nx * 0.35, nx)
                ny = np.where(is_qi, ny * 0.35, ny)
                nz = np.where(is_qi, 1.55, nz)

            nlen = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
            nx /= nlen
            ny /= nlen
            nz /= nlen

            cell_n = np.zeros((CELL_H, cell_w, 3), dtype=np.uint8)
            cell_n[:, :] = [128, 128, 255]
            cell_n[mask, 0] = np.clip((nx[mask] * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
            cell_n[mask, 1] = np.clip((ny[mask] * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
            cell_n[mask, 2] = np.clip((nz[mask] * 0.5 + 0.5) * 255.0, 128, 255).astype(np.uint8)
            out_norm[y0:y1, x0:x1] = cell_n

    return out_norm


def relight_cell(
    albedo_rgba: np.ndarray,
    normal_rgb: np.ndarray,
    lights: list[tuple[tuple[float, float, float], tuple[float, float, float]]],
    ambient: tuple[float, float, float],
) -> np.ndarray:
    mask = albedo_rgba[:, :, 3] > 0
    alb = albedo_rgba[:, :, :3].astype(np.float32) / 255.0
    n = (normal_rgb.astype(np.float32) / 255.0) * 2.0 - 1.0
    n = n / (np.linalg.norm(n, axis=2, keepdims=True) + 1e-6)
    total = np.zeros_like(alb)
    total[:, :] = np.array(ambient, dtype=np.float32)
    view = np.array([0.0, 0.0, 1.0], dtype=np.float32)
    for ldir, lcol in lights:
        L = np.array(ldir, dtype=np.float32)
        L = L / (np.linalg.norm(L) + 1e-6)
        ndotl = np.clip(n[:, :, 0] * L[0] + n[:, :, 1] * L[1] + n[:, :, 2] * L[2], 0.0, 1.0)
        H = L + view
        H = H / (np.linalg.norm(H) + 1e-6)
        spec = np.power(np.clip(n[:, :, 0] * H[0] + n[:, :, 1] * H[1] + n[:, :, 2] * H[2], 0.0, 1.0), 18.0) * 0.14
        for ch in range(3):
            total[:, :, ch] += lcol[ch] * (ndotl * 1.15 + spec)
    lit = np.clip(alb * total, 0.0, 1.0)
    out = np.zeros_like(albedo_rgba)
    out[mask, :3] = (lit[mask] * 255.0).astype(np.uint8)
    out[mask, 3] = 255
    return out


def make_checker(w: int, h: int, sq: int = 8, c0=(212, 216, 224), c1=(182, 188, 198)) -> Image.Image:
    ys, xs = np.indices((h, w))
    chk = ((xs // sq) + (ys // sq)) % 2
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    arr[chk == 0] = (*c0, 255)
    arr[chk == 1] = (*c1, 255)
    return Image.fromarray(arr, "RGBA")


def run_qa_checks(name: str, sheet: np.ndarray, normal: np.ndarray, cell_w: int, rows: int, cols: int, frame_metas: list[dict], palette_len: int) -> dict:
    expected_h, expected_w = rows * CELL_H, cols * cell_w
    assert sheet.shape == (expected_h, expected_w, 4), f"{name}: bad sheet shape {sheet.shape}"
    assert normal.shape == (expected_h, expected_w, 3), f"{name}: bad normal shape {normal.shape}"

    alpha = sheet[:, :, 3]
    uniq_a = set(np.unique(alpha).tolist())
    assert uniq_a == {0, 255}, f"{name}: non-binary alpha {uniq_a}"
    assert np.all(sheet[alpha == 0][:, :3] == 0), f"{name}: non-zero RGB in transparent pixels!"

    # Check residual pure magenta anywhere
    op = sheet[alpha == 255][:, :3].astype(np.float32)
    mag = 0.5 * (op[:, 0] + op[:, 2]) - op[:, 1]
    assert int(np.sum(mag > 30.0)) == 0, f"{name}: found {int(np.sum(mag > 30.0))} magenta-contaminated pixels!"

    uniq_cols = len(np.unique(sheet[alpha == 255][:, :3], axis=0))
    assert uniq_cols <= palette_len, f"{name}: unexpected color count {uniq_cols} > {palette_len}"

    # Normal checks
    assert np.all(normal[alpha == 0] == np.array([128, 128, 255])), f"{name}: normal bg not neutral!"
    assert np.all(normal[alpha == 255][:, 2] >= 128), f"{name}: normal Z < 0 detected!"

    # Foot & clipping checks
    for m in frame_metas:
        assert not m["clipped"], f"{name} {m['id']} CLIPPED! margins=({m['margin_left']}, {m['margin_right']})"
        assert m["y_max"] == FOOT_Y, f"{name} {m['id']} foot y={m['y_max']} != {FOOT_Y}"

    hs = [m["h"] for m in frame_metas]
    ws = [m["w"] for m in frame_metas]
    cx_errs = [abs(m["body_cx"] - m["target_cx"]) for m in frame_metas]
    # Max jitter inside each row
    row_jitters = {}
    for r in range(rows):
        rcxs = [m["body_cx"] for m in frame_metas if m["row"] == r]
        row_jitters[r] = round(max(rcxs) - min(rcxs), 2)

    return {
        "size": [expected_w, expected_h],
        "cell_size": [cell_w, CELL_H],
        "grid": [cols, rows],
        "used_colors": uniq_cols,
        "palette_cap": palette_len,
        "magenta_spill_pixels": int(np.sum(mag > 20.0)),
        "height_range": [min(hs), max(hs)],
        "width_range": [min(ws), max(ws)],
        "max_cx_err": round(max(cx_errs), 2),
        "row_cx_jitter": row_jitters,
        "foot_y_all_92": True,
        "normal_neutral_bg_ok": True,
        "zero_clipping": True,
    }


def process_action(name: str, spec: dict, walk_pal: np.ndarray, walk_head_ref: dict) -> dict:
    raw_rgb = np.array(Image.open(spec["raw"]).convert("RGB"))
    rows, cols = spec["rows"], spec["cols"]
    step = spec["native_step"]
    is_combat = spec["is_combat"]

    # 1. Border flood-fill + interior magenta loop removal on full sheet
    fg_full = extract_fullsheet_fg_mask(raw_rgb, preserve_small_sparks=spec["preserve_small_sparks"])

    # 2. Valley segmentation (NO hard W/4 cuts!)
    boxes = segment_cells_valley(raw_rgb, fg_full, rows, cols)

    # 3. Extract cleaned native phase-locked + EPX Scale2x sprites
    epx_cells: list[tuple[int, int, np.ndarray, tuple[int, int, int, int]]] = []
    for r in range(rows):
        for c in range(cols):
            by0, by1, bx0, bx1 = boxes[r][c]
            cell_rgb = raw_rgb[by0:by1, bx0:bx1]
            cell_fg = fg_full[by0:by1, bx0:bx1]
            cleaned = clean_cell_edges_and_despill(cell_rgb, cell_fg)
            px, py = find_optimal_grid_phase(cell_rgb, cleaned[:, :, 3] > 0, step)
            nat = sample_phase_locked_native(cleaned, px, py, step)
            epx = epix_scale2x_rgba(nat)
            epx_cells.append((r, c, epx, (by0, by1, bx0, bx1)))

    # 4. Determine uniform global scale per sheet anchored to Walk standing height / head proportions!
    ref_r, ref_c = spec["ref_row_col"]
    ref_epx = [e for rr, cc, e, _ in epx_cells if rr == ref_r and cc == ref_c][0]
    ref_head = measure_head_metrics_on_sprite(ref_epx)

    if spec["target_standing_h"] is not None:
        # Standing actions (Combat Col0): scale so upright reference pose == 74px
        # Combat: anchor strictly to standing draw-sword pose Col 0 (NOT crouched Col 1..3!)
        uniform_scale = 74.0 / float(ref_head["tot_h"])
    elif name in ("run", "channel"):
        # Forward-leaning run & horse-stance channeling: align strictly to Walk HEAD height & width using row 0 median metrics
        # so crouched/horse-stance posture lands naturally at ~68-72px (never stretched to 74px big-head!)
        r0_heads = [measure_head_metrics_on_sprite(e) for rr, cc, e, _ in epx_cells if rr == 0]
        med_hh = float(np.median([m["head_h"] for m in r0_heads]))
        med_hw = float(np.median([m["head_w"] for m in r0_heads]))
        med_fw = float(np.median([m["face_w"] for m in r0_heads]))
        sc_w = walk_head_ref["head_w"] / max(med_hw, 1.0)
        sc_face_w = walk_head_ref["face_w"] / max(med_fw, 1.0)
        sc_h = walk_head_ref["head_h"] / max(med_hh, 1.0)
        uniform_scale = 0.35 * sc_w + 0.25 * sc_face_w + 0.40 * sc_h
    else:
        # Sitting action: MUST match Walk HEAD size & true bent-leg sitting height (~66-67px vs standing 74px!)
        # Scaling sit strictly by face/head proportion keeps exact 1:1 chibi identity without big/fat head.
        sc_w = walk_head_ref["head_w"] / float(ref_head["head_w"])
        sc_face_w = walk_head_ref["face_w"] / float(max(ref_head["face_w"], 1))
        sc_h = walk_head_ref["head_h"] / float(ref_head["head_h"])
        uniform_scale = 0.35 * sc_w + 0.30 * sc_face_w + 0.35 * sc_h
        # Clamp subtly so sitting height lands cleanly in 66..68px (~90% of standing 74px)
        est_h = ref_head["tot_h"] * uniform_scale
        if est_h > 67.5:
            uniform_scale = 67.0 / float(ref_head["tot_h"])
        elif est_h < 63.0:
            uniform_scale = 64.0 / float(ref_head["tot_h"])

    # 5. Resample & anchor; auto-widen run cell_w to 80 only if any frame would touch/clip edge
    cropped_cells = []
    for r, c, epx, raw_box in epx_cells:
        cr = resample_epx_to_scale(epx, uniform_scale, spec["preserve_small_sparks"])
        cropped_cells.append((r, c, cr, raw_box))

    cell_w = spec["cell_w"]
    while True:
        sheet = np.zeros((rows * CELL_H, cols * cell_w, 4), dtype=np.uint8)
        frame_metas = []
        any_clipped_or_tight = False
        for r, c, cr, raw_box in cropped_cells:
            lbl = spec["row_labels"][r]
            is_side = lbl in ("left", "right")
            cell, meta = place_in_cell(cr, cell_w, is_side=is_side)
            if meta["clipped"] or meta["margin_left"] < 2 or meta["margin_right"] < 2:
                any_clipped_or_tight = True
            meta.update({
                "id": f"{name}_{lbl}_{c}",
                "row": r,
                "col": c,
                "dir": lbl,
                "raw_box_yxhw": [raw_box[0], raw_box[2], raw_box[1] - raw_box[0], raw_box[3] - raw_box[2]],
            })
            sheet[r * CELL_H:(r + 1) * CELL_H, c * cell_w:(c + 1) * cell_w] = cell
            frame_metas.append(meta)
        if any_clipped_or_tight and cell_w < 80 and name == "run":
            print(f"[{name}] Widening cell_w from {cell_w} to 80 to guarantee zero clipping!")
            cell_w = 80
        else:
            break

    # 6. Build anchor palette: Walk 42 + sheet-specific dedicated accents (hue-gated!)
    accents = np.array(spec["accents"], dtype=np.uint8) if spec["accents"] else np.zeros((0, 3), dtype=np.uint8)
    full_palette = np.vstack([walk_pal, accents]) if len(accents) else walk_pal
    sheet = quantize_to_anchor_palette(sheet, walk_pal, name)

    # 7. Generate OpenGL tangent-space normal map aligned 100% with alpha
    normal = generate_tangent_normal_sheet(sheet, rows, cols, cell_w, is_combat=is_combat)

    # 8. Measure scaled reference head vs Walk head
    ref_cell = sheet[ref_r * CELL_H:(ref_r + 1) * CELL_H, ref_c * cell_w:(ref_c + 1) * cell_w]
    final_head = measure_head_metrics_on_sprite(ref_cell)

    qa = run_qa_checks(name, sheet, normal, cell_w, rows, cols, frame_metas, len(full_palette))
    qa["uniform_scale"] = round(uniform_scale, 5)
    qa["ref_head_final"] = final_head
    qa["native_step"] = step

    # Export PNGs
    EXPORT_DIR.mkdir(parents=True, exist_ok=True)
    GODOT_TEX_DIR.mkdir(parents=True, exist_ok=True)
    out_sheet = EXPORT_DIR / spec["sheet_name"]
    out_norm = EXPORT_DIR / spec["normal_name"]
    Image.fromarray(sheet, "RGBA").save(out_sheet, optimize=True)
    Image.fromarray(normal, "RGB").save(out_norm, optimize=True)
    Image.fromarray(sheet, "RGBA").save(GODOT_TEX_DIR / spec["sheet_name"], optimize=True)
    Image.fromarray(normal, "RGB").save(GODOT_TEX_DIR / spec["normal_name"], optimize=True)

    print(f"[{name}] PASS | size={qa['size']} cell={qa['cell_size']} colors={qa['used_colors']}/{qa['palette_cap']} "
          f"h={qa['height_range']} w={qa['width_range']} head={final_head} row_cx_jitter={qa['row_cx_jitter']}")

    return {
        "name": name,
        "sheet": sheet,
        "normal": normal,
        "cell_w": cell_w,
        "rows": rows,
        "cols": cols,
        "row_labels": spec["row_labels"],
        "qa": qa,
        "frames": frame_metas,
        "sheet_file": spec["sheet_name"],
        "normal_file": spec["normal_name"],
        "palette_colors": full_palette.tolist(),
    }


def build_preview_board(walk_sheet: np.ndarray, walk_normal: np.ndarray, results: dict[str, dict], walk_pal: np.ndarray):
    """Render high-clarity <650KB QA preview board inspecting every single frame, baseline, crosshair, head ratio & normal relighting."""
    W, H = 2048, 1680
    board = Image.new("RGBA", (W, H), (20, 24, 32, 255))
    draw = ImageDraw.Draw(board)

    # Header bar
    draw.rectangle([0, 0, W, 50], fill=(12, 16, 22, 255))
    r_qa = results["run"]["qa"]
    c_qa = results["combat"]["qa"]
    s_qa = results["sit"]["qa"]
    q_qa = results["channel"]["qa"]
    draw.text(
        (22, 15),
        f"v7 Swordsman Multi-Action Pack (Route 1 / Route C)  |  Run {r_qa['size'][0]}x{r_qa['size'][1]} ({r_qa['used_colors']}c)  |  "
        f"Combat {c_qa['size'][0]}x{c_qa['size'][1]} ({c_qa['used_colors']}c)  |  Sit {s_qa['size'][0]}x{s_qa['size'][1]} ({s_qa['used_colors']}c)  |  "
        f"Channel {q_qa['size'][0]}x{q_qa['size'][1]} ({q_qa['used_colors']}c)  |  Alpha {{0,255}}  |  Foot y=92 (Red)",
        fill=(246, 224, 170, 255),
    )

    def draw_annotated_sheet(res: dict, x0: int, y0: int, scale: int, title: str):
        sh = res["sheet"]
        cw, rows, cols = res["cell_w"], res["rows"], res["cols"]
        tw, th = sh.shape[1] * scale, sh.shape[0] * scale
        draw.text((x0, y0 - 20), title, fill=(215, 226, 240, 255))
        board.alpha_composite(make_checker(tw, th, sq=max(8, 6 * scale)), (x0, y0))
        board.alpha_composite(Image.fromarray(sh, "RGBA").resize((tw, th), Image.Resampling.NEAREST), (x0, y0))
        draw.rectangle([x0 - 1, y0 - 1, x0 + tw, y0 + th], outline=(85, 100, 125, 255), width=1)
        # Grid lines, Red y=92 foot line, Green center X line
        for r in range(rows):
            ry = y0 + r * CELL_H * scale
            if r > 0:
                draw.line([(x0, ry), (x0 + tw, ry)], fill=(95, 110, 140, 150), width=1)
            fy = y0 + (r * CELL_H + FOOT_Y) * scale
            draw.line([(x0, fy), (x0 + tw, fy)], fill=(240, 42, 42, 220), width=1)
            draw.text((x0 + 4, ry + 3), res["row_labels"][r].upper(), fill=(40, 50, 70, 220))
        for c in range(cols):
            cx_grid = x0 + c * cw * scale
            if c > 0:
                draw.line([(cx_grid, y0), (cx_grid, y0 + th)], fill=(95, 110, 140, 150), width=1)
            cx_mid = x0 + (c * cw + cw // 2) * scale
            draw.line([(cx_mid, y0), (cx_mid, y0 + th)], fill=(28, 185, 78, 175), width=1)

    # Top Left: CHANNEL sheet at 2x (640x768)
    draw_annotated_sheet(
        results["channel"], 22, 82, 2,
        f"1. QI CHANNEL ({q_qa['cell_size'][0]}x96 x 4x4 = {q_qa['size'][0]}x{q_qa['size'][1]} @2x)  h={q_qa['height_range']}  jitter={q_qa['row_cx_jitter']}"
    )

    # Top Center: RUN sheet at 2x (640x768)
    run_x = 22 + results["channel"]["sheet"].shape[1] * 2 + 28
    draw_annotated_sheet(
        results["run"], run_x, 82, 2,
        f"2. RUN ({r_qa['cell_size'][0]}x96 x 4x4 = {r_qa['size'][0]}x{r_qa['size'][1]} @2x)  h={r_qa['height_range']}  jitter={r_qa['row_cx_jitter']}"
    )

    # Top Right: SIT sheet at 2x (512x576) + Normal Previews stacked below
    sit_x = run_x + results["run"]["sheet"].shape[1] * 2 + 28
    draw_annotated_sheet(
        results["sit"], sit_x, 82, 2,
        f"3. SIT TEA ({s_qa['cell_size'][0]}x96 x 4x3 = {s_qa['size'][0]}x{s_qa['size'][1]} @2x)  h={s_qa['height_range']}"
    )

    # Middle-Left: COMBAT sheet at 1.5x -> use 1x? No, 2x is 1024x768, fits nicely at bottom-left!
    com_y = 886
    draw_annotated_sheet(
        results["combat"], 22, com_y, 2,
        f"4. COMBAT (128x96 x 4x4 = 512x384 @2x)  h={c_qa['height_range']}  jitter={c_qa['row_cx_jitter']}  [Zero Tip Clipping]"
    )

    # Bottom-Right Top: 5-Action Proportion Lineup @ 3x on shared y=92!
    line_x, line_y = 1076, com_y
    line_w, line_h = 950, 326
    draw.text((line_x, line_y - 20), "5. Walk / Channel / Run / Combat / Sit Proportion Lineup (@3x, Shared y=92 Floor + Walk Head Rulers)", fill=(246, 224, 170, 255))
    draw.rectangle([line_x, line_y, line_x + line_w, line_y + line_h], fill=(28, 33, 44, 255), outline=(85, 100, 125, 255))
    board.alpha_composite(make_checker(line_w - 4, line_h - 32, sq=12, c0=(205, 210, 220), c1=(180, 186, 198)), (line_x + 2, line_y + 2))

    walk_f0 = walk_sheet[0:96, 0:64]
    ch_f0 = results["channel"]["sheet"][0:96, 0:results["channel"]["cell_w"]]
    ch_f1 = results["channel"]["sheet"][0:96, results["channel"]["cell_w"]:2 * results["channel"]["cell_w"]]
    run_f0 = results["run"]["sheet"][0:96, 0:results["run"]["cell_w"]]
    com_c0 = results["combat"]["sheet"][0:96, 0:128]
    com_c2 = results["combat"]["sheet"][0:96, 256:384]
    sit_f0 = results["sit"]["sheet"][192:288, 0:64]

    sc_cmp = 3
    y_base = line_y + 4
    slots = [
        ("Walk\n(74px)", walk_f0, 132),
        ("Qi c0\n(open)", ch_f0, 252),
        ("Qi c1\n(billow)", ch_f1, 384),
        ("Run F\n(c0)", run_f0, 512),
        ("Draw\n(c0)", com_c0, 628),
        ("Slash\n(c2)", com_c2, 764),
        ("Sit F\n(c0)", sit_f0, 892),
    ]
    for label, sp_arr, scx in slots:
        sw, sh = sp_arr.shape[1] * sc_cmp, sp_arr.shape[0] * sc_cmp
        sp_img = Image.fromarray(sp_arr, "RGBA").resize((sw, sh), Image.Resampling.NEAREST)
        paste_x = line_x + scx - sw // 2
        left_crop = max(0, line_x + 68 - paste_x)
        right_crop = max(0, (paste_x + sw) - (line_x + line_w - 2))
        if left_crop or right_crop:
            sp_img = sp_img.crop((left_crop, 0, sw - right_crop, sh))
            paste_x += left_crop
        board.alpha_composite(sp_img, (paste_x, y_base))
        draw.line([(line_x + scx, y_base), (line_x + scx, y_base + 288)], fill=(30, 175, 75, 110), width=1)
        draw.text((line_x + scx - 24, line_y + line_h - 26), label.replace("\n", " "), fill=(220, 230, 240, 255))

    fy_cmp = y_base + FOOT_Y * sc_cmp
    top_cmp = y_base + 19 * sc_cmp
    chin_cmp = y_base + 50 * sc_cmp
    draw.rectangle([line_x + 2, line_y + 2, line_x + 68, line_y + line_h - 32], fill=(22, 26, 36, 235))
    draw.line([(line_x + 68, top_cmp), (line_x + line_w - 2, top_cmp)], fill=(65, 165, 255, 190), width=1)
    draw.line([(line_x + 68, chin_cmp), (line_x + line_w - 2, chin_cmp)], fill=(255, 185, 55, 190), width=1)
    draw.line([(line_x + 68, fy_cmp), (line_x + line_w - 2, fy_cmp)], fill=(235, 38, 38, 230), width=2)
    draw.text((line_x + 6, top_cmp - 7), "bun y=19", fill=(105, 190, 255, 255))
    draw.text((line_x + 6, chin_cmp - 7), "chin y=50", fill=(255, 200, 95, 255))
    draw.text((line_x + 6, fy_cmp - 7), "foot y=92", fill=(255, 95, 95, 255))

    # Bottom-Right Lower: Normal Maps + Qi Relighting Showcase
    rel_y = line_y + line_h + 30
    draw.text((line_x, rel_y - 18), "6. OpenGL Tangent Normal Maps (+X Right, +Y Up, +Z Out)  &  Qi Aura Rim-Relit Showcase (@2x)", fill=(246, 224, 170, 255))

    def paste_normal_thumb(res: dict, nx: int, ny: int, scale: float, lbl: str):
        im = Image.fromarray(res["normal"], "RGB").convert("RGBA")
        nw, nh = int(im.width * scale), int(im.height * scale)
        im = im.resize((nw, nh), Image.Resampling.NEAREST)
        draw.rectangle([nx - 1, ny - 1, nx + nw, ny + nh], outline=(90, 105, 130, 255))
        board.alpha_composite(im, (nx, ny))
        draw.text((nx, ny + nh + 4), lbl, fill=(185, 200, 220, 255))

    paste_normal_thumb(results["channel"], line_x, rel_y, 0.50, "Channel Normal")
    paste_normal_thumb(results["run"], line_x + 178, rel_y, 0.44, "Run Normal")
    paste_normal_thumb(results["sit"], line_x + 334, rel_y, 0.48, "Sit Normal")

    # Qi-Relit cards
    cw_q = results["channel"]["cell_w"]
    qi_cyan_lights = [
        ((0.0, -0.70, 0.72), (0.32, 0.92, 1.32)),  # Below cyan ground vortex glow
        ((0.82, 0.35, 0.45), (0.65, 0.85, 1.10)),  # Cool snow rim
    ]
    qi_purple_lights = [
        ((0.0, -0.70, 0.72), (0.98, 0.35, 1.38)),  # Below violet ground vortex glow
        ((-0.82, 0.35, 0.45), (0.78, 0.55, 1.15)), # Neon lilac rim
    ]
    qi_gold_lights = [
        ((0.0, -0.70, 0.72), (1.35, 0.86, 0.25)),  # Below golden yang vortex glow
        ((0.85, 0.30, 0.42), (1.15, 0.65, 0.28)),  # Dusk warm lantern
    ]
    amb_qi = (0.22, 0.24, 0.32)
    relit_cards = [
        ("Qi Front c1 (Cyan)", results["channel"]["sheet"][0:96, cw_q:2*cw_q], results["channel"]["normal"][0:96, cw_q:2*cw_q], qi_cyan_lights),
        ("Qi Left c2 (Purple)", results["channel"]["sheet"][96:192, 2*cw_q:3*cw_q], results["channel"]["normal"][96:192, 2*cw_q:3*cw_q], qi_purple_lights),
        ("Qi Back c1 (Gold)", results["channel"]["sheet"][288:384, cw_q:2*cw_q], results["channel"]["normal"][288:384, cw_q:2*cw_q], qi_gold_lights),
    ]
    for idx, (lbl, alb, nrm, lts) in enumerate(relit_cards):
        cx = line_x + idx * 316
        cy = rel_y + 216
        draw.rectangle([cx, cy, cx + 302, cy + 196], fill=(16, 19, 30, 255), outline=(72, 84, 108, 255))
        lit = relight_cell(alb, nrm, lts, amb_qi)
        sp_w, sp_h = alb.shape[1] * 2, alb.shape[0] * 2
        sp_img = Image.fromarray(lit, "RGBA").resize((sp_w, sp_h), Image.Resampling.NEAREST)
        board.alpha_composite(sp_img, (cx + (302 - sp_w) // 2, cy - 4))
        draw.text((cx + 10, cy + 176), lbl, fill=(235, 210, 165, 255))

    # Palette swatches card next to normals
    draw.rectangle([line_x + 480, rel_y, line_x + line_w, rel_y + 198], fill=(24, 28, 38, 255), outline=(72, 84, 108, 255))
    draw.text((line_x + 492, rel_y + 8), "Anchored Palette (Walk 42 + Accents 11)", fill=(240, 220, 170, 255))
    all_acc = np.array(SLATE_TROUSER_ACCENTS + COMBAT_BLADE_QI_ACCENTS + SIT_CELADON_ACCENTS, dtype=np.uint8)
    lum_ord = np.argsort(0.2126 * walk_pal[:, 0] + 0.7152 * walk_pal[:, 1] + 0.0722 * walk_pal[:, 2])
    sw_cols, sw_sz = 14, 24
    for i, c in enumerate(walk_pal[lum_ord]):
        sr, sc = divmod(i, sw_cols)
        sx = line_x + 492 + sc * sw_sz
        sy = rel_y + 32 + sr * sw_sz
        draw.rectangle([sx, sy, sx + sw_sz - 2, sy + sw_sz - 2], fill=(int(c[0]), int(c[1]), int(c[2]), 255))
    draw.text((line_x + 492, rel_y + 118), "Dedicated Accents (Slate / Blade & Qi / Celadon)", fill=(180, 215, 225, 255))
    for i, c in enumerate(all_acc):
        sr, sc = divmod(i, sw_cols)
        sx = line_x + 492 + sc * sw_sz
        sy = rel_y + 140 + sr * sw_sz
        draw.rectangle([sx, sy, sx + sw_sz - 2, sy + sw_sz - 2], fill=(int(c[0]), int(c[1]), int(c[2]), 255))

    # Save strictly < 650 KB
    PREVIEW_JPG.parent.mkdir(parents=True, exist_ok=True)
    rgb_out = board.convert("RGB")
    for q in (90, 86, 82, 78, 72, 66):
        rgb_out.save(PREVIEW_JPG, quality=q, optimize=True)
        sz = PREVIEW_JPG.stat().st_size
        if sz < 640 * 1024:
            print(f"Saved preview {PREVIEW_JPG} ({sz / 1024:.1f} KB, q={q})")
            break


def main():
    walk_sheet = np.array(Image.open(WALK_SHEET).convert("RGBA"))
    walk_normal = np.array(Image.open(WALK_NORMAL).convert("RGB"))
    walk_pal = load_walk_palette()
    walk_head_ref = measure_head_metrics_on_sprite(walk_sheet[0:96, 0:64])
    print("Walk baseline head_ref:", walk_head_ref)

    results = {}
    for name in ("run", "combat", "sit", "channel"):
        results[name] = process_action(name, ACTION_SPECS[name], walk_pal, walk_head_ref)

    # Write unified metadata manifest swordsman_actions.json
    manifest = {
        "schema": "swordsman_actions_v5",
        "walk_baseline": {
            "sheet": "swordsman_sheet.png",
            "normal": "swordsman_normal.png",
            "size": [256, 384],
            "grid": [4, 4],
            "cell_size": [64, 96],
            "foot_y": FOOT_Y,
            "palette_colors": 42,
            "head_ref": walk_head_ref,
        },
        "actions": {},
    }
    for name, res in results.items():
        fps_val = 10 if name == "run" else (11 if name == "combat" else (7 if name == "channel" else 4))
        manifest["actions"][name] = {
            "sheet": res["sheet_file"],
            "normal": res["normal_file"],
            "size": res["qa"]["size"],
            "grid": res["qa"]["grid"],
            "cell_size": res["qa"]["cell_size"],
            "foot_y": FOOT_Y,
            "anchor_x": res["cell_w"] // 2,
            "rows": res["row_labels"],
            "fps": fps_val,
            "loop": name in ("run", "sit", "channel"),
            "qa": res["qa"],
            "frames": res["frames"],
        }

    manifest_path = EXPORT_DIR / "swordsman_actions.json"
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    (GODOT_TEX_DIR / "swordsman_actions.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    (WORK_DIR / "swordsman_actions.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"Wrote manifest: {manifest_path}")

    build_preview_board(walk_sheet, walk_normal, results, walk_pal)


if __name__ == "__main__":
    main()
