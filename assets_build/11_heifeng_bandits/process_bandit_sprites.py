#!/usr/bin/env python3
"""
Task #16: Heifeng Bandits Official Sprite Pipeline (Route C / v5)
Replaces the #3 placeholder recolor script with 6 verified original AI-assisted
hand-drawn #FF00FF 4x4 sheets:
  - enemy_heifeng_leibiao_{walk,combat}_{sheet,normal}.png
  - enemy_heifeng_blade_{walk,combat}_{sheet,normal}.png
  - enemy_heifeng_spear_{walk,combat}_{sheet,normal}.png
  - portrait_heifeng_{leibiao,blade,spear}.png (256x256 diamond bronze-gold frame)

Reuses core algorithms from assets_build/14_npcs_luoyang_wudang/process_npc_sprites.py
(4-border flood-fill #FF00FF removal + interior hole removal, dark-outline-preserving
despill, phase-locked native pixel resampling + EPX Scale2x, guofeng low-saturation
quantization sat <= 0.62, OpenGL tangent-space normal generation) and
assets_build/08_char_actions_v5/process_action_sheets.py (head-proportion-locked
Walk/Combat scale, weapon-immune head/torso X centering).

Crimson-safe despill note:
  Leibiao's dark crimson inner robe/headband and Spear's crimson tassel have
  R >> G >= B. True magenta bleed always has elevated B above G (and R above G).
  All despill passes require B > G + threshold so warm crimson and bronze bracers
  stay rich and intact while zero pink/magenta residual pixels survive.
"""

from __future__ import annotations

from collections import deque
import json
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "assets_build/14_npcs_luoyang_wudang"))
import process_npc_sprites as pns

RAW_DIR = ROOT / "assets_build/11_heifeng_bandits/raw"
WORK_DIR = ROOT / "assets_build/11_heifeng_bandits"
TEX_DIR = ROOT / "demos/godot-cuihu/assets/textures"
PREVIEW_JPG = ROOT / "assets_build/previews/heifeng_bandits_board.jpg"
QA_JSON = WORK_DIR / "qa_report.json"

CELL_H = 96
ROWS = 4
COLS = 4
FOOT_Y = 92
MAX_SAT = 0.58       # Strictly <= 0.62 low-saturation guofeng standard
MAX_VAL = 0.93       # Soft warm cap
PALETTE_SIZE = 46    # Unified per-bandit Walk+Combat palette

ROW_LABELS = ["front", "left", "right", "back"]

BANDIT_SPECS = [
    {
        "id": "leibiao",
        "name": "铁臂煞·雷彪",
        "title": "黑风寨二当家",
        "walk_raw": "enemy_heifeng_leibiao_walk_raw.jpg",
        "combat_raw": "enemy_heifeng_leibiao_combat_raw.jpg",
        "walk_cell_w": 64,
        "combat_cell_w": 128,
        "walk_target_h": 87.0,      # v2 头领版：魁梧高 86-88px（对比刀客 73px / 枪哨 74px / 主角 74px 高约 18-19%）
        "walk_ref_rc": (0, 0),      # Front Col 0 body height
        "combat_scale_override": 0.98,  # 匹配新 Walk 头身比例 (head_h ~33px vs 32px)，高举大刀零顶裁(top>=3)、横劈零边裁
        "default_pitch": 5.20,
        "portrait_bust_ratio": 0.56,
    },
    {
        "id": "blade",
        "name": "黑风刀客",
        "title": "绿林悍匪",
        "walk_raw": "enemy_heifeng_blade_walk_raw.jpg",
        "combat_raw": "enemy_heifeng_blade_combat_raw.jpg",
        "walk_cell_w": 64,
        "combat_cell_w": 128,
        "walk_target_h": 73.0,      # STORY_OUTLINE 4.1: 约 73px
        "walk_ref_rc": (0, 0),
        "combat_scale_override": None,
        "default_pitch": 5.20,
        "portrait_bust_ratio": 0.58,
    },
    {
        "id": "spear",
        "name": "黑风长枪哨",
        "title": "绿林悍匪",
        "walk_raw": "enemy_heifeng_spear_walk_raw.jpg",
        "combat_raw": "enemy_heifeng_spear_combat_raw.jpg",
        "walk_cell_w": 64,
        "combat_cell_w": 128,
        "walk_target_h": 74.0,      # STORY_OUTLINE 4.1: 约 74px (body height, ignoring tall spear tip!)
        "walk_ref_rc": (1, 0),      # Row 1 Col 0 has pure body height (no vertical spear tip above head)
        "combat_scale_override": 1.10,  # Exact head parity (~25px vs walk 26px) + zero clipping inside 128x96
        "default_pitch": 5.20,
        "portrait_bust_ratio": 0.56,
    },
]


# ---------------------------------------------------------------------------
# 1. Background removal & crimson-safe magenta despill
# ---------------------------------------------------------------------------
def extract_fg_mask_crimson_safe(rgb_u8: np.ndarray) -> np.ndarray:
    """
    4-border flood-fill #FF00FF removal + interior pure-magenta hole removal.
    Protects warm dark crimson headbands & spear tassels (where B <= G + 20).
    """
    h, w, _ = rgb_u8.shape
    rgb = rgb_u8.astype(np.float32)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    mag_score = 0.5 * (r + b) - g
    bg_dist = np.linalg.norm(rgb - np.array([255.0, 0.0, 255.0], dtype=np.float32), axis=2)

    # Require genuine blue lift above green for magenta candidate (avoids eating crimson!)
    is_bg_cand = ((mag_score > 58.0) & (b > g + 22.0) & (r > g + 22.0)) | (bg_dist < 118.0)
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

    # Interior enclosed pure-magenta holes (between arms/torso, legs, weapon/tassel loops)
    pure_mag_hole = (mag_score > 92.0) & (b > g + 45.0) & (r > g + 45.0) & (bg_dist < 105.0)
    bg_mask |= pure_mag_hole
    hole_halo = ndimage.binary_dilation(pure_mag_hole, iterations=1) & (mag_score > 46.0) & (b > g + 20.0)
    bg_mask |= hole_halo

    fg = ~bg_mask
    lab, ncomp = ndimage.label(fg, structure=np.ones((3, 3), dtype=bool))
    if ncomp > 0:
        sizes = np.bincount(lab.ravel())
        sizes[0] = 0
        keep = sizes >= 100
        keep[0] = False
        fg = keep[lab]
    return fg


def clean_cell_edges_crimson_safe(cell_rgb_u8: np.ndarray, cell_fg: np.ndarray) -> np.ndarray:
    """
    2-pass bright-magenta halo trim + crimson-safe 2px despill preserving crisp dark-brown
    outlines AND rich warm crimson headbands/tassels.
    """
    h, w, _ = cell_rgb_u8.shape
    rgb = cell_rgb_u8.astype(np.float32).copy()
    fg = cell_fg.copy()

    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    mag_score = 0.5 * (r + b) - g
    bg_dist = np.linalg.norm(rgb - np.array([255.0, 0.0, 255.0], dtype=np.float32), axis=2)
    lum = 0.2126 * r + 0.7152 * g + 0.0722 * b

    # Pass 1: trim genuine BRIGHT magenta JPEG halo on outer edge (never eat dark brown outlines or crimson!)
    for _ in range(2):
        er = ndimage.binary_erosion(fg, structure=np.ones((3, 3), dtype=bool), border_value=0)
        edge = fg & (~er)
        is_pink_halo = (b > g + 18.0) & (r > g + 18.0) & ((mag_score > 30.0) | (bg_dist < 142.0))
        halo = edge & (lum > 68.0) & is_pink_halo
        if not np.any(halo):
            break
        fg[halo] = False

    # Pass 2: despill subtle magenta tint on outermost 2px ring (only when B genuinely rises above G)
    er2 = ndimage.binary_erosion(fg, structure=np.ones((3, 3), dtype=bool), border_value=0)
    edge1 = fg & (~er2)
    er3 = ndimage.binary_erosion(er2, structure=np.ones((3, 3), dtype=bool), border_value=0)
    edge2 = er2 & (~er3)

    spill1 = edge1 & (b > g + 6.0) & (r > g + 4.0)
    if np.any(spill1):
        gv = rgb[spill1, 1]
        # Preserve warm red if pixel is strongly red-dominant, only kill excess blue-magenta
        is_crimson = (rgb[spill1, 0] - rgb[spill1, 2]) > 42.0
        rgb[spill1, 2] = np.minimum(rgb[spill1, 2], gv + 5.0)
        rgb[spill1, 0] = np.where(is_crimson, rgb[spill1, 0], np.minimum(rgb[spill1, 0], gv + 8.0))

    spill2 = edge2 & (b > g + 12.0) & (r > g + 10.0)
    if np.any(spill2):
        gv = rgb[spill2, 1]
        is_crimson = (rgb[spill2, 0] - rgb[spill2, 2]) > 42.0
        rgb[spill2, 2] = np.minimum(rgb[spill2, 2], gv + 8.0)
        rgb[spill2, 0] = np.where(is_crimson, rgb[spill2, 0], np.minimum(rgb[spill2, 0], gv + 12.0))

    # Despill dark outline pixels anywhere tainted by pink/purple into crisp neutral dark brown
    pink_outline = fg & (lum < 95.0) & (b > g + 10.0) & (r > g + 8.0)
    if np.any(pink_outline):
        gv = rgb[pink_outline, 1]
        rgb[pink_outline, 0] = np.minimum(rgb[pink_outline, 0], gv + 10.0)
        rgb[pink_outline, 2] = np.minimum(rgb[pink_outline, 2], gv + 5.0)

    # Final safety sweep for any leftover interior magenta bleed (strictly B > G + 22 & R > G + 22)
    rem_mag = fg & (b > g + 22.0) & (r > g + 22.0) & (mag_score > 28.0)
    if np.any(rem_mag):
        gv = rgb[rem_mag, 1]
        rgb[rem_mag, 0] = np.minimum(rgb[rem_mag, 0], gv + 14.0)
        rgb[rem_mag, 2] = np.minimum(rgb[rem_mag, 2], gv + 8.0)

    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[fg, :3] = np.clip(np.round(rgb[fg]), 0, 255).astype(np.uint8)
    out[fg, 3] = 255
    return out


# ---------------------------------------------------------------------------
# 2. Exact zero-valley 4x4 grid segmentation (no hard W/4 cuts!)
# ---------------------------------------------------------------------------
def find_valley_split(proj: np.ndarray, approx: int, half_win: int) -> int:
    lo = max(0, approx - half_win)
    hi = min(len(proj), approx + half_win)
    sub = proj[lo:hi]
    m = int(sub.min())
    # If there is a flat zero valley, split at the exact center of the longest zero run
    if m == 0:
        is_zero = sub == 0
        best_len, best_mid = -1, len(sub) // 2
        i = 0
        while i < len(sub):
            if is_zero[i]:
                j = i
                while j < len(sub) and is_zero[j]:
                    j += 1
                if (j - i) > best_len:
                    best_len = j - i
                    best_mid = (i + j) // 2
                i = j
            else:
                i += 1
        return lo + best_mid
    idx = np.where(sub == m)[0]
    return lo + int(round(idx.mean()))


def segment_4x4_valley(fg_full: np.ndarray) -> list[list[tuple[int, int, int, int]]]:
    h, w = fg_full.shape
    y_proj = fg_full.sum(axis=1)
    y_bounds = [0] + [find_valley_split(y_proj, int(round(h * k / ROWS)), h // 16) for k in range(1, ROWS)] + [h]

    grid: list[list[tuple[int, int, int, int]]] = []
    for r in range(ROWS):
        ry0, ry1 = y_bounds[r], y_bounds[r + 1]
        x_proj = fg_full[ry0:ry1, :].sum(axis=0)
        x_bounds = [0] + [find_valley_split(x_proj, int(round(w * k / COLS)), w // 12) for k in range(1, COLS)] + [w]
        row_boxes = []
        for c in range(COLS):
            cx0, cx1 = x_bounds[c], x_bounds[c + 1]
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


# ---------------------------------------------------------------------------
# 3. Head/face metrics & weapon-immune torso centering
# ---------------------------------------------------------------------------
def measure_head_metrics(rgba: np.ndarray) -> dict:
    """Measure hair-top -> chin height, face w/h, and body height ignoring tall protruding spears."""
    fg = rgba[:, :, 3] > 0
    ys, xs = np.where(fg)
    y_bot = int(ys.max())
    rgb = rgba[:, :, :3].astype(np.float32)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]

    skin = fg & (r > 180.0) & (g > 120.0) & (b > 78.0) & (r > g) & (g > b) & ((r - b) > 32.0) & ((r - g) < 92.0)
    # Restrict face search to upper 60% of bbox
    cutoff = int(ys.min() + (y_bot - ys.min()) * 0.60)
    skin[cutoff:, :] = False
    lab, n = ndimage.label(skin)
    if n == 0:
        bh = y_bot - int(ys.min()) + 1
        return {"body_h": bh, "head_h": int(bh * 0.36), "face_w": 0, "face_h": 0, "head_w": 0, "head_top": int(ys.min())}

    sz = np.bincount(lab.ravel())
    sz[0] = 0
    fys, fxs = np.where(lab == int(np.argmax(sz)))
    fcx = int(round(float(np.mean(fxs))))
    fw = int(fxs.max() - fxs.min() + 1)
    fh = int(fys.max() - fys.min() + 1)

    # Head top within face column span (ignores vertical spear shaft beside the character!)
    lx_h = max(0, fcx - max(6, int(fw * 0.95)))
    rx_h = min(rgba.shape[1], fcx + max(6, int(fw * 0.95)) + 1)
    hys, _ = np.where(fg[:, lx_h:rx_h])
    head_top = int(hys.min())
    body_h = y_bot - head_top + 1
    head_h = int(fys.max()) - head_top + 1

    # Walk outward from face center at mid-face row for head+hair width
    my = (int(fys.min()) + int(fys.max())) // 2
    row = fg[my]
    lx, rx = fcx, fcx
    while lx > 0 and row[lx - 1]:
        lx -= 1
    while rx < rgba.shape[1] - 1 and row[rx + 1]:
        rx += 1
    head_w = rx - lx + 1
    return {
        "body_h": body_h,
        "head_h": head_h,
        "head_w": head_w,
        "face_w": fw,
        "face_h": fh,
        "head_top": head_top,
        "y_bot": y_bot,
    }


def compute_weapon_immune_center_x(sprite_rgba: np.ndarray, is_side: bool = False) -> float:
    """
    Find horizontal center X of the bandit's HEAD + CORE TORSO, ignoring protruding
    heavy blades, curved sabres, and long wooden/iron spears.
    """
    fg = sprite_rgba[:, :, 3] > 0
    # Strip thin horizontal/diagonal weapon shafts via vertical opening (keeps solid head+torso intact)
    core = ndimage.binary_opening(fg, structure=np.ones((3, 5), dtype=bool))
    lab, n = ndimage.label(core, structure=np.ones((3, 3), dtype=bool))
    if n >= 1:
        sz = np.bincount(lab.ravel())
        sz[0] = 0
        body = lab == int(np.argmax(sz))
    else:
        body = fg

    ys, xs = np.where(body)
    y0, y1 = int(ys.min()), int(ys.max())
    bh = y1 - y0 + 1

    rgb = sprite_rgba[:, :, :3].astype(np.float32)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    top_band = np.zeros_like(body)
    top_band[y0:y0 + int(bh * 0.48), :] = True
    skin = (
        body & top_band
        & (r > 180.0) & (g > 120.0) & (b > 78.0)
        & (r > g) & (g > b)
        & ((r - b) > 32.0) & ((r - g) < 92.0)
    )
    slab, sn = ndimage.label(skin)
    has_face = False
    face_cx = 0.0
    if sn > 0:
        ssz = np.bincount(slab.ravel())
        ssz[0] = 0
        if ssz.max() >= 12:
            _, fxs = np.where(slab == int(np.argmax(ssz)))
            face_cx = float(np.mean(fxs))
            has_face = True

    ht_y0 = y0 + int(bh * 0.14)
    ht_y1 = y0 + int(bh * 0.62)
    row_centers = []
    for ry in range(ht_y0, min(ht_y1, body.shape[0])):
        rxs = np.where(body[ry])[0]
        if len(rxs) >= 6:
            lo, hi = np.percentile(rxs, [15, 85])
            sub = rxs[(rxs >= lo) & (rxs <= hi)]
            if len(sub):
                row_centers.append(float(np.median(sub)))
    torso_cx = float(np.median(row_centers)) if row_centers else float(np.mean(xs))

    if has_face and is_side:
        return 0.62 * torso_cx + 0.38 * face_cx
    elif has_face:
        return 0.72 * torso_cx + 0.28 * face_cx
    return torso_cx


def place_in_cell_bandit(cropped: np.ndarray, cell_w: int, is_side: bool = False) -> tuple[np.ndarray, dict]:
    """
    Place cropped sprite into (CELL_H, cell_w) locked to FOOT_Y=92, centered on torso/head X.
    Gently nudges inward ONLY if an outstretched weapon tip would touch [0, cell_w - 1].
    """
    fh, fw, _ = cropped.shape
    cx = compute_weapon_immune_center_x(cropped, is_side=is_side)
    target_cx = cell_w // 2
    dst_x0 = int(round(target_cx - cx))

    # Clamp minimally inside [1, cell_w - 2] to guarantee ZERO clipped weapon tips
    nudged_x = 0
    if dst_x0 < 1:
        nudged_x = 1 - dst_x0
        dst_x0 = 1
    if dst_x0 + fw > cell_w - 1:
        new_x0 = max(0, (cell_w - 1) - fw)
        nudged_x = new_x0 - dst_x0
        dst_x0 = new_x0

    dst_y1 = FOOT_Y + 1
    dst_y0 = dst_y1 - fh
    clipped = (dst_x0 < 0 or dst_x0 + fw > cell_w or dst_y0 < 1)

    cell = np.zeros((CELL_H, cell_w, 4), dtype=np.uint8)
    sy0 = max(0, 1 - dst_y0)
    sx0 = max(0, -dst_x0)
    dy0 = max(1, dst_y0)
    dx0 = max(0, dst_x0)
    ch_copy = min(fh - sy0, dst_y1 - dy0)
    cw_copy = min(fw - sx0, cell_w - dx0)
    if ch_copy > 0 and cw_copy > 0:
        cell[dy0:dy0 + ch_copy, dx0:dx0 + cw_copy] = cropped[sy0:sy0 + ch_copy, sx0:sx0 + cw_copy]

    oy, ox = np.where(cell[:, :, 3] > 0)
    final_cx = compute_weapon_immune_center_x(cell, is_side=is_side)
    meta = {
        "h": int(oy.max() - oy.min() + 1),
        "w": int(ox.max() - ox.min() + 1),
        "y_min": int(oy.min()),
        "y_max": int(oy.max()),
        "x_min": int(ox.min()),
        "x_max": int(ox.max()),
        "body_cx": round(final_cx, 2),
        "target_cx": target_cx,
        "nudged_x": nudged_x,
        "clipped": bool(clipped),
        "margin_left": int(ox.min()),
        "margin_right": int(cell_w - 1 - ox.max()),
        "margin_top": int(oy.min()),
    }
    return cell, meta


# ---------------------------------------------------------------------------
# 4. OpenGL tangent-space normal map (RGBA, Alpha 100% aligned to Albedo!)
# ---------------------------------------------------------------------------
def generate_tangent_normal_sheet_rgba(sheet_rgba: np.ndarray, cell_w: int) -> np.ndarray:
    """
    OpenGL tangent-space pixel normal map (+X right, +Y up, +Z out):
      - Background: (128, 128, 255, 0)
      - Foreground: (nx, ny, nz, 255) -> alpha 100% aligned to Albedo!
      - Solid cylindrical EDT dome + luminance fold relief on body/armor/head.
      - Slightly flatter crisp bevel on thin blades/spear shafts so specular edge gleams cleanly.
    """
    sh, sw, _ = sheet_rgba.shape
    out_norm = np.zeros((sh, sw, 4), dtype=np.uint8)
    out_norm[:, :, :3] = [128, 128, 255]
    out_norm[:, :, 3] = 0

    for r in range(ROWS):
        for c in range(COLS):
            y0, y1 = r * CELL_H, (r + 1) * CELL_H
            x0, x1 = c * cell_w, (c + 1) * cell_w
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

            cell_n = np.zeros((CELL_H, cell_w, 4), dtype=np.uint8)
            cell_n[:, :, :3] = [128, 128, 255]
            cell_n[:, :, 3] = 0
            cell_n[mask, 0] = np.clip((nx[mask] * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
            cell_n[mask, 1] = np.clip((ny[mask] * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
            cell_n[mask, 2] = np.clip((nz[mask] * 0.5 + 0.5) * 255.0, 128, 255).astype(np.uint8)
            cell_n[mask, 3] = 255
            out_norm[y0:y1, x0:x1] = cell_n

    return out_norm


# ---------------------------------------------------------------------------
# 5. Unified low-saturation guofeng palette quantization
# ---------------------------------------------------------------------------
def build_combined_palette(walk_rgba: np.ndarray, combat_rgba: np.ndarray, max_colors: int = PALETTE_SIZE) -> np.ndarray:
    fg_w = walk_rgba[walk_rgba[:, :, 3] > 0, :3]
    fg_c = combat_rgba[combat_rgba[:, :, 3] > 0, :3]
    fg_px = np.vstack([fg_w, fg_c])
    n = len(fg_px)
    strip_w = 256
    strip_h = int(np.ceil(n / strip_w))
    padded = np.zeros((strip_h * strip_w, 3), dtype=np.uint8)
    padded[:n] = fg_px
    if strip_h * strip_w > n:
        padded[n:] = np.median(fg_px, axis=0).astype(np.uint8)
    strip_im = Image.fromarray(padded.reshape(strip_h, strip_w, 3), "RGB")
    q_im = strip_im.quantize(colors=max_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    pal_raw = q_im.getpalette()[:max_colors * 3]
    pal_list = []
    seen = set()
    for i in range(0, len(pal_raw), 3):
        c = pns.clamp_guofeng_rgb((pal_raw[i], pal_raw[i + 1], pal_raw[i + 2]), max_sat=MAX_SAT, max_val=MAX_VAL)
        if c not in seen:
            seen.add(c)
            pal_list.append(c)
    return np.array(pal_list, dtype=np.uint8)


# ---------------------------------------------------------------------------
# 6. 256x256 Antique Diamond Battle Portrait (exact frame of portrait_swordsman.png)
# ---------------------------------------------------------------------------
def build_diamond_portrait_256(front_col0_native_rgba: np.ndarray, pal_u8: np.ndarray, bust_ratio: float = 0.58) -> np.ndarray:
    """
    Build a crisp 256x256 diamond bronze-gold framed battle portrait matching
    portrait_swordsman.png's exact outer diamond alpha & double-beveled gold frame,
    using the phase-locked NATIVE 1x pixel bust (zero JPEG mixels!).
    """
    ref_im = np.array(Image.open(TEX_DIR / "portrait_swordsman.png").convert("RGBA"))
    size = 256
    assert ref_im.shape == (size, size, 4)

    yy, xx = np.mgrid[0:size, 0:size]
    cx, cy = 127.5, 127.5
    manhattan = np.abs(xx - cx) + np.abs(yy - cy)

    # Outer diamond alpha + gold double-bevel frame strictly outside inner slate area (d >= 106.5)
    inner_mask = manhattan < 106.5
    frame_rgba = ref_im.copy()

    # Rich dark slate-charcoal radial gradient backdrop (harmonized with portrait_swordsman.png)
    dist = np.sqrt(((xx - cx) / 108.0) ** 2 + ((yy - cy) / 112.0) ** 2)
    t = np.clip(dist, 0.0, 1.0)
    bg_inner = np.array([46.0, 48.0, 52.0], dtype=np.float32)  # warm charcoal slate
    bg_outer = np.array([15.0, 19.0, 25.0], dtype=np.float32)  # deep ink slate
    bg_rgb = bg_inner[None, None, :] * (1.0 - t[:, :, None]) + bg_outer[None, None, :] * t[:, :, None]

    out = frame_rgba.copy()
    out[inner_mask, :3] = np.clip(np.round(bg_rgb[inner_mask]), 0, 255).astype(np.uint8)
    out[inner_mask, 3] = 255

    # Quantize native 1x front cell cleanly to the character's unified palette FIRST
    nat = front_col0_native_rgba.copy()
    fg_n = nat[:, :, 3] > 0
    if np.any(fg_n):
        nat[fg_n, :3] = pns.nearest_palette_redmean(nat[fg_n, :3].astype(np.float32), pal_u8)

    # Locate head/torso metrics on native 1x grid (immune to side spear/hilt!)
    hm = measure_head_metrics(nat)
    head_top = hm["head_top"]
    body_h = hm["body_h"]
    body_cx = int(round(compute_weapon_immune_center_x(nat, is_side=False)))

    bust_y0 = max(0, head_top - 2)
    bust_y1 = min(nat.shape[0], head_top + int(round(body_h * bust_ratio)))
    half_w = int(round((bust_y1 - bust_y0) * 0.62))
    bx0 = max(0, body_cx - half_w)
    bx1 = min(nat.shape[1], body_cx + half_w)
    bust = nat[bust_y0:bust_y1, bx0:bx1].copy()

    # Exact integer pixel-art upscale (sharp square pixels, zero mixels!)
    bh, bw, _ = bust.shape
    int_scale = max(3, min(6, int(round(170.0 / float(bh)))))
    nw, nh = bw * int_scale, bh * int_scale
    bust_res = np.array(Image.fromarray(bust, "RGBA").resize((nw, nh), Image.Resampling.NEAREST))

    # Align torso center inside the diamond (not raw crop center, which spears can shift!)
    bust_body_cx = (body_cx - bx0) * int_scale
    dx0 = int(round(127.5 - bust_body_cx))
    dy0 = 54 if nh >= 160 else (58 + (160 - nh) // 2)

    canvas = np.zeros_like(out)
    sy0 = max(0, -dy0)
    sx0 = max(0, -dx0)
    cy0 = max(0, dy0)
    cx0 = max(0, dx0)
    ch_c = min(nh - sy0, size - cy0)
    cw_c = min(nw - sx0, size - cx0)
    canvas[cy0:cy0 + ch_c, cx0:cx0 + cw_c] = bust_res[sy0:sy0 + ch_c, sx0:sx0 + cw_c]

    place = (canvas[:, :, 3] > 128) & inner_mask
    out[place, :3] = canvas[place, :3]
    out[place, 3] = 255

    # Re-stamp crisp outer frame pixels (d >= 106.5) on top to eliminate any seam
    out[~inner_mask] = frame_rgba[~inner_mask]
    # Guarantee RGB=(0,0,0) on fully transparent pixels outside the diamond
    out[out[:, :, 3] == 0, :3] = 0
    return out


# ---------------------------------------------------------------------------
# 7. Process a single raw 4x4 sheet into normalized cells
# ---------------------------------------------------------------------------
def process_sheet(raw_path: Path, cell_w: int, target_scale: float | None, target_body_h: float | None,
                  ref_rc: tuple[int, int], default_pitch: float) -> tuple[np.ndarray, list[dict], float, np.ndarray, dict]:
    rgb_u8 = np.array(Image.open(raw_path).convert("RGB"))
    fg_full = extract_fg_mask_crimson_safe(rgb_u8)
    grid = segment_4x4_valley(fg_full)

    # Refine native pixel pitch on foreground
    pitch = pns.refine_native_pitch(rgb_u8, fg_full, default_pitch)

    # Extract phase-locked native 1x -> EPX Scale2x sprites
    native_cells: list[list[np.ndarray]] = []
    epx_cells: list[list[np.ndarray]] = []
    for r in range(ROWS):
        row_nat, row_epx = [], []
        for c in range(COLS):
            y0, y1, x0, x1 = grid[r][c]
            c_rgb = rgb_u8[y0:y1, x0:x1]
            c_fg = fg_full[y0:y1, x0:x1]
            c_rgba = clean_cell_edges_crimson_safe(c_rgb, c_fg)
            px, py = pns.find_optimal_grid_phase(c_rgb, c_rgba[:, :, 3] > 0, pitch)
            native = pns.sample_phase_locked_native(c_rgba, px, py, pitch)
            epx = pns.epix_scale2x_rgba(native)
            row_nat.append(native)
            row_epx.append(epx)
        native_cells.append(row_nat)
        epx_cells.append(row_epx)

    # Measure reference cell on EPX sprites
    rr, rc = ref_rc
    ref_epx_metrics = measure_head_metrics(epx_cells[rr][rc])
    front_epx_metrics = measure_head_metrics(epx_cells[0][0])

    if target_scale is not None:
        scale = float(target_scale)
    else:
        assert target_body_h is not None
        scale = float(target_body_h) / float(ref_epx_metrics["body_h"])

    # Place all 16 frames into target canvas
    sheet = np.zeros((ROWS * CELL_H, COLS * cell_w, 4), dtype=np.uint8)
    metas: list[dict] = []
    for r in range(ROWS):
        is_side = r in (1, 2)
        for c in range(COLS):
            scaled = pns.resample_epx_to_scale(epx_cells[r][c], scale)
            cell, meta = place_in_cell_bandit(scaled, cell_w=cell_w, is_side=is_side)
            meta["row"] = r
            meta["col"] = c
            meta["row_label"] = ROW_LABELS[r]
            sheet[r * CELL_H:(r + 1) * CELL_H, c * cell_w:(c + 1) * cell_w] = cell
            metas.append(meta)

    return sheet, metas, scale, native_cells[0][0], front_epx_metrics


# ---------------------------------------------------------------------------
# 8. QA checks & visual board
# ---------------------------------------------------------------------------
def count_magenta_residual(sheet_rgba: np.ndarray) -> int:
    fg = sheet_rgba[:, :, 3] > 0
    rgb = sheet_rgba[:, :, :3].astype(np.float32)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    # True magenta bleed: BOTH R and B significantly exceed G
    return int(np.sum(fg & (b > g + 20.0) & (r > g + 20.0)))


def verify_sheet_invariants(label: str, sheet: np.ndarray, normal: np.ndarray, cell_w: int, metas: list[dict]) -> dict:
    exp_h, exp_w = ROWS * CELL_H, COLS * cell_w
    assert sheet.shape == (exp_h, exp_w, 4), f"{label}: bad albedo shape {sheet.shape}"
    assert normal.shape == (exp_h, exp_w, 4), f"{label}: bad normal shape {normal.shape}"

    alphas = np.unique(sheet[:, :, 3])
    assert set(alphas.tolist()).issubset({0, 255}), f"{label}: non-binary alpha {alphas}"
    assert np.all(sheet[sheet[:, :, 3] == 0, :3] == 0), f"{label}: non-zero RGB on transparent pixels"
    assert np.array_equal(sheet[:, :, 3], normal[:, :, 3]), f"{label}: normal alpha != albedo alpha"

    bg_n = normal[normal[:, :, 3] == 0, :3]
    assert np.all(bg_n == np.array([128, 128, 255])), f"{label}: normal bg != (128,128,255)"

    mag_res = count_magenta_residual(sheet)
    clipped_frames = [f"{m['row_label']}_c{m['col']}" for m in metas if m["clipped"]]
    foot_ys = [m["y_max"] for m in metas]
    min_ml = min(m["margin_left"] for m in metas)
    min_mr = min(m["margin_right"] for m in metas)
    min_mt = min(m["margin_top"] for m in metas)
    heights = [m["h"] for m in metas]
    widths = [m["w"] for m in metas]
    sat_stats = pns.compute_sat_stats(sheet)

    assert mag_res == 0, f"{label}: {mag_res} magenta residual pixels!"
    assert not clipped_frames, f"{label}: clipped frames {clipped_frames}"
    assert all(abs(fy - FOOT_Y) <= 1 for fy in foot_ys), f"{label}: foot_y drift {foot_ys}"
    assert sat_stats["max"] <= 0.62, f"{label}: sat max {sat_stats['max']} > 0.62"

    return {
        "shape": [exp_w, exp_h],
        "cell": [cell_w, CELL_H],
        "magenta_residual": mag_res,
        "clipped_frames": clipped_frames,
        "foot_y_range": [min(foot_ys), max(foot_ys)],
        "height_range": [min(heights), max(heights)],
        "width_range": [min(widths), max(widths)],
        "min_margins_lrt": [min_ml, min_mr, min_mt],
        "sat": sat_stats,
        "frames": metas,
    }


def make_checker(w: int, h: int, sq: int = 8) -> Image.Image:
    ys, xs = np.indices((h, w))
    chk = ((xs // sq) + (ys // sq)) % 2
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    arr[chk == 0] = (206, 210, 216, 255)
    arr[chk == 1] = (176, 182, 190, 255)
    return Image.fromarray(arr, "RGBA")


def build_qa_board(results: list[dict]) -> None:
    PREVIEW_JPG.parent.mkdir(parents=True, exist_ok=True)
    # Layout: 3 vertical sections (leibiao, blade, spear)
    # Each section shows:
    #   Left:  Walk Albedo (256x384) + Walk Normal (256x384)
    #   Mid:   Combat Albedo (512x384)
    #   Right: Portrait (160x160) + Relit comparison (Front Walk + Side Combat) + Hero Walk r0c0 ref
    scale = 1.0
    sec_h = 416
    board_w = 1880
    board_h = 70 + sec_h * 3 + 12
    board = Image.new("RGB", (board_w, board_h), (24, 28, 34))
    dr = ImageDraw.Draw(board)
    font = None
    for fp in ("/System/Library/Fonts/PingFang.ttc", "/System/Library/Fonts/Hiragino Sans GB.ttc", "/System/Library/Fonts/STHeiti Light.ttc"):
        if Path(fp).exists():
            try:
                font = ImageFont.truetype(fp, 18)
                font_sm = ImageFont.truetype(fp, 13)
                break
            except Exception:
                pass
    if font is None:
        font = ImageFont.load_default()
        font_sm = font

    dr.text((18, 18), "Task #16 Heifeng Bandits QA Board — 96 Frames (Walk 256x384 + Combat 512x384 + OpenGL Normals + 256x256 Portraits)", fill=(238, 212, 148), font=font)
    dr.text((18, 44), "Invariants: Binary Alpha {0,255} | 0 Magenta Residual | foot_y=92 locked | Head-locked Walk/Combat scale | sat <= 0.62", fill=(176, 188, 198), font=font_sm)

    hero_port = Image.open(TEX_DIR / "portrait_swordsman.png").convert("RGBA").resize((128, 128), Image.Resampling.NEAREST)
    hero_walk = np.array(Image.open(TEX_DIR / "swordsman_sheet.png").convert("RGBA"))[:96, :64]

    for idx, res in enumerate(results):
        sy = 70 + idx * sec_h
        dr.rectangle([10, sy, board_w - 10, sy + sec_h - 8], fill=(32, 37, 44), outline=(74, 82, 92))
        dr.text((22, sy + 6), f"{res['name']} ({res['id']}) | Walk h={res['walk_r0c0_h']}px, Combat scale={res['combat_scale']:.3f}, mag={res['walk_qa']['magenta_residual']}+{res['combat_qa']['magenta_residual']}, foot_y={res['walk_qa']['foot_y_range']}/{res['combat_qa']['foot_y_range']}, sat_max={max(res['walk_qa']['sat']['max'], res['combat_qa']['sat']['max']):.2f}", fill=(242, 224, 176), font=font_sm)

        y_img = sy + 26
        # Walk Albedo on checkerboard
        w_chk = make_checker(256, 384)
        w_chk.alpha_composite(Image.fromarray(res["walk_sheet"], "RGBA"))
        board.paste(w_chk.convert("RGB"), (22, y_img))
        # Walk Normal
        w_nrm = Image.fromarray(res["walk_normal"][:, :, :3], "RGB")
        board.paste(w_nrm, (290, y_img))

        # Combat Albedo on checkerboard
        c_chk = make_checker(512, 384)
        c_chk.alpha_composite(Image.fromarray(res["combat_sheet"], "RGBA"))
        board.paste(c_chk.convert("RGB"), (562, y_img))

        # Combat Normal (scaled down 50% width/height -> 256x192)
        c_nrm_sm = Image.fromarray(res["combat_normal"][:, :, :3], "RGB").resize((256, 192), Image.Resampling.NEAREST)
        board.paste(c_nrm_sm, (1090, y_img))
        dr.text((1090, y_img + 196), "Combat Normal (50% preview)", fill=(168, 178, 190), font=font_sm)

        # Relit side-by-side: Hero ref + Bandit Walk r0c0 + Bandit Combat r1c2 (2x)
        rel_panel = make_checker(256, 160)
        rel_panel.alpha_composite(Image.fromarray(hero_walk, "RGBA"), (6, 32))
        b_w0 = res["walk_sheet"][:96, :64]
        rel_panel.alpha_composite(Image.fromarray(b_w0, "RGBA"), (74, 32))
        relit_w0 = pns.relight_cell(b_w0, res["walk_normal"][:96, :64, :3])
        rel_panel.alpha_composite(Image.fromarray(relit_w0, "RGBA"), (142, 32))
        board.paste(rel_panel.convert("RGB"), (1090, y_img + 216))
        dr.text((1094, y_img + 218), "Hero | Walk | Relit", fill=(30, 34, 40), font=font_sm)

        # 256x256 Portrait
        p_im = Image.fromarray(res["portrait"], "RGBA")
        bg_p = Image.new("RGBA", (256, 256), (32, 37, 44, 255))
        bg_p.alpha_composite(p_im)
        board.paste(bg_p.convert("RGB"), (1366, y_img))
        dr.text((1448, y_img + 260), "256x256 Portrait", fill=(180, 192, 204), font=font_sm)

        # Hero portrait ref beside it (128x128) + key cell zoomed margins
        bg_h = Image.new("RGBA", (128, 128), (32, 37, 44, 255))
        bg_h.alpha_composite(hero_port)
        board.paste(bg_h.convert("RGB"), (1644, y_img))
        dr.text((1666, y_img + 132), "Hero Ref", fill=(168, 178, 190), font=font_sm)

        # Margins summary text
        wl, wr, wt = res["walk_qa"]["min_margins_lrt"]
        cl, cr, ct = res["combat_qa"]["min_margins_lrt"]
        dr.text((1638, y_img + 168), f"Walk min margin:\n  L={wl} R={wr} T={wt}", fill=(168, 224, 180), font=font_sm)
        dr.text((1638, y_img + 220), f"Combat min margin:\n  L={cl} R={cr} T={ct}", fill=(168, 224, 180), font=font_sm)
        dr.text((1638, y_img + 272), f"Walk colors: {res['palette_colors']}\nMax H: {res['walk_qa']['height_range'][1]}px", fill=(210, 210, 200), font=font_sm)
        dr.text((1638, y_img + 324), f"Combat W: {res['combat_qa']['width_range']}\nCombat H: {res['combat_qa']['height_range']}", fill=(210, 210, 200), font=font_sm)

    # Save JPEG < 500KB
    for q in (86, 80, 74, 68):
        board.save(PREVIEW_JPG, "JPEG", quality=q, optimize=True)
        kb = PREVIEW_JPG.stat().st_size / 1024.0
        if kb < 495.0:
            print(f"wrote {PREVIEW_JPG.relative_to(ROOT)} ({kb:.1f} KB, q={q})")
            return
    print(f"wrote {PREVIEW_JPG.relative_to(ROOT)} ({PREVIEW_JPG.stat().st_size / 1024.0:.1f} KB)")


def main() -> None:
    report = {"bandits": {}}
    board_results = []

    for spec in BANDIT_SPECS:
        bid = spec["id"]
        walk_raw = RAW_DIR / spec["walk_raw"]
        combat_raw = RAW_DIR / spec["combat_raw"]
        print(f"\n=== Processing {spec['name']} ({bid}) ===")

        # Step 1: Process Walk sheet locked to target standing body height
        walk_sheet, walk_metas, walk_scale, walk_r0c0_hi, walk_front_epx_hm = process_sheet(
            raw_path=walk_raw,
            cell_w=spec["walk_cell_w"],
            target_scale=None,
            target_body_h=spec["walk_target_h"],
            ref_rc=spec["walk_ref_rc"],
            default_pitch=spec["default_pitch"],
        )

        # Step 2: Head-proportion-locked Combat scale matching Walk's scaled head height!
        scaled_walk_head_h = walk_front_epx_hm["head_h"] * walk_scale
        scaled_walk_face_h = walk_front_epx_hm["face_h"] * walk_scale

        # Pre-sample Combat EPX head height using a temporary pass
        _, _, _, _, combat_front_epx_hm = process_sheet(
            raw_path=combat_raw,
            cell_w=spec["combat_cell_w"],
            target_scale=0.35,
            target_body_h=None,
            ref_rc=(0, 0),
            default_pitch=spec["default_pitch"],
        )
        if spec["combat_scale_override"] is not None:
            combat_scale = float(spec["combat_scale_override"])
        else:
            # Blend head_h and face_h match slightly (70/30) so chin/headband match cleanly
            s_hh = scaled_walk_head_h / max(1.0, float(combat_front_epx_hm["head_h"]))
            s_fh = scaled_walk_face_h / max(1.0, float(combat_front_epx_hm["face_h"]))
            combat_scale = 0.70 * s_hh + 0.30 * s_fh

        combat_sheet, combat_metas, combat_scale, _, _ = process_sheet(
            raw_path=combat_raw,
            cell_w=spec["combat_cell_w"],
            target_scale=combat_scale,
            target_body_h=None,
            ref_rc=(0, 0),
            default_pitch=spec["default_pitch"],
        )

        print(f"  Walk head_h*scale={scaled_walk_head_h:.2f}px -> Combat head_h*scale={combat_front_epx_hm['head_h']*combat_scale:.2f}px (walk_scale={walk_scale:.4f}, combat_scale={combat_scale:.4f})")

        # Step 3: Unified low-saturation guofeng quantization across Walk + Combat
        pal_u8 = build_combined_palette(walk_sheet, combat_sheet, max_colors=PALETTE_SIZE)
        walk_q = pns.quantize_sheet(walk_sheet, pal_u8)
        combat_q = pns.quantize_sheet(combat_sheet, pal_u8)

        # Ensure RGB=(0,0,0) on alpha==0 strictly
        walk_q[walk_q[:, :, 3] == 0, :3] = 0
        combat_q[combat_q[:, :, 3] == 0, :3] = 0

        # Step 4: Dedicated OpenGL tangent-space normal maps (RGBA, alpha 100% aligned!)
        walk_nrm = generate_tangent_normal_sheet_rgba(walk_q, cell_w=spec["walk_cell_w"])
        combat_nrm = generate_tangent_normal_sheet_rgba(combat_q, cell_w=spec["combat_cell_w"])

        # Step 5: 256x256 antique diamond battle portrait
        portrait = build_diamond_portrait_256(walk_r0c0_hi, pal_u8, bust_ratio=spec["portrait_bust_ratio"])

        # Step 6: Strict QA assertions
        walk_qa = verify_sheet_invariants(f"{bid}_walk", walk_q, walk_nrm, spec["walk_cell_w"], walk_metas)
        combat_qa = verify_sheet_invariants(f"{bid}_combat", combat_q, combat_nrm, spec["combat_cell_w"], combat_metas)

        assert portrait.shape == (256, 256, 4), f"{bid}: bad portrait shape {portrait.shape}"
        assert np.all(portrait[portrait[:, :, 3] == 0, :3] == 0), f"{bid}: portrait transparent RGB != 0"
        p_mag = count_magenta_residual(portrait)
        assert p_mag == 0, f"{bid}: portrait has {p_mag} magenta residual pixels"

        # Step 7: Save outputs to demos/godot-cuihu/assets/textures/
        out_files = {
            TEX_DIR / f"enemy_heifeng_{bid}_walk_sheet.png": walk_q,
            TEX_DIR / f"enemy_heifeng_{bid}_walk_normal.png": walk_nrm,
            TEX_DIR / f"enemy_heifeng_{bid}_combat_sheet.png": combat_q,
            TEX_DIR / f"enemy_heifeng_{bid}_combat_normal.png": combat_nrm,
            TEX_DIR / f"portrait_heifeng_{bid}.png": portrait,
        }
        for path, arr in out_files.items():
            Image.fromarray(arr, "RGBA").save(path, "PNG", optimize=True)
            print(f"  wrote {path.relative_to(ROOT)} ({arr.shape[1]}x{arr.shape[0]} RGBA)")

        walk_r0c0_hm = measure_head_metrics(walk_q[:CELL_H, :spec["walk_cell_w"]])
        combat_r0c0_hm = measure_head_metrics(combat_q[:CELL_H, :spec["combat_cell_w"]])
        print(f"  QA OK: walk_body_h={walk_r0c0_hm['body_h']}px combat_body_h={combat_r0c0_hm['body_h']}px walk_head={walk_r0c0_hm['head_h']}px combat_head={combat_r0c0_hm['head_h']}px")
        print(f"  Margins LRT: walk={walk_qa['min_margins_lrt']} combat={combat_qa['min_margins_lrt']} sat_max={max(walk_qa['sat']['max'], combat_qa['sat']['max']):.3f}")

        report["bandits"][bid] = {
            "name": spec["name"],
            "palette_colors": int(len(pal_u8)),
            "walk_scale": round(walk_scale, 4),
            "combat_scale": round(combat_scale, 4),
            "walk_r0c0_metrics": walk_r0c0_hm,
            "combat_r0c0_metrics": combat_r0c0_hm,
            "walk_qa": walk_qa,
            "combat_qa": combat_qa,
        }
        board_results.append({
            "id": bid,
            "name": spec["name"],
            "palette_colors": int(len(pal_u8)),
            "walk_r0c0_h": walk_r0c0_hm["body_h"],
            "combat_scale": combat_scale,
            "walk_sheet": walk_q,
            "walk_normal": walk_nrm,
            "combat_sheet": combat_q,
            "combat_normal": combat_nrm,
            "portrait": portrait,
            "walk_qa": walk_qa,
            "combat_qa": combat_qa,
        })

    QA_JSON.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"\nwrote {QA_JSON.relative_to(ROOT)}")
    build_qa_board(board_results)


if __name__ == "__main__":
    main()
