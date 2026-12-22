#!/usr/bin/env python3
"""
Task #45: Luoyang Citizens & East Market Vendors Sprite Pipeline (Route C / v5)

Processes 10 completely independent 4-direction x 4-frame TRUE WALK sprites:
  6 walkers:
    - npc_ly_elder_man         (洛阳大爷)
    - npc_ly_elder_woman       (洛阳大妈)
    - npc_ly_scholar_walker    (洛阳游学书生)
    - npc_ly_martial_wanderer  (洛阳行脚武者)
    - npc_ly_townswoman        (洛阳商妇)
    - npc_ly_traveling_merchant (行脚商)
  4 East Market vendors:
    - npc_ly_vendor_fruit      (果蔬摊主)
    - npc_ly_vendor_snack      (点心摊主)
    - npc_ly_vendor_curio      (古玩摊主)
    - npc_ly_vendor_silk       (绸布摊主)

Reuses proven Route C / v5 algorithms from:
  - assets_build/14_npcs_luoyang_wudang/process_npc_sprites.py
  - assets_build/11_heifeng_bandits/process_bandit_sprites.py (crimson-safe keying!)
  - assets_build/16_wudang_enemies/process_wudang_enemy_sprites.py (deterministic .import writer)

Outputs per character in demos/godot-cuihu/assets/textures/:
  - {id}_sheet.png     (256x384 RGBA, 64x96/cell, rows=[front,left,right,back], cols=[0..3] walk)
  - {id}_normal.png    (256x384 RGBA OpenGL tangent-space normal, alpha aligned to albedo)
  - portrait_{id}.png  (64x64 RGBA antique bronze-gold beveled frame portrait)
  - 30 lossless Nearest no-mipmap .png.import files

Hard QA invariants:
  - Binary alpha {0, 255}, transparent RGB == (0,0,0)
  - Zero pure magenta & zero magenta-spill residual pixels (sheet + portrait)
  - Zero cell clipping across all 16 frames (margins >= 0, y_min >= 1)
  - Locked foot_y == 92 across all 16 frames
  - Guofeng low saturation: HSV sat_max <= 0.62
  - Unified palette per character: used_colors <= 48
  - OpenGL normal: bg=(128,128,255,0), fg alpha=255, B>=128, unit length 0.88..1.14
  - Walk-cycle leg-region inter-frame pixel change check (shift-invariant anti-zombie-hop!)

Usage:
  python3 assets_build/45_luoyang_citizens/process_citizen_sprites.py --selftest
  python3 assets_build/45_luoyang_citizens/process_citizen_sprites.py --update-catalog
  python3 assets_build/45_luoyang_citizens/process_citizen_sprites.py --only npc_ly_elder_man,npc_ly_vendor_fruit
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "assets_build/14_npcs_luoyang_wudang"))
sys.path.insert(0, str(ROOT / "assets_build/11_heifeng_bandits"))
import process_npc_sprites as pns
import process_bandit_sprites as pbs

WORK_DIR = ROOT / "assets_build/45_luoyang_citizens"
RAW_DIR = WORK_DIR / "raw"
EXPORT_DIR = ROOT / "assets_build/exports/luoyang_citizens"
TEX_DIR = ROOT / "demos/godot-cuihu/assets/textures"
CATALOG_JSON = ROOT / "demos/godot-cuihu/data/npc_sprite_catalog.json"
PREVIEW_JPG = ROOT / "assets_build/previews/luoyang_citizens_board.jpg"
QA_JSON = WORK_DIR / "qa_report.json"

CELL_W = 64
CELL_H = 96
ROWS = 4
COLS = 4
SHEET_W = CELL_W * COLS   # 256
SHEET_H = CELL_H * ROWS   # 384
FOOT_Y = 92
MAX_SAT = 0.60            # Strictly <= 0.62 guofeng low-saturation rule
MAX_VAL = 0.93
PALETTE_SIZE = 46         # Hard cap <= 48 unique colors per character
MAX_COLORS_HARD = 48

# Walk-cycle leg-region QA thresholds (calibrated against real 4-frame strides vs zombie hop)
MIN_CONSEC_LEG_DIFF_PX = 18          # raw leg-region pixel diff between consecutive frames
MIN_CONSEC_SHIFT_INV_DIFF_PX = 14    # after best vertical/horizontal whole-body shift (anti-zombie-hop!)
MIN_CYCLE_SHIFT_INV_DIFF_PX = 36     # max shift-invariant diff across any two frames in row
MIN_ROW_MEAN_SHIFT_INV_DIFF_PX = 20.0
MIN_SIDE_CYCLE_SHIFT_INV_DIFF_PX = 42  # left/right side views must show clear stride alternation

ROW_LABELS = ["front", "left", "right", "back"]

# Sync imported module globals so shared helpers enforce identical caps
pbs.MAX_SAT = MAX_SAT
pbs.MAX_VAL = MAX_VAL
pbs.PALETTE_SIZE = PALETTE_SIZE
pbs.FOOT_Y = FOOT_Y
pns.MAX_SAT = MAX_SAT
pns.MAX_VAL = MAX_VAL
pns.FOOT_Y = FOOT_Y

CITIZEN_SPECS: list[dict] = [
    # --- 6 Walkers ---
    {
        "id": "npc_ly_elder_man",
        "name": "洛阳大爷",
        "title": "市井老翁",
        "category": "walker",
        "faction": "luoyang_citizen",
        "faction_label": "洛阳百姓",
        "region_hint": "luoyang",
        "raw_stem": "npc_ly_elder_man_raw",
        "target_h": 71.0,
        "default_pitch": 5.15,
    },
    {
        "id": "npc_ly_elder_woman",
        "name": "洛阳大妈",
        "title": "市井老妇",
        "category": "walker",
        "faction": "luoyang_citizen",
        "faction_label": "洛阳百姓",
        "region_hint": "luoyang",
        "raw_stem": "npc_ly_elder_woman_raw",
        "target_h": 68.0,
        "default_pitch": 5.15,
        # Align side rows so Col 0 = standing/passing frame matching the other characters
        "row_col_order": {1: [2, 3, 0, 1], 2: [2, 3, 0, 1]},
    },
    {
        "id": "npc_ly_scholar_walker",
        "name": "游学书生",
        "title": "读书学子",
        "category": "walker",
        "faction": "luoyang_citizen",
        "faction_label": "洛阳百姓",
        "region_hint": "luoyang",
        "raw_stem": "npc_ly_scholar_walker_raw",
        "target_h": 74.0,
        "default_pitch": 5.15,
    },
    {
        "id": "npc_ly_martial_wanderer",
        "name": "行脚武者",
        "title": "江湖散客",
        "category": "walker",
        "faction": "luoyang_citizen",
        "faction_label": "江湖行客",
        "region_hint": "luoyang",
        "raw_stem": "npc_ly_martial_wanderer_raw",
        "target_h": 75.0,
        "default_pitch": 5.15,
        # Raw side rows are [step, stand, step, stand] -> rotate so Col 0 = standing
        "row_col_order": {1: [1, 2, 3, 0], 2: [1, 2, 3, 0]},
    },
    {
        "id": "npc_ly_townswoman",
        "name": "洛阳商妇",
        "title": "城中妇人",
        "category": "walker",
        "faction": "luoyang_citizen",
        "faction_label": "洛阳百姓",
        "region_hint": "luoyang",
        "raw_stem": "npc_ly_townswoman_raw",
        "target_h": 70.0,
        "default_pitch": 5.15,
    },
    {
        "id": "npc_ly_traveling_merchant",
        "name": "行脚商",
        "title": "过往商旅",
        "category": "walker",
        "faction": "luoyang_citizen",
        "faction_label": "四方商旅",
        "region_hint": "luoyang",
        "raw_stem": "npc_ly_traveling_merchant_raw",
        "target_h": 73.0,
        "default_pitch": 5.15,
    },
    # --- 4 East Market Vendors ---
    {
        "id": "npc_ly_vendor_fruit",
        "name": "果蔬摊主",
        "title": "东市果蔬商",
        "category": "vendor",
        "faction": "luoyang_market",
        "faction_label": "东市摊贩",
        "region_hint": "luoyang_east",
        "raw_stem": "npc_ly_vendor_fruit_raw",
        "target_h": 72.0,
        "default_pitch": 5.15,
    },
    {
        "id": "npc_ly_vendor_snack",
        "name": "点心摊主",
        "title": "东市糕点商",
        "category": "vendor",
        "faction": "luoyang_market",
        "faction_label": "东市摊贩",
        "region_hint": "luoyang_east",
        "raw_stem": "npc_ly_vendor_snack_raw",
        "target_h": 72.0,
        "default_pitch": 5.15,
    },
    {
        "id": "npc_ly_vendor_curio",
        "name": "古玩摊主",
        "title": "东市古玩商",
        "category": "vendor",
        "faction": "luoyang_market",
        "faction_label": "东市摊贩",
        "region_hint": "luoyang_east",
        "raw_stem": "npc_ly_vendor_curio_raw",
        "target_h": 71.0,
        "default_pitch": 5.15,
    },
    {
        "id": "npc_ly_vendor_silk",
        "name": "绸布摊主",
        "title": "东市布庄摊主",
        "category": "vendor",
        "faction": "luoyang_market",
        "faction_label": "东市摊贩",
        "region_hint": "luoyang_east",
        "raw_stem": "npc_ly_vendor_silk_raw",
        "target_h": 70.0,
        "default_pitch": 5.15,
    },
]

EXPECTED_CITIZEN_IDS = [s["id"] for s in CITIZEN_SPECS]


# ---------------------------------------------------------------------------
# 1. File discovery & deterministic Godot .png.import writer
# ---------------------------------------------------------------------------
def find_raw_file(raw_dir: Path, stem: str) -> Path:
    for ext in (".png", ".jpg", ".jpeg", ".webp"):
        cand = raw_dir / f"{stem}{ext}"
        if cand.exists():
            return cand
    # Also allow exact {id}.{ext} without _raw suffix
    short_stem = stem[:-4] if stem.endswith("_raw") else stem
    for ext in (".png", ".jpg", ".jpeg", ".webp"):
        cand = raw_dir / f"{short_stem}{ext}"
        if cand.exists():
            return cand
    raise FileNotFoundError(f"Missing raw image for '{stem}' in {raw_dir}")


def make_godot_uid(seed_str: str) -> str:
    alphabet = "abcdefghijklmnopqrstuvwxyz0123456789"
    h = hashlib.sha256(seed_str.encode("utf-8")).digest()
    val = int.from_bytes(h[:9], "big")
    chars = []
    for _ in range(12):
        chars.append(alphabet[val % 36])
        val //= 36
    return "uid://" + "".join(chars)


def write_import_file(tex_filename: str, is_normal: bool) -> None:
    imp_path = TEX_DIR / f"{tex_filename}.import"
    md5_hex = hashlib.md5(f"res://assets/textures/{tex_filename}".encode("utf-8")).hexdigest()
    uid = make_godot_uid(f"2dhd_luoyang_citizen:{tex_filename}")
    if imp_path.exists():
        for line in imp_path.read_text(encoding="utf-8").splitlines():
            if line.startswith('uid="uid://'):
                uid = line.split('"')[1]
                break

    normal_flag = "1" if is_normal else "0"
    fix_alpha = "false" if is_normal else "true"
    ctex = f"res://.godot/imported/{tex_filename}-{md5_hex}.ctex"
    content = f"""[remap]

importer="texture"
type="CompressedTexture2D"
uid="{uid}"
path="{ctex}"
metadata={{
"vram_texture": false
}}

[deps]

source_file="res://assets/textures/{tex_filename}"
dest_files=["{ctex}"]

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map={normal_flag}
compress/channel_pack=0
mipmaps/generate=false
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border={fix_alpha}
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""
    imp_path.write_text(content, encoding="utf-8")


# ---------------------------------------------------------------------------
# 2. Magenta check & gentle crimson-safe scrub
# ---------------------------------------------------------------------------
def compute_strict_magenta_count(rgba: np.ndarray) -> int:
    fg = rgba[:, :, 3] > 0
    rgb = rgba[:, :, :3].astype(np.float32) / 255.0
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    pure = (r > 0.82) & (g < 0.24) & (b > 0.82)
    spill = ((0.5 * (r + b) - g) > 0.14) & ((b - g) > 0.10)
    return int(np.sum(fg & (pure | spill)))


def scrub_residual_magenta_gentle(rgba: np.ndarray) -> np.ndarray:
    """Gentle safety net preserving warm reds/crimson/peach/rose outfits without spill."""
    out = rgba.copy()
    fg = out[:, :, 3] > 0
    rgb = out[:, :, :3].astype(np.float32)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    bad = fg & (
        ((r > 205.0) & (g < 64.0) & (b > 205.0))
        | (((0.5 * (r + b) - g) > 33.0) & ((b - g) > 22.0))
    )
    if np.any(bad):
        gv = rgb[bad, 1]
        is_warm = (rgb[bad, 0] - rgb[bad, 2]) > 35.0
        out[bad, 2] = np.clip(np.round(gv + 6.0), 0, 255).astype(np.uint8)
        out[bad, 0] = np.clip(
            np.round(np.where(is_warm, rgb[bad, 0], np.minimum(rgb[bad, 0], gv + 12.0))),
            0,
            255,
        ).astype(np.uint8)
    return out


# ---------------------------------------------------------------------------
# 3. Walk-cycle leg-region inter-frame pixel change detector (anti-zombie-hop)
# ---------------------------------------------------------------------------
def _cell_diff_pixels(a: np.ndarray, b: np.ndarray, rgb_thresh: int = 24) -> int:
    """Count pixels differing in alpha OR RGB L1 distance > rgb_thresh."""
    a_fg = a[:, :, 3] > 127
    b_fg = b[:, :, 3] > 127
    alpha_xor = a_fg != b_fg
    both_fg = a_fg & b_fg
    l1 = np.sum(
        np.abs(a[:, :, :3].astype(np.int16) - b[:, :, :3].astype(np.int16)),
        axis=2,
    )
    return int(np.sum(alpha_xor | (both_fg & (l1 > rgb_thresh))))


def _shift_patch(arr: np.ndarray, dy: int, dx: int) -> np.ndarray:
    h, w, c = arr.shape
    out = np.zeros((h, w, c), dtype=arr.dtype)
    sy0 = max(0, -dy)
    sy1 = min(h, h - dy)
    sx0 = max(0, -dx)
    sx1 = min(w, w - dx)
    dy0 = max(0, dy)
    dx0 = max(0, dx)
    if sy1 > sy0 and sx1 > sx0:
        out[dy0:dy0 + (sy1 - sy0), dx0:dx0 + (sx1 - sx0)] = arr[sy0:sy1, sx0:sx1]
    return out


def _min_shift_invariant_diff(a_leg: np.ndarray, b_leg: np.ndarray, max_dy: int = 4, max_dx: int = 2) -> tuple[int, int, int]:
    """
    Align b_leg onto a_leg across integer shifts (dy, dx) and return (min_diff, best_dy, best_dx).
    A zombie hop (pure whole-sprite vertical bounce) collapses near 0 at optimal dy.
    A genuine walk stride changes leg separation/silhouette and keeps a high min_diff!
    """
    best_diff = 10**9
    best_dy, best_dx = 0, 0
    for dy in range(-max_dy, max_dy + 1):
        for dx in range(-max_dx, max_dx + 1):
            shifted = _shift_patch(b_leg, dy, dx)
            d = _cell_diff_pixels(a_leg, shifted)
            if d < best_diff:
                best_diff = d
                best_dy, best_dx = dy, dx
    return best_diff, best_dy, best_dx


def analyze_walk_cycle_row(sheet_rgba: np.ndarray, row: int) -> dict:
    """Measure inter-frame leg-region stepping motion for one direction row."""
    y0, y1 = row * CELL_H, (row + 1) * CELL_H
    cells = [sheet_rgba[y0:y1, c * CELL_W:(c + 1) * CELL_W] for c in range(COLS)]

    # Dynamic leg band covering lower ~36% of character height (handles 68px elder .. 75px wanderer)
    y_mins, y_maxs = [], []
    for cell in cells:
        ys, _ = np.where(cell[:, :, 3] > 127)
        if len(ys) > 0:
            y_mins.append(int(ys.min()))
            y_maxs.append(int(ys.max()))
    top_y = min(y_mins) if y_mins else 18
    bot_y = max(y_maxs) if y_maxs else FOOT_Y
    body_h = bot_y - top_y + 1
    leg_y0 = max(top_y + 1, bot_y - int(round(body_h * 0.36)))
    leg_y1 = min(CELL_H, bot_y + 1)

    legs = [c[leg_y0:leg_y1, :] for c in cells]

    # Silhouette width & lower-leg horizontal spread across frames
    leg_widths = []
    leg_fg_counts = []
    for lg in legs:
        ys, xs = np.where(lg[:, :, 3] > 127)
        if len(xs) > 0:
            leg_widths.append(int(xs.max() - xs.min() + 1))
            leg_fg_counts.append(int(len(xs)))
        else:
            leg_widths.append(0)
            leg_fg_counts.append(0)

    consec_raw = []
    consec_shift_inv = []
    for c in range(COLS):
        nc = (c + 1) % COLS
        raw_d = _cell_diff_pixels(legs[c], legs[nc])
        inv_d, bdy, bdx = _min_shift_invariant_diff(legs[c], legs[nc])
        consec_raw.append(raw_d)
        consec_shift_inv.append(inv_d)

    all_pairs_inv = []
    all_pairs_raw = []
    for i in range(COLS):
        for j in range(i + 1, COLS):
            all_pairs_raw.append(_cell_diff_pixels(legs[i], legs[j]))
            inv_d, _, _ = _min_shift_invariant_diff(legs[i], legs[j])
            all_pairs_inv.append(inv_d)

    # Full-frame duplicate check
    full_consec = [_cell_diff_pixels(cells[c], cells[(c + 1) % COLS]) for c in range(COLS)]

    is_side = row in (1, 2)
    min_consec_raw = min(consec_raw)
    min_consec_inv = min(consec_shift_inv)
    max_pair_inv = max(all_pairs_inv)
    mean_pair_inv = round(float(np.mean(all_pairs_inv)), 1)
    min_pair_inv = min(all_pairs_inv)

    passed = (
        min_consec_raw >= MIN_CONSEC_LEG_DIFF_PX
        and min_consec_inv >= MIN_CONSEC_SHIFT_INV_DIFF_PX
        and max_pair_inv >= (MIN_SIDE_CYCLE_SHIFT_INV_DIFF_PX if is_side else MIN_CYCLE_SHIFT_INV_DIFF_PX)
        and mean_pair_inv >= MIN_ROW_MEAN_SHIFT_INV_DIFF_PX
        and min(full_consec) > 0
    )

    reasons = []
    if min_consec_raw < MIN_CONSEC_LEG_DIFF_PX:
        reasons.append(f"consec_raw_min={min_consec_raw}<{MIN_CONSEC_LEG_DIFF_PX}")
    if min_consec_inv < MIN_CONSEC_SHIFT_INV_DIFF_PX:
        reasons.append(f"consec_shift_inv_min={min_consec_inv}<{MIN_CONSEC_SHIFT_INV_DIFF_PX}(possible_zombie_hop)")
    need_max = MIN_SIDE_CYCLE_SHIFT_INV_DIFF_PX if is_side else MIN_CYCLE_SHIFT_INV_DIFF_PX
    if max_pair_inv < need_max:
        reasons.append(f"max_pair_shift_inv={max_pair_inv}<{need_max}")
    if mean_pair_inv < MIN_ROW_MEAN_SHIFT_INV_DIFF_PX:
        reasons.append(f"mean_pair_shift_inv={mean_pair_inv}<{MIN_ROW_MEAN_SHIFT_INV_DIFF_PX}")
    if min(full_consec) == 0:
        reasons.append("duplicate_consecutive_frame")

    return {
        "row": row,
        "dir": ROW_LABELS[row],
        "leg_band_y": [leg_y0, leg_y1 - 1],
        "leg_widths": leg_widths,
        "leg_width_spread": max(leg_widths) - min(leg_widths),
        "consec_raw_diff_px": consec_raw,
        "consec_shift_inv_diff_px": consec_shift_inv,
        "all_pair_raw_max": max(all_pairs_raw),
        "all_pair_shift_inv_min": min_pair_inv,
        "all_pair_shift_inv_max": max_pair_inv,
        "all_pair_shift_inv_mean": mean_pair_inv,
        "full_consec_diff_px": full_consec,
        "passed": passed,
        "reasons": reasons,
    }


def analyze_walk_cycle_sheet(sheet_rgba: np.ndarray) -> dict:
    rows = [analyze_walk_cycle_row(sheet_rgba, r) for r in range(ROWS)]
    all_ok = all(r["passed"] for r in rows)
    return {
        "all_rows_passed": all_ok,
        "min_consec_shift_inv_px": min(min(r["consec_shift_inv_diff_px"]) for r in rows),
        "min_cycle_max_shift_inv_px": min(r["all_pair_shift_inv_max"] for r in rows),
        "rows": rows,
    }


# ---------------------------------------------------------------------------
# 4. Core processing for one citizen/vendor 4x4 walk sheet
# ---------------------------------------------------------------------------
def build_single_sheet_palette(sheet_rgba: np.ndarray, max_colors: int = PALETTE_SIZE) -> np.ndarray:
    pal = pns.build_npc_palette(sheet_rgba, max_colors=max_colors)
    return pal


def process_one_citizen(spec: dict, raw_dir: Path, strict_walk: bool = True) -> dict:
    cid = spec["id"]
    raw_path = find_raw_file(raw_dir, spec["raw_stem"])
    print(f"\n=== Processing {spec['name']} ({cid}) ===")
    print(f"  raw: {raw_path.name}")

    # Step 1: Valley 4x4 segmentation + crimson-safe cleaning + uniform scale locked to Front Col 0
    raw_rgb = np.array(Image.open(raw_path).convert("RGB"))
    fg_full = pbs.extract_fg_mask_crimson_safe(raw_rgb)
    step = pns.refine_native_pitch(raw_rgb, fg_full, spec["default_pitch"])
    boxes = pns.segment_cells_valley(fg_full)

    cleaned_cells: dict[tuple[int, int], np.ndarray] = {}
    for r in range(ROWS):
        for c in range(COLS):
            by0, by1, bx0, bx1 = boxes[r][c]
            crgb = raw_rgb[by0:by1, bx0:bx1]
            cfg = fg_full[by0:by1, bx0:bx1]
            cleaned = pbs.clean_cell_edges_crimson_safe(crgb, cfg)
            ys, xs = np.where(cleaned[:, :, 3] > 0)
            assert len(ys) > 0, f"{cid} r{r}c{c}: empty cell after cleaning"
            cleaned_cells[(r, c)] = cleaned[ys.min():ys.max() + 1, xs.min():xs.max() + 1]

    front_col0_hi = cleaned_cells[(0, 0)]
    ref_h = float(front_col0_hi.shape[0])
    scale = float(spec["target_h"]) / ref_h

    def assemble_at_scale(sc: float) -> tuple[np.ndarray, list[dict]]:
        sh = np.zeros((SHEET_H, SHEET_W, 4), dtype=np.uint8)
        ms = []
        col_orders = spec.get("row_col_order", {})
        for r in range(ROWS):
            is_side = r in (1, 2)
            order = col_orders.get(r, [0, 1, 2, 3])
            for dst_c, src_c in enumerate(order):
                resamp = pns.downsample_area_crisp(cleaned_cells[(r, src_c)], sc)
                cell, meta = pbs.place_in_cell_bandit(resamp, CELL_W, is_side=is_side)
                sh[r * CELL_H:(r + 1) * CELL_H, dst_c * CELL_W:(dst_c + 1) * CELL_W] = cell
                meta["row"] = r
                meta["col"] = dst_c
                meta["src_col"] = src_c
                meta["dir"] = ROW_LABELS[r]
                ms.append(meta)
        return sh, ms

    sheet, metas = assemble_at_scale(scale)

    # Auto shrink slightly if any wide stride / basket / bundle frame touches cell edge
    attempts = 0
    while (
        any(m["clipped"] or m["margin_top"] < 1 or m["margin_left"] < 0 or m["margin_right"] < 0 for m in metas)
        and attempts < 6
    ):
        scale *= 0.94
        sheet, metas = assemble_at_scale(scale)
        attempts += 1

    # Step 2: Unified low-saturation guofeng quantization (<= 46 colors, hard <= 48, sat <= 0.60)
    pal = build_single_sheet_palette(sheet, PALETTE_SIZE)
    sheet_q = scrub_residual_magenta_gentle(pns.quantize_sheet(sheet, pal))
    pal = build_single_sheet_palette(sheet_q, PALETTE_SIZE)
    sheet_q = pns.quantize_sheet(sheet_q, pal)
    sheet_q[sheet_q[:, :, 3] == 0, :3] = 0

    # Step 3: Dedicated RGBA OpenGL tangent-space normal map (+X right, +Y up, +Z out)
    normal_rgba = pbs.generate_tangent_normal_sheet_rgba(sheet_q, cell_w=CELL_W)

    # Step 4: 64x64 antique-framed dialogue portrait
    dlg_src = front_col0_hi.copy()
    fg_d = dlg_src[:, :, 3] > 0
    if np.any(fg_d):
        dlg_src[fg_d, :3] = pns.nearest_palette_redmean(dlg_src[fg_d, :3].astype(np.float32), pal)
    portrait_64 = scrub_residual_magenta_gentle(pns.build_portrait_64(dlg_src, pal))

    # Step 5: Hard QA invariants
    assert sheet_q.shape == (SHEET_H, SHEET_W, 4), f"{cid}: bad sheet shape {sheet_q.shape}"
    assert normal_rgba.shape == (SHEET_H, SHEET_W, 4), f"{cid}: bad normal shape {normal_rgba.shape}"
    assert portrait_64.shape == (64, 64, 4), f"{cid}: bad portrait shape {portrait_64.shape}"

    alpha = sheet_q[:, :, 3]
    assert set(np.unique(alpha).tolist()) == {0, 255}, f"{cid}: non-binary alpha"
    assert np.all(sheet_q[alpha == 0, :3] == 0), f"{cid}: non-zero RGB on transparent pixel"

    sheet_mag = compute_strict_magenta_count(sheet_q)
    port_mag = compute_strict_magenta_count(portrait_64)
    assert sheet_mag == 0, f"{cid}: {sheet_mag} strict magenta pixels remain in sheet!"
    assert port_mag == 0, f"{cid}: {port_mag} strict magenta pixels remain in portrait!"

    # Normal alignment & unit length checks
    assert np.all(normal_rgba[alpha == 0] == np.array([128, 128, 255, 0], dtype=np.uint8)), f"{cid}: normal bg mismatch!"
    assert np.all(normal_rgba[alpha == 255, 3] == 255), f"{cid}: normal fg alpha mismatch!"
    assert np.all(normal_rgba[alpha == 255, 2] >= 128), f"{cid}: normal Z < 0!"
    n_fg = (normal_rgba[alpha == 255, :3].astype(np.float32) / 255.0) * 2.0 - 1.0
    n_lens = np.linalg.norm(n_fg, axis=1)
    assert np.all((n_lens >= 0.88) & (n_lens <= 1.14)), f"{cid}: normal len out of range {n_lens.min():.3f}..{n_lens.max():.3f}"

    # Per-frame foot_y == 92 & zero clipping
    for m in metas:
        assert not m["clipped"], f"{cid} r{m['row']}c{m['col']}: CLIPPED!"
        assert m["y_min"] >= 1 and m["x_min"] >= 0 and m["x_max"] < CELL_W, f"{cid} r{m['row']}c{m['col']}: border clip!"
        assert m["y_max"] == FOOT_Y, f"{cid} r{m['row']}c{m['col']}: foot_y={m['y_max']} != {FOOT_Y}"

    sat = pns.compute_sat_stats(sheet_q)
    assert sat["max"] <= 0.62, f"{cid}: max sat {sat['max']:.3f} > 0.62!"

    uniq_cols = int(len(np.unique(sheet_q[alpha == 255, :3], axis=0)))
    assert uniq_cols <= MAX_COLORS_HARD, f"{cid}: used_colors={uniq_cols} > {MAX_COLORS_HARD}"

    # Step 6: Walk-cycle leg-region pixel change QA (anti-static / anti-zombie-hop)
    walk_qa = analyze_walk_cycle_sheet(sheet_q)
    if strict_walk and not walk_qa["all_rows_passed"]:
        bad_rows = [f"{r['dir']}:{r['reasons']}" for r in walk_qa["rows"] if not r["passed"]]
        raise AssertionError(f"{cid}: walk-cycle QA FAILED -> {bad_rows}")

    # Step 7: Save archive + Godot textures + .png.import
    sheet_fn = f"{cid}_sheet.png"
    norm_fn = f"{cid}_normal.png"
    port_fn = f"portrait_{cid}.png"
    for out_dir in (EXPORT_DIR, TEX_DIR):
        out_dir.mkdir(parents=True, exist_ok=True)
        Image.fromarray(sheet_q, "RGBA").save(out_dir / sheet_fn, optimize=True)
        Image.fromarray(normal_rgba, "RGBA").save(out_dir / norm_fn, optimize=True)
        Image.fromarray(portrait_64, "RGBA").save(out_dir / port_fn, optimize=True)

    write_import_file(sheet_fn, is_normal=False)
    write_import_file(norm_fn, is_normal=True)
    write_import_file(port_fn, is_normal=False)

    hs = [m["h"] for m in metas]
    ws = [m["w"] for m in metas]
    qa = {
        "id": cid,
        "name": spec["name"],
        "category": spec["category"],
        "size": [SHEET_W, SHEET_H],
        "cell_size": [CELL_W, CELL_H],
        "grid": [COLS, ROWS],
        "native_step": step,
        "uniform_scale": round(scale, 4),
        "target_h": spec["target_h"],
        "height_px_front_c0": metas[0]["h"],
        "height_range": [min(hs), max(hs)],
        "width_range": [min(ws), max(ws)],
        "min_margins_lrt": [
            min(m["margin_left"] for m in metas),
            min(m["margin_right"] for m in metas),
            min(m["margin_top"] for m in metas),
        ],
        "used_colors": uniq_cols,
        "palette_cap": MAX_COLORS_HARD,
        "sat": sat,
        "strict_magenta_sheet": sheet_mag,
        "strict_magenta_portrait": port_mag,
        "foot_y_all_92": True,
        "zero_clipping": True,
        "normal_aligned_and_unit": True,
        "normal_len_range": [round(float(n_lens.min()), 3), round(float(n_lens.max()), 3)],
        "walk_qa": walk_qa,
    }
    print(
        f"  [OK] h={qa['height_px_front_c0']}px ({min(hs)}..{max(hs)}) cols={uniq_cols} "
        f"sat={sat['mean']:.3f}/{sat['max']:.3f} mag=0 clip=0 foot=92 "
        f"walk_ok={walk_qa['all_rows_passed']} minShiftInv={walk_qa['min_consec_shift_inv_px']}px "
        f"maxCycleInv={walk_qa['min_cycle_max_shift_inv_px']}px"
    )
    return {
        "spec": spec,
        "qa": qa,
        "sheet": sheet_q,
        "normal": normal_rgba,
        "portrait": portrait_64,
    }


# ---------------------------------------------------------------------------
# 5. QA Roster Board (with 4-frame stride strips + leg-diff readouts)
# ---------------------------------------------------------------------------
def build_roster_board(results: list[dict]) -> None:
    PREVIEW_JPG.parent.mkdir(parents=True, exist_ok=True)
    tile_w, tile_h = 620, 412
    pad = 12
    header_h = 56
    cols_g = 2
    rows_g = int(np.ceil(len(results) / cols_g))
    board_w = cols_g * tile_w + (cols_g + 1) * pad
    board_h = header_h + rows_g * tile_h + (rows_g + 1) * pad

    board = Image.new("RGB", (board_w, board_h), (24, 28, 34))
    dr = ImageDraw.Draw(board)
    f_title = pns.load_font(21)
    f_sub = pns.load_font(14)
    f_sm = pns.load_font(11)

    dr.text(
        (pad, 14),
        "Task #45 Luoyang Citizens & East Market Vendors — 10 Independent 4x4 Walk Sprites QA Board",
        fill=(238, 224, 194),
        font=f_title,
    )
    dr.text(
        (pad, 36),
        "Invariants: 256x384 (64x96/cell) | 0 Magenta | 0 Clip | foot_y=92 | sat<=0.62 | pal<=48 | Shift-Invariant Leg Stride Check",
        fill=(170, 186, 196),
        font=f_sm,
    )

    for idx, item in enumerate(results):
        spec = item["spec"]
        qa = item["qa"]
        sheet = item["sheet"]
        normal = item["normal"]
        portrait = item["portrait"]
        gr, gc = divmod(idx, cols_g)
        tx = pad + gc * (tile_w + pad)
        ty = header_h + pad + gr * (tile_h + pad)
        dr.rounded_rectangle([tx, ty, tx + tile_w, ty + tile_h], radius=8, fill=(36, 42, 50), outline=(86, 96, 108))

        tag = "WALKER" if spec["category"] == "walker" else "VENDOR"
        w_ok = "PASS" if qa["walk_qa"]["all_rows_passed"] else "WARN"
        dr.text((tx + 10, ty + 8), f"[{tag}] {spec['name']} ({spec['id']})", fill=(242, 232, 206), font=f_sub)
        dr.text(
            (tx + 10, ty + 28),
            f"h={qa['height_range'][0]}-{qa['height_range'][1]}px  cols={qa['used_colors']}  satMax={qa['sat']['max']:.2f}  "
            f"mag=0  foot=92  walk={w_ok}  minInv={qa['walk_qa']['min_consec_shift_inv_px']}px",
            fill=(166, 220, 184) if w_ok == "PASS" else (246, 182, 118),
            font=f_sm,
        )

        # Left: 4x4 Albedo sheet at 0.85x (218x326) -> use exact 256x384? 224x336 fits cleanly!
        sh_w, sh_h = 224, 336
        chk = pns.make_checker(sh_w, sh_h, sq=7)
        sh_im = Image.fromarray(sheet, "RGBA").resize((sh_w, sh_h), Image.Resampling.NEAREST)
        chk.alpha_composite(sh_im)
        board.paste(chk.convert("RGB"), (tx + 10, ty + 52))

        # Middle top: OpenGL normal (144x216)
        nm_w, nm_h = 144, 216
        nm_chk = pns.make_checker(nm_w, nm_h, sq=6)
        nm_rgb = Image.fromarray(normal[:, :, :3], "RGB").resize((nm_w, nm_h), Image.Resampling.NEAREST)
        board.paste(nm_rgb, (tx + 244, ty + 52))
        dr.text((tx + 244, ty + 271), "OpenGL Normal (RGBA)", fill=(162, 178, 216), font=f_sm)

        # Right top: 64x64 Portrait zoomed 2x (128x128) + relit Front Col 0
        pt_im = Image.fromarray(portrait, "RGBA").resize((128, 128), Image.Resampling.NEAREST)
        board.paste(pt_im.convert("RGB"), (tx + 402, ty + 52))
        dr.text((tx + 402, ty + 184), "Portrait 64x64 (2x)", fill=(216, 196, 150), font=f_sm)

        # Relit preview (right bottom)
        fc0 = sheet[:CELL_H, :CELL_W]
        nc0 = normal[:CELL_H, :CELL_W, :3]
        rl0 = pns.relight_cell(fc0, nc0)
        fc1 = sheet[CELL_H:2 * CELL_H, 2 * CELL_W:3 * CELL_W]
        nc1 = normal[CELL_H:2 * CELL_H, 2 * CELL_W:3 * CELL_W, :3]
        rl1 = pns.relight_cell(fc1, nc1)
        bg_rl = pns.make_checker(196, 114, sq=6)
        bg_rl.alpha_composite(Image.fromarray(rl0, "RGBA").resize((64, 96), Image.Resampling.NEAREST), (14, 9))
        bg_rl.alpha_composite(Image.fromarray(rl1, "RGBA").resize((64, 96), Image.Resampling.NEAREST), (104, 9))
        board.paste(bg_rl.convert("RGB"), (tx + 402, ty + 206))
        dr.text((tx + 402, ty + 324), "Relit Front c0 | Left c2", fill=(218, 200, 162), font=f_sm)

        # Bottom middle: compact per-row shift-inv leg diff metrics (strictly inside middle column)
        y_m = ty + 292
        for rq in qa["walk_qa"]["rows"]:
            col_txt = (162, 224, 178) if rq["passed"] else (248, 148, 122)
            c_min = min(rq["consec_shift_inv_diff_px"])
            dr.text(
                (tx + 244, y_m),
                f"{rq['dir']:5s}: min={c_min:3d} max={rq['all_pair_shift_inv_max']:3d}",
                fill=col_txt,
                font=f_sm,
            )
            y_m += 16
        lrt = qa["min_margins_lrt"]
        dr.text((tx + 244, ty + 368), f"L/R/T={lrt} step={qa['native_step']}", fill=(166, 176, 188), font=f_sm)
        dr.text((tx + 402, ty + 368), f"sc={qa['uniform_scale']:.3f} w={qa['width_range']}", fill=(166, 176, 188), font=f_sm)

    for q in (84, 78, 72, 66, 60):
        board.save(PREVIEW_JPG, "JPEG", quality=q, optimize=True)
        if PREVIEW_JPG.stat().st_size <= 900 * 1024:
            break
    print(f"Saved preview board: {PREVIEW_JPG} ({PREVIEW_JPG.stat().st_size // 1024} KB)")


# ---------------------------------------------------------------------------
# 6. Backward-compatible catalog update (preserves existing 9 named NPCs!)
# ---------------------------------------------------------------------------
def update_catalog(results: list[dict]) -> None:
    if not CATALOG_JSON.exists():
        raise FileNotFoundError(f"Missing catalog JSON: {CATALOG_JSON}")
    catalog = json.loads(CATALOG_JSON.read_text(encoding="utf-8"))
    assert "npcs" in catalog and len(catalog["npcs"]) == 9, "Existing catalog must retain all 9 named NPCs!"

    existing_by_id = {c["id"]: c for c in catalog.get("citizens", [])}
    for item in results:
        spec = item["spec"]
        qa = item["qa"]
        existing_by_id[spec["id"]] = {
            "id": spec["id"],
            "name": spec["name"],
            "title": spec["title"],
            "category": spec["category"],
            "faction": spec["faction"],
            "faction_label": spec["faction_label"],
            "region_hint": spec["region_hint"],
            "sheet": f"{spec['id']}_sheet.png",
            "normal": f"{spec['id']}_normal.png",
            "portrait": f"portrait_{spec['id']}.png",
            "sheet_size": [SHEET_W, SHEET_H],
            "cell_size": [CELL_W, CELL_H],
            "grid": [COLS, ROWS],
            "row_order": ROW_LABELS,
            "anim_type": "walk",
            "walk_cols": [0, 1, 2, 3],
            "idle_col": 0,
            "height_px": qa["height_px_front_c0"],
            "foot_y": FOOT_Y,
            "pixel_size_m": 0.0175,
            "walk_qa_min_shift_inv_px": qa["walk_qa"]["min_consec_shift_inv_px"],
            "walk_qa_max_cycle_shift_inv_px": qa["walk_qa"]["min_cycle_max_shift_inv_px"],
        }

    # Keep canonical order matching CITIZEN_SPECS
    ordered = [existing_by_id[cid] for cid in EXPECTED_CITIZEN_IDS if cid in existing_by_id]
    catalog["citizens"] = ordered
    CATALOG_JSON.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Updated catalog {CATALOG_JSON} (npcs={len(catalog['npcs'])}, citizens={len(ordered)})")


# ---------------------------------------------------------------------------
# 7. Self-test for QA & anti-zombie-hop detector (no files written)
# ---------------------------------------------------------------------------
def run_selftest() -> None:
    print("Running process_citizen_sprites.py selftest...")
    # A) Synthetic real stride: legs swing cleanly left/right across cols 0..3
    walk_sheet = np.zeros((SHEET_H, SHEET_W, 4), dtype=np.uint8)
    for r in range(ROWS):
        y0 = r * CELL_H
        for c in range(COLS):
            x0 = c * CELL_W
            # Head + torso
            walk_sheet[y0 + 22:y0 + 36, x0 + 26:x0 + 38] = [212, 178, 148, 255]
            walk_sheet[y0 + 36:y0 + 68, x0 + 22:x0 + 42] = [88, 108, 128, 255]
            # Alternating leg stride offsets
            strides = [(-6, 6), (0, 0), (6, -6), (0, 0)]
            l_off, r_off = strides[c]
            # Left leg (grounded or mid-pass)
            lx = 27 + l_off
            walk_sheet[y0 + 68:y0 + FOOT_Y + 1, x0 + lx:x0 + lx + 5] = [56, 52, 48, 255]
            # Right leg
            rx = 33 + r_off
            walk_sheet[y0 + 68:y0 + FOOT_Y + 1, x0 + rx:x0 + rx + 5] = [72, 66, 60, 255]
            # Extra foot lift cue on passing frames so 0->1 != 2->3
            if c == 1:
                walk_sheet[y0 + 68:y0 + 82, x0 + 36:x0 + 41] = [132, 92, 62, 255]
            elif c == 3:
                walk_sheet[y0 + 68:y0 + 82, x0 + 23:x0 + 28] = [132, 92, 62, 255]

    walk_res = analyze_walk_cycle_sheet(walk_sheet)
    assert walk_res["all_rows_passed"], f"Expected synthetic real walk to PASS, got: {walk_res}"
    print(f"  [PASS] real walk detected: min_consec_inv={walk_res['min_consec_shift_inv_px']}px, min_cycle_max={walk_res['min_cycle_max_shift_inv_px']}px")

    # B) Synthetic zombie hop: identical legs, whole sprite merely bobs vertically
    hop_sheet = np.zeros((SHEET_H, SHEET_W, 4), dtype=np.uint8)
    bobs = [0, -2, 0, -2]
    for r in range(ROWS):
        y0 = r * CELL_H
        for c in range(COLS):
            x0 = c * CELL_W
            by = bobs[c]
            hop_sheet[y0 + 22 + by:y0 + 36 + by, x0 + 26:x0 + 38] = [212, 178, 148, 255]
            hop_sheet[y0 + 36 + by:y0 + 68 + by, x0 + 22:x0 + 42] = [88, 108, 128, 255]
            hop_sheet[y0 + 68 + by:y0 + FOOT_Y + 1 + by, x0 + 26:x0 + 31] = [56, 52, 48, 255]
            hop_sheet[y0 + 68 + by:y0 + FOOT_Y + 1 + by, x0 + 33:x0 + 38] = [72, 66, 60, 255]

    hop_res = analyze_walk_cycle_sheet(hop_sheet)
    assert not hop_res["all_rows_passed"], f"Expected zombie hop to FAIL, got: {hop_res}"
    print(f"  [PASS] zombie hop REJECTED: min_consec_inv={hop_res['min_consec_shift_inv_px']}px")

    # C) Verify normal map generation invariants on synthetic walk
    norm = pbs.generate_tangent_normal_sheet_rgba(walk_sheet, cell_w=CELL_W)
    a = walk_sheet[:, :, 3]
    assert np.all(norm[a == 0] == np.array([128, 128, 255, 0], dtype=np.uint8))
    assert np.all(norm[a == 255, 3] == 255)
    assert np.all(norm[a == 255, 2] >= 128)
    assert compute_strict_magenta_count(walk_sheet) == 0
    print(f"  [PASS] normal alignment & magenta check OK ({len(CITIZEN_SPECS)} citizen specs registered)")
    print("[SELFTEST_PASS] process_citizen_sprites.py ready for raw sprites!")


def main() -> None:
    parser = argparse.ArgumentParser(description="Task #45 Luoyang citizens & vendors 4x4 walk sprite pipeline")
    parser.add_argument("--raw-dir", type=Path, default=RAW_DIR, help="Directory holding raw #FF00FF sheets")
    parser.add_argument("--only", type=str, default="", help="Comma-separated subset of citizen IDs to process")
    parser.add_argument("--skip-missing", action="store_true", help="Skip specs whose raw file is not yet present")
    parser.add_argument("--allow-walk-warn", action="store_true", help="Report walk-cycle failures as warnings instead of aborting")
    parser.add_argument("--update-catalog", action="store_true", help="Append/update citizens[] in npc_sprite_catalog.json")
    parser.add_argument("--no-board", action="store_true", help="Skip generating preview JPEG board")
    parser.add_argument("--selftest", action="store_true", help="Run in-memory QA & anti-zombie-hop selftest")
    args = parser.parse_args()

    if args.selftest:
        run_selftest()
        return

    only_set = {s.strip() for s in args.only.split(",") if s.strip()} if args.only else set()
    specs = [s for s in CITIZEN_SPECS if not only_set or s["id"] in only_set]
    if only_set:
        unknown = only_set - set(EXPECTED_CITIZEN_IDS)
        if unknown:
            raise ValueError(f"Unknown citizen IDs in --only: {sorted(unknown)}")

    results = []
    qa_summary = {}
    if QA_JSON.exists():
        try:
            qa_summary = json.loads(QA_JSON.read_text(encoding="utf-8"))
        except Exception:
            qa_summary = {}

    for spec in specs:
        try:
            _ = find_raw_file(args.raw_dir, spec["raw_stem"])
        except FileNotFoundError:
            if args.skip_missing:
                print(f"[SKIP] Missing raw for {spec['id']}")
                continue
            raise
        item = process_one_citizen(spec, args.raw_dir, strict_walk=not args.allow_walk_warn)
        results.append(item)
        qa_summary[spec["id"]] = item["qa"]

    if not results:
        print("No citizens processed.")
        return

    WORK_DIR.mkdir(parents=True, exist_ok=True)
    QA_JSON.write_text(json.dumps(qa_summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"\nWrote QA report: {QA_JSON}")

    if not args.no_board:
        build_roster_board(results)

    if args.update_catalog:
        update_catalog(results)

    print(f"\nAll {len(results)} citizen sprite(s) processed successfully!")


if __name__ == "__main__":
    main()
