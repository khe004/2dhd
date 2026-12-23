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

# Stance & alternation gait QA thresholds (PR #36 review gates)
COL0_GROUND_MIN_Y = FOOT_Y           # both feet on front/back Col 0 must reach foot_y == 92
COL0_GROUND_BAND_Y = FOOT_Y - 1      # grounded sole contact band y in [91, 92]
COL0_MIN_FOOT_GROUND_COLS = 3        # each foot must have >= 3 columns grounded at y >= 91
COL2_MAX_FOOT_DIFF_PX = 1            # Col 2 (passing/stand) must not lift one foot >= 2px (anti-limp)
COL13_MIN_ASYM_SCORE = 3.0           # combined |d_y|*2 + |g_diff| lift asymmetry floor on Col 1 & 3
SIDE_COL0_MAX_STANCE_W = 25          # side-view Col 0 feet stance (cane excluded)
SIDE_COL0_STRIDE_MARGIN_PX = 5       # side Col 0 must be >=5px narrower than stride Col 1 & 3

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
        # Align side rows so Col 0 = standing/passing frame matching the other characters;
        # Front Col 2 = copy of Col 0 (clean stand->L->stand->R);
        # Back raw Col 1 is both-feet grounded standing, Col 3=L-up, Col 2=R-up -> [1, 3, 1, 2].
        "row_col_order": {0: [0, 1, 0, 3], 1: [2, 3, 0, 1], 2: [2, 3, 0, 1], 3: [1, 3, 1, 2]},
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
        # Raw side rows are [step, stand, step, stand] -> rotate so Col 0 = standing;
        # Front [0,1,0,2] & Back [0,1,0,3] pair with synthesized double-foot stand in Col 0/2.
        "row_col_order": {0: [0, 1, 0, 2], 1: [1, 2, 3, 0], 2: [1, 2, 3, 0], 3: [0, 1, 0, 3]},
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
        # Front raw c2 & c3 both lifted right foot -> copy c0 stand into c2 for even L/R cycle
        "row_col_order": {0: [0, 1, 0, 3]},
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
        # Front raw c2 & c3 both lifted right foot -> copy c0 stand into c2 for even L/R cycle
        "row_col_order": {0: [0, 1, 0, 3]},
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
        # Front raw c2 & c3 both lifted right foot -> copy c0 stand into c2 for even L/R cycle
        "row_col_order": {0: [0, 1, 0, 3]},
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
        # Front raw c2 & c3 both lifted right foot -> copy c0 stand into c2 for even L/R cycle
        "row_col_order": {0: [0, 1, 0, 3]},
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
        # Front raw c2 & c3 both lifted right foot -> copy c0 stand into c2 for even L/R cycle
        "row_col_order": {0: [0, 1, 0, 3]},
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
        # Copy flat double-foot stand c0 into c2 for crisp even stand->L->stand->R front cycle
        "row_col_order": {0: [0, 1, 0, 3]},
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


def _detect_torso_center_x(cell: np.ndarray) -> float:
    """Estimate torso horizontal center ignoring side-held canes/baskets."""
    a = cell[:, :, 3] > 127
    ys, xs = np.where(a[45:72, :])
    if len(xs) == 0:
        return 31.5
    med = float(np.median(xs))
    core_xs = xs[np.abs(xs - med) <= 10]
    return float(np.median(core_xs)) if len(core_xs) > 0 else med


def _extract_foot_columns(cell: np.ndarray, cx: float) -> tuple[dict[int, int], dict[int, int]]:
    """
    Extract lowest opaque y per column for left & right feet in y=[76..95],
    filtering out thin isolated props (e.g. elder_man's cane separated by >= 2px gap).
    """
    a = cell[:, :, 3] > 127
    cand_xs: list[int] = []
    low_y_map: dict[int, int] = {}
    for x in range(max(0, int(cx - 13)), min(CELL_W, int(cx + 14))):
        col = np.where(a[76:CELL_H, x])[0]
        if len(col) > 0:
            low_y_map[x] = int(76 + col.max())
            cand_xs.append(x)

    if not cand_xs:
        return {}, {}

    # Split into contiguous horizontal runs; reject thin (<=4px) detached sticks extending far up
    runs: list[list[int]] = []
    cur = [cand_xs[0]]
    for x in cand_xs[1:]:
        if x == cur[-1] + 1:
            cur.append(x)
        else:
            runs.append(cur)
            cur = [x]
    runs.append(cur)

    kept_xs: set[int] = set()
    for run in runs:
        is_thin_stick = (
            len(run) <= 4
            and abs(float(np.mean(run)) - cx) >= 6.0
            and any(int(np.sum(a[58:78, x])) >= 6 for x in run)
        )
        if not is_thin_stick:
            kept_xs.update(run)

    # Split strictly around body center cx (integer boundary)
    split_x = int(round(cx))
    left_map = {x: low_y_map[x] for x in sorted(kept_xs) if x < split_x}
    right_map = {x: low_y_map[x] for x in sorted(kept_xs) if x >= split_x}
    return left_map, right_map


def measure_cell_feet(cell: np.ndarray) -> dict:
    """Measure left/right foot lowest Y, grounded contact width, and lift asymmetry."""
    cx = _detect_torso_center_x(cell)
    left_map, right_map = _extract_foot_columns(cell, cx)
    a = cell[:, :, 3] > 127

    def summarize(col_map: dict[int, int]) -> tuple[int, int, int, int]:
        if not col_map:
            return -1, 0, 0, 0
        max_y = max(col_map.values())
        g_cols = sum(1 for y in col_map.values() if y >= COL0_GROUND_BAND_Y)
        y92_cols = sum(1 for y in col_map.values() if y >= FOOT_Y)
        g_px = sum(int(np.sum(a[COL0_GROUND_BAND_Y:FOOT_Y + 1, x])) for x in col_map)
        return max_y, g_cols, y92_cols, g_px

    ly_max, l_gcols, l_y92, l_gpx = summarize(left_map)
    ry_max, r_gcols, r_y92, r_gpx = summarize(right_map)
    d_y = ly_max - ry_max        # >0: left lower / right lifted; <0: right lower / left lifted
    g_diff = l_gpx - r_gpx       # >0: left more grounded / right lifted; <0: right more grounded / left lifted
    # Combined lift asymmetry sign/score (positive => RIGHT foot lifted; negative => LEFT foot lifted)
    asym_score = float(d_y * 2 + g_diff)

    # Side-view bottom stance width (y in [88..92]), excluding detached thin canes (<=2px wide)
    a_foot = a[88:FOOT_Y + 1, :]
    col_any = np.any(a_foot, axis=0)
    f_xs = np.where(col_any)[0]
    runs_s: list[list[int]] = []
    for x in f_xs.tolist():
        if not runs_s or x != runs_s[-1][-1] + 1:
            runs_s.append([x])
        else:
            runs_s[-1].append(x)
    foot_xs: list[int] = []
    for run in runs_s:
        is_cane = (
            len(run) <= 4
            and abs(float(np.mean(run)) - cx) >= 6.0
            and any(int(np.sum(a[58:78, x])) >= 6 for x in run)
        )
        if not is_cane:
            foot_xs.extend(run)
    stance_w = int(max(foot_xs) - min(foot_xs) + 1) if foot_xs else 0

    return {
        "cx": round(cx, 1),
        "ly_max": ly_max,
        "ry_max": ry_max,
        "l_gcols": l_gcols,
        "r_gcols": r_gcols,
        "l_y92": l_y92,
        "r_y92": r_y92,
        "l_gpx": l_gpx,
        "r_gpx": r_gpx,
        "d_y": d_y,
        "g_diff": g_diff,
        "asym_score": round(asym_score, 1),
        "stance_w": stance_w,
    }


def analyze_gait_stance_and_alternation(sheet_rgba: np.ndarray) -> dict:
    """
    PR #36 review gates:
      (a) Col 0 double-foot grounding: Front & Back Col 0 must have both feet planted at foot_y=92
          with >= COL0_MIN_FOOT_GROUND_COLS grounded columns each; Side Col 0 stance must be compact.
      (b) Alternating walk stride: Front & Back Col 1 and Col 3 must lift OPPOSITE feet (opposite
          asymmetry sign & strong lift magnitude), and Col 2 must NOT repeat a lifted foot from 1/3.
    """
    col0_issues: list[str] = []
    alt_issues: list[str] = []
    per_row: list[dict] = []

    for r in range(ROWS):
        y0, y1 = r * CELL_H, (r + 1) * CELL_H
        metrics = [measure_cell_feet(sheet_rgba[y0:y1, c * CELL_W:(c + 1) * CELL_W]) for c in range(COLS)]
        m0, m1, m2, m3 = metrics
        rname = ROW_LABELS[r]

        if r in (0, 3):
            # (a) Col 0 both feet grounded
            if not (
                m0["ly_max"] == COL0_GROUND_MIN_Y
                and m0["ry_max"] == COL0_GROUND_MIN_Y
                and m0["l_gcols"] >= COL0_MIN_FOOT_GROUND_COLS
                and m0["r_gcols"] >= COL0_MIN_FOOT_GROUND_COLS
            ):
                col0_issues.append(
                    f"{rname}_c0(L={m0['ly_max']}/{m0['l_gcols']}c,R={m0['ry_max']}/{m0['r_gcols']}c)"
                )

            # (b1) Col 1 and Col 3 lift opposite feet
            a1, a3 = m1["asym_score"], m3["asym_score"]
            if abs(a1) < COL13_MIN_ASYM_SCORE or abs(a3) < COL13_MIN_ASYM_SCORE or (a1 * a3) >= 0:
                alt_issues.append(
                    f"{rname}_c1c3_not_opposite(c1={a1:+.1f}[dy={m1['d_y']:+d},gd={m1['g_diff']:+d}],"
                    f"c3={a3:+.1f}[dy={m3['d_y']:+d},gd={m3['g_diff']:+d}])"
                )

            # (b2) Col 2 must stay grounded/passing (no duplicate same-foot limp like stand-L-R-R)
            if (
                m2["ly_max"] < COL0_GROUND_BAND_Y
                or m2["ry_max"] < COL0_GROUND_BAND_Y
                or abs(m2["d_y"]) > COL2_MAX_FOOT_DIFF_PX
                or m2["l_gcols"] < COL0_MIN_FOOT_GROUND_COLS
                or m2["r_gcols"] < COL0_MIN_FOOT_GROUND_COLS
            ):
                alt_issues.append(
                    f"{rname}_c2_not_grounded(L={m2['ly_max']}/{m2['l_gcols']}c,R={m2['ry_max']}/{m2['r_gcols']}c)"
                )
        else:
            # Side Col 0 must be grounded at FOOT_Y and clearly narrower than stride Col 1 & 3
            stride_min = min(m1["stance_w"], m3["stance_w"])
            if (
                max(m0["ly_max"], m0["ry_max"]) != FOOT_Y
                or m0["stance_w"] > SIDE_COL0_MAX_STANCE_W
                or m0["stance_w"] > stride_min - SIDE_COL0_STRIDE_MARGIN_PX
            ):
                col0_issues.append(
                    f"{rname}_c0_side_stance(w={m0['stance_w']},stride_min={stride_min},y={max(m0['ly_max'], m0['ry_max'])})"
                )

        per_row.append({
            "row": r,
            "dir": rname,
            "cols": metrics,
        })

    return {
        "col0_grounded_ok": len(col0_issues) == 0,
        "alternating_feet_ok": len(alt_issues) == 0,
        "col0_issues": col0_issues,
        "alt_issues": alt_issues,
        "rows": per_row,
    }


def analyze_walk_cycle_sheet(sheet_rgba: np.ndarray) -> dict:
    rows = [analyze_walk_cycle_row(sheet_rgba, r) for r in range(ROWS)]
    gait = analyze_gait_stance_and_alternation(sheet_rgba)
    all_ok = all(r["passed"] for r in rows) and gait["col0_grounded_ok"] and gait["alternating_feet_ok"]
    return {
        "all_rows_passed": all_ok,
        "col0_grounded_ok": gait["col0_grounded_ok"],
        "alternating_feet_ok": gait["alternating_feet_ok"],
        "col0_issues": gait["col0_issues"],
        "alt_issues": gait["alt_issues"],
        "min_consec_shift_inv_px": min(min(r["consec_shift_inv_diff_px"]) for r in rows),
        "min_cycle_max_shift_inv_px": min(r["all_pair_shift_inv_max"] for r in rows),
        "rows": rows,
        "gait": gait,
    }


# ---------------------------------------------------------------------------
# 3b. Deterministic pixel-level fixes for #45 PR #36 review findings
# ---------------------------------------------------------------------------
def _shift_front_edge_row(cell: np.ndarray, y: int, shift_out: int, facing_left: bool) -> None:
    """
    Smoothly move the front edge of row y outward (shift_out > 0) or inward (shift_out < 0)
    by 1..2 px using the cell's own outline & adjacent interior garment pixels.
    """
    if shift_out == 0:
        return
    xs = np.where(cell[y, :, 3] > 127)[0]
    if len(xs) < 4:
        return
    if facing_left:
        fx = int(xs.min())
        outline_px = cell[y, fx].copy()
        interior_px = cell[y, fx + 1].copy()
        inner2_px = cell[y, min(fx + 2, CELL_W - 1)].copy()
        if shift_out > 0:
            for k in range(1, shift_out + 1):
                cell[y, fx - k] = outline_px if k == shift_out else (interior_px if k == 1 else inner2_px)
            # Fill former outline column with adjacent garment color
            cell[y, fx] = interior_px
            if shift_out >= 2:
                cell[y, fx - 1] = interior_px
        else:
            steps = -shift_out
            for k in range(steps):
                cell[y, fx + k] = np.array([0, 0, 0, 0], dtype=np.uint8)
            cell[y, fx + steps] = outline_px
    else:
        fx = int(xs.max())
        outline_px = cell[y, fx].copy()
        interior_px = cell[y, fx - 1].copy()
        inner2_px = cell[y, max(fx - 2, 0)].copy()
        if shift_out > 0:
            for k in range(1, shift_out + 1):
                cell[y, fx + k] = outline_px if k == shift_out else (interior_px if k == 1 else inner2_px)
            cell[y, fx] = interior_px
            if shift_out >= 2:
                cell[y, fx + 1] = interior_px
        else:
            steps = -shift_out
            for k in range(steps):
                cell[y, fx - k] = np.array([0, 0, 0, 0], dtype=np.uint8)
            cell[y, fx - steps] = outline_px


def _sculpt_mw_side_front(cell: np.ndarray, facing_left: bool) -> np.ndarray:
    """
    Remove the dead-vertical 22..23px ruler-cut front edge on martial_wanderer side standing
    frames (Col 0 & Col 2) by sculpting natural chest, cinched belt, flared tunic hem, and
    tapered thigh curves using only the sprite's own palette pixels.
    """
    out = cell.copy()
    # Profile shift_out (+ = forward, - = inward) indexed by cell y coordinate (chest -> thigh)
    profile = {
        56: -1,  # smooth diagonal drop from collar into chest
        59: 1,   # gentle ribcage/chest curve forward
        60: 1,
        61: 1,
        62: 1,
        63: 1,
        # 64..68: clean cinched leather belt waist (0)
        69: 1,   # tunic front flap flares smoothly outward
        70: 1,
        71: 1,
        72: 2,
        73: 2,
        74: 1,   # hem corner tapers back
        # 75..77: hem-to-trouser shadow tuck (0)
        78: 1,   # subtle curved front thigh trouser
        79: 1,
    }
    for y, dx in profile.items():
        _shift_front_edge_row(out, y, dx, facing_left=facing_left)

    # Place clean crisp 1px dark outline along diagonal transitions where adjacent shifted rows meet
    if facing_left:
        # Tuck corner outline pixel at y=56..57, y=68..69, y=75..76 so silhouette reads crisp
        pass
    # Anti-stray cleanup: ensure transparent pixels carry RGB=0
    out[out[:, :, 3] == 0, :3] = 0
    return out


def _replace_foot_half(
    dst_cell: np.ndarray,
    src_cell: np.ndarray,
    side: str,
    y_start: int = 81,
    dx_offset: int = 0,
) -> None:
    """Copy a cleanly planted lower leg/boot half (left or right) from src_cell into dst_cell."""
    dst_cx = int(round(_detect_torso_center_x(dst_cell)))
    src_cx = int(round(_detect_torso_center_x(src_cell)))
    shift_x = (dst_cx - src_cx) + dx_offset
    if side == "left":
        dst_x0, dst_x1 = 0, dst_cx
    else:
        dst_x0, dst_x1 = dst_cx, CELL_W

    # Clear target region and copy shifted source pixels within half
    for y in range(y_start, FOOT_Y + 1):
        for x in range(dst_x0, dst_x1):
            sx = x - shift_x
            if 0 <= sx < CELL_W:
                dst_cell[y, x] = src_cell[y, sx]
            else:
                dst_cell[y, x] = 0


def apply_pixel_fixes(cid: str, sheet_q: np.ndarray) -> np.ndarray:
    """Apply deterministic, reproducible pixel-level fixes required by PR #36 review."""
    out = sheet_q.copy()

    def get_cell(r: int, c: int) -> np.ndarray:
        return out[r * CELL_H:(r + 1) * CELL_H, c * CELL_W:(c + 1) * CELL_W]

    def set_cell(r: int, c: int, arr: np.ndarray) -> None:
        out[r * CELL_H:(r + 1) * CELL_H, c * CELL_W:(c + 1) * CELL_W] = arr

    if cid == "npc_ly_martial_wanderer":
        # 1) FRONT row (0): row_col_order=[0, 1, 0, 2]
        #    dst c0 (from raw c0) has clean torso & planted RIGHT boot (y=92), slightly raised LEFT.
        #    dst c3 (from raw c2) has crisp planted LEFT boot (y=92).
        f0 = get_cell(0, 0).copy()
        f3 = get_cell(0, 3)
        _replace_foot_half(f0, f3, side="left", y_start=81, dx_offset=0)
        f0[f0[:, :, 3] == 0, :3] = 0
        set_cell(0, 0, f0)
        set_cell(0, 2, f0.copy())

        # 2) BACK row (3): row_col_order=[0, 1, 0, 3]
        #    dst c0 (from raw c0) has clean torso & planted LEFT boot (y=92), raised RIGHT (y=90).
        #    dst c1 (from raw c1) has crisp planted RIGHT boot (y=92).
        b0 = get_cell(3, 0).copy()
        b1 = get_cell(3, 1)
        _replace_foot_half(b0, b1, side="right", y_start=80, dx_offset=0)
        # 左脚原来露着鞋底，像踮在身后；换成 c3 放平的左靴（任务 #70 顺手补）
        _replace_foot_half(b0, get_cell(3, 3).copy(), side="left", y_start=80, dx_offset=0)
        b0[b0[:, :, 3] == 0, :3] = 0
        set_cell(3, 0, b0)
        set_cell(3, 2, b0.copy())

        # 3) SIDE rows (1=left, 2=right): sculpt organic front edge on Col 0 & Col 2
        for c in (0, 2):
            set_cell(1, c, _sculpt_mw_side_front(get_cell(1, c), facing_left=True))
            set_cell(2, c, _sculpt_mw_side_front(get_cell(2, c), facing_left=False))

    elif cid == "npc_ly_elder_woman":
        # 1) FRONT row (0): row_col_order=[0, 1, 0, 3]
        #    Fix c0 (and c2 copy) so RIGHT foot sits flat on y=92 (raw c0 right foot stops at y=91).
        #    Fix c3 so it lifts RIGHT foot (mirror lower shoes y>=87 of c1) instead of duplicating left lift!
        f0 = get_cell(0, 0).copy()
        f1 = get_cell(0, 1).copy()
        f3 = get_cell(0, 3).copy()
        # Use f3's crisp flat right shoe (y=88..92) onto f0's right leg so both soles sit solidly at y=92
        _replace_foot_half(f0, f3, side="right", y_start=88, dx_offset=-1)
        # Swap f3 lower legs/shoes (y>=87) with horizontally flipped f1 shoes centered on skirt hem
        f1_flip = f1[:, ::-1, :].copy()
        cx1 = int(round(_detect_torso_center_x(f1)))
        cx3 = int(round(_detect_torso_center_x(f3)))
        # Compute center of f1's flipped shoes around (CELL_W - 1 - cx1)
        src_shoe_cx = (CELL_W - 1) - cx1
        shift_x = cx3 - src_shoe_cx
        for y in range(88, FOOT_Y + 1):
            for x in range(18, 46):
                sx = x - shift_x
                if 0 <= sx < CELL_W:
                    f3[y, x] = f1_flip[y, sx]
                else:
                    f3[y, x] = 0
        f0[f0[:, :, 3] == 0, :3] = 0
        f3[f3[:, :, 3] == 0, :3] = 0
        set_cell(0, 0, f0)
        set_cell(0, 2, f0.copy())
        set_cell(0, 3, f3)
        # 2) BACK row (3)：立正帧左脚露着鞋底、顶起裙边，换成右半边的镜像（任务 #70 顺手补）
        b0 = get_cell(3, 0).copy()
        for x in range(16, 32):
            b0[82:FOOT_Y + 1, x] = b0[82:FOOT_Y + 1, 64 - x]
        b0[b0[:, :, 3] == 0, :3] = 0
        set_cell(3, 0, b0)
        set_cell(3, 2, b0.copy())

    # Guarantee clean binary alpha & zero RGB on transparent pixels
    out[:, :, 3] = np.where(out[:, :, 3] > 127, 255, 0).astype(np.uint8)
    out[out[:, :, 3] == 0, :3] = 0
    return out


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
    sheet_q = apply_pixel_fixes(cid, sheet_q)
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

    # Step 6: Walk-cycle leg-region pixel change QA + PR #36 Col 0 grounding & L/R alternation gates
    walk_qa = analyze_walk_cycle_sheet(sheet_q)
    if strict_walk and not walk_qa["all_rows_passed"]:
        bad_rows = [f"{r['dir']}:{r['reasons']}" for r in walk_qa["rows"] if not r["passed"]]
        if walk_qa.get("col0_issues"):
            bad_rows.append(f"col0_grounded:{walk_qa['col0_issues']}")
        if walk_qa.get("alt_issues"):
            bad_rows.append(f"alt_feet:{walk_qa['alt_issues']}")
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
    print(f"  [OK] h={qa['height_px_front_c0']}px ({min(hs)}..{max(hs)}) cols={uniq_cols} "
        f"sat={sat['mean']:.3f}/{sat['max']:.3f} mag=0 clip=0 foot=92 "
        f"walk_ok={walk_qa['all_rows_passed']} c0_ok={walk_qa['col0_grounded_ok']} alt_ok={walk_qa['alternating_feet_ok']} "
        f"minShiftInv={walk_qa['min_consec_shift_inv_px']}px "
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
    assert "npcs" in catalog and len(catalog["npcs"]) >= 9, "Existing catalog must retain all 9 named NPCs!"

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
    def make_base_sheet() -> np.ndarray:
        sh = np.zeros((SHEET_H, SHEET_W, 4), dtype=np.uint8)
        for r in range(ROWS):
            y0 = r * CELL_H
            for c in range(COLS):
                x0 = c * CELL_W
                # Head + torso
                sh[y0 + 22:y0 + 36, x0 + 26:x0 + 38] = [212, 178, 148, 255]
                sh[y0 + 36:y0 + 68, x0 + 22:x0 + 42] = [88, 108, 128, 255]
        return sh

    def draw_feet_front_back(sh: np.ndarray, r: int, c: int, l_bot: int, r_bot: int) -> None:
        y0, x0 = r * CELL_H, c * CELL_W
        sh[y0 + 68:y0 + l_bot + 1, x0 + 25:x0 + 30] = [56, 52, 48, 255]
        sh[y0 + 68:y0 + r_bot + 1, x0 + 34:x0 + 39] = [72, 66, 60, 255]

    def draw_feet_side(sh: np.ndarray, r: int, c: int, spread: int) -> None:
        y0, x0 = r * CELL_H, c * CELL_W
        if spread == 0:
            sh[y0 + 68:y0 + FOOT_Y + 1, x0 + 28:x0 + 35] = [56, 52, 48, 255]
        else:
            sh[y0 + 68:y0 + FOOT_Y + 1, x0 + 28 - spread:x0 + 33 - spread] = [56, 52, 48, 255]
            sh[y0 + 68:y0 + FOOT_Y + 1, x0 + 31 + spread:x0 + 36 + spread] = [72, 66, 60, 255]

    # A) Synthetic real alternating walk: Col0=stand, Col1=L-up, Col2=stand, Col3=R-up
    walk_sheet = make_base_sheet()
    for r in (0, 3):
        draw_feet_front_back(walk_sheet, r, 0, FOOT_Y, FOOT_Y)
        draw_feet_front_back(walk_sheet, r, 1, FOOT_Y - 4, FOOT_Y)
        draw_feet_front_back(walk_sheet, r, 2, FOOT_Y, FOOT_Y)
        draw_feet_front_back(walk_sheet, r, 3, FOOT_Y, FOOT_Y - 4)
        # Arm/hem swing cues so consec leg diffs remain clear
        walk_sheet[r * CELL_H + 68:r * CELL_H + 78, 1 * CELL_W + 38:1 * CELL_W + 42] = [132, 92, 62, 255]
        walk_sheet[r * CELL_H + 68:r * CELL_H + 78, 3 * CELL_W + 22:3 * CELL_W + 26] = [132, 92, 62, 255]
    for r in (1, 2):
        draw_feet_side(walk_sheet, r, 0, 0)
        draw_feet_side(walk_sheet, r, 1, 7)
        draw_feet_side(walk_sheet, r, 2, 0)
        draw_feet_side(walk_sheet, r, 3, 9)

    walk_res = analyze_walk_cycle_sheet(walk_sheet)
    assert walk_res["all_rows_passed"], f"Expected synthetic real walk to PASS, got: {walk_res}"
    print(f"  [PASS] real walk detected: c0={walk_res['col0_grounded_ok']} alt={walk_res['alternating_feet_ok']} "
          f"min_consec_inv={walk_res['min_consec_shift_inv_px']}px, min_cycle_max={walk_res['min_cycle_max_shift_inv_px']}px")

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

    # C) Negative gate test: Col 0 one foot lifted (must FAIL col0_grounded_ok)
    c0_lift = walk_sheet.copy()
    c0_lift[FOOT_Y - 2:FOOT_Y + 1, 25:30] = 0
    c0_res = analyze_gait_stance_and_alternation(c0_lift)
    assert not c0_res["col0_grounded_ok"], f"Expected lifted Col 0 to FAIL, got: {c0_res}"
    print(f"  [PASS] lifted Col 0 REJECTED: {c0_res['col0_issues']}")

    # D) Negative gate test: Limp cycle stand-L-R-R (must FAIL alternating_feet_ok via Col 2)
    limp = walk_sheet.copy()
    limp[0:CELL_H, 2 * CELL_W:3 * CELL_W] = limp[0:CELL_H, 3 * CELL_W:4 * CELL_W]
    limp_res = analyze_gait_stance_and_alternation(limp)
    assert not limp_res["alternating_feet_ok"], f"Expected stand-L-R-R limp to FAIL, got: {limp_res}"
    print(f"  [PASS] stand-L-R-R limp REJECTED: {limp_res['alt_issues']}")

    # E) Negative gate test: Same-foot Col 1 & Col 3 stand-L-stand-L (must FAIL alternating_feet_ok)
    same_foot = walk_sheet.copy()
    same_foot[0:CELL_H, 3 * CELL_W:4 * CELL_W] = same_foot[0:CELL_H, 1 * CELL_W:2 * CELL_W]
    sf_res = analyze_gait_stance_and_alternation(same_foot)
    assert not sf_res["alternating_feet_ok"], f"Expected same-foot Col 1/3 to FAIL, got: {sf_res}"
    print(f"  [PASS] same-foot Col 1/3 REJECTED: {sf_res['alt_issues']}")

    # F) Verify normal map generation invariants on synthetic walk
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
