#!/usr/bin/env python3
"""
Task #46: Character Half-Body Portrait Standardization Pipeline
---------------------------------------------------------------
Processes 5 high-resolution guofeng ink-wash half-body raw paintings on solid
#FF00FF magenta backgrounds into game-ready 768x1024 (3:4) transparent PNG masters:

  - hero_swordsman       (白衣少侠 / 主角)
  - npc_wudang_qingxu    (清虚道长 / 武当掌教)
  - npc_wudang_song      (宋明远 / 武当执法弟子)
  - npc_wudang_songhe    (松鹤 / 武当丹房道童)
  - npc_wudang_disciple  (武当外门弟子 / 外门执役)

Pipeline stages per portrait:
  1. Robust background magenta detection from border strips.
  2. Border flood-fill + trapped pure-magenta cavity removal (protects interior
     warm skin tones, lips, vermilion seals, red/amber robe accents).
  3. Soft anti-aliased edge alpha matte with chroma-unmix & magenta despill so
     edges are crisp and halo-free on BOTH dark ink (#14181C) and xuan paper (#EFE5CF).
  4. Stray speck cleanup (drops tiny isolated AI artifacts).
  5. Eye-line & head-top detection (with optional portrait_overrides.json lock),
     uniform aspect-preserving scale to 768x1024 (head_top ≈ 10%, eye_y ≈ 0.28).
  6. Smooth waist/abdomen bottom alpha fade (cosine smoothstep ending at alpha=0).
  7. RGB zeroing on fully transparent pixels + PNG lossless optimization (< 2 MB).
  8. Deterministic Godot 4.7 lossless, no-mipmap .png.import generation.
  9. Export demos/godot-cuihu/data/character_portraits_catalog.json with anchor
     crops (safe_bust_crop, dialogue_crop, sheet_panel_crop, avatar_crop).
 10. Generate dual-background QA preview sheet with eye_y=0.28 & head_top=0.10
     ruler overlays + machine-readable qa_report.json.

Usage:
  python3 assets_build/46_character_portraits/process_portraits.py
  python3 assets_build/46_character_portraits/process_portraits.py --self-test
  python3 assets_build/46_character_portraits/process_portraits.py --raw-dir /path/to/raw --dry-run
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
import sys
import tempfile
from collections import deque
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parent.parent
DEFAULT_RAW_DIR = SCRIPT_DIR / "raw"
DEFAULT_OVERRIDES = SCRIPT_DIR / "portrait_overrides.json"
DEFAULT_OUT_DIR = REPO_ROOT / "demos" / "godot-cuihu" / "assets" / "textures" / "portraits"
DEFAULT_CATALOG_PATH = REPO_ROOT / "demos" / "godot-cuihu" / "data" / "character_portraits_catalog.json"
DEFAULT_QA_JSON = SCRIPT_DIR / "qa_report.json"
DEFAULT_QA_PREVIEW = SCRIPT_DIR / "qa_preview_grid.png"

MASTER_W = 768
MASTER_H = 1024
MAX_FILE_BYTES = 2 * 1024 * 1024  # Strict < 2 MB per PNG
TARGET_HEAD_TOP_NORM = 0.10
TARGET_EYE_Y_NORM = 0.28
DEFAULT_FADE_START_NORM = 0.80
DEFAULT_FADE_END_NORM = 0.992

CHARACTERS: List[Dict[str, Any]] = [
    {
        "id": "hero_swordsman",
        "dialogue_npc_id": "player",
        "name": "白衣少侠",
        "title": "主角",
        "faction": "jianghu_wanderer",
        "faction_label": "江湖散人",
        "default_facing": "three_quarter_right",
        "expected_eye_from_head_ratio": 0.21,
        "head_span_est_frac": 0.28,
    },
    {
        "id": "npc_wudang_qingxu",
        "dialogue_npc_id": "npc_wudang_qingxu",
        "name": "清虚道长",
        "title": "武当掌教",
        "faction": "wudang",
        "faction_label": "武当派",
        "default_facing": "three_quarter_right",
        "expected_eye_from_head_ratio": 0.21,
        "head_span_est_frac": 0.28,
    },
    {
        "id": "npc_wudang_song",
        "dialogue_npc_id": "npc_wudang_song",
        "name": "宋明远",
        "title": "武当执法弟子",
        "faction": "wudang",
        "faction_label": "武当派",
        "default_facing": "three_quarter_right",
        "expected_eye_from_head_ratio": 0.21,
        "head_span_est_frac": 0.28,
    },
    {
        "id": "npc_wudang_songhe",
        "dialogue_npc_id": "npc_wudang_songhe",
        "name": "松鹤",
        "title": "武当丹房道童",
        "faction": "wudang",
        "faction_label": "武当派",
        "default_facing": "three_quarter_right",
        "expected_eye_from_head_ratio": 0.23,
        "head_span_est_frac": 0.30,
    },
    {
        "id": "npc_wudang_disciple",
        "dialogue_npc_id": "npc_wudang_disciple",
        "name": "武当外门弟子",
        "title": "外门执役",
        "faction": "wudang",
        "faction_label": "武当派",
        "default_facing": "three_quarter_right",
        "expected_eye_from_head_ratio": 0.21,
        "head_span_est_frac": 0.28,
    },
]

SUPPORTED_EXTS = (".png", ".webp", ".jpg", ".jpeg")


def is_magenta_pixel_mask(rgb: np.ndarray, alpha: np.ndarray) -> np.ndarray:
    """Shared strict magenta residue detector (aligned with portraits_verify.gd)."""
    r = rgb[:, :, 0].astype(np.float32)
    g = rgb[:, :, 1].astype(np.float32)
    b = rgb[:, :, 2].astype(np.float32)
    visible = alpha >= 13  # ~0.05
    pure_mag = (r > 200.0) & (g < 65.0) & (b > 200.0)
    fringe_mag = (
        (np.minimum(r, b) - g > 70.0)
        & (r > 135.0)
        & (b > 135.0)
        & (np.abs(r - b) < 110.0)
    )
    return visible & (pure_mag | fringe_mag)


def find_raw_file(raw_dir: Path, char_id: str, override_file: Optional[str] = None) -> Optional[Path]:
    if override_file:
        p = Path(override_file)
        if not p.is_absolute():
            p = raw_dir / override_file
        if p.is_file():
            return p
    if not raw_dir.is_dir():
        return None
    candidates = [
        f"{char_id}",
        f"bust_{char_id}",
        f"{char_id}_raw",
        f"portrait_{char_id}",
    ]
    for stem in candidates:
        for ext in SUPPORTED_EXTS:
            p = raw_dir / f"{stem}{ext}"
            if p.is_file():
                return p
    # Fallback substring match (unique match only)
    hits = [
        p for p in sorted(raw_dir.iterdir())
        if p.is_file() and p.suffix.lower() in SUPPORTED_EXTS and char_id in p.stem.lower()
    ]
    if len(hits) == 1:
        return hits[0]
    return None


def estimate_bg_color(rgb: np.ndarray) -> np.ndarray:
    """Robustly estimate solid #FF00FF backdrop RGB from border strips."""
    h, w, _ = rgb.shape
    strip = max(4, min(20, min(h, w) // 40))
    samples = np.concatenate([
        rgb[:strip, :, :].reshape(-1, 3),
        rgb[:, :strip, :].reshape(-1, 3),
        rgb[:, -strip:, :].reshape(-1, 3),
    ], axis=0).astype(np.float32)

    # Filter to magenta-ish pixels to avoid sleeve/hair touching bottom or corners
    r, g, b = samples[:, 0], samples[:, 1], samples[:, 2]
    mag_mask = (r > 160.0) & (b > 160.0) & (g < 110.0) & ((np.minimum(r, b) - g) > 85.0)
    if np.count_nonzero(mag_mask) >= 32:
        return np.median(samples[mag_mask], axis=0)
    # Check corners explicitly
    corners = np.array([
        rgb[0, 0], rgb[0, w - 1], rgb[min(8, h - 1), 0], rgb[min(8, h - 1), w - 1]
    ], dtype=np.float32)
    cr, cg, cb = corners[:, 0], corners[:, 1], corners[:, 2]
    cmask = (np.minimum(cr, cb) - cg) > 80.0
    if np.any(cmask):
        return np.median(corners[cmask], axis=0)
    return np.array([255.0, 0.0, 255.0], dtype=np.float32)


def remove_magenta_background(rgb_u8: np.ndarray, extra_interior_tol: float = 1.0) -> Tuple[np.ndarray, np.ndarray]:
    """
    Remove solid #FF00FF backdrop with anti-aliased alpha & edge despill.
    Returns (cleaned_rgb_u8, alpha_u8).
    """
    h, w, _ = rgb_u8.shape
    rgb = rgb_u8.astype(np.float32)
    bg = estimate_bg_color(rgb_u8)

    r = rgb[:, :, 0]
    g = rgb[:, :, 1]
    b = rgb[:, :, 2]

    # Color distance to measured magenta background
    diff = rgb - bg[None, None, :]
    dist_bg = np.sqrt(np.sum(diff * diff, axis=2))
    excess_m = np.minimum(r, b) - g
    rb_balance = np.abs(r - b)

    # Strong background candidate: clearly magenta-like (handles JPEG/AI compression noise)
    bg_strong = (
        (dist_bg < 115.0)
        & (excess_m > 75.0)
        & (rb_balance < 110.0)
    ) | (
        (r > 185.0) & (b > 185.0) & (g < 85.0) & (excess_m > 110.0)
    )

    # Seed flood-fill from top, left, right edges (and magenta bottom pixels)
    seed_mask = np.zeros((h, w), dtype=bool)
    seed_mask[0, :] = bg_strong[0, :]
    seed_mask[:, 0] = bg_strong[:, 0]
    seed_mask[:, -1] = bg_strong[:, -1]
    seed_mask[-1, :] = bg_strong[-1, :]

    labeled, num_features = ndimage.label(bg_strong)
    if num_features > 0:
        edge_labels = np.unique(labeled[seed_mask])
        edge_labels = edge_labels[edge_labels > 0]
        outer_bg = np.isin(labeled, edge_labels)
    else:
        outer_bg = np.zeros((h, w), dtype=bool)

    # Also clear interior trapped magenta cavities (e.g. between hair locks, under chin/arm)
    # Require tighter pure-magenta threshold so pink/vermilion details are completely safe
    cavity_thresh = 72.0 * extra_interior_tol
    interior_cavity = (
        (~outer_bg)
        & (dist_bg < cavity_thresh)
        & (r > 195.0)
        & (b > 195.0)
        & (g < 65.0)
        & (rb_balance < 60.0)
    )
    # Also catch tiny JPEG-darkened magenta pockets trapped between hair locks,
    # beard strands, or cap ribbons (strictly symmetrical R/B excess over G).
    dim_mag_cand = (
        (~outer_bg)
        & (~interior_cavity)
        & (excess_m > 38.0)
        & (rb_balance < 50.0)
        & (r > g + 36.0)
        & (b > g + 36.0)
    )
    dim_lbl, dim_num = ndimage.label(dim_mag_cand)
    small_dim_cavity = np.zeros((h, w), dtype=bool)
    if dim_num > 0:
        dim_sizes = np.bincount(dim_lbl.ravel())
        dim_sizes[0] = 0
        # Limit to small enclosed holes in upper head/shoulder zone (protects lower floral herbs/accents)
        y_head_limit = int(h * 0.56)
        for lid in np.where((dim_sizes > 0) & (dim_sizes <= 280))[0]:
            py, px = np.where(dim_lbl == lid)
            if py.mean() < y_head_limit:
                small_dim_cavity[py, px] = True

    bg_seed = outer_bg | interior_cavity | small_dim_cavity

    # Clean tiny disconnected foreground speckles (isolated stray AI dots)
    fg_raw = ~bg_seed
    fg_labels, fg_num = ndimage.label(fg_raw)
    if fg_num > 1:
        sizes = np.bincount(fg_labels.ravel())
        sizes[0] = 0
        min_keep = max(32, int(h * w * 0.0004))
        keep_ids = np.where(sizes >= min_keep)[0]
        if keep_ids.size == 0:
            keep_ids = np.array([int(np.argmax(sizes))])
        bg_seed = ~np.isin(fg_labels, keep_ids)

    # Build continuous anti-aliased alpha in narrow edge transition band around bg_seed
    alpha = np.where(bg_seed, 0.0, 1.0).astype(np.float32)

    # Expand edge band 5 px into foreground to handle soft hair strands & brush AA
    near_bg = ndimage.binary_dilation(bg_seed, iterations=5) & (~bg_seed)
    near_fg = ndimage.binary_dilation(~bg_seed, iterations=2) & bg_seed
    edge_band = near_bg | near_fg

    # Estimate magenta mixing factor inside edge_band:
    # A pure neutral/warm foreground has excess_m <= ~25, while magenta bg has ~255.
    bg_excess = max(120.0, float(min(bg[0], bg[2]) - bg[1]))
    # Only treat as background-contaminated when BOTH R and B dominate G reasonably symmetrically
    sym_mag = (excess_m > 18.0) & (r > g + 16.0) & (b > g + 16.0) & (rb_balance < 130.0)

    # Soft key inside near_bg where magenta bleed is present
    mix_mask = near_bg & sym_mag
    if np.any(mix_mask):
        # Background fraction t in [0, 1] estimated from excess magenta over foreground baseline
        fg_base = 18.0
        t_excess = np.clip((excess_m - fg_base) / max(bg_excess - fg_base, 1.0), 0.0, 1.0)
        # Also weigh chroma proximity to bg
        t_dist = np.clip(1.0 - (dist_bg / 220.0), 0.0, 1.0)
        t_bg = np.clip(0.68 * t_excess + 0.32 * t_dist, 0.0, 1.0)
        est_alpha = np.clip(1.0 - t_bg * 1.12, 0.0, 1.0)
        # Smoothly feather pixels with strong magenta contamination
        alpha[mix_mask] = np.minimum(alpha[mix_mask], est_alpha[mix_mask])

    # Un-premultiply/recover foreground color in semi-transparent fringe band
    out_rgb = rgb.copy()
    semi = (alpha > 0.02) & (alpha < 0.995) & near_bg
    if np.any(semi):
        a_safe = np.maximum(alpha[semi], 0.12)[:, None]
        recovered = (rgb[semi] - (1.0 - alpha[semi])[:, None] * bg[None, :]) / a_safe
        out_rgb[semi] = np.clip(recovered, 0.0, 255.0)

    # Gentle despill across entire edge_band (and any rare strongly magenta interior edge pixel)
    despill_mask = (near_bg | (alpha > 0.02)) & sym_mag
    if np.any(despill_mask):
        r_d = out_rgb[:, :, 0]
        g_d = out_rgb[:, :, 1]
        b_d = out_rgb[:, :, 2]

        # Strength stronger in outer 4px fringe, softer inside
        outer_4 = ndimage.binary_dilation(alpha < 0.15, iterations=4) & (alpha > 0.0)
        # Suppress excess magenta cleanly by pulling R/B down toward local balanced neutral ceiling
        max_rb = np.maximum(g_d + 22.0, np.where(r_d > b_d, 0.55 * r_d + 0.45 * g_d, 0.55 * b_d + 0.45 * g_d))
        # Stronger neutralization on true fringe pixels
        strong_spill = outer_4 & (excess_m > 22.0) & (rb_balance < 120.0)
        if np.any(strong_spill):
            ceiling = g_d[strong_spill] + np.minimum(24.0, np.maximum(6.0, 0.20 * g_d[strong_spill]))
            # Preserve luminance slightly by lifting G a tiny bit only if pixel was pure dark fringe
            new_r = np.minimum(r_d[strong_spill], ceiling)
            new_b = np.minimum(b_d[strong_spill], ceiling)
            r_d[strong_spill] = new_r
            b_d[strong_spill] = new_b

        # Final hard safeguard: zero out any remaining magenta-detector hits anywhere visible
        out_rgb[:, :, 0] = r_d
        out_rgb[:, :, 2] = b_d

        residual = is_magenta_pixel_mask(
            np.clip(out_rgb, 0, 255).astype(np.uint8),
            np.clip(alpha * 255.0, 0, 255).astype(np.uint8),
        )
        if np.any(residual):
            # If on fringe (outer_4), drop alpha slightly or neutralize fully
            res_outer = residual & outer_4
            res_inner = residual & (~outer_4)
            if np.any(res_outer):
                alpha[res_outer] = 0.0
            if np.any(res_inner):
                # Pull B & R gently down to eliminate magenta cast while keeping brightness natural
                lum = 0.299 * out_rgb[res_inner, 0] + 0.587 * out_rgb[res_inner, 1] + 0.114 * out_rgb[res_inner, 2]
                g_target = np.clip(lum, 0.0, 255.0)
                out_rgb[res_inner, 0] = np.clip(0.5 * out_rgb[res_inner, 0] + 0.5 * g_target, 0, 255)
                out_rgb[res_inner, 1] = np.clip(np.maximum(out_rgb[res_inner, 1], g_target * 0.92), 0, 255)
                out_rgb[res_inner, 2] = np.clip(0.45 * out_rgb[res_inner, 2] + 0.55 * g_target, 0, 255)

    # Tiny feather cleanup on exact boundary to eliminate jagged stair-stepping without blurring
    alpha_u8 = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)
    # Remove near-invisible haze dust (alpha <= 6 -> 0)
    alpha_u8[alpha_u8 <= 6] = 0

    cleaned_rgb = np.clip(np.round(out_rgb), 0, 255).astype(np.uint8)
    # Strictly zero RGB where alpha == 0
    cleaned_rgb[alpha_u8 == 0] = 0
    return cleaned_rgb, alpha_u8


def detect_head_and_eyes(
    rgb_u8: np.ndarray,
    alpha_u8: np.ndarray,
    char_spec: Dict[str, Any],
    override: Dict[str, Any],
) -> Dict[str, float]:
    """
    Estimate head top y, head horizontal center cx, and eye line y on the
    matted raw image. Supports explicit overrides in normalized raw coordinates
    (head_top_norm, eye_y_norm, center_x_norm) for final visual locking.
    """
    h, w = alpha_u8.shape
    ys, xs = np.where(alpha_u8 >= 128)
    if ys.size == 0:
        raise ValueError("Matted portrait has zero opaque foreground pixels!")

    fig_top = int(ys.min())
    fig_bot = int(ys.max())
    fig_h = max(1, fig_bot - fig_top + 1)

    # Determine head top horizontal center using top 18% of figure
    head_probe_bot = min(h, fig_top + max(16, int(fig_h * 0.18)))
    hy, hx = np.where(alpha_u8[fig_top:head_probe_bot, :] >= 128)
    if hx.size > 0:
        raw_head_cx = float(np.median(hx))
    else:
        raw_head_cx = float(np.median(xs))

    # Estimate head span by tracking horizontal width profile downwards until shoulders flare
    row_widths = np.zeros(h, dtype=np.float32)
    for y in range(fig_top, min(h, fig_top + int(fig_h * 0.65))):
        cols = np.where(alpha_u8[y, :] >= 128)[0]
        if cols.size > 0:
            row_widths[y] = float(cols.max() - cols.min() + 1)

    # Find typical head width around 10%..20% below top
    w_sample = row_widths[
        fig_top + int(fig_h * 0.08): fig_top + int(fig_h * 0.22)
    ]
    head_w = float(np.median(w_sample[w_sample > 0])) if np.any(w_sample > 0) else float(fig_h * 0.22)

    # Detect shoulder start where width exceeds 1.55 * head_w (smoothed)
    shoulder_y = fig_top + int(fig_h * float(char_spec.get("head_span_est_frac", 0.28)))
    for y in range(fig_top + int(fig_h * 0.16), min(h, fig_top + int(fig_h * 0.48))):
        if row_widths[y] > head_w * 1.55:
            shoulder_y = y
            break

    head_h = max(16.0, float(shoulder_y - fig_top))

    # Refine eye line inside face band using horizontal dark-contrast valley (eyebrows/eyes)
    # Note: skin pixels typically satisfy r > g > b and warm luminance
    face_y0 = int(fig_top + head_h * 0.30)
    face_y1 = int(fig_top + head_h * 0.72)
    face_hw = max(12, int(head_w * 0.36))
    fx0 = max(0, int(raw_head_cx - face_hw))
    fx1 = min(w, int(raw_head_cx + face_hw))

    est_eye_y = fig_top + fig_h * float(char_spec.get("expected_eye_from_head_ratio", 0.21))
    if face_y1 > face_y0 + 6 and fx1 > fx0 + 6:
        patch_rgb = rgb_u8[face_y0:face_y1, fx0:fx1].astype(np.float32)
        patch_a = alpha_u8[face_y0:face_y1, fx0:fx1]
        lum = 0.299 * patch_rgb[:, :, 0] + 0.587 * patch_rgb[:, :, 1] + 0.114 * patch_rgb[:, :, 2]
        # Vertical edge gradient highlights horizontal eyelid/brow/lash lines
        gy = np.abs(np.diff(lum, axis=0, prepend=lum[:1, :]))
        valid = patch_a >= 180
        row_scores = np.zeros(face_y1 - face_y0, dtype=np.float32)
        for dy in range(face_y1 - face_y0):
            v = valid[dy]
            if np.count_nonzero(v) > max(4, (fx1 - fx0) // 4):
                # Prefer strong edge energy paired with slightly darker row (lashes/pupils)
                mean_l = float(np.mean(lum[dy, v]))
                mean_g = float(np.mean(gy[dy, v]))
                row_scores[dy] = mean_g + max(0.0, 180.0 - mean_l) * 0.25
        # Smooth with gaussian window and pick peak inside eye-plausible band (0.35..0.68 of head)
        if np.max(row_scores) > 0:
            smooth = ndimage.gaussian_filter1d(row_scores, sigma=max(1.5, head_h * 0.025))
            rel_best = int(np.argmax(smooth))
            est_eye_y = float(face_y0 + rel_best)

    # Apply explicit raw-image overrides if supplied
    head_top_y = float(override["raw_head_top_norm"]) * h if "raw_head_top_norm" in override else float(fig_top)
    eye_y = float(override["raw_eye_y_norm"]) * h if "raw_eye_y_norm" in override else float(est_eye_y)
    cx = float(override["raw_center_x_norm"]) * w if "raw_center_x_norm" in override else raw_head_cx

    return {
        "fig_top": float(fig_top),
        "fig_bot": float(fig_bot),
        "fig_h": float(fig_h),
        "head_top_y": head_top_y,
        "eye_y": eye_y,
        "center_x": cx,
        "head_w": head_w,
        "shoulder_y": float(shoulder_y),
    }


def compose_master(
    rgb_u8: np.ndarray,
    alpha_u8: np.ndarray,
    metrics: Dict[str, float],
    override: Dict[str, Any],
) -> Tuple[np.ndarray, np.ndarray, Dict[str, Any]]:
    """
    Place the matted portrait cleanly onto a 768x1024 (3:4) RGBA canvas:
      - Head top margin ≈ 10% (102px)
      - Eye line aligned ≈ 0.28 (287px)
      - Aspect ratio strictly preserved
      - Bottom waist/abdomen soft cosine fade ending at alpha=0 on bottom rows
    """
    src_h, src_w = alpha_u8.shape
    target_head_top = float(override.get("target_head_top_norm", TARGET_HEAD_TOP_NORM)) * MASTER_H
    target_eye_y = float(override.get("target_eye_y_norm", TARGET_EYE_Y_NORM)) * MASTER_H
    target_cx = float(override.get("target_center_x_norm", 0.50)) * MASTER_W

    head_to_eye = max(16.0, metrics["eye_y"] - metrics["head_top_y"])
    desired_head_to_eye = max(80.0, target_eye_y - target_head_top)

    # Scale primarily to match head_top=0.10 -> eye_y=0.28 (and allow manual scale multiplier)
    scale_by_eye = desired_head_to_eye / head_to_eye
    # Also ensure bust spans nicely from head_top down to ~MASTER_H (no huge gap floating mid-air)
    fig_span_below_eye = max(100.0, metrics["fig_bot"] - metrics["eye_y"])
    min_scale_fill = (MASTER_H * 0.96 - target_eye_y) / fig_span_below_eye
    # Clamp unreasonable extreme scales if automatic eye detection is slightly off on an unusual hat/hairpin
    scale = scale_by_eye
    if scale < min_scale_fill * 0.72:
        scale = min_scale_fill * 0.85
    if scale > min_scale_fill * 1.45:
        scale = min_scale_fill * 1.15
    if "scale_override" in override:
        scale = float(override["scale_override"])

    # Compute exact anchor translation so eye_y lands RIGHT ON target_eye_y (0.28)
    new_w = max(1, int(round(src_w * scale)))
    new_h = max(1, int(round(src_h * scale)))

    src_rgba = np.dstack([rgb_u8, alpha_u8])
    src_img = Image.fromarray(src_rgba, mode="RGBA")
    # Use premultiplied alpha resizing to prevent dark/color fringe bleed during Lanczos resize
    arr_f = src_rgba.astype(np.float32)
    a_f = arr_f[:, :, 3:4] / 255.0
    pm_rgb = np.clip(arr_f[:, :, :3] * a_f, 0, 255).astype(np.uint8)
    pm_img = Image.fromarray(np.dstack([pm_rgb, alpha_u8]), mode="RGBA")
    resized_pm = pm_img.resize((new_w, new_h), Image.Resampling.LANCZOS)
    res_arr = np.array(resized_pm, dtype=np.float32)
    res_a = res_arr[:, :, 3] / 255.0
    res_rgb = np.zeros_like(res_arr[:, :, :3])
    nz = res_a > 0.004
    res_rgb[nz] = np.clip(res_arr[nz, :3] / res_a[nz, None], 0.0, 255.0)

    # Position on MASTER_W x MASTER_H canvas
    paste_x = int(round(target_cx - metrics["center_x"] * scale))
    paste_y = int(round(target_eye_y - metrics["eye_y"] * scale))
    if "offset_x_px" in override:
        paste_x += int(override["offset_x_px"])
    if "offset_y_px" in override:
        paste_y += int(override["offset_y_px"])

    canvas_rgb = np.zeros((MASTER_H, MASTER_W, 3), dtype=np.float32)
    canvas_a = np.zeros((MASTER_H, MASTER_W), dtype=np.float32)

    sx0 = max(0, -paste_x)
    sy0 = max(0, -paste_y)
    dx0 = max(0, paste_x)
    dy0 = max(0, paste_y)
    copy_w = min(new_w - sx0, MASTER_W - dx0)
    copy_h = min(new_h - sy0, MASTER_H - dy0)
    if copy_w <= 0 or copy_h <= 0:
        raise ValueError("Composed portrait falls outside canvas bounds!")

    canvas_rgb[dy0:dy0 + copy_h, dx0:dx0 + copy_w] = res_rgb[sy0:sy0 + copy_h, sx0:sx0 + copy_w]
    canvas_a[dy0:dy0 + copy_h, dx0:dx0 + copy_w] = res_a[sy0:sy0 + copy_h, sx0:sx0 + copy_w]

    # Soft bottom fade (waist/abdomen smooth cosine fade to alpha=0 before bottom edge)
    fade_start_norm = float(override.get("fade_start_y", DEFAULT_FADE_START_NORM))
    fade_end_norm = float(override.get("fade_end_y", DEFAULT_FADE_END_NORM))
    y_coords = np.linspace(0.0, 1.0, MASTER_H, dtype=np.float32)
    t = np.clip((y_coords - fade_start_norm) / max(fade_end_norm - fade_start_norm, 1e-4), 0.0, 1.0)
    # Cosine smoothstep fade
    fade_curve = 0.5 * (1.0 + np.cos(math.pi * t))
    fade_curve[y_coords >= fade_end_norm] = 0.0
    # Guarantee bottom 2 rows are strictly zero alpha
    fade_curve[-2:] = 0.0
    canvas_a *= fade_curve[:, None]

    # Guarantee top 2 rows clean (no accidental clipping)
    out_a = np.clip(np.round(canvas_a * 255.0), 0, 255).astype(np.uint8)
    out_a[out_a <= 3] = 0
    out_rgb = np.clip(np.round(canvas_rgb), 0, 255).astype(np.uint8)

    # Post-resize magenta safeguard: Lanczos un-premultiply on very low-alpha fringe
    # pixels (a < 64) can amplify +/-1 quantization noise into magenta tints.
    post_mag = is_magenta_pixel_mask(out_rgb, out_a)
    if np.any(post_mag):
        low_a_mag = post_mag & (out_a < 96)
        out_a[low_a_mag] = 0
        hi_a_mag = post_mag & (out_a >= 96)
        if np.any(hi_a_mag):
            lum = (
                0.299 * out_rgb[hi_a_mag, 0].astype(np.float32)
                + 0.587 * out_rgb[hi_a_mag, 1].astype(np.float32)
                + 0.114 * out_rgb[hi_a_mag, 2].astype(np.float32)
            )
            g_t = np.clip(lum, 0.0, 255.0)
            out_rgb[hi_a_mag, 0] = np.clip(0.5 * out_rgb[hi_a_mag, 0] + 0.5 * g_t, 0, 255).astype(np.uint8)
            out_rgb[hi_a_mag, 1] = np.clip(np.maximum(out_rgb[hi_a_mag, 1], g_t * 0.92), 0, 255).astype(np.uint8)
            out_rgb[hi_a_mag, 2] = np.clip(0.45 * out_rgb[hi_a_mag, 2] + 0.55 * g_t, 0, 255).astype(np.uint8)

    # Also neutralize any subtle magenta cast in semi-transparent border pixels (a in 4..180)
    r_f = out_rgb[:, :, 0].astype(np.float32)
    g_f = out_rgb[:, :, 1].astype(np.float32)
    b_f = out_rgb[:, :, 2].astype(np.float32)
    soft_spill = (out_a > 0) & (out_a < 180) & ((np.minimum(r_f, b_f) - g_f) > 35.0) & (np.abs(r_f - b_f) < 90.0)
    if np.any(soft_spill):
        ceil = g_f[soft_spill] + 22.0
        out_rgb[soft_spill, 0] = np.clip(np.minimum(r_f[soft_spill], ceil), 0, 255).astype(np.uint8)
        out_rgb[soft_spill, 2] = np.clip(np.minimum(b_f[soft_spill], ceil), 0, 255).astype(np.uint8)

    out_rgb[out_a == 0] = 0

    # Measure final master anchor coordinates
    fys, fxs = np.where(out_a >= 64)
    actual_head_top_px = int(fys.min()) if fys.size else 0
    actual_bot_px = int(fys.max()) if fys.size else MASTER_H - 1
    actual_eye_x = int(round(paste_x + metrics["center_x"] * scale))
    actual_eye_y = int(round(paste_y + metrics["eye_y"] * scale))

    placement = {
        "scale": round(scale, 5),
        "head_top_px": actual_head_top_px,
        "head_top_y": round(actual_head_top_px / MASTER_H, 4),
        "eye_px": [actual_eye_x, actual_eye_y],
        "eye_y": round(actual_eye_y / MASTER_H, 4),
        "bottom_visible_px": actual_bot_px,
        "fade_start_y": round(fade_start_norm, 4),
        "fade_end_y": round(fade_end_norm, 4),
    }
    return out_rgb, out_a, placement


def save_optimized_png(rgb_u8: np.ndarray, alpha_u8: np.ndarray, out_path: Path) -> int:
    """Save RGBA PNG losslessly, ensuring file size strictly < 2 MB."""
    out_path.parent.mkdir(parents=True, exist_ok=True)
    img = Image.fromarray(np.dstack([rgb_u8, alpha_u8]), mode="RGBA")
    img.save(out_path, format="PNG", optimize=True, compress_level=9)
    size = out_path.stat().st_size
    if size >= MAX_FILE_BYTES:
        # Gentle fallback: slight PNG-friendly quantization keeping smooth RGBA alpha
        rgb_q = img.convert("RGB").quantize(colors=256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.FLOYDSTEINBERG).convert("RGB")
        q_arr = np.dstack([np.array(rgb_q, dtype=np.uint8), alpha_u8])
        q_arr[alpha_u8 == 0, :3] = 0
        Image.fromarray(q_arr, mode="RGBA").save(out_path, format="PNG", optimize=True, compress_level=9)
        size = out_path.stat().st_size
    return size


def deterministic_uid(rel_path: str) -> str:
    """Generate a stable Godot-style base34-like UID string for .png.import."""
    alphabet = "0123456789abcdefghijklmnopqrstuvwxyz"
    digest = int(hashlib.sha256(f"2dhd-portrait:{rel_path}".encode("utf-8")).hexdigest()[:16], 16)
    chars = []
    for _ in range(13):
        chars.append(alphabet[digest % 36])
        digest //= 36
    return "uid://" + "".join(chars)


def write_godot_import(png_path: Path, filename: str) -> Path:
    """Write Godot 4.7 lossless, no-mipmap .png.import sidecar."""
    res_src = f"res://assets/textures/portraits/{filename}"
    md5_hex = hashlib.md5(res_src.encode("utf-8")).hexdigest()
    ctex = f"res://.godot/imported/{filename}-{md5_hex}.ctex"
    uid = deterministic_uid(res_src)
    content = f"""[remap]

importer="texture"
type="CompressedTexture2D"
uid="{uid}"
path="{ctex}"
metadata={{
"vram_texture": false
}}

[deps]

source_file="{res_src}"
dest_files=["{ctex}"]

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=false
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""
    imp_path = png_path.with_suffix(".png.import")
    imp_path.write_text(content, encoding="utf-8")
    return imp_path


def _rect_norm_and_px(x: float, y: float, w: float, h: float) -> Tuple[List[float], List[int]]:
    x = max(0.0, min(1.0, x))
    y = max(0.0, min(1.0, y))
    w = max(0.01, min(1.0 - x, w))
    h = max(0.01, min(1.0 - y, h))
    norm = [round(x, 4), round(y, 4), round(w, 4), round(h, 4)]
    px = [
        int(round(x * MASTER_W)),
        int(round(y * MASTER_H)),
        int(round(w * MASTER_W)),
        int(round(h * MASTER_H)),
    ]
    return norm, px


def compute_crop_anchors(placement: Dict[str, Any]) -> Dict[str, Any]:
    """Compute standardized zero-rework crop boxes anchored on eye_y."""
    eye_x = placement["eye_px"][0] / MASTER_W
    eye_y = placement["eye_y"]
    head_top = placement["head_top_y"]

    # 1. safe_bust_crop: full safe bust with subtle breathing margins
    safe_n, safe_px = _rect_norm_and_px(
        0.04,
        max(0.0, head_top - 0.04),
        0.92,
        min(0.96, 0.96 - max(0.0, head_top - 0.04)),
    )

    # 2. dialogue_crop: tight chest-up bust portrait for dialogue box (eye sits ~34% down inside crop)
    dlg_h = 0.62
    dlg_w = 0.78
    dlg_y = max(0.0, min(1.0 - dlg_h, eye_y - dlg_h * 0.34))
    dlg_x = max(0.0, min(1.0 - dlg_w, eye_x - dlg_w * 0.50))
    dlg_n, dlg_px = _rect_norm_and_px(dlg_x, dlg_y, dlg_w, dlg_h)

    # 3. sheet_panel_crop: fuller waist-up vertical framing for #37 character/meridian panels
    sh_h = 0.92
    sh_w = 0.90
    sh_y = max(0.0, min(1.0 - sh_h, head_top - 0.05))
    sh_x = max(0.0, min(1.0 - sh_w, eye_x - sh_w * 0.50))
    sh_n, sh_px = _rect_norm_and_px(sh_x, sh_y, sh_w, sh_h)

    # 4. avatar_crop: exact 1:1 square head/face crop for #37 top-left HUD avatar
    av_w = 0.52
    av_h = av_w * (MASTER_W / MASTER_H)  # square in pixel coordinates (399x399)
    av_y = max(0.0, min(1.0 - av_h, eye_y - av_h * 0.44))
    av_x = max(0.0, min(1.0 - av_w, eye_x - av_w * 0.50))
    av_n, av_px = _rect_norm_and_px(av_x, av_y, av_w, av_h)

    return {
        "safe_bust_crop": safe_n,
        "safe_bust_crop_px": safe_px,
        "dialogue_crop": dlg_n,
        "dialogue_crop_px": dlg_px,
        "sheet_panel_crop": sh_n,
        "sheet_panel_crop_px": sh_px,
        "avatar_crop": av_n,
        "avatar_crop_px": av_px,
    }


def run_qa_metrics(rgb_u8: np.ndarray, alpha_u8: np.ndarray, file_bytes: int, placement: Dict[str, Any]) -> Dict[str, Any]:
    mag_mask = is_magenta_pixel_mask(rgb_u8, alpha_u8)
    mag_count = int(np.count_nonzero(mag_mask))
    tr_nonzero_rgb = int(np.count_nonzero(np.any(rgb_u8[alpha_u8 == 0] != 0, axis=1)))
    semi_aa_px = int(np.count_nonzero((alpha_u8 > 0) & (alpha_u8 < 255)))
    opaque_ratio = float(np.count_nonzero(alpha_u8 >= 128)) / float(MASTER_W * MASTER_H)
    bottom_max_a = int(alpha_u8[-2:, :].max())
    top_corner_max_a = int(max(alpha_u8[:8, :8].max(), alpha_u8[:8, -8:].max()))

    checks = {
        "size_exact_768x1024": rgb_u8.shape == (MASTER_H, MASTER_W, 3) and alpha_u8.shape == (MASTER_H, MASTER_W),
        "file_under_2mb": 20_000 < file_bytes < MAX_FILE_BYTES,
        "zero_magenta_fringe": mag_count == 0,
        "transparent_rgb_clean": tr_nonzero_rgb == 0,
        "smooth_aa_edges": semi_aa_px >= 200,
        "bottom_fade_clean": bottom_max_a <= 8,
        "corners_transparent": top_corner_max_a == 0,
        "head_top_margin_ok": 0.05 <= placement["head_top_y"] <= 0.16,
        "eye_line_aligned_ok": 0.24 <= placement["eye_y"] <= 0.32,
        "opaque_coverage_ok": 0.20 <= opaque_ratio <= 0.80,
    }
    return {
        "pass": all(checks.values()),
        "checks": checks,
        "file_bytes": file_bytes,
        "file_kb": round(file_bytes / 1024.0, 1),
        "magenta_fringe_px": mag_count,
        "transparent_nonzero_rgb_px": tr_nonzero_rgb,
        "semi_transparent_aa_px": semi_aa_px,
        "opaque_ratio": round(opaque_ratio, 4),
        "bottom_2rows_max_alpha": bottom_max_a,
        "top_corners_max_alpha": top_corner_max_a,
    }


def render_qa_preview(items: List[Tuple[Dict[str, Any], np.ndarray, np.ndarray, Dict[str, Any]]], out_path: Path) -> None:
    """Render side-by-side 5-character QA sheet on dark ink + xuan paper with rulers."""
    n = max(1, len(items))
    thumb_w, thumb_h = 256, 341
    pad = 14
    header_h = 34
    row_label_h = 24
    total_w = pad + n * (thumb_w + pad)
    total_h = header_h + 2 * (thumb_h + row_label_h + pad) + pad

    canvas = Image.new("RGB", (total_w, total_h), (24, 28, 30))
    draw = ImageDraw.Draw(canvas)

    bgs = [
        ("Dark Ink (#14181C) - eye_y=0.28 / head_top=0.10", (20, 24, 28), (225, 214, 188)),
        ("Xuan Paper (#EFE5CF) - eye_y=0.28 / head_top=0.10", (239, 229, 207), (40, 34, 28)),
    ]
    font = ImageFont.load_default()
    draw.text((pad, 10), "Task #46 Character Portrait Masters QA Sheet (768x1024 -> preview)", fill=(235, 222, 190), font=font)

    for row_idx, (title, bg_rgb, txt_rgb) in enumerate(bgs):
        y_top = header_h + row_idx * (thumb_h + row_label_h + pad)
        draw.rectangle([0, y_top, total_w, y_top + thumb_h + row_label_h], fill=bg_rgb)
        draw.text((pad, y_top + 4), title, fill=txt_rgb, font=font)
        img_y = y_top + row_label_h
        for i, (spec, rgb_u8, alpha_u8, placement) in enumerate(items):
            x0 = pad + i * (thumb_w + pad)
            fg = Image.fromarray(np.dstack([rgb_u8, alpha_u8]), mode="RGBA").resize((thumb_w, thumb_h), Image.Resampling.LANCZOS)
            bg_tile = Image.new("RGBA", (thumb_w, thumb_h), bg_rgb + (255,))
            bg_tile.alpha_composite(fg)
            canvas.paste(bg_tile.convert("RGB"), (x0, img_y))
            draw.rectangle([x0, img_y, x0 + thumb_w - 1, img_y + thumb_h - 1], outline=(120, 110, 90))

            # Draw ruler guides: head_top=0.10 (gold dashed), eye_y=0.28 (cyan dashed)
            hy = int(img_y + TARGET_HEAD_TOP_NORM * thumb_h)
            ey = int(img_y + TARGET_EYE_Y_NORM * thumb_h)
            for dx in range(0, thumb_w, 8):
                draw.line([(x0 + dx, hy), (x0 + min(thumb_w - 1, dx + 4), hy)], fill=(212, 175, 95), width=1)
                draw.line([(x0 + dx, ey), (x0 + min(thumb_w - 1, dx + 4), ey)], fill=(78, 196, 204), width=1)

            draw.text((x0 + 6, img_y + thumb_h - 16), f"{spec['id']} eye={placement['eye_y']:.2f}", fill=txt_rgb, font=font)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, format="PNG")


def run_pipeline(
    raw_dir: Path,
    out_dir: Path,
    catalog_path: Path,
    overrides_path: Path,
    qa_json_path: Path,
    qa_preview_path: Path,
    dry_run: bool = False,
) -> int:
    overrides: Dict[str, Any] = {}
    if overrides_path.is_file():
        data = json.loads(overrides_path.read_text(encoding="utf-8"))
        if isinstance(data, dict):
            overrides = data.get("characters", data)

    catalog_entries: List[Dict[str, Any]] = []
    qa_records: List[Dict[str, Any]] = []
    preview_items: List[Tuple[Dict[str, Any], np.ndarray, np.ndarray, Dict[str, Any]]] = []
    missing: List[str] = []
    failed_qa: List[str] = []

    for spec in CHARACTERS:
        cid = spec["id"]
        ov = overrides.get(cid, {}) if isinstance(overrides.get(cid, {}), dict) else {}
        raw_path = find_raw_file(raw_dir, cid, ov.get("raw_file"))
        if raw_path is None:
            missing.append(cid)
            continue

        raw_img = Image.open(raw_path).convert("RGB")
        rgb_in = np.array(raw_img, dtype=np.uint8)
        cleaned_rgb, alpha_u8 = remove_magenta_background(rgb_in)
        metrics = detect_head_and_eyes(cleaned_rgb, alpha_u8, spec, ov)
        master_rgb, master_a, placement = compose_master(cleaned_rgb, alpha_u8, metrics, ov)

        filename = f"bust_{cid}.png"
        out_png = out_dir / filename
        if dry_run:
            with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
                tmp_path = Path(tf.name)
            try:
                file_bytes = save_optimized_png(master_rgb, master_a, tmp_path)
                sha256_hex = hashlib.sha256(tmp_path.read_bytes()).hexdigest()
            finally:
                tmp_path.unlink(missing_ok=True)
        else:
            file_bytes = save_optimized_png(master_rgb, master_a, out_png)
            sha256_hex = hashlib.sha256(out_png.read_bytes()).hexdigest()
            write_godot_import(out_png, filename)

        qa = run_qa_metrics(master_rgb, master_a, file_bytes, placement)
        crops = compute_crop_anchors(placement)
        if not qa["pass"]:
            failed_qa.append(f"{cid}: {[k for k, v in qa['checks'].items() if not v]}")

        entry = {
            "id": cid,
            "dialogue_npc_id": spec["dialogue_npc_id"],
            "name": spec["name"],
            "title": spec["title"],
            "faction": spec["faction"],
            "faction_label": spec["faction_label"],
            "facing": str(ov.get("facing", spec["default_facing"])),
            "file": filename,
            "path": f"res://assets/textures/portraits/{filename}",
            "size": [MASTER_W, MASTER_H],
            "file_bytes": file_bytes,
            "sha256": sha256_hex,
            "head_top_y": placement["head_top_y"],
            "head_top_px": placement["head_top_px"],
            "eye_y": placement["eye_y"],
            "eye_px": placement["eye_px"],
            "fade_start_y": placement["fade_start_y"],
            "fade_end_y": placement["fade_end_y"],
            **crops,
            "qa": {
                "magenta_fringe_px": qa["magenta_fringe_px"],
                "transparent_nonzero_rgb_px": qa["transparent_nonzero_rgb_px"],
                "semi_transparent_aa_px": qa["semi_transparent_aa_px"],
                "opaque_ratio": qa["opaque_ratio"],
                "bottom_2rows_max_alpha": qa["bottom_2rows_max_alpha"],
                "file_kb": qa["file_kb"],
            },
        }
        catalog_entries.append(entry)
        qa_records.append({"id": cid, "raw_file": raw_path.name, "placement": placement, "qa": qa})
        preview_items.append((spec, master_rgb, master_a, placement))
        print(
            f"[{'OK' if qa['pass'] else 'FAIL'}] {cid}: {file_bytes / 1024:.1f} KB | "
            f"head_top={placement['head_top_y']:.3f} eye_y={placement['eye_y']:.3f} | "
            f"mag={qa['magenta_fringe_px']} aa={qa['semi_transparent_aa_px']} bot_a={qa['bottom_2rows_max_alpha']}"
        )

    if missing:
        print(f"[MISSING] {len(missing)} raw portrait(s) not found in {raw_dir}: {', '.join(missing)}", file=sys.stderr)
        return 2

    if preview_items and not dry_run:
        render_qa_preview(preview_items, qa_preview_path)

    eye_ys = [e["eye_y"] for e in catalog_entries]
    eye_spread = round(max(eye_ys) - min(eye_ys), 4) if eye_ys else 0.0
    if eye_spread > 0.03:
        failed_qa.append(f"cross_character_eye_spread={eye_spread:.4f} > 0.03")

    catalog = {
        "schema_version": 1,
        "task": 46,
        "origin": "100% project-original AI-assisted guofeng gongbi ink-wash half-body portraits (image-generator pure #FF00FF raw -> process_portraits.py matting, de-magenta, alignment & soft fade)",
        "style": "guofeng_gongbi_ink_wash",
        "master_size": [MASTER_W, MASTER_H],
        "aspect_ratio": "3:4",
        "head_top_margin_target": TARGET_HEAD_TOP_NORM,
        "eye_y_target": TARGET_EYE_Y_NORM,
        "max_file_bytes": MAX_FILE_BYTES,
        "eye_spread": eye_spread,
        "crop_spec_note": "Normalized [x, y, w, h] anchors allow zero-rework UI cropping once task #37 finalizes panel dimensions.",
        "portraits": catalog_entries,
    }

    if not dry_run:
        catalog_path.parent.mkdir(parents=True, exist_ok=True)
        catalog_path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        qa_json_path.parent.mkdir(parents=True, exist_ok=True)
        qa_json_path.write_text(
            json.dumps({"eye_spread": eye_spread, "all_pass": not failed_qa, "records": qa_records}, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )

    if failed_qa:
        print(f"[QA_FAIL] {len(failed_qa)} issue(s): {failed_qa}", file=sys.stderr)
        return 1
    print(f"[PORTRAIT_PIPELINE_PASS] All {len(catalog_entries)} portraits processed (eye_spread={eye_spread:.4f}).")
    return 0


def run_self_test() -> int:
    """Synthetic self-test verifying matting, de-magenta, alignment, fade, size, and JSON export."""
    with tempfile.TemporaryDirectory(prefix="portrait_selftest_") as td:
        tmp = Path(td)
        raw_d = tmp / "raw"
        out_d = tmp / "out"
        raw_d.mkdir()
        out_d.mkdir()

        for i, spec in enumerate(CHARACTERS):
            # Create synthetic 960x1280 bust on pure #FF00FF with anti-aliased edge + warm skin + red seal accent
            img = Image.new("RGB", (960, 1280), (255, 0, 255))
            d = ImageDraw.Draw(img)
            # Slight framing offset per character to test alignment invariance
            ox = (i - 2) * 28
            oy = (i - 2) * 22
            # Flowing robe shoulders
            d.pieslice([210 + ox, 470 + oy, 750 + ox, 1500 + oy], start=180, end=360, fill=(215, 220, 222))
            # Hair bun / top
            d.ellipse([395 + ox, 140 + oy, 565 + ox, 310 + oy], fill=(38, 42, 48))
            # Face oval
            d.ellipse([385 + ox, 220 + oy, 575 + ox, 480 + oy], fill=(230, 198, 174))
            # Eyes (strong horizontal dark contrast band)
            d.rectangle([422 + ox, 326 + oy, 464 + ox, 344 + oy], fill=(28, 24, 24))
            d.rectangle([496 + ox, 326 + oy, 538 + ox, 344 + oy], fill=(28, 24, 24))
            # Small vermilion accent (must NOT be removed as magenta!)
            d.ellipse([468 + ox, 420 + oy, 492 + ox, 434 + oy], fill=(176, 62, 58))
            # Anti-aliased magenta fringe test ring around hair
            d.arc([390 + ox, 138 + oy, 570 + ox, 316 + oy], start=200, end=340, fill=(170, 50, 165), width=2)
            # Slight subtle magenta-tinted outer robe AA pixel strip
            d.arc([208 + ox, 468 + oy, 752 + ox, 1502 + oy], start=185, end=210, fill=(235, 110, 238), width=2)
            img.save(raw_d / f"{spec['id']}.png")

        cat_p = tmp / "catalog.json"
        qa_j = tmp / "qa.json"
        qa_v = tmp / "preview.png"
        ov_p = tmp / "overrides.json"
        rc = run_pipeline(raw_d, out_d, cat_p, ov_p, qa_j, qa_v, dry_run=False)
        if rc != 0:
            return rc
        cat = json.loads(cat_p.read_text(encoding="utf-8"))
        assert len(cat["portraits"]) == 5, f"Expected 5 portraits, got {len(cat['portraits'])}"
        for entry in cat["portraits"]:
            p = out_d / entry["file"]
            imp = out_d / (entry["file"] + ".import")
            assert p.is_file() and imp.is_file(), f"Missing output or import for {entry['id']}"
            assert p.stat().st_size < MAX_FILE_BYTES, f"File too large: {entry['id']}"
            assert entry["qa"]["magenta_fringe_px"] == 0, f"Magenta fringe leaked: {entry['id']}"
            assert entry["qa"]["bottom_2rows_max_alpha"] <= 8, f"Bottom fade failed: {entry['id']}"
        print("[SELFTEST_PASS] All 5 synthetic portraits matted, de-magenta'd, aligned, faded, imported & verified.")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Task #46 half-body portrait standardization pipeline")
    parser.add_argument("--raw-dir", type=Path, default=DEFAULT_RAW_DIR)
    parser.add_argument("--out-dir", type=Path, default=DEFAULT_OUT_DIR)
    parser.add_argument("--catalog", type=Path, default=DEFAULT_CATALOG_PATH)
    parser.add_argument("--overrides", type=Path, default=DEFAULT_OVERRIDES)
    parser.add_argument("--qa-json", type=Path, default=DEFAULT_QA_JSON)
    parser.add_argument("--qa-preview", type=Path, default=DEFAULT_QA_PREVIEW)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()

    if args.self_test:
        return run_self_test()
    return run_pipeline(
        args.raw_dir,
        args.out_dir,
        args.catalog,
        args.overrides,
        args.qa_json,
        args.qa_preview,
        dry_run=args.dry_run,
    )


if __name__ == "__main__":
    raise SystemExit(main())
