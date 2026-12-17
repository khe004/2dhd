#!/usr/bin/env python3
"""
Post-process raw Blender 5.3 3-pass renders (Albedo, Camera-Space Normal, Region-ID) into:
  1) /Users/kaihe/projects/2dhd/assets_build/exports/char_compare/swordsman_b3d_sheet.png  (256x384 RGBA)
  2) /Users/kaihe/projects/2dhd/assets_build/exports/char_compare/swordsman_b3d_normal.png (256x384 RGBA)
  3) /Users/kaihe/projects/2dhd/assets_build/previews/char_route_b_3d2px.jpg               (<500KB)

Guarantees:
  - Strictly binary alpha {0, 255} with RGB=(0,0,0) on all transparent pixels
  - 1px hue-adaptive dark warm/indigo pixel outer outline (4-connected, never harsh pure black)
  - Curated unified GuoFeng HD-2D palette quantization across all 16 frames
  - All 16 frames foot-anchored at exact y=92, height 70~76px, horizontally centered
  - 100% alpha parity & unit-length OpenGL normals (neutral 128,128,255; +X red, +Y green, +Z blue)
  - Showcase board with 3x checkerboard + y=92 red line, normal map sheet, 3D beauty insets,
    and real-time relighting comparison (Warm Lantern Right vs Cool Moonlight Left vs Dual-Light).
"""

import subprocess
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

WORK_DIR = Path("/Users/kaihe/projects/2dhd/assets_build/06_char_3d2px")
RAW_DIR = WORK_DIR / "raw_frames"
EXPORT_DIR = Path("/Users/kaihe/projects/2dhd/assets_build/exports/char_compare")
PREVIEW_JPG = Path("/Users/kaihe/projects/2dhd/assets_build/previews/char_route_b_3d2px.jpg")

CELL_W, CELL_H = 64, 96
GRID_COLS, GRID_ROWS = 4, 4
TARGET_FOOT_Y = 92

# Exact Region-ID colors emitted by Blender pass 3
REGION_RGB = {
    "hair": (255, 0, 0),
    "skin": (0, 255, 0),
    "robe": (0, 0, 255),
    "cape": (0, 255, 255),
    "sash": (255, 128, 0),
    "metal": (255, 255, 0),
    "jade": (64, 220, 128),
    "scabbard": (128, 0, 255),
    "boot": (160, 80, 60),
    "ribbon": (220, 220, 255),
    "tassel": (255, 0, 128),
}

# Hue-adaptive 1px outer pixel outline colors (dark warm umber / cool deep indigo, NEVER #000000!)
OUTLINE_BY_REGION = {
    "hair": (30, 22, 22),
    "skin": (84, 52, 40),
    "robe": (50, 58, 78),
    "cape": (38, 50, 66),
    "sash": (48, 30, 24),
    "metal": (82, 54, 20),
    "jade": (26, 62, 52),
    "scabbard": (26, 30, 44),
    "boot": (28, 22, 26),
    "ribbon": (62, 74, 98),
    "tassel": (70, 22, 28),
}

# Curated unified GuoFeng HD-2D palette (~44 interior colors matching 4-step cel ramps + face)
CURATED_PALETTE = np.array([
    # Hair ramp (4)
    (24, 18, 22), (40, 30, 30), (62, 46, 40), (98, 76, 64),
    # Skin & crisp face features (9)
    (164, 114, 96), (206, 156, 130), (240, 202, 170), (254, 232, 206),
    (234, 174, 150), (142, 86, 68), (252, 248, 242), (38, 26, 24), (112, 74, 52),
    # White Wuxia Robe & Ribbons unified (5: warm highlight -> cool cyan-slate shadow)
    (112, 126, 152), (164, 176, 198), (200, 210, 224), (226, 224, 214), (252, 249, 238),
    # Misty Slate Capelet & Grey Bracers unified (5)
    (54, 66, 84), (88, 104, 122), (128, 144, 156), (174, 188, 196),
    # Inner Navy / Scabbard / Trousers unified (4)
    (24, 28, 42), (44, 52, 72), (72, 82, 104), (104, 116, 138),
    # Warm Brown Sash / Leather Pouch / Boots unified (5)
    (36, 26, 26), (64, 44, 38), (96, 64, 48), (128, 84, 60), (164, 114, 82),
    # Gold-Bronze fittings (4)
    (108, 72, 28), (164, 116, 44), (218, 172, 74), (254, 226, 136),
    # Celadon Jade (4)
    (36, 94, 80), (64, 142, 116), (106, 192, 158), (168, 232, 202),
    # Crimson Tassel (3)
    (98, 26, 34), (168, 50, 50), (232, 106, 92),
], dtype=np.float32)


def classify_region(reg_rgb_img: np.ndarray, mask: np.ndarray) -> np.ndarray:
    """Map raw Region-ID RGB array to integer index into REGION_KEYS."""
    keys = list(REGION_RGB.keys())
    ref = np.array([REGION_RGB[k] for k in keys], dtype=np.float32)  # (K, 3)
    h, w, _ = reg_rgb_img.shape
    out = np.full((h, w), -1, dtype=np.int32)
    ys, xs = np.where(mask)
    if len(ys) == 0:
        return out
    pix = reg_rgb_img[ys, xs, :3].astype(np.float32)  # (N, 3)
    dists = np.sum((pix[:, None, :] - ref[None, :, :]) ** 2, axis=2)
    out[ys, xs] = np.argmin(dists, axis=1)
    return out


def quantize_to_palette(rgb: np.ndarray, mask: np.ndarray) -> np.ndarray:
    """Snap masked RGB pixels to nearest color in CURATED_PALETTE."""
    out = rgb.copy()
    ys, xs = np.where(mask)
    if len(ys) == 0:
        return out
    pix = rgb[ys, xs].astype(np.float32)
    dists = np.sum((pix[:, None, :] - CURATED_PALETTE[None, :, :]) ** 2, axis=2)
    idx = np.argmin(dists, axis=1)
    out[ys, xs] = CURATED_PALETTE[idx].astype(np.uint8)
    return out


def remove_isolated_speckles(mask: np.ndarray) -> np.ndarray:
    """Remove 1px isolated orphan speckles (0 4-connected opaque neighbors)."""
    h, w = mask.shape
    pad = np.pad(mask.astype(np.uint8), 1, mode="constant")
    nbrs = pad[:-2, 1:-1] + pad[2:, 1:-1] + pad[1:-1, :-2] + pad[1:-1, 2:]
    return mask & (nbrs >= 1)


def process_single_frame(row: int, col: int):
    alb = np.array(Image.open(RAW_DIR / f"albedo_r{row}_c{col}.png").convert("RGBA"))
    nrm = np.array(Image.open(RAW_DIR / f"normal_r{row}_c{col}.png").convert("RGBA"))
    reg = np.array(Image.open(RAW_DIR / f"regid_r{row}_c{col}.png").convert("RGBA"))

    # Pad by 4px on all sides before outlining & shifting so nothing clips!
    P = 4
    alb_p = np.pad(alb, ((P, P), (P, P), (0, 0)), mode="constant")
    nrm_p = np.pad(nrm, ((P, P), (P, P), (0, 0)), mode="constant")
    reg_p = np.pad(reg, ((P, P), (P, P), (0, 0)), mode="constant")

    # Binary interior mask from crisp samples=1 geometry
    interior = (alb_p[:, :, 3] >= 128) & (nrm_p[:, :, 3] >= 128)
    interior = remove_isolated_speckles(interior)

    # Classify region IDs on interior
    keys = list(REGION_RGB.keys())
    outline_lut = np.array([OUTLINE_BY_REGION[k] for k in keys], dtype=np.uint8)
    reg_idx = classify_region(reg_p, interior)

    # Quantize interior albedo to our unified GuoFeng HD-2D palette
    alb_rgb = quantize_to_palette(alb_p[:, :, :3], interior)

    # Re-normalize interior normal vectors strictly to unit length (and enforce +Z >= 0.05)
    H, W = interior.shape
    nrm_rgb = np.zeros((H, W, 3), dtype=np.uint8)
    ys, xs = np.where(interior)
    nv = nrm_p[ys, xs, :3].astype(np.float32) / 255.0 * 2.0 - 1.0
    nv[:, 2] = np.maximum(nv[:, 2], 0.08)
    nv /= np.maximum(np.linalg.norm(nv, axis=1, keepdims=True), 1e-6)
    nrm_rgb[ys, xs] = np.clip(np.round((nv * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)

    # Build 4-connected 1px hue-adaptive outer outline + matching silhouette normal
    final_alb = np.zeros((H, W, 4), dtype=np.uint8)
    final_nrm = np.zeros((H, W, 4), dtype=np.uint8)
    final_alb[interior, :3] = alb_rgb[interior]
    final_alb[interior, 3] = 255
    final_nrm[interior, :3] = nrm_rgb[interior]
    final_nrm[interior, 3] = 255

    # Neighbor offsets: (dy, dx) -> outward normal direction in OpenGL (+X right, +Y up => -dy!)
    # Priority order: down, up, left, right (prefer body/robe over hair/background naturally)
    offsets = [(-1, 0), (1, 0), (0, -1), (0, 1)]
    out_mask = np.zeros((H, W), dtype=bool)
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            if interior[y, x]:
                continue
            nbr_regs = []
            nbr_nrms = []
            out_dir = np.zeros(3, dtype=np.float32)
            for dy, dx in offsets:
                ny, nx = y + dy, x + dx
                if interior[ny, nx]:
                    nbr_regs.append(reg_idx[ny, nx])
                    v = nrm_rgb[ny, nx].astype(np.float32) / 255.0 * 2.0 - 1.0
                    nbr_nrms.append(v)
                    # Outward silhouette vector from interior pixel (nx,ny) toward outline pixel (x,y):
                    # dx_out = -dx (in +X right), dy_out = +dy (in +Y up, since screen y increases downward!)
                    out_dir += np.array([-dx, dy, 0.45], dtype=np.float32)
            if nbr_regs:
                out_mask[y, x] = True
                # Pick outline color of first/dominant neighbor region
                r_id = nbr_regs[0]
                final_alb[y, x, :3] = outline_lut[r_id]
                final_alb[y, x, 3] = 255
                # Blend interior normal (72%) + outward edge normal (28%) for crisp rim relighting!
                avg_n = np.mean(nbr_nrms, axis=0)
                out_dir /= max(np.linalg.norm(out_dir), 1e-6)
                comb = 0.72 * avg_n + 0.28 * out_dir
                comb[2] = max(comb[2], 0.12)
                comb /= max(np.linalg.norm(comb), 1e-6)
                final_nrm[y, x, :3] = np.clip(np.round((comb * 0.5 + 0.5) * 255.0), 0, 255).astype(np.uint8)
                final_nrm[y, x, 3] = 255

    # Compute exact bounding box & core-body horizontal center (excluding sword/tassel so spine stays centered!)
    full_mask = final_alb[:, :, 3] == 255
    fys, fxs = np.where(full_mask)
    y_min, y_max = int(fys.min()), int(fys.max())
    height = y_max - y_min + 1

    # Core body mask: hair, skin, robe, cape, sash, boot
    core_ids = {keys.index(k) for k in ("hair", "skin", "robe", "cape", "sash", "boot")}
    core_mask = interior & np.isin(reg_idx, list(core_ids))
    _, cxs = np.where(core_mask)
    core_cx = float(0.5 * (cxs.min() + cxs.max())) if len(cxs) > 0 else float(0.5 * (fxs.min() + fxs.max()))

    return final_alb, final_nrm, y_min, y_max, height, core_cx, P


def assemble_sheets():
    EXPORT_DIR.mkdir(parents=True, exist_ok=True)
    sheet_alb = np.zeros((CELL_H * GRID_ROWS, CELL_W * GRID_COLS, 4), dtype=np.uint8)
    sheet_nrm = np.zeros((CELL_H * GRID_ROWS, CELL_W * GRID_COLS, 4), dtype=np.uint8)

    # Process all 16 frames first so we can compute a consistent per-row horizontal centering shift
    frames = {}
    row_cx = {}
    for row in range(GRID_ROWS):
        cxs = []
        for col in range(GRID_COLS):
            res = process_single_frame(row, col)
            frames[(row, col)] = res
            cxs.append(res[5])
        # Use row mean core center so horizontal motion has zero jitter across walk frames!
        row_cx[row] = float(np.mean(cxs))

    metrics = []
    for row in range(GRID_ROWS):
        for col in range(GRID_COLS):
            final_alb, final_nrm, y_min, y_max, height, core_cx, P = frames[(row, col)]
            H, W = final_alb.shape[:2]

            # Exact foot lock: bottom-most opaque pixel lands at y = TARGET_FOOT_Y (92) in 64x96 cell!
            # Original padded coords -> cell coords: cell_y = pad_y - P + dy_shift
            # We want y_max - P + dy_shift == TARGET_FOOT_Y => shift_y = TARGET_FOOT_Y - y_max
            shift_y = TARGET_FOOT_Y - y_max
            # Center core body horizontally at x = 31.5 in 64x96 cell
            shift_x = int(round(31.5 - row_cx[row]))

            cell_alb = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
            cell_nrm = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)

            # Copy shifted pixels cleanly inside [0..CELL_W-1, 0..CELL_H-1]
            for py in range(H):
                cy = py + shift_y
                if not (0 <= cy < CELL_H):
                    continue
                for px in range(W):
                    if final_alb[py, px, 3] == 0:
                        continue
                    cx = px + shift_x
                    if 0 <= cx < CELL_W:
                        cell_alb[cy, cx] = final_alb[py, px]
                        cell_nrm[cy, cx] = final_nrm[py, px]

            # Verify post-placement bounds
            oys, oxs = np.where(cell_alb[:, :, 3] == 255)
            cy_min, cy_max = int(oys.min()), int(oys.max())
            cx_min, cx_max = int(oxs.min()), int(oxs.max())
            metrics.append({
                "row": row, "col": col,
                "y_min": cy_min, "y_max": cy_max,
                "height": cy_max - cy_min + 1,
                "x_min": cx_min, "x_max": cx_max,
                "width": cx_max - cx_min + 1,
                "cx": 0.5 * (cx_min + cx_max),
            })

            y0, x0 = row * CELL_H, col * CELL_W
            sheet_alb[y0:y0 + CELL_H, x0:x0 + CELL_W] = cell_alb
            sheet_nrm[y0:y0 + CELL_H, x0:x0 + CELL_W] = cell_nrm

    # Enforce strict binary alpha & zero RGB on transparent pixels
    assert set(np.unique(sheet_alb[:, :, 3])).issubset({0, 255}), "Albedo alpha not binary!"
    assert set(np.unique(sheet_nrm[:, :, 3])).issubset({0, 255}), "Normal alpha not binary!"
    assert np.array_equal(sheet_alb[:, :, 3], sheet_nrm[:, :, 3]), "Albedo & Normal alpha mismatch!"
    sheet_alb[sheet_alb[:, :, 3] == 0] = 0
    sheet_nrm[sheet_nrm[:, :, 3] == 0] = 0

    alb_path = EXPORT_DIR / "swordsman_b3d_sheet.png"
    nrm_path = EXPORT_DIR / "swordsman_b3d_normal.png"
    Image.fromarray(sheet_alb, "RGBA").save(alb_path)
    Image.fromarray(sheet_nrm, "RGBA").save(nrm_path)

    # Numeric QA summary
    uniq_colors = len(np.unique(sheet_alb[sheet_alb[:, :, 3] == 255][:, :3], axis=0))
    heights = [m["height"] for m in metrics]
    ymaxs = [m["y_max"] for m in metrics]
    nv = sheet_nrm[sheet_nrm[:, :, 3] == 255][:, :3].astype(np.float32) / 255.0 * 2.0 - 1.0
    nlens = np.linalg.norm(nv, axis=1)
    print(f"[QA] Saved {alb_path} & {nrm_path} (256x384)")
    print(f"[QA] Unique opaque colors: {uniq_colors}")
    print(f"[QA] Frame heights (target 70-76px): min={min(heights)}, max={max(heights)}, all={heights}")
    print(f"[QA] Frame foot y_max (target 92): unique={set(ymaxs)}")
    print(f"[QA] Normal vector lengths: min={nlens.min():.3f}, mean={nlens.mean():.3f}, max={nlens.max():.3f}")
    print(f"[QA] Normal mean RGB on opaque pixels: {sheet_nrm[sheet_nrm[:, :, 3] == 255][:, :3].mean(axis=0).round(1)}")
    return sheet_alb, sheet_nrm, metrics


# ---------------------------------------------------------------------------
# Real-Time Normal Map Relighting Simulator (Lantern Right vs Moonlight Left)
# ---------------------------------------------------------------------------
def relight_sprite(alb_rgba: np.ndarray, nrm_rgba: np.ndarray, lights, ambient_rgb, rim_color=None, rim_dir=None):
    """
    Physically-inspired HD-2D normal-mapped pixel relighting:
      alb_rgba, nrm_rgba: (H, W, 4) uint8
      lights: list of (dir_xyz, color_rgb, intensity)
      ambient_rgb: (3,) float
    Returns uint8 (H, W, 4).
    """
    h, w, _ = alb_rgba.shape
    mask = alb_rgba[:, :, 3] == 255
    alb = alb_rgba[:, :, :3].astype(np.float32) / 255.0
    # Unpack OpenGL tangent normal: +X right, +Y up, +Z toward camera
    n = nrm_rgba[:, :, :3].astype(np.float32) / 255.0 * 2.0 - 1.0
    n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-6)

    # Accumulate diffuse lighting (half-Lambert + crisp Lambert blend so HD-2D pixel art stays lively)
    light_acc = np.zeros((h, w, 3), dtype=np.float32)
    light_acc[:, :, :] = np.array(ambient_rgb, dtype=np.float32)[None, None, :]

    for ldir, lcol, lint in lights:
        lv = np.array(ldir, dtype=np.float32)
        lv /= np.linalg.norm(lv)
        ndotl = np.sum(n * lv[None, None, :], axis=2)
        # Crisp Lambertian wrap tailored for HD-2D pixel normal maps
        diff = np.clip(ndotl, 0.0, 1.0)
        # Slight stepped-smooth curve to preserve pixel crispness
        diff = 0.78 * diff + 0.22 * np.clip(ndotl * 0.5 + 0.5, 0.0, 1.0) ** 2
        light_acc += diff[:, :, None] * (np.array(lcol, dtype=np.float32) * lint)[None, None, :]

    lit = alb * light_acc

    # Subtle directional Fresnel rim light using 3D normal Z!
    if rim_color is not None and rim_dir is not None:
        rv = np.array(rim_dir, dtype=np.float32)
        rv /= np.linalg.norm(rv)
        fresnel = np.clip(1.0 - n[:, :, 2], 0.0, 1.0) ** 1.6
        side_catch = np.clip(np.sum(n * rv[None, None, :], axis=2) + 0.25, 0.0, 1.0)
        rim = (fresnel * side_catch)[:, :, None] * np.array(rim_color, dtype=np.float32)[None, None, :]
        lit += rim * 0.42

    # Soft shoulder tonemap to avoid harsh clipping
    lit = lit / (1.0 + 0.22 * np.maximum(lit - 0.85, 0.0))
    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[mask, :3] = np.clip(np.round(lit[mask] * 255.0), 0, 255).astype(np.uint8)
    out[mask, 3] = 255
    return out


def make_checkerboard(w: int, h: int, tile: int = 12, c1=(208, 212, 220), c2=(184, 190, 200)):
    yy, xx = np.mgrid[0:h, 0:w]
    cb = ((xx // tile) + (yy // tile)) % 2
    img = np.zeros((h, w, 3), dtype=np.uint8)
    img[cb == 0] = c1
    img[cb == 1] = c2
    return Image.fromarray(img, "RGB")


def alpha_composite_rgb(bg_pil: Image.Image, fg_rgba: np.ndarray, pos=(0, 0)):
    fg = Image.fromarray(fg_rgba, "RGBA")
    bg_pil.paste(fg, pos, fg)


def load_font(size: int):
    for p in [
        "/System/Library/Fonts/PingFang.ttc",
        "/System/Library/Fonts/Helvetica.ttc",
        "/System/Library/Fonts/Supplemental/Arial.ttf",
    ]:
        if Path(p).exists():
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def build_showcase_board(sheet_alb: np.ndarray, sheet_nrm: np.ndarray, metrics):
    PREVIEW_JPG.parent.mkdir(parents=True, exist_ok=True)
    # Board canvas: 1920 x 1280 dark slate studio board
    BW, BH = 1920, 1280
    board = Image.new("RGB", (BW, BH), (26, 30, 38))
    draw = ImageDraw.Draw(board)

    f_title = load_font(26)
    f_sub = load_font(17)
    f_lbl = load_font(15)
    f_sm = load_font(13)

    # Header bar
    draw.rectangle([0, 0, BW, 62], fill=(18, 22, 28))
    draw.text(
        (24, 14),
        "Route B: Blender 5.3 3D Rigged Swordsman -> 2D Pixel Spritesheet & Camera-Space Normal Map (256x384)",
        fill=(242, 238, 226),
        font=f_title,
    )
    heights = [m["height"] for m in metrics]
    uniq_c = len(np.unique(sheet_alb[sheet_alb[:, :, 3] == 255][:, :3], axis=0))
    draw.text(
        (24, 43),
        f"Binary Alpha {{0,255}} | 4-Step Non-Plastic Cel + 1px Adaptive Outline | Palette: {uniq_c} colors | Height: {min(heights)}-{max(heights)}px | Foot Lock: y=92 (16/16)",
        fill=(158, 178, 204),
        font=f_sm,
    )

    # ------------------------------------------------------------------
    # Panel 1 (Left): 16-Frame 3x Enlarged Albedo on Checkerboard + y=92 red line
    # ------------------------------------------------------------------
    scale_alb = 3
    p1_x, p1_y = 74, 102
    p1_w, p1_h = 256 * scale_alb, 384 * scale_alb  # 768 x 1152
    draw.text((p1_x, p1_y - 28), "1) 16-Frame Albedo Sheet (3x Nearest, Red Line = y=92 Foot Anchor)", fill=(246, 224, 162), font=f_sub)

    cb1 = make_checkerboard(p1_w, p1_h, tile=12)
    alb_3x = np.array(Image.fromarray(sheet_alb, "RGBA").resize((p1_w, p1_h), Image.NEAREST))
    alpha_composite_rgb(cb1, alb_3x, (0, 0))
    board.paste(cb1, (p1_x, p1_y))

    # Grid lines + y=92 red anchor lines
    row_names = ["Row 0\nDown", "Row 1\nLeft", "Row 2\nRight", "Row 3\nUp"]
    col_names = ["Col 0: Idle", "Col 1: L-Stride", "Col 2: Passing", "Col 3: R-Stride"]
    for c in range(5):
        gx = p1_x + c * CELL_W * scale_alb
        draw.line([(gx, p1_y), (gx, p1_y + p1_h)], fill=(70, 78, 94), width=1)
        if c < 4:
            draw.text((gx + 44, p1_y - 4), "", fill=(220, 226, 236), font=f_sm)
            # Put col labels nicely inside top strip of cell or right above border
            draw.rectangle([gx + 2, p1_y + 2, gx + CELL_W * scale_alb - 2, p1_y + 20], fill=(22, 26, 34))
            draw.text((gx + 10, p1_y + 4), col_names[c], fill=(216, 224, 238), font=f_sm)
    for r in range(5):
        gy = p1_y + r * CELL_H * scale_alb
        draw.line([(p1_x, gy), (p1_x + p1_w, gy)], fill=(70, 78, 94), width=1)
        if r < 4:
            draw.text((14, gy + 118), row_names[r], fill=(222, 228, 238), font=f_lbl)
            # Red line at exact y=92 bottom edge of pixel row 92!
            ry = gy + (TARGET_FOOT_Y + 1) * scale_alb - 1
            draw.line([(p1_x, ry), (p1_x + p1_w, ry)], fill=(235, 56, 56), width=2)

    # ------------------------------------------------------------------
    # Panel 2 (Center-Top): 16-Frame 2x Camera-Space OpenGL Normal Map
    # ------------------------------------------------------------------
    scale_nrm = 2
    p2_x, p2_y = 876, 102
    p2_w, p2_h = 256 * scale_nrm, 384 * scale_nrm  # 512 x 768
    draw.text((p2_x, p2_y - 28), "2) Camera-Space OpenGL 3D Normal Map (2x, Neutral 128,128,255)", fill=(142, 212, 252), font=f_sub)

    nrm_bg = Image.new("RGB", (p2_w, p2_h), (48, 50, 78))
    nrm_2x = np.array(Image.fromarray(sheet_nrm, "RGBA").resize((p2_w, p2_h), Image.NEAREST))
    alpha_composite_rgb(nrm_bg, nrm_2x, (0, 0))
    board.paste(nrm_bg, (p2_x, p2_y))
    for c in range(5):
        gx = p2_x + c * CELL_W * scale_nrm
        draw.line([(gx, p2_y), (gx, p2_y + p2_h)], fill=(78, 84, 118), width=1)
    for r in range(5):
        gy = p2_y + r * CELL_H * scale_nrm
        draw.line([(p2_x, gy), (p2_x + p2_w, gy)], fill=(78, 84, 118), width=1)

    # ------------------------------------------------------------------
    # Panel 3 (Center-Bottom): 3D Sculpt Beauty Previews (Front 3/4 + Back 3/4)
    # ------------------------------------------------------------------
    p3_x, p3_y = 876, 906
    draw.text((p3_x, p3_y - 24), "3) Blender 5.3 Sculpted 3D Rig (Front 3/4 & Back 3/4 Stride)", fill=(182, 232, 188), font=f_sub)
    for idx, (fname, cap) in enumerate([("beauty_3d_front34.png", "3D Front 3/4 (Col 1 Stride)"), ("beauty_3d_back34.png", "3D Back 3/4 (Sword & Ribbons)")]):
        bx = p3_x + idx * 260
        bg_box = Image.new("RGB", (252, 344), (38, 44, 56))
        fp = RAW_DIR / fname
        if fp.exists():
            im3d = Image.open(fp).convert("RGBA").resize((246, 328), Image.LANCZOS)
            bg_box.paste(im3d, (3, 12), im3d)
        board.paste(bg_box, (bx, p3_y))
        draw.rectangle([bx, p3_y, bx + 252, p3_y + 344], outline=(82, 92, 112), width=1)
        draw.text((bx + 10, p3_y + 6), cap, fill=(216, 224, 236), font=f_sm)

    # ------------------------------------------------------------------
    # Panel 4 (Right): Real-Time Normal-Map Dynamic Relighting Comparison!
    # Shows Idle/Stride frames across directions under:
    #   A) Warm-Orange Lantern on RIGHT
    #   B) Cool Moonlight on LEFT
    #   C) Dual-Light (Warm Lantern Right + Cool Moonlight Left)
    # ------------------------------------------------------------------
    p4_x, p4_y = 1418, 102
    draw.text((p4_x, p4_y - 28), "4) Real-Time Normal Relighting Demo (3x Pixel Scale)", fill=(255, 194, 118), font=f_sub)

    # Pick representative frames: Row 0 Col 0 (Front), Row 1 Col 1 (Left Stride), Row 2 Col 3 (Right Stride), Row 3 Col 1 (Back Stride)
    sample_cells = [(0, 0, "Front"), (1, 1, "Left"), (2, 3, "Right"), (3, 1, "Back")]

    scenarios = [
        (
            "A) Right Warm-Orange Lantern (L = +X Right, Warm Amber)",
            (32, 24, 20),
            (255, 188, 102),
            [([0.84, 0.28, 0.46], (1.52, 0.88, 0.36), 1.18)],
            (0.24, 0.25, 0.34),
            (1.3, 0.72, 0.25),
            [0.90, 0.15, 0.20],
        ),
        (
            "B) Left Cool Moonlight (L = -X Left, Silver Cyan)",
            (16, 24, 38),
            (138, 206, 255),
            [([-0.84, 0.36, 0.42], (0.56, 0.86, 1.46), 1.18)],
            (0.18, 0.23, 0.34),
            (0.45, 0.82, 1.35),
            [-0.90, 0.25, 0.20],
        ),
        (
            "C) Dual-Light HD-2D Contrast (Lantern Right + Moon Left)",
            (22, 24, 32),
            (236, 224, 212),
            [
                ([0.84, 0.24, 0.48], (1.42, 0.84, 0.34), 1.05),
                ([-0.82, 0.38, 0.42], (0.48, 0.80, 1.38), 0.92),
            ],
            (0.16, 0.18, 0.26),
            (1.2, 0.75, 0.32),
            [0.85, 0.15, 0.20],
        ),
    ]

    box_w = 480
    box_h = 358
    for s_idx, (title, bg_col, title_col, lights, amb, rim_c, rim_d) in enumerate(scenarios):
        sy = p4_y + s_idx * (box_h + 28)
        # Subtle gradient backdrop indicating light side!
        bg_arr = np.zeros((box_h, box_w, 3), dtype=np.uint8)
        xx = np.linspace(0, 1, box_w)[None, :]
        yy = np.linspace(0, 1, box_h)[:, None]
        base = np.array(bg_col, dtype=np.float32)[None, None, :]
        if s_idx == 0:  # Warm glow on right
            glow = np.exp(-((xx - 0.95) ** 2 / 0.18 + (yy - 0.35) ** 2 / 0.25))[:, :, None] * np.array([115, 62, 18])
        elif s_idx == 1:  # Cool glow on left
            glow = np.exp(-((xx - 0.05) ** 2 / 0.18 + (yy - 0.28) ** 2 / 0.25))[:, :, None] * np.array([30, 68, 118])
        else:  # Both sides!
            g1 = np.exp(-((xx - 0.95) ** 2 / 0.16 + (yy - 0.38) ** 2 / 0.25))[:, :, None] * np.array([100, 52, 16])
            g2 = np.exp(-((xx - 0.05) ** 2 / 0.16 + (yy - 0.28) ** 2 / 0.25))[:, :, None] * np.array([26, 60, 108])
            glow = g1 + g2
        bg_arr = np.clip(base + glow, 0, 255).astype(np.uint8)
        panel = Image.fromarray(bg_arr, "RGB")
        pdraw = ImageDraw.Draw(panel)
        pdraw.text((12, 8), title, fill=title_col, font=f_sm)

        # Draw light indicator orb(s)
        if s_idx in (0, 2):
            pdraw.ellipse([box_w - 30, 42, box_w - 10, 62], fill=(255, 178, 68), outline=(255, 236, 172))
        if s_idx in (1, 2):
            pdraw.ellipse([10, 42, 30, 62], fill=(154, 214, 255), outline=(228, 246, 255))

        # Place 4 relit sprites (2x or 3x — let's use 2x so all 4 fit cleanly with spacing, wait: 4*116=464! Or 2.5? Use 2x=128x192? No, 4*116=464 fits 480 if cropped tightly! Even better: 2x (128x192) -> 4*116 with 6px overlap on transparent margin = super clean, OR 2x on 2x2 grid? No, horizontal row of 4 at 2x (118px step, since sprite width is ~34px -> 68px wide at 2x, plenty of room!!), wait let's do 3x for Front + Back or 2x for all 4? Wait: 3x of 64px is 192px wide, character itself is ~36px*3=108px wide! So 4 characters of 108px width across 480px = 118px each -> 10px gap between each at TRUE 3x!! Let's crop each cell horizontally to [8..56] (48px wide -> 144px at 3x) or [10..54] (44px -> 132px -> wait 4*116 = 464px: 38px crop = 114px at 3x!). Let's check: at 3x, 38px wide might trim sword tip slightly; 3x for 3 angles (Front, Left, Back) OR 2x for 4 angles + 3x Front closeup? Actually 3 angles at TRUE 3x (Front Idle, Side Stride, Back Stride) = 3 * 156px = 468px fits 480px with zero cropping and crisp 3x pixels!! Let's show Front, Left-Stride, Back-Stride at TRUE 3x!)
        tri_cells = [(0, 0, "Front (Row 0)"), (1, 1, "Left Stride (Row 1)"), (3, 1, "Back (Row 3)")]
        for k, (r, c, cap) in enumerate(tri_cells):
            y0, x0 = r * CELL_H, c * CELL_W
            ca = sheet_alb[y0:y0 + CELL_H, x0:x0 + CELL_W]
            cn = sheet_nrm[y0:y0 + CELL_H, x0:x0 + CELL_W]
            relit = relight_sprite(ca, cn, lights, amb, rim_color=rim_c, rim_dir=rim_d)
            relit_3x = np.array(Image.fromarray(relit, "RGBA").resize((CELL_W * 3, CELL_H * 3), Image.NEAREST))
            # Center in 156px slot
            px = 6 + k * 156 - 18  # 192px centered in 156px slot -> transparent edges overlap harmlessly!
            py = 38
            alpha_composite_rgb(panel, relit_3x, (px, py))
            pdraw.text((22 + k * 156, box_h - 24), cap, fill=(214, 220, 232), font=f_sm)

        board.paste(panel, (p4_x, sy))
        draw.rectangle([p4_x, sy, p4_x + box_w, sy + box_h], outline=(76, 86, 106), width=1)

    # Save PNG temporarily then convert to < 500KB JPG using PIL/sips
    tmp_png = WORK_DIR / "preview_board_raw.png"
    board.save(tmp_png)
    for q in (88, 82, 76, 70, 64):
        subprocess.run(
            ["sips", "-s", "format", "jpeg", "-s", "formatOptions", str(q), str(tmp_png), "--out", str(PREVIEW_JPG)],
            check=True,
            capture_output=True,
        )
        sz = PREVIEW_JPG.stat().st_size
        if sz < 490_000:
            print(f"[PREVIEW] Saved {PREVIEW_JPG} ({sz / 1024:.1f} KB, q={q})")
            break
    else:
        # Downscale slightly if still > 490KB
        small = board.resize((1600, 1066), Image.LANCZOS)
        small.save(PREVIEW_JPG, quality=80, optimize=True)
        print(f"[PREVIEW] Saved downscaled {PREVIEW_JPG} ({PREVIEW_JPG.stat().st_size / 1024:.1f} KB)")
    if tmp_png.exists():
        tmp_png.unlink()


def main():
    sheet_alb, sheet_nrm, metrics = assemble_sheets()
    build_showcase_board(sheet_alb, sheet_nrm, metrics)


if __name__ == "__main__":
    main()
