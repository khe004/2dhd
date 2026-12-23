#!/usr/bin/env python3
"""
Tasks #28/#29: Wudang Arena 3 Loose Cultivators + Wudang Enforcer Disciple Sprite Pipeline
Reuses Route C / v5 algorithms from:
  - assets_build/11_heifeng_bandits/process_bandit_sprites.py
  - assets_build/14_npcs_luoyang_wudang/process_npc_sprites.py

Produces 24 textures + 24 .png.import files in demos/godot-cuihu/assets/textures/:
  - enemy_wudang_{ironarm,twinblade,blackrobe,enforcer}_{walk,combat}_sheet.png (8)
      Walk: 256x384 (64x96/cell), Combat: 512x384 (128x96/cell), all foot_y=92
  - enemy_wudang_{ironarm,twinblade,blackrobe,enforcer}_{walk,combat}_normal.png (8)
      OpenGL tangent-space RGBA normals (+X right, +Y up, +Z out, alpha aligned to albedo)
  - portrait_wudang_{ironarm,twinblade,blackrobe,enforcer}.png (4)
      256x256 bronze-gold diamond battle portraits matching portrait_swordsman.png
  - portrait_dlg_wudang_{ironarm,twinblade,blackrobe,enforcer}.png (4)
      64x64 antique-framed dialogue portraits matching portrait_npc_wudang_song.png

Also outputs:
  - demos/godot-cuihu/data/wudang_enemy_sprites.json
  - assets_build/16_wudang_enemies/qa_report.json
  - assets_build/previews/wudang_enemies_board.jpg
"""

from __future__ import annotations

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

RAW_DIR = ROOT / "assets_build/16_wudang_enemies/raw"
WORK_DIR = ROOT / "assets_build/16_wudang_enemies"
TEX_DIR = ROOT / "demos/godot-cuihu/assets/textures"
MANIFEST_JSON = ROOT / "demos/godot-cuihu/data/wudang_enemy_sprites.json"
PREVIEW_JPG = ROOT / "assets_build/previews/wudang_enemies_board.jpg"
QA_JSON = WORK_DIR / "qa_report.json"

CELL_H = 96
ROWS = 4
COLS = 4
FOOT_Y = 92
MAX_SAT = 0.58       # Strictly <= 0.62 low-saturation guofeng standard
MAX_VAL = 0.93
PALETTE_SIZE = 46    # <= 48 unified palette per character

ROW_LABELS = ["front", "left", "right", "back"]

ENEMY_SPECS = [
    {
        "key": "wudang_ironarm",
        "short_id": "ironarm",
        "name": "铁臂散修",
        "title": "江湖散修 · 拳师",
        "faction": "wudang_arena",
        "usage": "武当擂台比武（#26 encounter_tables.json sprite 字段）",
        "walk_raw_stem": "enemy_wudang_ironarm_walk_raw",
        "combat_raw_stem": "enemy_wudang_ironarm_combat_raw",
        "walk_cell_w": 64,
        "combat_cell_w": 128,
        "walk_target_h": 80.0,
        "walk_ref_rc": (0, 0),
        "combat_scale_override": 1.00,  # Avoid shirtless chest skin biasing head metric; exact Walk parity ~80px
        "default_pitch": 5.20,
        "portrait_bust_ratio": 0.56,
        "portrait_region_pad": 2,
    },
    {
        "key": "wudang_twinblade",
        "short_id": "twinblade",
        "name": "双刀散修",
        "title": "江湖散修 · 刀客",
        "faction": "wudang_arena",
        "usage": "武当擂台比武（#26 encounter_tables.json sprite 字段）",
        "walk_raw_stem": "enemy_wudang_twinblade_walk_raw",
        "combat_raw_stem": "enemy_wudang_twinblade_combat_raw",
        "walk_cell_w": 64,
        "combat_cell_w": 128,
        "walk_target_h": 73.5,
        "walk_ref_rc": (0, 0),
        "combat_scale_override": 0.91,  # Lock Combat r0c0 ~74px matching Walk + generous blade margin
        "default_pitch": 5.20,
        "portrait_bust_ratio": 0.58,
        "portrait_region_pad": 2,
    },
    {
        "key": "wudang_blackrobe",
        "short_id": "blackrobe",
        "name": "黑袍首领",
        "title": "玄阴掌头领",
        "faction": "wudang_arena",
        "usage": "武当擂台压轴首领（#26 encounter_tables.json sprite 字段）",
        "walk_raw_stem": "enemy_wudang_blackrobe_walk_raw",
        "combat_raw_stem": "enemy_wudang_blackrobe_combat_raw",
        "walk_cell_w": 64,
        "combat_cell_w": 128,
        "walk_target_h": 85.0,
        "walk_ref_rc": (0, 0),
        "combat_scale_override": None,
        "default_pitch": 5.20,
        "portrait_bust_ratio": 0.54,
        "portrait_region_pad": 2,
    },
    {
        "key": "wudang_enforcer",
        "short_id": "enforcer",
        "name": "武当执法弟子",
        "title": "武当戒律院",
        "faction": "wudang",
        "usage": "叛师追兵 / 门规执法战（#27 encounter_tables.json sprite 字段）",
        "walk_raw_stem": "enemy_wudang_enforcer_walk_raw",
        "combat_raw_stem": "enemy_wudang_enforcer_combat_raw",
        "walk_cell_w": 64,
        "combat_cell_w": 128,
        "walk_target_h": 75.5,
        "walk_ref_rc": (0, 0),
        "combat_scale_override": 0.95,  # Lock Combat r0c0 ~76px matching Walk
        "default_pitch": 5.20,
        "portrait_bust_ratio": 0.56,
        "portrait_region_pad": 2,
    },
]

# Reuse bandit pipeline constants (same module globals used inside process_bandit_sprites helpers)
pbs.MAX_SAT = MAX_SAT
pbs.MAX_VAL = MAX_VAL
pbs.PALETTE_SIZE = PALETTE_SIZE
pbs.FOOT_Y = FOOT_Y


def find_raw_file(stem: str) -> Path:
    for ext in (".jpg", ".jpeg", ".png", ".webp"):
        cand = RAW_DIR / f"{stem}{ext}"
        if cand.exists():
            return cand
    raise FileNotFoundError(f"Missing raw image for stem '{stem}' in {RAW_DIR}")


def make_godot_uid(seed_str: str) -> str:
    """Generate a deterministic valid Godot uid:// (13 lowercase base36 chars)."""
    alphabet = "abcdefghijklmnopqrstuvwxyz0123456789"
    h = hashlib.sha256(seed_str.encode("utf-8")).digest()
    val = int.from_bytes(h[:9], "big")
    chars = []
    for _ in range(12):
        chars.append(alphabet[val % 36])
        val //= 36
    return "uid://" + "".join(chars)


def write_import_file(tex_filename: str, is_normal: bool) -> None:
    """Write Godot 4.7 lossless Nearest no-mipmap .png.import matching repo standards."""
    imp_path = TEX_DIR / f"{tex_filename}.import"
    md5_hex = hashlib.md5(f"res://assets/textures/{tex_filename}".encode("utf-8")).hexdigest()
    # Preserve existing UID if file already exists so re-runs stay stable
    uid = make_godot_uid(f"2dhd_wudang_enemy:{tex_filename}")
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


def compute_strict_magenta_count(rgba: np.ndarray) -> int:
    """Matches both Python QA and GDScript bandit_battle_verifier.gd strict checks."""
    fg = rgba[:, :, 3] > 0
    rgb = rgba[:, :, :3].astype(np.float32) / 255.0
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    pure = (r > 0.82) & (g < 0.24) & (b > 0.82)
    spill = ((0.5 * (r + b) - g) > 0.14) & ((b - g) > 0.10)
    return int(np.sum(fg & (pure | spill)))


def scrub_residual_magenta_gentle(rgba: np.ndarray) -> np.ndarray:
    """Safety net for rare post-EPX/quantization edge tint pixels without touching warm skin/crimson."""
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
        out[bad, 0] = np.clip(np.round(np.where(is_warm, rgb[bad, 0], np.minimum(rgb[bad, 0], gv + 12.0))), 0, 255).astype(np.uint8)
    return out


def compute_recommended_portrait_region(walk_r0c0: np.ndarray, pad: int = 2) -> list[int]:
    """Compute crisp square [x, y, w, h] covering head + upper shoulders on 64x96 Front Col 0."""
    fg = walk_r0c0[:, :, 3] > 0
    ys, xs = np.where(fg)
    top_y = int(ys.min())
    bot_y = int(ys.max())
    body_h = bot_y - top_y + 1
    cx = int(round(pbs.compute_weapon_immune_center_x(walk_r0c0, is_side=False)))

    # Height covers hair/crown top cleanly down below chin (~36-40px for 73-86px bodies)
    size = max(36, min(44, int(round(body_h * 0.48))))
    y0 = max(0, top_y - pad)
    if y0 + size > CELL_H:
        y0 = CELL_H - size
    x0 = max(0, min(64 - size, cx - size // 2))
    return [int(x0), int(y0), int(size), int(size)]


def process_one_enemy(spec: dict, overrides: dict | None = None) -> tuple[dict, dict, dict]:
    ov = overrides or {}
    key = spec["key"]
    walk_raw = find_raw_file(spec["walk_raw_stem"])
    combat_raw = find_raw_file(spec["combat_raw_stem"])
    print(f"\n=== Processing {spec['name']} ({key}) ===")
    print(f"  raw walk: {walk_raw.name}, combat: {combat_raw.name}")

    # Step 1: Process Walk sheet locked to target standing body height
    walk_sheet, walk_metas, walk_scale, walk_r0c0_hi, walk_front_epx_hm = pbs.process_sheet(
        raw_path=walk_raw,
        cell_w=spec["walk_cell_w"],
        target_scale=None,
        target_body_h=float(ov.get("walk_target_h", spec["walk_target_h"])),
        ref_rc=spec["walk_ref_rc"],
        default_pitch=spec["default_pitch"],
    )

    # Step 2: Head-proportion-locked Combat scale matching Walk's scaled head height
    scaled_walk_head_h = walk_front_epx_hm["head_h"] * walk_scale
    scaled_walk_face_h = walk_front_epx_hm["face_h"] * walk_scale
    _, _, _, _, combat_front_epx_hm = pbs.process_sheet(
        raw_path=combat_raw,
        cell_w=spec["combat_cell_w"],
        target_scale=0.35,
        target_body_h=None,
        ref_rc=(0, 0),
        default_pitch=spec["default_pitch"],
    )
    combat_override = ov.get("combat_scale_override", spec["combat_scale_override"])
    if combat_override is not None:
        combat_scale = float(combat_override)
    else:
        s_hh = scaled_walk_head_h / max(1.0, float(combat_front_epx_hm["head_h"]))
        s_fh = scaled_walk_face_h / max(1.0, float(combat_front_epx_hm["face_h"]))
        combat_scale = 0.70 * s_hh + 0.30 * s_fh
        # Clamp safely so tall boss swings fit inside 96px cell height
        combat_scale = max(0.32, min(1.30, combat_scale))

    combat_sheet, combat_metas, combat_scale, _, _ = pbs.process_sheet(
        raw_path=combat_raw,
        cell_w=spec["combat_cell_w"],
        target_scale=combat_scale,
        target_body_h=None,
        ref_rc=(0, 0),
        default_pitch=spec["default_pitch"],
    )

    # Auto downscale combat slightly if any frame touches top edge (y_min <= 1) or clips
    while any(m["clipped"] or m["margin_top"] < 1 or m["margin_left"] < 1 or m["margin_right"] < 1 for m in combat_metas) and combat_scale > 0.30:
        combat_scale *= 0.94
        combat_sheet, combat_metas, combat_scale, _, _ = pbs.process_sheet(
            raw_path=combat_raw,
            cell_w=spec["combat_cell_w"],
            target_scale=combat_scale,
            target_body_h=None,
            ref_rc=(0, 0),
            default_pitch=spec["default_pitch"],
        )

    print(
        f"  Walk head_h*scale={scaled_walk_head_h:.2f}px -> "
        f"Combat head_h*scale={combat_front_epx_hm['head_h']*combat_scale:.2f}px "
        f"(walk_scale={walk_scale:.4f}, combat_scale={combat_scale:.4f})"
    )

    # Step 3: Unified low-saturation guofeng palette quantization across Walk + Combat
    pal_u8 = pbs.build_combined_palette(walk_sheet, combat_sheet, max_colors=PALETTE_SIZE)
    walk_q = scrub_residual_magenta_gentle(pns.quantize_sheet(walk_sheet, pal_u8))
    combat_q = scrub_residual_magenta_gentle(pns.quantize_sheet(combat_sheet, pal_u8))
    # Re-snap any gently scrubbed pixels to keep palette <= PALETTE_SIZE
    pal_u8 = pbs.build_combined_palette(walk_q, combat_q, max_colors=PALETTE_SIZE)
    walk_q = pns.quantize_sheet(walk_q, pal_u8)
    combat_q = pns.quantize_sheet(combat_q, pal_u8)
    walk_q[walk_q[:, :, 3] == 0, :3] = 0
    combat_q[combat_q[:, :, 3] == 0, :3] = 0

    # Step 4: Dedicated OpenGL tangent-space normal maps (RGBA, alpha 100% aligned)
    walk_nrm = pbs.generate_tangent_normal_sheet_rgba(walk_q, cell_w=spec["walk_cell_w"])
    combat_nrm = pbs.generate_tangent_normal_sheet_rgba(combat_q, cell_w=spec["combat_cell_w"])

    # Step 5: 256x256 diamond battle portrait + 64x64 antique-framed dialogue portrait
    battle_portrait = pbs.build_diamond_portrait_256(
        walk_r0c0_hi, pal_u8, bust_ratio=float(spec["portrait_bust_ratio"])
    )
    battle_portrait = scrub_residual_magenta_gentle(battle_portrait)
    battle_portrait[battle_portrait[:, :, 3] == 0, :3] = 0

    # Use cleaned high-res Front Col 0 RGB from raw walk sheet for sharp 64x64 dialogue bust
    dlg_raw_src = walk_r0c0_hi.copy()
    fg_d = dlg_raw_src[:, :, 3] > 0
    if np.any(fg_d):
        dlg_raw_src[fg_d, :3] = pns.nearest_palette_redmean(dlg_raw_src[fg_d, :3].astype(np.float32), pal_u8)
    dlg_portrait = pns.build_portrait_64(dlg_raw_src, pal_u8)
    dlg_portrait = scrub_residual_magenta_gentle(dlg_portrait)

    # Step 6: Strict QA assertions
    walk_qa = pbs.verify_sheet_invariants(f"{key}_walk", walk_q, walk_nrm, spec["walk_cell_w"], walk_metas)
    combat_qa = pbs.verify_sheet_invariants(f"{key}_combat", combat_q, combat_nrm, spec["combat_cell_w"], combat_metas)
    walk_mag_strict = compute_strict_magenta_count(walk_q)
    combat_mag_strict = compute_strict_magenta_count(combat_q)
    bp_mag = compute_strict_magenta_count(battle_portrait)
    dp_mag = compute_strict_magenta_count(dlg_portrait)
    assert walk_mag_strict == 0, f"{key}_walk: {walk_mag_strict} strict magenta pixels!"
    assert combat_mag_strict == 0, f"{key}_combat: {combat_mag_strict} strict magenta pixels!"
    assert bp_mag == 0, f"{key}_battle_portrait: {bp_mag} strict magenta pixels!"
    assert dp_mag == 0, f"{key}_dlg_portrait: {dp_mag} strict magenta pixels!"
    assert battle_portrait.shape == (256, 256, 4)
    assert dlg_portrait.shape == (64, 64, 4)
    assert np.all(battle_portrait[battle_portrait[:, :, 3] == 0, :3] == 0)
    assert int(len(pal_u8)) <= 48, f"{key}: palette {len(pal_u8)} > 48"

    # Re-verify exact foot_y == 92 (stricter than ±1)
    for tag, metas_list in (("walk", walk_metas), ("combat", combat_metas)):
        for m in metas_list:
            assert m["y_max"] == FOOT_Y, f"{key}_{tag} r{m['row']}c{m['col']}: foot_y={m['y_max']} != {FOOT_Y}"

    # Step 7: Save 6 PNGs + 6 .png.import files
    out_specs = [
        (f"enemy_{key}_walk_sheet.png", walk_q, False),
        (f"enemy_{key}_walk_normal.png", walk_nrm, True),
        (f"enemy_{key}_combat_sheet.png", combat_q, False),
        (f"enemy_{key}_combat_normal.png", combat_nrm, True),
        (f"portrait_{key}.png", battle_portrait, False),
        (f"portrait_dlg_{key}.png", dlg_portrait, False),
    ]
    for fname, arr, is_norm in out_specs:
        p = TEX_DIR / fname
        Image.fromarray(arr, "RGBA").save(p, "PNG", optimize=True)
        write_import_file(fname, is_normal=is_norm)
        print(f"  wrote {p.relative_to(ROOT)} ({arr.shape[1]}x{arr.shape[0]} RGBA, norm={is_norm})")

    walk_r0c0_cell = walk_q[:CELL_H, :spec["walk_cell_w"]]
    walk_r0c0_hm = pbs.measure_head_metrics(walk_r0c0_cell)
    combat_r0c0_hm = pbs.measure_head_metrics(combat_q[:CELL_H, :spec["combat_cell_w"]])
    portrait_region = compute_recommended_portrait_region(walk_r0c0_cell, pad=spec["portrait_region_pad"])
    print(
        f"  QA OK: walk_body_h={walk_r0c0_hm['body_h']}px combat_body_h={combat_r0c0_hm['body_h']}px "
        f"pal={len(pal_u8)} pr={portrait_region} sat_max={max(walk_qa['sat']['max'], combat_qa['sat']['max']):.3f}"
    )

    qa_entry = {
        "key": key,
        "name": spec["name"],
        "title": spec["title"],
        "palette_colors": int(len(pal_u8)),
        "walk_scale": round(walk_scale, 4),
        "combat_scale": round(combat_scale, 4),
        "walk_r0c0_body_h": int(walk_r0c0_hm["body_h"]),
        "walk_r0c0_metrics": walk_r0c0_hm,
        "combat_r0c0_metrics": combat_r0c0_hm,
        "portrait_region": portrait_region,
        "walk_qa": walk_qa,
        "combat_qa": combat_qa,
        "strict_magenta": {
            "walk": walk_mag_strict,
            "combat": combat_mag_strict,
            "battle_portrait": bp_mag,
            "dialogue_portrait": dp_mag,
        },
    }
    manifest_entry = {
        "sprite": key,
        "name": spec["name"],
        "title": spec["title"],
        "faction": spec["faction"],
        "usage": spec["usage"],
        "portrait_region": portrait_region,
        "walk_height_px": int(walk_r0c0_hm["body_h"]),
        "foot_y": FOOT_Y,
        "pixel_size_m": 0.0175,
        "walk_sheet": f"enemy_{key}_walk_sheet.png",
        "walk_normal": f"enemy_{key}_walk_normal.png",
        "combat_sheet": f"enemy_{key}_combat_sheet.png",
        "combat_normal": f"enemy_{key}_combat_normal.png",
        "battle_portrait": f"portrait_{key}.png",
        "dialogue_portrait": f"portrait_dlg_{key}.png",
    }
    board_item = {
        "key": key,
        "name": spec["name"],
        "palette_colors": int(len(pal_u8)),
        "walk_r0c0_h": int(walk_r0c0_hm["body_h"]),
        "combat_scale": combat_scale,
        "walk_sheet": walk_q,
        "walk_normal": walk_nrm,
        "combat_sheet": combat_q,
        "combat_normal": combat_nrm,
        "battle_portrait": battle_portrait,
        "dlg_portrait": dlg_portrait,
        "walk_qa": walk_qa,
        "combat_qa": combat_qa,
        "portrait_region": portrait_region,
    }
    return qa_entry, manifest_entry, board_item


def build_qa_board(items: list[dict]) -> None:
    PREVIEW_JPG.parent.mkdir(parents=True, exist_ok=True)
    sec_h = 416
    board_w = 1920
    board_h = 74 + sec_h * len(items) + 12
    board = Image.new("RGB", (board_w, board_h), (24, 28, 34))
    dr = ImageDraw.Draw(board)
    font = None
    font_sm = None
    for fp in (
        "/System/Library/Fonts/PingFang.ttc",
        "/System/Library/Fonts/Hiragino Sans GB.ttc",
        "/System/Library/Fonts/STHeiti Light.ttc",
    ):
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

    dr.text(
        (18, 18),
        "Tasks #28/#29 Wudang Enemies QA Board — 128 Frames (Walk 256x384 + Combat 512x384 + OpenGL Normals + 256 Diamond + 64 Dlg Portraits)",
        fill=(238, 212, 148),
        font=font,
    )
    dr.text(
        (18, 44),
        "Invariants: Binary Alpha {0,255} | 0 Magenta Residual | foot_y=92 locked | Head-locked scale | sat <= 0.62 | PALETTE <= 48",
        fill=(176, 188, 198),
        font=font_sm,
    )

    song_walk = np.array(Image.open(TEX_DIR / "npc_wudang_song_sheet.png").convert("RGBA"))[:96, :64]
    hero_walk = np.array(Image.open(TEX_DIR / "swordsman_sheet.png").convert("RGBA"))[:96, :64]

    for idx, res in enumerate(items):
        sy = 74 + idx * sec_h
        dr.rectangle([10, sy, board_w - 10, sy + sec_h - 8], fill=(32, 37, 44), outline=(74, 82, 92))
        dr.text(
            (22, sy + 6),
            f"{res['name']} ({res['key']}) | Walk h={res['walk_r0c0_h']}px | Combat scale={res['combat_scale']:.3f} | "
            f"pal={res['palette_colors']} | mag=0 | foot_y=92 | sat_max={max(res['walk_qa']['sat']['max'], res['combat_qa']['sat']['max']):.2f} | "
            f"pr={res['portrait_region']}",
            fill=(242, 224, 176),
            font=font_sm,
        )

        y_img = sy + 26
        # Walk Albedo on checkerboard
        w_chk = pbs.make_checker(256, 384)
        w_chk.alpha_composite(Image.fromarray(res["walk_sheet"], "RGBA"))
        board.paste(w_chk.convert("RGB"), (22, y_img))
        # Walk Normal
        board.paste(Image.fromarray(res["walk_normal"][:, :, :3], "RGB"), (290, y_img))
        # Combat Albedo on checkerboard
        c_chk = pbs.make_checker(512, 384)
        c_chk.alpha_composite(Image.fromarray(res["combat_sheet"], "RGBA"))
        board.paste(c_chk.convert("RGB"), (560, y_img))
        # Combat Normal (50% preview)
        c_nrm_sm = Image.fromarray(res["combat_normal"][:, :, :3], "RGB").resize((256, 192), Image.Resampling.NEAREST)
        board.paste(c_nrm_sm, (1088, y_img))
        dr.text((1088, y_img + 195), "Combat Normal (50%)", fill=(168, 178, 190), font=font_sm)

        # Comparison strip: Hero | Song | Walk | Relit
        rel_panel = pbs.make_checker(268, 160)
        rel_panel.alpha_composite(Image.fromarray(hero_walk, "RGBA"), (2, 36))
        rel_panel.alpha_composite(Image.fromarray(song_walk, "RGBA"), (68, 36))
        w0 = res["walk_sheet"][:96, :64]
        rel_panel.alpha_composite(Image.fromarray(w0, "RGBA"), (134, 36))
        relit_w0 = pns.relight_cell(w0, res["walk_normal"][:96, :64, :3])
        rel_panel.alpha_composite(Image.fromarray(relit_w0, "RGBA"), (200, 36))
        board.paste(rel_panel.convert("RGB"), (1088, y_img + 216))
        dr.text((1092, y_img + 219), "Hero | Song | Walk | Relit", fill=(30, 34, 40), font=font_sm)

        # 256x256 Diamond Battle Portrait
        bg_p = Image.new("RGBA", (256, 256), (32, 37, 44, 255))
        bg_p.alpha_composite(Image.fromarray(res["battle_portrait"], "RGBA"))
        board.paste(bg_p.convert("RGB"), (1372, y_img))
        dr.text((1436, y_img + 260), "256x256 Battle Portrait", fill=(180, 192, 204), font=font_sm)

        # 64x64 Dialogue Portrait (zoomed 2x to 128x128)
        dp_2x = Image.fromarray(res["dlg_portrait"], "RGBA").resize((128, 128), Image.Resampling.NEAREST)
        board.paste(dp_2x.convert("RGB"), (1652, y_img))
        dr.text((1656, y_img + 132), "64x64 Dlg (2x)", fill=(180, 192, 204), font=font_sm)

        wl, wr, wt = res["walk_qa"]["min_margins_lrt"]
        cl, cr, ct = res["combat_qa"]["min_margins_lrt"]
        dr.text((1652, y_img + 170), f"Walk LRT:\n  {wl} / {wr} / {wt}", fill=(168, 224, 180), font=font_sm)
        dr.text((1652, y_img + 220), f"Combat LRT:\n  {cl} / {cr} / {ct}", fill=(168, 224, 180), font=font_sm)
        dr.text((1652, y_img + 272), f"Combat W: {res['combat_qa']['width_range']}\nCombat H: {res['combat_qa']['height_range']}", fill=(210, 210, 200), font=font_sm)
        dr.text((1652, y_img + 324), f"Walk H: {res['walk_qa']['height_range']}", fill=(210, 210, 200), font=font_sm)

    for q in (84, 78, 72, 66, 60):
        board.save(PREVIEW_JPG, "JPEG", quality=q, optimize=True)
        kb = PREVIEW_JPG.stat().st_size / 1024.0
        if kb < 550.0:
            print(f"wrote {PREVIEW_JPG.relative_to(ROOT)} ({kb:.1f} KB, q={q})")
            return
    print(f"wrote {PREVIEW_JPG.relative_to(ROOT)} ({PREVIEW_JPG.stat().st_size / 1024.0:.1f} KB)")


def main() -> None:
    TEX_DIR.mkdir(parents=True, exist_ok=True)
    WORK_DIR.mkdir(parents=True, exist_ok=True)
    report = {"schema_version": 1, "enemies": {}}
    manifest_entries = []
    board_items = []

    for spec in ENEMY_SPECS:
        qa_e, man_e, b_item = process_one_enemy(spec)
        report["enemies"][spec["key"]] = qa_e
        manifest_entries.append(man_e)
        board_items.append(b_item)

    # Cross-character height hierarchy check
    h_black = report["enemies"]["wudang_blackrobe"]["walk_r0c0_body_h"]
    h_twin = report["enemies"]["wudang_twinblade"]["walk_r0c0_body_h"]
    h_iron = report["enemies"]["wudang_ironarm"]["walk_r0c0_body_h"]
    h_enf = report["enemies"]["wudang_enforcer"]["walk_r0c0_body_h"]
    assert h_black > h_twin, f"blackrobe ({h_black}) must be taller than twinblade ({h_twin})"
    assert h_iron > h_twin, f"ironarm ({h_iron}) must be taller than twinblade ({h_twin})"
    report["height_summary"] = {
        "wudang_ironarm": h_iron,
        "wudang_twinblade": h_twin,
        "wudang_blackrobe": h_black,
        "wudang_enforcer": h_enf,
    }

    QA_JSON.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"\nwrote {QA_JSON.relative_to(ROOT)}")

    # 别的脚本写进来的条目（如 #59 的清虚道长）要留着，不能重跑一次就抹掉
    mine = {e["sprite"] for e in manifest_entries}
    if MANIFEST_JSON.exists():
        old = json.loads(MANIFEST_JSON.read_text(encoding="utf-8"))
        manifest_entries += [e for e in old.get("enemies", []) if e["sprite"] not in mine]
    manifest = {
        "schema_version": 1,
        "pipeline": "16_wudang_enemies/process_wudang_enemy_sprites.py",
        "notes": "供 #26（武当擂台散修）与 #27（武当执法追兵）的 encounter_tables.json 直接引用 sprite 与 portrait_region。",
        "enemies": manifest_entries,
    }
    MANIFEST_JSON.parent.mkdir(parents=True, exist_ok=True)
    MANIFEST_JSON.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"wrote {MANIFEST_JSON.relative_to(ROOT)}")

    build_qa_board(board_items)


if __name__ == "__main__":
    main()
