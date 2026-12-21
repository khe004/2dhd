#!/usr/bin/env python3
"""
Task #14: Luoyang & Wudang NPC Sprite Pipeline (Route C / v5)
Replicates assets_build/08_char_actions_v5/process_action_sheets.py for 9 formal NPCs:
  - 4x4 sheets (256x384, cell 64x96), rows = [front, left, right, back]
  - Col 0-1: idle breathing, Col 2-3: dialogue gestures
  - OpenGL tangent-space normal maps (+X right, +Y up, +Z out, bg=(128,128,255))
  - 64x64 antique-framed pixel portraits (portrait_npc_*.png)

Strict invariants:
  - 4-border flood-fill #FF00FF removal + interior magenta hole removal
  - 2-pass halo trim + 2px silhouette despill preserving crisp dark-brown outlines
  - Valley segmentation (no hard W/4 cuts!)
  - Phase-locked native pixel grid sampling + EPX Scale2x + uniform per-NPC scale
  - Locked foot_y=92, head/torso centered X, zero clipping (margins >= 0)
  - Binary alpha {0, 255}, RGB=(0,0,0) on alpha==0
  - Low-saturation guofeng palette quantization (HSV sat <= 0.62, per-NPC <= 40 colors)
  - Special fix: npc_luoyang_scholar Row 0 & Row 3 Col 1 replaced by natural 1px breathing
    frame derived from Col 0 to eliminate scroll hand-swapping in idle loop.
    Also smooths npc_wudang_disciple Row 0 Col 1 to match arms-down idle loop.
"""

from __future__ import annotations

from collections import deque
import colorsys
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
RAW_DIR = ROOT / "assets_build/14_npcs_luoyang_wudang/raw"
WORK_DIR = ROOT / "assets_build/14_npcs_luoyang_wudang"
EXPORT_DIR = ROOT / "assets_build/exports/npcs_3a"
GODOT_TEX_DIR = ROOT / "demos/godot-cuihu/assets/textures"
CATALOG_JSON = ROOT / "demos/godot-cuihu/data/npc_sprite_catalog.json"
PREVIEW_JPG = ROOT / "assets_build/previews/npc_3a_roster_board.jpg"
QA_JSON = WORK_DIR / "qa_report.json"

CELL_W = 64
CELL_H = 96
ROWS = 4
COLS = 4
SHEET_W = CELL_W * COLS   # 256
SHEET_H = CELL_H * ROWS   # 384
FOOT_Y = 92
MAX_SAT = 0.60            # Strictly <= 0.62 guofeng low-saturation rule
MAX_VAL = 0.93            # Soft warm cap, no harsh neon whites
PALETTE_SIZE = 40

ROW_LABELS = ["front", "left", "right", "back"]

NPC_SPECS = [
    {
        "id": "npc_zhou",
        "dialogue_npc_id": "npc_master_zhou",
        "name": "周铁拳",
        "title": "江湖武馆教头",
        "faction": "luoyang_wuguan",
        "faction_label": "江湖武馆",
        "region_hint": "T01_watertown_proto / luoyang",
        "replaces_placeholder": True,
        "raw": "npc_zhou_raw.jpg",
        "native_step": 5.15,
        "target_h": 75.0,
        "breath_fix_rows": [],
    },
    {
        "id": "npc_envoy",
        "dialogue_npc_id": "npc_sect_envoy",
        "name": "清风使",
        "title": "门派接引人",
        "faction": "jianghu_neutral",
        "faction_label": "江湖引路",
        "region_hint": "T01_watertown_proto",
        "replaces_placeholder": True,
        "raw": "npc_envoy_raw.jpg",
        "native_step": 5.15,
        "target_h": 74.0,
        "breath_fix_rows": [],
    },
    {
        "id": "npc_zhao",
        "dialogue_npc_id": "npc_escort_zhao",
        "name": "赵镖头",
        "title": "威远镖局镖师",
        "faction": "weiyuan_escort",
        "faction_label": "威远镖局",
        "region_hint": "T02_heifeng_road_proto / luoyang",
        "replaces_placeholder": True,
        "raw": "npc_zhao_raw.jpg",
        "native_step": 5.15,
        "target_h": 75.0,
        "breath_fix_rows": [],
    },
    {
        "id": "npc_wudang_qingxu",
        "dialogue_npc_id": "npc_wudang_qingxu",
        "name": "清虚道长",
        "title": "武当掌教",
        "faction": "wudang",
        "faction_label": "武当派",
        "region_hint": "wudang_mountain",
        "replaces_placeholder": False,
        "raw": "npc_wudang_qingxu_raw.jpg",
        "native_step": 5.15,
        "target_h": 75.0,
        "breath_fix_rows": [],
    },
    {
        "id": "npc_wudang_song",
        "dialogue_npc_id": "npc_wudang_song",
        "name": "宋明远",
        "title": "武当执法弟子",
        "faction": "wudang",
        "faction_label": "武当派",
        "region_hint": "wudang_mountain",
        "replaces_placeholder": False,
        "raw": "npc_wudang_song_raw.jpg",
        "native_step": 5.15,
        "target_h": 74.0,
        "breath_fix_rows": [],
    },
    {
        "id": "npc_wudang_songhe",
        "dialogue_npc_id": "npc_wudang_songhe",
        "name": "松鹤",
        "title": "武当丹房道童",
        "faction": "wudang",
        "faction_label": "武当派",
        "region_hint": "wudang_mountain",
        "replaces_placeholder": False,
        "raw": "npc_wudang_songhe_raw.jpg",
        "native_step": 5.15,
        "target_h": 67.0,  # Youthful Daoist acolyte: 90.5% of adult 74px height
        "breath_fix_rows": [],
    },
    {
        "id": "npc_wudang_disciple",
        "dialogue_npc_id": "npc_wudang_disciple",
        "name": "武当外门弟子",
        "title": "外门执役",
        "faction": "wudang",
        "faction_label": "武当派",
        "region_hint": "wudang_mountain",
        "replaces_placeholder": False,
        "raw": "npc_wudang_disciple_raw.jpg",
        "native_step": 5.15,
        "target_h": 73.0,
        "breath_fix_rows": [0],  # Smooth Row 0 Col 1 (raw clasped hands -> gentle 1px idle breath)
    },
    {
        "id": "npc_luoyang_scholar",
        "dialogue_npc_id": "npc_luoyang_scholar",
        "name": "洛阳书院学正",
        "title": "书院学正",
        "faction": "luoyang_academy",
        "faction_label": "洛阳书院",
        "region_hint": "luoyang",
        "replaces_placeholder": False,
        "raw": "npc_luoyang_scholar_raw.jpg",
        "native_step": 5.15,
        "target_h": 75.0,
        "breath_fix_rows": [0, 3],  # Required fix: Row 0 & Row 3 Col 1 swapped scroll hand!
    },
    {
        "id": "npc_luoyang_innkeeper",
        "dialogue_npc_id": "npc_luoyang_innkeeper",
        "name": "洛阳客栈掌柜",
        "title": "客栈掌柜",
        "faction": "luoyang_inn",
        "faction_label": "洛阳客栈",
        "region_hint": "luoyang",
        "replaces_placeholder": False,
        "raw": "npc_luoyang_innkeeper_raw.jpg",
        "native_step": 5.15,
        "target_h": 72.0,
        "breath_fix_rows": [],
    },
]


# ---------------------------------------------------------------------------
# 1. Background removal & halo cleanup (exact v5 algorithm)
# ---------------------------------------------------------------------------
def extract_fullsheet_fg_mask(rgb_u8: np.ndarray) -> np.ndarray:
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

    # Interior enclosed pure-magenta holes (under arms, between legs, inside whisk loop)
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
        keep[0] = False
        fg = keep[lab]
    return fg


def clean_cell_edges_and_despill(cell_rgb_u8: np.ndarray, cell_fg: np.ndarray) -> np.ndarray:
    h, w, _ = cell_rgb_u8.shape
    rgb = cell_rgb_u8.astype(np.float32).copy()
    fg = cell_fg.copy()

    mag_score = 0.5 * (rgb[:, :, 0] + rgb[:, :, 2]) - rgb[:, :, 1]
    bg_dist = np.linalg.norm(rgb - np.array([255.0, 0.0, 255.0], dtype=np.float32), axis=2)
    lum = 0.2126 * rgb[:, :, 0] + 0.7152 * rgb[:, :, 1] + 0.0722 * rgb[:, :, 2]

    # Pass 1: trim genuine BRIGHT magenta JPEG halo on outer edge,
    # NEVER eat dark brown outlines (hands/boots/sword hilts) — despill those in place!
    for _ in range(2):
        er = ndimage.binary_erosion(fg, structure=np.ones((3, 3), dtype=bool), border_value=0)
        edge = fg & (~er)
        halo = edge & (lum > 76.0) & ((mag_score > 34.0) | (bg_dist < 138.0))
        if not np.any(halo):
            break
        fg[halo] = False

    # Pass 2: despill subtle magenta tint on outermost 2px ring
    er2 = ndimage.binary_erosion(fg, structure=np.ones((3, 3), dtype=bool), border_value=0)
    edge1 = fg & (~er2)
    er3 = ndimage.binary_erosion(er2, structure=np.ones((3, 3), dtype=bool), border_value=0)
    edge2 = er2 & (~er3)

    spill1 = edge1 & (mag_score > 5.0)
    if np.any(spill1):
        g = rgb[spill1, 1]
        rgb[spill1, 0] = np.minimum(rgb[spill1, 0], g + 7.0)
        rgb[spill1, 2] = np.minimum(rgb[spill1, 2], g + 5.0)

    spill2 = edge2 & (mag_score > 14.0)
    if np.any(spill2):
        g = rgb[spill2, 1]
        rgb[spill2, 0] = np.minimum(rgb[spill2, 0], g + 12.0)
        rgb[spill2, 2] = np.minimum(rgb[spill2, 2], g + 10.0)

    # Despill dark outline pixels anywhere into crisp neutral dark brown (no erosion loss!)
    pink_outline = fg & (lum < 92.0) & (mag_score > 10.0)
    if np.any(pink_outline):
        g = rgb[pink_outline, 1]
        rgb[pink_outline, 0] = np.minimum(rgb[pink_outline, 0], g + 10.0)
        rgb[pink_outline, 2] = np.minimum(rgb[pink_outline, 2], g + 6.0)

    # Final safety sweep for any leftover interior magenta bleed
    rem_mag = fg & (mag_score > 26.0)
    if np.any(rem_mag):
        g = rgb[rem_mag, 1]
        rgb[rem_mag, 0] = np.minimum(rgb[rem_mag, 0], g + 16.0)
        rgb[rem_mag, 2] = np.minimum(rgb[rem_mag, 2], g + 10.0)

    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[fg, :3] = np.clip(np.round(rgb[fg]), 0, 255).astype(np.uint8)
    out[fg, 3] = 255
    return out


# ---------------------------------------------------------------------------
# 2. Valley segmentation & phase-locked native pixel resampling
# ---------------------------------------------------------------------------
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


def segment_cells_valley(fg_full: np.ndarray) -> list[list[tuple[int, int, int, int]]]:
    h, w = fg_full.shape
    y_runs = find_runs_with_merge(fg_full.sum(axis=1) > 0, ROWS, max_merge_gap=10)
    assert len(y_runs) == ROWS, f"Expected {ROWS} row runs, got {len(y_runs)}: {y_runs}"
    y_bounds = [0] + [(y_runs[r][1] + y_runs[r + 1][0]) // 2 + 1 for r in range(ROWS - 1)] + [h]

    grid: list[list[tuple[int, int, int, int]]] = []
    for r in range(ROWS):
        ry0, ry1 = y_bounds[r], y_bounds[r + 1]
        x_runs = find_runs_with_merge(fg_full[ry0:ry1, :].sum(axis=0) > 0, COLS, max_merge_gap=14)
        assert len(x_runs) == COLS, f"Row {r}: expected {COLS} col runs, got {len(x_runs)}: {x_runs}"
        x_bounds = [0] + [(x_runs[c][1] + x_runs[c + 1][0]) // 2 + 1 for c in range(COLS - 1)] + [w]

        row_boxes = []
        for c in range(COLS):
            cx0, cx1 = x_bounds[c], x_bounds[c + 1]
            ys, xs = np.where(fg_full[ry0:ry1, cx0:cx1])
            assert len(ys) > 0, f"Empty cell r{r}c{c}"
            pad = 4
            by0 = max(ry0, ry0 + int(ys.min()) - pad)
            by1 = min(ry1, ry0 + int(ys.max()) + 1 + pad)
            bx0 = max(cx0, cx0 + int(xs.min()) - pad)
            bx1 = min(cx1, cx0 + int(xs.max()) + 1 + pad)
            row_boxes.append((by0, by1, bx0, bx1))
        grid.append(row_boxes)
    return grid


def refine_native_pitch(rgb_u8: np.ndarray, fg_full: np.ndarray, default_step: float = 5.15) -> float:
    """Estimate exact pixel pitch near default_step using gradient autocorrelation."""
    arr = rgb_u8.astype(np.float32)
    gx = np.mean(np.abs(np.diff(arr, axis=1)), axis=2) * fg_full[:, 1:]
    gy = np.mean(np.abs(np.diff(arr, axis=0)), axis=2) * fg_full[1:, :]
    gx_1d = gx.sum(axis=0) / (fg_full[:, 1:].sum(axis=0) + 1e-6)
    gy_1d = gy.sum(axis=1) / (fg_full[1:, :].sum(axis=1) + 1e-6)

    def best_step(sig: np.ndarray) -> float:
        s = sig - sig.mean()
        best_e, best_k = -1e18, default_step
        for step in np.linspace(4.75, 5.60, 35):
            # Sample phase energy variance: sharp grid gives max ratio between edge & center energy
            vals = []
            for ph in np.linspace(0.0, step, 12, endpoint=False):
                idx = np.round(ph + np.arange(0, int((len(s) - ph) / step)) * step).astype(int)
                idx = idx[(idx >= 1) & (idx < len(s) - 1)]
                if len(idx) > 10:
                    vals.append(float(np.mean(s[idx])))
            if vals:
                contrast = max(vals) - min(vals)
                if contrast > best_e:
                    best_e, best_k = contrast, float(step)
        return best_k

    sx = best_step(gx_1d)
    sy = best_step(gy_1d)
    return round(0.5 * (sx + sy), 3)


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
        if len(xs) > 0:
            e = float(np.mean(gx_1d[xs]))
            if e < best_ex:
                best_ex, best_px = e, float(px)

    best_py, best_ey = 0.0, 1e18
    for py in np.linspace(0.0, step - 0.05, 32):
        ys = np.round(py + np.arange(0, int((h - py) / step)) * step).astype(int)
        ys = ys[(ys >= 1) & (ys < h - 1)]
        if len(ys) > 0:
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
            (x[:, :, 3] > 0)
            & (y[:, :, 3] > 0)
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

    mask = out_fg[:, :, 3] > 0
    lab, n = ndimage.label(mask, structure=np.ones((3, 3), dtype=bool))
    if n > 1:
        sz = np.bincount(lab.ravel())
        sz[0] = 0
        min_keep = max(8, int(sz.max() * 0.025))
        keep = np.zeros(n + 1, dtype=bool)
        for cid in range(1, n + 1):
            if sz[cid] >= min_keep:
                keep[cid] = True
        out_fg[~keep[lab]] = 0

    oy, ox = np.where(out_fg[:, :, 3] > 0)
    return out_fg[oy.min():oy.max() + 1, ox.min():ox.max() + 1]


def compute_head_torso_center_x(sprite_rgba: np.ndarray, is_side: bool = False) -> float:
    body = sprite_rgba[:, :, 3] > 0
    lab, n = ndimage.label(body, structure=np.ones((3, 3), dtype=bool))
    if n > 1:
        sz = np.bincount(lab.ravel())
        sz[0] = 0
        body = lab == int(np.argmax(sz))

    ys, xs = np.where(body)
    y0, y1 = int(ys.min()), int(ys.max())
    bh = y1 - y0 + 1
    rgb = sprite_rgba[:, :, :3].astype(np.float32)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]

    top_band = np.zeros_like(body)
    top_band[y0:y0 + int(bh * 0.44), :] = True
    skin = (
        body & top_band
        & (r > 180.0) & (g > 130.0)
        & (r > g) & (g > b)
        & ((r - b) > 32.0) & ((r - g) < 85.0)
    )
    slab, sn = ndimage.label(skin)
    has_face = False
    face_cx = 0.0
    if sn > 0:
        ssz = np.bincount(slab.ravel())
        ssz[0] = 0
        if ssz.max() >= 14:
            _, fxs = np.where(slab == int(np.argmax(ssz)))
            face_cx = float(np.mean(fxs))
            has_face = True

    ht_y0 = y0 + int(bh * 0.14)
    ht_y1 = y0 + int(bh * 0.62)
    row_centers = []
    for ry in range(ht_y0, min(ht_y1, body.shape[0])):
        rxs = np.where(body[ry])[0]
        if len(rxs) >= 8:
            lo, hi = np.percentile(rxs, [12, 88])
            core = rxs[(rxs >= lo) & (rxs <= hi)]
            if len(core):
                row_centers.append(float(np.median(core)))
    torso_cx = float(np.median(row_centers)) if row_centers else float(np.mean(xs))

    if has_face and is_side:
        return 0.65 * torso_cx + 0.35 * face_cx
    elif has_face:
        return 0.72 * torso_cx + 0.28 * face_cx
    return torso_cx


def place_in_cell(cropped: np.ndarray, is_side: bool = False) -> tuple[np.ndarray, dict]:
    """Place cropped sprite into 64x96 locked to FOOT_Y=92, safely clamped inside [1, 62] to prevent clipping."""
    fh, fw, _ = cropped.shape
    # Safety cap if unusually wide outstretched gesture exceeds 62px
    if fw > CELL_W - 2:
        # Gently trim only if >62 (uniform downscale slightly? Better assert and handle cleanly)
        scale_fit = (CELL_W - 2) / float(fw)
        cropped = resample_epx_to_scale(cropped, scale_fit)
        fh, fw, _ = cropped.shape

    cx = compute_head_torso_center_x(cropped, is_side=is_side)
    target_cx = CELL_W // 2
    dst_x0 = int(round(target_cx - cx))
    # Shift gently inward if an outstretched hand/whisk would touch cell border
    if dst_x0 < 1:
        dst_x0 = 1
    if dst_x0 + fw > CELL_W - 1:
        dst_x0 = CELL_W - 1 - fw

    dst_y1 = FOOT_Y + 1
    dst_y0 = dst_y1 - fh
    clipped = (dst_x0 < 0 or dst_x0 + fw > CELL_W or dst_y0 < 1)

    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    sy0 = max(0, 1 - dst_y0)
    sx0 = max(0, -dst_x0)
    dy0 = max(1, dst_y0)
    dx0 = max(0, dst_x0)
    ch_copy = min(fh - sy0, dst_y1 - dy0)
    cw_copy = min(fw - sx0, CELL_W - dx0)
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
        "clipped": bool(clipped),
        "margin_left": int(ox.min()),
        "margin_right": int(CELL_W - 1 - ox.max()),
    }
    return cell, meta


def make_breath_idle_from_col0(col0_cell: np.ndarray) -> np.ndarray:
    """
    Create a subtle, crisp 1px idle breathing frame from Col 0:
    - Lower legs & boots stay anchored tightly at FOOT_Y=92
    - Head/shoulders/torso/arms drop by exactly 1px at the waist fold (zero gaps, zero hand-swap!)
    """
    ys, _ = np.where(col0_cell[:, :, 3] > 0)
    y_top, y_bot = int(ys.min()), int(ys.max())
    bh = y_bot - y_top + 1
    # Drop upper 66% of character down 1px (compresses 1 row inside mid-skirt/belt zone)
    split_y = y_top + int(round(bh * 0.68))

    out = np.zeros_like(col0_cell)
    # Keep lower body locked from split_y..FOOT_Y
    out[split_y:FOOT_Y + 1] = col0_cell[split_y:FOOT_Y + 1]
    # Shift upper body down 1px into y_top+1 .. split_y
    upper_src = col0_cell[y_top:split_y]
    dst_y0 = y_top + 1
    dst_y1 = dst_y0 + upper_src.shape[0]
    # Upper silhouette overwrites split_y row cleanly so belt/robe outline stays unbroken
    upper_mask = upper_src[:, :, 3] > 0
    slice_dst = out[dst_y0:dst_y1]
    slice_dst[upper_mask] = upper_src[upper_mask]
    # Clear any stray pixel above dst_y0
    out[:dst_y0] = 0
    return out


# ---------------------------------------------------------------------------
# 3. Low-saturation guofeng palette quantization (per NPC, sat <= 0.60)
# ---------------------------------------------------------------------------
def clamp_guofeng_rgb(rgb_tuple: tuple[int, int, int], max_sat: float = MAX_SAT, max_val: float = MAX_VAL) -> tuple[int, int, int]:
    r, g, b = rgb_tuple[0] / 255.0, rgb_tuple[1] / 255.0, rgb_tuple[2] / 255.0
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    if s > max_sat:
        s = max_sat
    if v > max_val:
        v = max_val
    nr, ng, nb = colorsys.hsv_to_rgb(h, s, v)
    return (int(round(nr * 255)), int(round(ng * 255)), int(round(nb * 255)))


def build_npc_palette(sheet_rgba: np.ndarray, max_colors: int = PALETTE_SIZE) -> np.ndarray:
    mask = sheet_rgba[:, :, 3] > 0
    fg_px = sheet_rgba[mask, :3]
    # Pack opaque pixels into a tiny RGB strip and run PIL median-cut quantizer
    n = len(fg_px)
    strip_w = 256
    strip_h = int(np.ceil(n / strip_w))
    padded = np.zeros((strip_h * strip_w, 3), dtype=np.uint8)
    padded[:n] = fg_px
    # Fill tail with foreground mean so median-cut ignores padding
    if strip_h * strip_w > n:
        padded[n:] = np.median(fg_px, axis=0).astype(np.uint8)
    strip_im = Image.fromarray(padded.reshape(strip_h, strip_w, 3), "RGB")
    q_im = strip_im.quantize(colors=max_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    pal_raw = q_im.getpalette()[:max_colors * 3]
    pal_list = []
    seen = set()
    for i in range(0, len(pal_raw), 3):
        c = clamp_guofeng_rgb((pal_raw[i], pal_raw[i + 1], pal_raw[i + 2]))
        if c not in seen:
            seen.add(c)
            pal_list.append(c)
    return np.array(pal_list, dtype=np.uint8)


def nearest_palette_redmean(px_f32: np.ndarray, pal_u8: np.ndarray) -> np.ndarray:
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


def quantize_sheet(sheet_rgba: np.ndarray, pal_u8: np.ndarray) -> np.ndarray:
    out = np.zeros_like(sheet_rgba)
    mask = sheet_rgba[:, :, 3] > 0
    out[mask, :3] = nearest_palette_redmean(sheet_rgba[mask, :3].astype(np.float32), pal_u8)
    out[mask, 3] = 255
    return out


# ---------------------------------------------------------------------------
# 4. OpenGL tangent-space normal map (+X right, +Y up, +Z out, bg=128,128,255)
# ---------------------------------------------------------------------------
def generate_tangent_normal_sheet(sheet_rgba: np.ndarray) -> np.ndarray:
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
            dist_body = ndimage.distance_transform_edt(mask).astype(np.float32)
            max_d = max(float(dist_body.max()), 1.0)
            vol_body = np.sqrt(np.clip(dist_body / max_d, 0.0, 1.0)) * 4.4
            vol_body = ndimage.gaussian_filter(vol_body, sigma=1.05)

            lum = 0.2126 * rgb[:, :, 0] + 0.7152 * rgb[:, :, 1] + 0.0722 * rgb[:, :, 2]
            lum_h = ndimage.gaussian_filter(lum, sigma=0.55) * 1.50
            height = np.where(mask, vol_body + lum_h, 0.0)

            gy, gx = np.gradient(height)
            # OpenGL tangent space: +X right, +Y up, +Z toward camera
            nx = -gx * 1.05
            ny = gy * 1.05
            nz = np.ones_like(height) * 1.15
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


# ---------------------------------------------------------------------------
# 5. 64x64 Antique-framed Pixel Portrait (matching portrait_swordsman palette vibe)
# ---------------------------------------------------------------------------
def build_portrait_64(front_col0_raw_rgba: np.ndarray, pal_u8: np.ndarray) -> np.ndarray:
    """Crop head+shoulders bust from cleaned Front Col 0 high-res RGBA into a 64x64 framed portrait."""
    ys, xs = np.where(front_col0_raw_rgba[:, :, 3] > 0)
    y0, y1 = int(ys.min()), int(ys.max())
    x0, x1 = int(xs.min()), int(xs.max())
    ch = y1 - y0 + 1

    # Bust crop: top of hair/hat down to mid-chest (~60% of figure height)
    bust_y0 = max(0, y0 - int(ch * 0.05))
    bust_y1 = min(front_col0_raw_rgba.shape[0], y0 + int(ch * 0.62))
    side_pad = int(ch * 0.07)
    cx = (x0 + x1) // 2
    half_span = max((bust_y1 - bust_y0) // 2, (x1 - x0) // 2 + side_pad)
    bx0 = max(0, cx - half_span)
    bx1 = min(front_col0_raw_rgba.shape[1], cx + half_span)
    bust = front_col0_raw_rgba[bust_y0:bust_y1, bx0:bx1]

    # Canvas 64x64 with subtle dark slate-blue radial gradient backdrop
    size = 64
    canvas = np.zeros((size, size, 4), dtype=np.uint8)
    yy, xx = np.indices((size, size))
    dist = np.sqrt(((xx - 31.5) / 34.0) ** 2 + ((yy - 30.0) / 34.0) ** 2)
    t = np.clip(dist, 0.0, 1.0)
    bg_inner = np.array([42.0, 56.0, 68.0])   # muted slate-cyan
    bg_outer = np.array([18.0, 24.0, 32.0])   # deep ink slate
    bg = bg_inner[None, None, :] * (1.0 - t[:, :, None]) + bg_outer[None, None, :] * t[:, :, None]
    canvas[:, :, :3] = np.clip(bg, 0, 255).astype(np.uint8)
    canvas[:, :, 3] = 255

    # Resize bust sharply into 54x56 inner area (bottom-aligned to frame inside edge)
    inner_w, inner_h = 56, 56
    bh, bw, _ = bust.shape
    scale = min(inner_w / float(bw), inner_h / float(bh))
    nw = max(1, int(round(bw * scale)))
    nh = max(1, int(round(bh * scale)))
    # Resize RGB with box (clean anti-noise from high-res JPEG) then snap to NPC palette; Alpha nearest!
    bust_pil = Image.fromarray(bust, "RGBA")
    bust_small = np.array(bust_pil.resize((nw, nh), Image.Resampling.NEAREST))
    fg_m = bust_small[:, :, 3] > 128
    if np.any(fg_m):
        bust_small[fg_m, :3] = nearest_palette_redmean(bust_small[fg_m, :3].astype(np.float32), pal_u8)

    dx0 = (size - nw) // 2
    dy0 = (size - 4) - nh
    dy0 = max(4, dy0)
    sub = canvas[dy0:dy0 + nh, dx0:dx0 + nw]
    sub[fg_m, :3] = bust_small[fg_m, :3]

    # Antique bronze-gold beveled pixel frame (harmonized with portrait_swordsman.png)
    im = Image.fromarray(canvas, "RGBA")
    dr = ImageDraw.Draw(im)
    outer_ink = (22, 18, 16, 255)
    gold_hi = (196, 166, 98, 255)
    gold_mid = (138, 112, 62, 255)
    gold_dk = (74, 58, 34, 255)
    dr.rectangle([0, 0, 63, 63], outline=outer_ink)
    dr.rectangle([1, 1, 62, 62], outline=gold_hi)
    dr.rectangle([2, 2, 61, 61], outline=gold_mid)
    dr.rectangle([3, 3, 60, 60], outline=gold_dk)
    # Corner rivets
    for (rx, ry) in [(2, 2), (61, 2), (2, 61), (61, 61)]:
        dr.point((rx, ry), fill=(224, 198, 128, 255))
    return np.array(im, dtype=np.uint8)


# ---------------------------------------------------------------------------
# 6. QA & Relighting preview
# ---------------------------------------------------------------------------
def compute_sat_stats(sheet_rgba: np.ndarray) -> dict:
    mask = sheet_rgba[:, :, 3] > 0
    rgb = sheet_rgba[mask, :3].astype(np.float32) / 255.0
    cmax = rgb.max(axis=1)
    cmin = rgb.min(axis=1)
    sat = np.where(cmax > 1e-4, (cmax - cmin) / np.maximum(cmax, 1e-6), 0.0)
    return {
        "mean": round(float(sat.mean()), 3),
        "p95": round(float(np.percentile(sat, 95)), 3),
        "max": round(float(sat.max()), 3),
    }


def relight_cell(albedo_rgba: np.ndarray, normal_rgb: np.ndarray) -> np.ndarray:
    mask = albedo_rgba[:, :, 3] > 0
    alb = albedo_rgba[:, :, :3].astype(np.float32) / 255.0
    n = (normal_rgb.astype(np.float32) / 255.0) * 2.0 - 1.0
    n = n / (np.linalg.norm(n, axis=2, keepdims=True) + 1e-6)
    lights = [
        ((0.72, 0.55, 0.65), (0.85, 0.66, 0.42)),   # warm lantern key from upper-right
        ((-0.75, 0.35, 0.50), (0.34, 0.44, 0.56)),  # cool sky bounce from left
    ]
    total = np.zeros_like(alb)
    total[:, :] = [0.38, 0.40, 0.44]
    view = np.array([0.0, 0.0, 1.0], dtype=np.float32)
    for ldir, lcol in lights:
        L = np.array(ldir, dtype=np.float32)
        L = L / np.linalg.norm(L)
        ndotl = np.clip(n[:, :, 0] * L[0] + n[:, :, 1] * L[1] + n[:, :, 2] * L[2], 0.0, 1.0)
        H = L + view
        H = H / np.linalg.norm(H)
        spec = np.power(np.clip(n[:, :, 0] * H[0] + n[:, :, 1] * H[1] + n[:, :, 2] * H[2], 0.0, 1.0), 18.0) * 0.14
        for ch in range(3):
            total[:, :, ch] += lcol[ch] * (ndotl * 1.10 + spec)
    out = np.zeros_like(albedo_rgba)
    out[mask, :3] = np.clip(alb[mask] * total[mask] * 255.0, 0, 255).astype(np.uint8)
    out[mask, 3] = 255
    return out


def make_checker(w: int, h: int, sq: int = 8) -> Image.Image:
    ys, xs = np.indices((h, w))
    chk = ((xs // sq) + (ys // sq)) % 2
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    arr[chk == 0] = (216, 220, 226, 255)
    arr[chk == 1] = (188, 194, 204, 255)
    return Image.fromarray(arr, "RGBA")


def run_qa_checks(npc_id: str, sheet: np.ndarray, normal: np.ndarray, portrait: np.ndarray, metas: list[dict], pal_len: int) -> dict:
    assert sheet.shape == (SHEET_H, SHEET_W, 4), f"{npc_id}: bad sheet shape {sheet.shape}"
    assert normal.shape == (SHEET_H, SHEET_W, 3), f"{npc_id}: bad normal shape {normal.shape}"
    assert portrait.shape == (64, 64, 4), f"{npc_id}: bad portrait shape {portrait.shape}"

    alpha = sheet[:, :, 3]
    assert set(np.unique(alpha).tolist()) == {0, 255}, f"{npc_id}: non-binary alpha"
    assert np.all(sheet[alpha == 0][:, :3] == 0), f"{npc_id}: non-zero RGB on transparent pixel"

    op = sheet[alpha == 255][:, :3].astype(np.float32)
    pure_mag = int(np.sum((op[:, 0] > 210) & (op[:, 1] < 60) & (op[:, 2] > 210)))
    mag_spill = int(np.sum(0.5 * (op[:, 0] + op[:, 2]) - op[:, 1] > 28.0))
    assert pure_mag == 0, f"{npc_id}: {pure_mag} pure magenta pixels remain!"
    assert mag_spill == 0, f"{npc_id}: {mag_spill} magenta-spill pixels remain!"

    assert np.all(normal[alpha == 0] == np.array([128, 128, 255])), f"{npc_id}: normal bg mismatch!"
    assert np.all(normal[alpha == 255][:, 2] >= 128), f"{npc_id}: normal Z < 0!"
    n_fg = (normal[:, :, :3].astype(np.float32) / 255.0) * 2.0 - 1.0
    n_lens = np.linalg.norm(n_fg[alpha == 255], axis=1)
    assert np.all((n_lens >= 0.90) & (n_lens <= 1.12)), f"{npc_id}: non-unit normals {n_lens.min():.3f}..{n_lens.max():.3f}"

    for m in metas:
        assert not m["clipped"], f"{npc_id} r{m['row']}c{m['col']} CLIPPED!"
        assert m["y_max"] == FOOT_Y, f"{npc_id} r{m['row']}c{m['col']} foot_y={m['y_max']} != {FOOT_Y}"

    sat = compute_sat_stats(sheet)
    assert sat["max"] <= 0.62, f"{npc_id}: max sat {sat['max']} > 0.62!"

    uniq_cols = len(np.unique(sheet[alpha == 255][:, :3], axis=0))
    hs = [m["h"] for m in metas]
    ws = [m["w"] for m in metas]
    return {
        "size": [SHEET_W, SHEET_H],
        "cell_size": [CELL_W, CELL_H],
        "grid": [COLS, ROWS],
        "used_colors": uniq_cols,
        "palette_cap": pal_len,
        "sat": sat,
        "pure_magenta_px": pure_mag,
        "magenta_spill_px": mag_spill,
        "height_px_front_c0": metas[0]["h"],
        "height_range": [min(hs), max(hs)],
        "width_range": [min(ws), max(ws)],
        "foot_y_all_92": True,
        "normal_aligned_and_unit": True,
        "normal_len_range": [round(float(n_lens.min()), 3), round(float(n_lens.max()), 3)],
        "zero_clipping": True,
    }


def downsample_area_crisp(cleaned_rgba: np.ndarray, scale: float) -> np.ndarray:
    """
    Supersampled majority-alpha area-median resampling:
    Eliminates dropout on thin hands/boots/sword-hilts while keeping razor-crisp pixel edges
    with ZERO mixel blurring and ZERO dark-outline erosion.
    """
    sh, sw, _ = cleaned_rgba.shape
    new_h = max(1, int(round(sh * scale)))
    new_w = max(1, int(round(sw * scale)))
    out_fg = np.zeros((new_h, new_w, 4), dtype=np.uint8)
    for dy in range(new_h):
        y0 = int(dy / scale)
        y1 = max(y0 + 1, min(sh, int(round((dy + 1) / scale))))
        for dx in range(new_w):
            x0 = int(dx / scale)
            x1 = max(x0 + 1, min(sw, int(round((dx + 1) / scale))))
            patch = cleaned_rgba[y0:y1, x0:x1]
            op = patch[patch[:, :, 3] > 0, :3]
            if len(op) > 0 and len(op) * 2 >= patch.shape[0] * patch.shape[1]:
                out_fg[dy, dx, :3] = np.median(op, axis=0).astype(np.uint8)
                out_fg[dy, dx, 3] = 255

    # Remove only stray tiny isolated specks
    mask = out_fg[:, :, 3] > 0
    lab, n = ndimage.label(mask, structure=np.ones((3, 3), dtype=bool))
    if n > 1:
        sz = np.bincount(lab.ravel())
        sz[0] = 0
        min_keep = max(8, int(sz.max() * 0.025))
        keep = np.zeros(n + 1, dtype=bool)
        for cid in range(1, n + 1):
            if sz[cid] >= min_keep:
                keep[cid] = True
        out_fg[~keep[lab]] = 0

    oy, ox = np.where(out_fg[:, :, 3] > 0)
    return out_fg[oy.min():oy.max() + 1, ox.min():ox.max() + 1]


def _rgb_to_hsv_vec(rgb_u8: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    arr = rgb_u8.astype(np.float32) / 255.0
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    cmax = arr.max(axis=2)
    cmin = arr.min(axis=2)
    delta = cmax - cmin
    h = np.zeros_like(cmax)
    nz = delta > 1e-5
    rm = nz & (cmax == r)
    gm = nz & (cmax == g)
    bm = nz & (cmax == b)
    h[rm] = ((g[rm] - b[rm]) / delta[rm]) % 6.0
    h[gm] = ((b[gm] - r[gm]) / delta[gm]) + 2.0
    h[bm] = ((r[bm] - g[bm]) / delta[bm]) + 4.0
    h *= 60.0
    s = np.where(cmax > 1e-5, delta / np.maximum(cmax, 1e-5), 0.0)
    return h, s, cmax


def _ramp_colors(t: np.ndarray, c_lo: tuple[int, int, int], c_mid: tuple[int, int, int], c_hi: tuple[int, int, int]) -> np.ndarray:
    t = np.clip(t, 0.0, 1.0)
    lo = np.array(c_lo, dtype=np.float32)
    mid = np.array(c_mid, dtype=np.float32)
    hi = np.array(c_hi, dtype=np.float32)
    out = np.empty((*t.shape, 3), dtype=np.float32)
    low_m = t <= 0.5
    tl = (t * 2.0)[..., None]
    th = ((t - 0.5) * 2.0)[..., None]
    out[low_m] = (lo * (1.0 - tl) + mid * tl)[low_m]
    out[~low_m] = (mid * (1.0 - th) + hi * th)[~low_m]
    return np.clip(np.round(out), 0, 255).astype(np.uint8)


def apply_costume_recolor_rgba(npc_id: str, cell_rgba: np.ndarray) -> np.ndarray:
    """
    Deterministic low-saturation costume differentiation pass (PR #15 review):
      - npc_luoyang_scholar: cool slate-cyan robe -> warm ivory/parchment-beige scholar robe
        (keeps black scholar cap, skin, beard, bamboo scroll, shoes & crisp dark outlines intact).
      - npc_wudang_song: cool slate-cyan robe -> deep indigo-navy enforcer robe (one full tier
        darker than Wudang outer disciple & envoy) with subtle muted bronze/gold guard highlight.
    Applied on high-res cleaned cells BEFORE downsampling/quantization/portrait generation so
    both the 4x4 sprite sheet and 64x64 portrait stay 100% color-consistent.
    """
    if npc_id not in ("npc_luoyang_scholar", "npc_wudang_song"):
        return cell_rgba

    out = cell_rgba.copy()
    fg = out[:, :, 3] > 0
    if not np.any(fg):
        return out

    gh = out.shape[0]
    rel_y = np.arange(gh, dtype=np.float32)[:, None] / float(max(gh - 1, 1))
    h, s, v = _rgb_to_hsv_vec(out[:, :, :3])

    if npc_id == "npc_luoyang_scholar":
        # Robe region only (rel_y >= 0.37 strictly excludes the black scholar cap above rel_y~0.30)
        robe_main = fg & (rel_y >= 0.37) & (h >= 162.0) & (h <= 238.0) & (s >= 0.06) & (v >= 0.25)
        if np.any(robe_main):
            t = np.clip((v - 0.25) / 0.27, 0.0, 1.0)
            # Warm rice-paper / light beige-taupe Confucian scholar robe (sat ~0.13-0.23)
            recolored = _ramp_colors(t, (142, 129, 110), (196, 181, 156), (229, 219, 198))
            out[robe_main, :3] = recolored[robe_main]

        # Softly warm any cool slate hem/shadow transition pixels inside the robe (keep dark outlines untouched!)
        robe_dk = fg & (rel_y >= 0.40) & (h >= 180.0) & (h <= 245.0) & (s >= 0.08) & (v >= 0.21) & (v < 0.25)
        if np.any(robe_dk):
            t = np.clip((v - 0.21) / 0.04, 0.0, 1.0)
            recolored_dk = _ramp_colors(t, (76, 66, 56), (96, 84, 72), (118, 106, 90))
            out[robe_dk, :3] = recolored_dk[robe_dk]

    elif npc_id == "npc_wudang_song":
        # Robe & top hair-ribbon shifted to crisp deep daqing/indigo-navy (distinctly darker than envoy/disciple)
        robe_mask = (
            fg
            & ((rel_y >= 0.37) | (rel_y <= 0.14))
            & (h >= 162.0)
            & (h <= 232.0)
            & (s >= 0.08)
            & (v >= 0.24)
        )
        if np.any(robe_mask):
            t = np.clip((v - 0.24) / 0.26, 0.0, 1.0)
            # Deep indigo-navy ramp (max sat ~0.46 << 0.62)
            recolored = _ramp_colors(t, (30, 39, 58), (48, 63, 90), (76, 97, 130))
            out[robe_mask, :3] = recolored[robe_mask]

        # Deepen cool slate mid-dark shadows so folds stay cohesive in deep navy
        robe_dk = fg & (rel_y >= 0.40) & (h >= 185.0) & (h <= 238.0) & (s >= 0.08) & (v >= 0.19) & (v < 0.24)
        if np.any(robe_dk):
            t = np.clip((v - 0.19) / 0.05, 0.0, 1.0)
            recolored_dk = _ramp_colors(t, (24, 30, 44), (30, 38, 56), (38, 48, 70))
            out[robe_dk, :3] = recolored_dk[robe_dk]

    return out


def apply_song_bronze_belt_and_guard(cell: np.ndarray, row: int, col: int) -> np.ndarray:
    """
    Add a crisp low-saturation antique bronze/gold waist clasp/token and highlight the
    sword crossguard on Song Mingyuan (npc_wudang_song) so he reads unmistakably as
    Wudang's Law Enforcement Disciple in both close-ups and wide shots.
    """
    out = cell.copy()
    gold_hi = np.array([208, 174, 102, 255], dtype=np.uint8)   # sat=0.51 <= 0.60
    gold_mid = np.array([164, 128, 66, 255], dtype=np.uint8)   # sat=0.60 <= 0.60
    gold_dk = np.array([112, 84, 44, 255], dtype=np.uint8)

    fg = out[:, :, 3] > 0
    if not np.any(fg):
        return out

    # Locate torso horizontal center at waist band (y=62..67)
    belt_rows = [y for y in range(62, 68)]
    waist_xs = []
    for y in belt_rows:
        rxs = np.where(fg[y])[0]
        if len(rxs) >= 8:
            waist_xs.append(float(np.median(rxs)))
    cx = int(round(float(np.median(waist_xs)))) if waist_xs else (CELL_W // 2)

    # Locate exact dark belt Y row by searching lowest mean luminance across torso core
    best_y, best_lum = 64, 999.0
    for y in range(60, 68):
        x0, x1 = max(0, cx - 5), min(CELL_W, cx + 6)
        m = fg[y, x0:x1]
        if np.sum(m) >= 6:
            px = out[y, x0:x1, :3][m].astype(np.float32)
            lum = float(np.mean(0.2126 * px[:, 0] + 0.7152 * px[:, 1] + 0.0722 * px[:, 2]))
            if lum < best_lum:
                best_lum = lum
                best_y = y

    def set_if_fg(py: int, px: int, rgba: np.ndarray) -> None:
        if 0 <= py < CELL_H and 0 <= px < CELL_W and fg[py, px]:
            out[py, px] = rgba

    # 1. Crisp antique bronze waist clasp/enforcement token on dark sash
    if row == 0:  # Front: centered bronze belt plaque + side trim pips
        set_if_fg(best_y, cx - 1, gold_mid)
        set_if_fg(best_y, cx, gold_hi)
        set_if_fg(best_y, cx + 1, gold_mid)
        set_if_fg(best_y + 1, cx - 1, gold_dk)
        set_if_fg(best_y + 1, cx, gold_mid)
        set_if_fg(best_y + 1, cx + 1, gold_dk)
        # Small enforcement waist-token highlight tucked beside sash knot (left side of viewer's belt)
        for ox in (cx - 4, cx + 4):
            set_if_fg(best_y, ox, gold_mid)
    elif row == 1:  # Left-facing: clasp on forward side + side bronze stud
        set_if_fg(best_y, cx - 2, gold_hi)
        set_if_fg(best_y, cx - 1, gold_mid)
        set_if_fg(best_y + 1, cx - 2, gold_mid)
        set_if_fg(best_y, cx + 2, gold_dk)
    elif row == 2:  # Right-facing: mirror
        set_if_fg(best_y, cx + 2, gold_hi)
        set_if_fg(best_y, cx + 1, gold_mid)
        set_if_fg(best_y + 1, cx + 2, gold_mid)
        set_if_fg(best_y, cx - 2, gold_dk)
    else:  # Back: centered brass belt buckle
        set_if_fg(best_y, cx - 1, gold_mid)
        set_if_fg(best_y, cx, gold_hi)
        set_if_fg(best_y, cx + 1, gold_mid)
        set_if_fg(best_y + 1, cx, gold_dk)

    # 2. Brighten existing warm brass/copper sword crossguard & chape (strictly avoiding face/skin hands)
    h_arr, s_arr, v_arr = _rgb_to_hsv_vec(out[:, :, :3])
    # Sword hilt/guard sits around y=62..74, warm wood/bronze hue, moderate value (<0.72 avoids bright skin!)
    # Check outer diagonal scabbard zone (outside central torso or extending down-side)
    yy, xx = np.indices((CELL_H, CELL_W))
    if row == 0:
        sword_zone = (yy >= 63) & (yy <= 82) & (xx >= cx + 2)
    elif row == 1:
        sword_zone = (yy >= 61) & (yy <= 82) & (xx >= cx - 2)
    elif row == 2:
        sword_zone = (yy >= 61) & (yy <= 82) & (xx <= cx + 2)
    else:
        sword_zone = (yy >= 68) & (yy <= 84) & (xx <= cx - 5)

    # Only lift small bronze/copper fittings (moderate-warm, not dark outlines or pale flesh hands)
    bronze_cand = fg & sword_zone & (h_arr >= 12.0) & (h_arr <= 42.0) & (s_arr >= 0.30) & (v_arr >= 0.34) & (v_arr <= 0.68)
    if np.any(bronze_cand):
        # Pick the brightest ~40% pixels in sword zone as guard/chape brass highlights
        thr = float(np.percentile(v_arr[bronze_cand], 55))
        guard_hi = bronze_cand & (v_arr >= thr)
        out[guard_hi] = gold_hi
        guard_mid = bronze_cand & (v_arr < thr) & (v_arr >= thr - 0.12)
        out[guard_mid] = gold_mid

    return out


def process_one_npc(spec: dict) -> tuple[dict, np.ndarray, np.ndarray, np.ndarray]:
    npc_id = spec["id"]
    raw_rgb = np.array(Image.open(RAW_DIR / spec["raw"]).convert("RGB"))
    fg_full = extract_fullsheet_fg_mask(raw_rgb)
    step = refine_native_pitch(raw_rgb, fg_full, spec["native_step"])
    boxes = segment_cells_valley(fg_full)

    # First pass: clean all 16 high-res cells (preserving dark outlines!)
    cleaned_cells: dict[tuple[int, int], np.ndarray] = {}
    for r in range(ROWS):
        for c in range(COLS):
            by0, by1, bx0, bx1 = boxes[r][c]
            crgb = raw_rgb[by0:by1, bx0:bx1]
            cfg = fg_full[by0:by1, bx0:bx1]
            cleaned = clean_cell_edges_and_despill(crgb, cfg)
            ys, xs = np.where(cleaned[:, :, 3] > 0)
            cropped_clean = cleaned[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
            cleaned_cells[(r, c)] = apply_costume_recolor_rgba(npc_id, cropped_clean)

    front_col0_raw_rgba = cleaned_cells[(0, 0)]
    # Uniform scale locked to Front Col 0 standing height (preserves natural proportions!)
    ref_h = float(front_col0_raw_rgba.shape[0])
    scale = spec["target_h"] / ref_h

    sheet = np.zeros((SHEET_H, SHEET_W, 4), dtype=np.uint8)
    metas = []
    for r in range(ROWS):
        is_side = r in (1, 2)
        for c in range(COLS):
            if c == 1 and r in spec["breath_fix_rows"]:
                # Generate subtle 1px idle breathing frame from Col 0 after Col 0 is placed
                col0_cell = sheet[r * CELL_H:(r + 1) * CELL_H, 0:CELL_W]
                cell = make_breath_idle_from_col0(col0_cell)
                oy, ox = np.where(cell[:, :, 3] > 0)
                meta = {
                    "h": int(oy.max() - oy.min() + 1),
                    "w": int(ox.max() - ox.min() + 1),
                    "y_min": int(oy.min()),
                    "y_max": int(oy.max()),
                    "x_min": int(ox.min()),
                    "x_max": int(ox.max()),
                    "body_cx": round(compute_head_torso_center_x(cell, is_side=is_side), 2),
                    "target_cx": CELL_W // 2,
                    "clipped": False,
                    "margin_left": int(ox.min()),
                    "margin_right": int(CELL_W - 1 - ox.max()),
                    "breath_fix_from_col0": True,
                }
            else:
                resamp = downsample_area_crisp(cleaned_cells[(r, c)], scale)
                cell, meta = place_in_cell(resamp, is_side=is_side)
            if npc_id == "npc_wudang_song":
                cell = apply_song_bronze_belt_and_guard(cell, r, c)
            sheet[r * CELL_H:(r + 1) * CELL_H, c * CELL_W:(c + 1) * CELL_W] = cell
            meta["row"] = r
            meta["col"] = c
            meta["dir"] = ROW_LABELS[r]
            metas.append(meta)

    # Low-saturation per-NPC palette quantization
    pal = build_npc_palette(sheet, PALETTE_SIZE)
    sheet_q = quantize_sheet(sheet, pal)

    # Normal map & 64x64 antique portrait
    normal = generate_tangent_normal_sheet(sheet_q)
    portrait = build_portrait_64(front_col0_raw_rgba, pal)

    qa = run_qa_checks(npc_id, sheet_q, normal, portrait, metas, len(pal))
    qa["native_step"] = step
    qa["uniform_scale"] = round(scale, 4)
    qa["target_h"] = spec["target_h"]
    qa["breath_fix_rows"] = spec["breath_fix_rows"]

    # Save to both export archive and Godot textures dir
    for out_dir in (EXPORT_DIR, GODOT_TEX_DIR):
        out_dir.mkdir(parents=True, exist_ok=True)
        Image.fromarray(sheet_q, "RGBA").save(out_dir / f"{npc_id}_sheet.png", optimize=True)
        Image.fromarray(normal, "RGB").save(out_dir / f"{npc_id}_normal.png", optimize=True)
        Image.fromarray(portrait, "RGBA").save(out_dir / f"portrait_{npc_id}.png", optimize=True)

    return qa, sheet_q, normal, portrait


def load_font(size: int):
    for p in [
        "/System/Library/Fonts/PingFang.ttc",
        "/System/Library/Fonts/STHeiti Medium.ttc",
        "/System/Library/Fonts/Helvetica.ttc",
    ]:
        if Path(p).exists():
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def build_roster_board(results: list[tuple[dict, dict, np.ndarray, np.ndarray, np.ndarray]]) -> None:
    """Build crisp compact 3x3 roster QA board (<500KB JPEG) showing Albedo 4x4, Normal, Relit, Portrait."""
    PREVIEW_JPG.parent.mkdir(parents=True, exist_ok=True)
    tile_w, tile_h = 540, 390
    pad = 14
    header_h = 52
    cols_g, rows_g = 3, 3
    board_w = cols_g * tile_w + (cols_g + 1) * pad
    board_h = header_h + rows_g * tile_h + (rows_g + 1) * pad

    board = Image.new("RGB", (board_w, board_h), (28, 32, 38))
    dr = ImageDraw.Draw(board)
    f_title = load_font(22)
    f_sub = load_font(14)
    f_sm = load_font(11)

    dr.text(
        (pad, 14),
        "Phase 3A Task #14 — 9 Formal NPCs QA Roster Board (4x4 Albedo + Normal + Relit + 64x64 Portrait)",
        fill=(236, 224, 198),
        font=f_title,
    )

    for idx, (spec, qa, sheet, normal, portrait) in enumerate(results):
        gr, gc = divmod(idx, cols_g)
        tx = pad + gc * (tile_w + pad)
        ty = header_h + pad + gr * (tile_h + pad)
        dr.rounded_rectangle([tx, ty, tx + tile_w, ty + tile_h], radius=8, fill=(40, 46, 54), outline=(92, 100, 112), width=1)

        tag = " [REPLACE #5]" if spec["replaces_placeholder"] else ""
        dr.text((tx + 10, ty + 8), f"{spec['id']} · {spec['name']}{tag}", fill=(242, 232, 208), font=f_sub)
        fix_txt = f" fix={spec['breath_fix_rows']}" if spec["breath_fix_rows"] else ""
        dr.text(
            (tx + 10, ty + 28),
            f"h={qa['height_range'][0]}-{qa['height_range'][1]}px  cols={qa['used_colors']}  satMax={qa['sat']['max']}  mag=0  foot=92{fix_txt}",
            fill=(176, 198, 186),
            font=f_sm,
        )

        # Left: 4x4 Albedo sheet at 0.85x (218x326) on checker
        sh_w, sh_h = 216, 324
        chk = make_checker(sh_w, sh_h, sq=8)
        sh_im = Image.fromarray(sheet, "RGBA").resize((sh_w, sh_h), Image.Resampling.NEAREST)
        chk.alpha_composite(sh_im)
        board.paste(chk.convert("RGB"), (tx + 10, ty + 52))

        # Middle: OpenGL Normal map (136x204)
        nm_w, nm_h = 136, 204
        nm_im = Image.fromarray(normal, "RGB").resize((nm_w, nm_h), Image.Resampling.NEAREST)
        board.paste(nm_im, (tx + 236, ty + 52))
        dr.text((tx + 236, ty + 260), "OpenGL Normal", fill=(160, 174, 210), font=f_sm)

        # Right top: 64x64 Portrait zoomed 2x (128x128)
        pt_im = Image.fromarray(portrait, "RGBA").resize((128, 128), Image.Resampling.NEAREST)
        board.paste(pt_im.convert("RGB"), (tx + 390, ty + 52))
        dr.text((tx + 390, ty + 184), "Portrait 64x64 (2x)", fill=(214, 196, 152), font=f_sm)

        # Right bottom: Relit Front Col 0 + Col 3 zoomed ~1.25x
        fc0 = sheet[0:CELL_H, 0:CELL_W]
        nc0 = normal[0:CELL_H, 0:CELL_W]
        rl0 = relight_cell(fc0, nc0)
        fc3 = sheet[0:CELL_H, 3 * CELL_W:4 * CELL_W]
        nc3 = normal[0:CELL_H, 3 * CELL_W:4 * CELL_W]
        rl3 = relight_cell(fc3, nc3)
        bg_rl = make_checker(156, 118, sq=6)
        r0_im = Image.fromarray(rl0, "RGBA").resize((72, 108), Image.Resampling.NEAREST)
        r3_im = Image.fromarray(rl3, "RGBA").resize((72, 108), Image.Resampling.NEAREST)
        bg_rl.alpha_composite(r0_im, (4, 5))
        bg_rl.alpha_composite(r3_im, (80, 5))
        board.paste(bg_rl.convert("RGB"), (tx + 236, ty + 280))
        dr.text((tx + 400, ty + 284), "Relit Front", fill=(228, 206, 160), font=f_sm)
        dr.text((tx + 400, ty + 302), "Col 0 (Idle)", fill=(190, 196, 204), font=f_sm)
        dr.text((tx + 400, ty + 318), "Col 3 (Talk)", fill=(190, 196, 204), font=f_sm)
        dr.text((tx + 400, ty + 340), f"step={qa['native_step']}", fill=(154, 164, 178), font=f_sm)

    # Save under 500KB with adaptive quality
    for q in (84, 78, 72, 66, 60):
        board.save(PREVIEW_JPG, "JPEG", quality=q, optimize=True)
        if PREVIEW_JPG.stat().st_size <= 490 * 1024:
            break
    print(f"Saved preview board: {PREVIEW_JPG} ({PREVIEW_JPG.stat().st_size // 1024} KB)")


def write_catalog(results: list[tuple[dict, dict, np.ndarray, np.ndarray, np.ndarray]]) -> None:
    CATALOG_JSON.parent.mkdir(parents=True, exist_ok=True)
    entries = []
    for spec, qa, _, _, _ in results:
        entries.append({
            "id": spec["id"],
            "dialogue_npc_id": spec["dialogue_npc_id"],
            "name": spec["name"],
            "title": spec["title"],
            "faction": spec["faction"],
            "faction_label": spec["faction_label"],
            "region_hint": spec["region_hint"],
            "replaces_placeholder": spec["replaces_placeholder"],
            "sheet": f"{spec['id']}_sheet.png",
            "normal": f"{spec['id']}_normal.png",
            "portrait": f"portrait_{spec['id']}.png",
            "sheet_size": [SHEET_W, SHEET_H],
            "cell_size": [CELL_W, CELL_H],
            "grid": [COLS, ROWS],
            "row_order": ROW_LABELS,
            "idle_cols": [0, 1],
            "talk_cols": [2, 3],
            "height_px": qa["height_px_front_c0"],
            "foot_y": FOOT_Y,
            "pixel_size_m": 0.0175,
        })
    catalog = {
        "schema_version": 1,
        "pipeline": "08_char_actions_v5 / 14_npcs_luoyang_wudang",
        "origin": "100% project-original AI-assisted hand-drawn pixel sprites (image-generator pure #FF00FF raw -> industrial Python cleanup & OpenGL normal derivation)",
        "npcs": entries,
    }
    CATALOG_JSON.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote catalog: {CATALOG_JSON}")


def main() -> None:
    results = []
    qa_summary = {}
    for spec in NPC_SPECS:
        qa, sheet, normal, portrait = process_one_npc(spec)
        results.append((spec, qa, sheet, normal, portrait))
        qa_summary[spec["id"]] = qa
        print(
            f"[OK] {spec['id']:22s} h={qa['height_px_front_c0']} ({qa['height_range'][0]}..{qa['height_range'][1]}) "
            f"cols={qa['used_colors']:2d} sat={qa['sat']['mean']:.3f}/{qa['sat']['max']:.3f} "
            f"step={qa['native_step']:.3f} mag=0 clip=0"
        )

    QA_JSON.write_text(json.dumps(qa_summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    write_catalog(results)
    build_roster_board(results)
    print(f"\nAll {len(results)} NPCs processed & verified!")


if __name__ == "__main__":
    main()
