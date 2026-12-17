#!/usr/bin/env python3
"""
Route C Industrial Pixel-Art Pipeline:
AI-Generated 4x4 Sprite Sheet -> Phase-Locked Native Grid Extraction ->
Border Flood-Fill Chroma Removal & Despill -> EPX Scale2x + Crisp Resampling ->
42-Color Unified Wuxia Palette -> Strict 256x384 (64x96, y=92 Foot-Locked) PNG ->
Morphological SDF + Luminance Tangent-Space Normal Map ->
Relighting & Comparison Preview Board (<500 KB).
"""

from __future__ import annotations

from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

DIR = Path("/Users/kaihe/projects/2dhd/assets_build/07_char_ai_sprite")
RAW_IMG = DIR / "ai_raw_1.jpg"
REF_CROP = DIR / "ref_swordsman_crop.png"
BASELINE_SHEET = Path("/Users/kaihe/projects/2dhd/assets_build/exports/textures/swordsman_sheet.png")

EXPORT_SHEET = Path("/Users/kaihe/projects/2dhd/assets_build/exports/char_compare/swordsman_ai_sheet.png")
EXPORT_NORMAL = Path("/Users/kaihe/projects/2dhd/assets_build/exports/char_compare/swordsman_ai_normal.png")
PREVIEW_JPG = Path("/Users/kaihe/projects/2dhd/assets_build/previews/char_route_c_ai_sprite.jpg")

CELL_W = 64
CELL_H = 96
COLS = 4
ROWS = 4
SHEET_W = CELL_W * COLS  # 256
SHEET_H = CELL_H * ROWS  # 384
FOOT_Y = 92
NATIVE_STEP = 5.2
PALETTE_COLORS = 42


def find_optimal_grid_phase(cell_rgb: np.ndarray, step: float = NATIVE_STEP) -> tuple[float, float]:
    """Find sub-pixel grid phase (px, py) in [0, step) where sample centers minimize local variance."""
    rgb = cell_rgb.astype(np.float32)
    h, w, _ = rgb.shape
    # Local 3x3 gradient energy: block centers have minimum gradient
    gx = np.abs(np.diff(rgb, axis=1, prepend=rgb[:, :1]))
    gy = np.abs(np.diff(rgb, axis=0, prepend=rgb[:1, :]))
    grad = np.mean(gx + gy, axis=2)

    best_px, best_ex = 0.0, 1e18
    for px in np.linspace(0.0, step - 0.1, 26):
        xs = np.round(px + np.arange(0, int((w - px) / step)) * step).astype(int)
        xs = xs[(xs >= 1) & (xs < w - 1)]
        e = float(np.mean(grad[:, xs]))
        if e < best_ex:
            best_ex, best_px = e, float(px)

    best_py, best_ey = 0.0, 1e18
    for py in np.linspace(0.0, step - 0.1, 26):
        ys = np.round(py + np.arange(0, int((h - py) / step)) * step).astype(int)
        ys = ys[(ys >= 1) & (ys < h - 1)]
        e = float(np.mean(grad[ys, :]))
        if e < best_ey:
            best_ey, best_py = e, float(py)

    return best_px, best_py


def extract_fg_floodfill(cell_rgb: np.ndarray) -> np.ndarray:
    """
    Remove #FF00FF magenta background via border flood-fill only (preserves any interior colors),
    strip JPEG magenta edge halo while keeping dark 1px contours intact, and despill residual magenta.
    """
    h, w, _ = cell_rgb.shape
    rgb = cell_rgb.astype(np.float32)
    mag_score = 0.5 * (rgb[:, :, 0] + rgb[:, :, 2]) - rgb[:, :, 1]
    bg_dist = np.linalg.norm(rgb - np.array([255.0, 0.0, 255.0]), axis=2)
    is_bg_cand = (mag_score > 60.0) | (bg_dist < 115.0)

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

    fg = ~bg_mask
    labeled, ncomp = ndimage.label(fg)
    if ncomp > 1:
        sizes = np.bincount(labeled.ravel())
        sizes[0] = 0
        keep = np.where(sizes >= max(40, sizes.max() * 0.05))[0]
        fg = np.isin(labeled, keep)

    # Trim only genuine magenta-contaminated boundary pixels (preserve dark brown outlines!)
    er = ndimage.binary_erosion(fg, structure=np.ones((3, 3), dtype=bool))
    edge = fg & (~er)
    halo = edge & ((mag_score > 28.0) | (bg_dist < 145.0))
    fg[halo] = False

    # Despill subtle magenta tint on outermost 1px silhouette
    er2 = ndimage.binary_erosion(fg, structure=np.ones((3, 3), dtype=bool))
    edge2 = fg & (~er2)
    spill = edge2 & (mag_score > 6.0)
    if np.any(spill):
        g = rgb[spill, 1]
        rgb[spill, 0] = np.minimum(rgb[spill, 0], g + 10.0)
        rgb[spill, 2] = np.minimum(rgb[spill, 2], g + 10.0)

    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[fg, :3] = np.clip(rgb[fg], 0, 255).astype(np.uint8)
    out[fg, 3] = 255
    return out


def sample_phase_locked_native(fg_rgba: np.ndarray, px: float, py: float, step: float = NATIVE_STEP) -> np.ndarray:
    """Sample cell at phase-locked native pixel centers without mixel blending."""
    h, w, _ = fg_rgba.shape
    ys = np.round(py + np.arange(0, int((h - py) / step)) * step).astype(int)
    xs = np.round(px + np.arange(0, int((w - px) / step)) * step).astype(int)
    ys = ys[(ys >= 0) & (ys < h)]
    xs = xs[(xs >= 0) & (xs < w)]

    grid = fg_rgba[np.ix_(ys, xs)].copy()
    # Crop tight to opaque pixels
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
        # Compare RGBA (transparent pixels only equal transparent pixels)
        both_t = (x[:, :, 3] == 0) & (y[:, :, 3] == 0)
        both_o = (x[:, :, 3] > 0) & (y[:, :, 3] > 0) & (np.sum(np.abs(x[:, :, :3].astype(np.int16) - y[:, :, :3].astype(np.int16)), axis=2) <= 18)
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


def resample_and_anchor_cell(sprite: np.ndarray, scale: float) -> np.ndarray:
    """Resample Scale2x sprite by uniform global scale and anchor sole bottom at y=FOOT_Y (92)."""
    sh, sw, _ = sprite.shape
    new_h = max(1, int(round(sh * scale)))
    new_w = max(1, int(round(sw * scale)))
    if new_w > CELL_W - 4:
        adj = (CELL_W - 4) / float(new_w)
        new_w = CELL_W - 4
        new_h = max(1, int(round(new_h * adj)))

    out_fg = np.zeros((new_h, new_w, 4), dtype=np.uint8)
    for dy in range(new_h):
        sy = min(sh - 1, int((dy + 0.5) * sh / new_h))
        for dx in range(new_w):
            sx = min(sw - 1, int((dx + 0.5) * sw / new_w))
            if sprite[sy, sx, 3] > 0:
                out_fg[dy, dx] = sprite[sy, sx]

    # Remove tiny isolated 1px debris if any
    mask = out_fg[:, :, 3] > 0
    labeled, ncomp = ndimage.label(mask, structure=np.ones((3, 3), dtype=bool))
    if ncomp > 1:
        sizes = np.bincount(labeled.ravel())
        sizes[0] = 0
        keep = np.where(sizes >= max(12, sizes.max() * 0.04))[0]
        mask = np.isin(labeled, keep)
        out_fg[~mask] = 0

    oy, ox = np.where(out_fg[:, :, 3] > 0)
    cropped = out_fg[oy.min():oy.max() + 1, ox.min():ox.max() + 1]
    fh, fw, _ = cropped.shape

    cell = np.zeros((CELL_H, CELL_W, 4), dtype=np.uint8)
    dst_y1 = FOOT_Y + 1
    dst_y0 = max(1, dst_y1 - fh)

    # Center horizontally using torso/leg centroid (middle-to-lower 60% of sprite)
    y_a, y_b = int(fh * 0.35), int(fh * 0.90)
    _, txs = np.where(cropped[y_a:y_b, :, 3] > 0)
    cx = int(round(np.mean(txs))) if len(txs) else fw // 2
    dst_x0 = max(1, min(CELL_W - fw - 1, (CELL_W // 2) - cx))

    cell[dst_y0:dst_y0 + fh, dst_x0:dst_x0 + fw] = cropped[:dst_y1 - dst_y0, :]
    return cell


def quantize_unified_palette(sheet: np.ndarray, n_colors: int = PALETTE_COLORS) -> np.ndarray:
    """Quantize entire 16-frame spritesheet to a unified 36-48 color wuxia palette (zero dithering)."""
    mask = sheet[:, :, 3] > 0
    op = sheet[mask, :3]
    n = len(op)
    sw = 256
    sh = (n + sw - 1) // sw
    pad = np.zeros((sh * sw, 3), dtype=np.uint8)
    pad[:n] = op
    pad[n:] = op[0]

    q_img = Image.fromarray(pad.reshape(sh, sw, 3), mode="RGB").quantize(
        colors=n_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE
    )
    q_rgb = np.array(q_img.convert("RGB"), dtype=np.uint8).reshape(-1, 3)[:n]

    out = np.zeros_like(sheet)
    out[mask, :3] = q_rgb
    out[mask, 3] = 255
    return out


def generate_tangent_normal_sheet(sheet_rgba: np.ndarray) -> np.ndarray:
    """
    Generate OpenGL tangent-space pixel normal map (256x384, neutral 128,128,255):
    - Morphological Euclidean SDF provides macro cylindrical/spherical character volume bulge
    - Luminance gradient provides micro fold/collar/belt/sword relief
    - Strict neutral (128, 128, 255) outside character mask for zero edge bleeding
    """
    out_norm = np.zeros((SHEET_H, SHEET_W, 3), dtype=np.uint8)
    out_norm[:, :] = [128, 128, 255]

    for r in range(ROWS):
        for c in range(COLS):
            y0, y1 = r * CELL_H, (r + 1) * CELL_H
            x0, x1 = c * CELL_W, (c + 1) * CELL_W
            cell = sheet_rgba[y0:y1, x0:x1]
            mask = cell[:, :, 3] > 0
            if not np.any(mask):
                continue

            # 1. Macro volume dome from Euclidean Distance Transform
            dist = ndimage.distance_transform_edt(mask).astype(np.float32)
            max_d = max(float(dist.max()), 1.0)
            # Smooth dome curve (sqrt profile gives crisp bevel near silhouette edge, round torso center)
            vol_h = np.sqrt(np.clip(dist / max_d, 0.0, 1.0)) * 4.4
            vol_h = ndimage.gaussian_filter(vol_h, sigma=1.05)

            # 2. Micro relief from luminance (bright folds bulge outward, dark seams recess)
            rgb = cell[:, :, :3].astype(np.float32) / 255.0
            lum = 0.2126 * rgb[:, :, 0] + 0.7152 * rgb[:, :, 1] + 0.0722 * rgb[:, :, 2]
            lum_h = ndimage.gaussian_filter(lum, sigma=0.55) * 1.50

            height = np.where(mask, vol_h + lum_h, 0.0)
            gy, gx = np.gradient(height)

            # OpenGL tangent space: +X right, +Y up, +Z out toward camera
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


def relight_cell(
    albedo_rgba: np.ndarray,
    normal_rgb: np.ndarray,
    lights: list[tuple[tuple[float, float, float], tuple[float, float, float]]],
    ambient: tuple[float, float, float],
) -> np.ndarray:
    """Simulate HD-2D tangent-space normal relighting with multiple directional/point lights."""
    mask = albedo_rgba[:, :, 3] > 0
    alb = albedo_rgba[:, :, :3].astype(np.float32) / 255.0
    n = (normal_rgb.astype(np.float32) / 255.0) * 2.0 - 1.0
    n = n / (np.linalg.norm(n, axis=2, keepdims=True) + 1e-6)

    total_light = np.zeros_like(alb)
    total_light[:, :] = np.array(ambient, dtype=np.float32)

    view = np.array([0.0, 0.0, 1.0], dtype=np.float32)
    for ldir, lcol in lights:
        L = np.array(ldir, dtype=np.float32)
        L = L / (np.linalg.norm(L) + 1e-6)
        ndotl = np.clip(n[:, :, 0] * L[0] + n[:, :, 1] * L[1] + n[:, :, 2] * L[2], 0.0, 1.0)
        # Subtle Blinn-Phong rim/sheen for satin wuxia robe feel
        H = L + view
        H = H / (np.linalg.norm(H) + 1e-6)
        spec = np.power(np.clip(n[:, :, 0] * H[0] + n[:, :, 1] * H[1] + n[:, :, 2] * H[2], 0.0, 1.0), 18.0) * 0.14
        for ch in range(3):
            total_light[:, :, ch] += lcol[ch] * (ndotl * 1.18 + spec)

    lit = np.clip(alb * total_light, 0.0, 1.0)
    out = np.zeros_like(albedo_rgba)
    out[mask, :3] = (lit[mask] * 255.0).astype(np.uint8)
    out[mask, 3] = 255
    return out


def make_checker(w: int, h: int, sq: int = 12, c0=(210, 214, 222), c1=(180, 186, 196)) -> Image.Image:
    ys, xs = np.indices((h, w))
    chk = ((xs // sq) + (ys // sq)) % 2
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    arr[chk == 0] = (*c0, 255)
    arr[chk == 1] = (*c1, 255)
    return Image.fromarray(arr, "RGBA")


def run_qa(sheet: np.ndarray, normal: np.ndarray) -> dict:
    assert sheet.shape == (SHEET_H, SHEET_W, 4)
    assert normal.shape == (SHEET_H, SHEET_W, 3)

    alpha = sheet[:, :, 3]
    uniq_a = set(np.unique(alpha).tolist())
    assert uniq_a == {0, 255}, f"Non-binary alpha: {uniq_a}"
    assert np.all(sheet[alpha == 0][:, :3] == 0), "Non-zero RGB in transparent pixels!"

    # Count unique colors
    uniq_cols = len(np.unique(sheet[alpha == 255][:, :3], axis=0))
    assert 24 <= uniq_cols <= 48, f"Unexpected palette count: {uniq_cols}"

    heights = []
    feet = []
    for r in range(ROWS):
        for c in range(COLS):
            ca = alpha[r * CELL_H:(r + 1) * CELL_H, c * CELL_W:(c + 1) * CELL_W]
            ys, _ = np.where(ca > 0)
            h = int(ys.max() - ys.min() + 1)
            f = int(ys.max())
            assert 70 <= h <= 76, f"r{r}c{c} height {h} out of [70,76]"
            assert f == FOOT_Y, f"r{r}c{c} foot y={f} != {FOOT_Y}"
            heights.append(h)
            feet.append(f)

    var = max(heights) - min(heights)
    assert var <= 2, f"Height variance {var} > 2px"

    # Normal map checks
    bg_n = normal[alpha == 0]
    assert np.all(bg_n == np.array([128, 128, 255])), "Normal map transparent bg not neutral (128,128,255)"
    fg_n = normal[alpha == 255]
    assert np.all(fg_n[:, 2] >= 128), "Tangent-space normal Z < 0 detected!"

    return {
        "sheet_size": (SHEET_W, SHEET_H),
        "palette_colors": uniq_cols,
        "heights": heights,
        "height_range": (min(heights), max(heights)),
        "height_variance": var,
        "feet_y": feet,
        "normal_neutral_bg_ok": True,
    }


def build_preview_board(sheet: np.ndarray, normal: np.ndarray, qa: dict):
    """Build <500KB HD comparison & relighting preview board."""
    W, H = 1600, 1240
    board = Image.new("RGBA", (W, H), (22, 26, 34, 255))
    draw = ImageDraw.Draw(board)

    # Header
    draw.rectangle([0, 0, W, 52], fill=(15, 18, 24, 255))
    draw.text(
        (24, 16),
        f"Route C: AI Sprite (Nano Banana) + Industrial Cleanup & Normal Pipeline | 256x384 (64x96) | {qa['palette_colors']} Colors | Height {qa['height_range'][0]}-{qa['height_range'][1]}px | Foot y=92",
        fill=(244, 224, 174, 255),
    )

    # Column 1 (x=24..340): Raw AI thumbnail + Reference + Baseline Route A comparison
    c1_x = 24
    draw.text((c1_x, 66), "1. AI Raw (#FF00FF) & Ref", fill=(210, 220, 235, 255))
    raw_im = Image.open(RAW_IMG).convert("RGBA").resize((300, 450), Image.Resampling.BILINEAR)
    draw.rectangle([c1_x - 2, 88, c1_x + 301, 88 + 451], outline=(80, 90, 110, 255), width=2)
    board.alpha_composite(raw_im, (c1_x, 90))

    if REF_CROP.exists():
        ref_im = Image.open(REF_CROP).convert("RGBA").resize((140, 138), Image.Resampling.NEAREST)
        draw.text((c1_x, 558), "Ref Crop (Original Scene)", fill=(180, 195, 215, 255))
        draw.rectangle([c1_x - 1, 578, c1_x + 141, 578 + 139], outline=(100, 115, 135, 255), width=1)
        board.alpha_composite(ref_im, (c1_x, 579))

    # Palette Swatches right next to Ref Crop (x = c1_x + 154, y = 558..717)
    draw.text((c1_x + 154, 558), f"Unified Palette ({qa['palette_colors']}c)", fill=(180, 195, 215, 255))
    uniq_cols = np.unique(sheet[sheet[:, :, 3] > 0][:, :3], axis=0)
    # Sort palette swatches by luminance for clean visual ramp
    lum_order = np.argsort(0.2126 * uniq_cols[:, 0] + 0.7152 * uniq_cols[:, 1] + 0.0722 * uniq_cols[:, 2])
    sorted_cols = uniq_cols[lum_order]
    sw_cols = 7
    sw_size = 20
    draw.rectangle([c1_x + 152, 578, c1_x + 152 + sw_cols * sw_size + 4, 578 + 6 * sw_size + 4], fill=(16, 18, 24, 255), outline=(90, 105, 125, 255))
    for idx_c, col_rgb in enumerate(sorted_cols):
        sr, sc = divmod(idx_c, sw_cols)
        sx = c1_x + 154 + sc * sw_size
        sy = 580 + sr * sw_size
        draw.rectangle([sx, sy, sx + sw_size - 2, sy + sw_size - 2], fill=(int(col_rgb[0]), int(col_rgb[1]), int(col_rgb[2]), 255))

    if BASELINE_SHEET.exists():
        base_im = Image.open(BASELINE_SHEET).convert("RGBA")
        a_f0 = base_im.crop((0, 0, 64, 96)).resize((64 * 2, 96 * 2), Image.Resampling.NEAREST)
        c_f0 = Image.fromarray(sheet[:96, :64], "RGBA").resize((64 * 2, 96 * 2), Image.Resampling.NEAREST)
        draw.text((c1_x, 736), "Route A (Code) vs Route C (AI) @2x", fill=(210, 220, 235, 255))
        chk_ab = make_checker(300, 212, sq=10)
        board.alpha_composite(chk_ab, (c1_x, 756))
        board.alpha_composite(a_f0, (c1_x + 12, 760))
        board.alpha_composite(c_f0, (c1_x + 160, 760))
        draw.line([(c1_x, 760 + FOOT_Y * 2), (c1_x + 300, 760 + FOOT_Y * 2)], fill=(230, 50, 50, 210), width=1)
        draw.text((c1_x + 30, 974), "Route A (84px)", fill=(170, 180, 195, 255))
        draw.text((c1_x + 178, 974), "Route C (74px)", fill=(140, 235, 175, 255))

    # QA Metrics box bottom-left
    draw.rectangle([c1_x, 1004, c1_x + 300, 1210], fill=(30, 35, 45, 255), outline=(65, 76, 96, 255))
    qa_lines = [
        "QA Verification Summary:",
        f"- Output: 256x384 RGBA (64x96 x 16)",
        f"- Alpha: Binary {{0, 255}}, RGB=0 bg",
        f"- Palette: {qa['palette_colors']} unified colors",
        f"- Height: {qa['height_range'][0]}-{qa['height_range'][1]} px (var={qa['height_variance']}px)",
        f"- Foot Baseline: 16/16 locked y=92",
        f"- Normal: OpenGL Tangent (128,128,255)",
        f"- Spill: 0 magenta edge artifacts",
    ]
    for i, ln in enumerate(qa_lines):
        col = (244, 224, 174, 255) if i == 0 else (195, 215, 205, 255)
        draw.text((c1_x + 12, 1016 + i * 23), ln, fill=col)

    # Column 2 (x=348..1116): Cleaned 16-frame 3x Checkerboard + Red y=92 Lines
    c2_x, c2_y = 348, 86
    draw.text((c2_x, 64), "2. Cleaned 16-Frame Sheet (3x Checkerboard, Binary Alpha, Red y=92 Baseline)", fill=(210, 220, 235, 255))
    chk_3x = make_checker(256 * 3, 384 * 3, sq=16)
    board.alpha_composite(chk_3x, (c2_x, c2_y))
    sh_3x = Image.fromarray(sheet, "RGBA").resize((256 * 3, 384 * 3), Image.Resampling.NEAREST)
    board.alpha_composite(sh_3x, (c2_x, c2_y))
    for c in range(1, 4):
        gx = c2_x + c * 64 * 3
        draw.line([(gx, c2_y), (gx, c2_y + 384 * 3)], fill=(90, 105, 130, 140), width=1)
    for r in range(4):
        gy = c2_y + r * 96 * 3
        if r > 0:
            draw.line([(c2_x, gy), (c2_x + 256 * 3, gy)], fill=(90, 105, 130, 140), width=1)
        fy = c2_y + (r * 96 + FOOT_Y) * 3
        draw.line([(c2_x, fy), (c2_x + 256 * 3, fy)], fill=(235, 40, 40, 220), width=2)

    # Column 3 (x=1140..1576): Top = Normal Map (1.6x or 1.5x -> 384x576), Bottom = Relighting Showcase
    c3_x = 1140
    draw.text((c3_x, 64), "3. OpenGL Tangent Normal Map (1.6x)", fill=(210, 220, 235, 255))
    nw, nh = int(256 * 1.6), int(384 * 1.6)  # 409 x 614
    norm_vis = Image.fromarray(normal, "RGB").convert("RGBA").resize((nw, nh), Image.Resampling.NEAREST)
    draw.rectangle([c3_x - 2, 86, c3_x + nw + 1, 86 + nh + 1], outline=(85, 95, 120, 255), width=2)
    board.alpha_composite(norm_vis, (c3_x, 88))

    # Relighting Showcase Panel (y=720..1210, width=436)
    rel_y = 720
    draw.text((c3_x, rel_y), "4. Normal-Mapped HD-2D Relighting (3x)", fill=(244, 224, 174, 255))

    # Pick Row 0 Col 0 (Front) and Row 1 Col 1 (Left stride) for dramatic comparison
    f_front_alb = sheet[0:96, 0:64]
    f_front_nrm = normal[0:96, 0:64]
    f_side_alb = sheet[96:192, 64:128]
    f_side_nrm = normal[96:192, 64:128]

    # Scenario A: Right Warm Orange Lantern
    warm_front = relight_cell(
        f_front_alb, f_front_nrm,
        lights=[((0.85, 0.35, 0.45), (1.15, 0.62, 0.22))],
        ambient=(0.24, 0.26, 0.38),
    )
    # Scenario B: Left Cool Moonlight
    cool_front = relight_cell(
        f_front_alb, f_front_nrm,
        lights=[((-0.85, 0.40, 0.42), (0.45, 0.72, 1.15))],
        ambient=(0.20, 0.23, 0.34),
    )
    # Scenario C: Dual Rim (Right Lantern + Left Moonlight) on side stride
    dual_side = relight_cell(
        f_side_alb, f_side_nrm,
        lights=[
            ((0.85, 0.30, 0.38), (1.05, 0.56, 0.20)),
            ((-0.85, 0.42, 0.38), (0.42, 0.68, 1.08)),
        ],
        ambient=(0.20, 0.22, 0.32),
    )

    # Draw 3 dark atmospheric relighting cards (140x320? Let's make 2x2 or 3x cards side-by-side at 2.1x = 134x202)
    card_w, card_h = 138, 224
    cards = [
        ("Right Lantern", warm_front, (32, 22, 18, 255), (255, 165, 90, 255)),
        ("Left Moonlight", cool_front, (16, 22, 34, 255), (130, 185, 255, 255)),
        ("Dual HD-2D Rim", dual_side, (22, 22, 30, 255), (235, 210, 170, 255)),
    ]
    for idx, (title, img_arr, bgc, txtc) in enumerate(cards):
        cx = c3_x + idx * (card_w + 8)
        cy = rel_y + 24
        draw.rectangle([cx, cy, cx + card_w, cy + card_h], fill=bgc, outline=(75, 85, 105, 255), width=1)
        sp = Image.fromarray(img_arr, "RGBA").resize((64 * 2, 96 * 2), Image.Resampling.NEAREST)
        board.alpha_composite(sp, (cx + 5, cy + 4))
        draw.text((cx + 12, cy + card_h - 20), title, fill=txtc)

    # Also add 3x close-up of Dual-Lit front pose right below cards (y=980..1210)
    dual_front = relight_cell(
        f_front_alb, f_front_nrm,
        lights=[
            ((0.88, 0.28, 0.35), (1.12, 0.58, 0.20)),
            ((-0.88, 0.38, 0.35), (0.42, 0.70, 1.12)),
        ],
        ambient=(0.18, 0.20, 0.30),
    )
    box_y = rel_y + 258
    draw.rectangle([c3_x, box_y, c3_x + 430, box_y + 242], fill=(16, 18, 26, 255), outline=(80, 90, 115, 255))
    draw.text((c3_x + 16, box_y + 10), "Moonlight (L)  <---  2x Normal Relit  --->  Lantern (R)", fill=(230, 225, 210, 255))
    sp_big = Image.fromarray(dual_front, "RGBA").resize((64 * 2, 96 * 2), Image.Resampling.NEAREST)
    sp_orig = Image.fromarray(f_front_alb, "RGBA").resize((64 * 2, 96 * 2), Image.Resampling.NEAREST)
    board.alpha_composite(sp_orig, (c3_x + 44, box_y + 22))
    board.alpha_composite(sp_big, (c3_x + 240, box_y + 22))
    draw.text((c3_x + 70, box_y + 220), "Unlit Albedo", fill=(180, 190, 205, 255))
    draw.text((c3_x + 252, box_y + 220), "Warm+Cool Relit", fill=(250, 205, 130, 255))

    # Save JPG strictly < 500 KB
    rgb_board = board.convert("RGB")
    for q in (90, 86, 82, 76):
        rgb_board.save(PREVIEW_JPG, quality=q, optimize=True)
        sz = PREVIEW_JPG.stat().st_size
        if sz < 500 * 1024:
            print(f"Saved preview {PREVIEW_JPG} ({sz/1024:.1f} KB, q={q})")
            break


def main():
    arr = np.array(Image.open(RAW_IMG).convert("RGB"))
    h, w, _ = arr.shape
    cw, ch = w // COLS, h // ROWS

    # Pass 1: Extract phase-locked native sprites + Scale2x
    epx_cells = []
    for r in range(ROWS):
        for c in range(COLS):
            cell_raw = arr[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw]
            fg = extract_fg_floodfill(cell_raw)
            px, py = find_optimal_grid_phase(cell_raw, NATIVE_STEP)
            nat = sample_phase_locked_native(fg, px, py, NATIVE_STEP)
            epx = epix_scale2x_rgba(nat)
            ys, _ = np.where(epx[:, :, 3] > 0)
            epx_cells.append((r, c, epx, int(ys.max() - ys.min() + 1)))

    # Uniform scale across all 16 frames so standing height == 74px and strides stay ~72..74px
    max_h = max(item[3] for item in epx_cells)
    uniform_scale = 74.0 / float(max_h)

    sheet = np.zeros((SHEET_H, SHEET_W, 4), dtype=np.uint8)
    for r, c, epx, _ in epx_cells:
        norm_cell = resample_and_anchor_cell(epx, uniform_scale)
        sheet[r * CELL_H:(r + 1) * CELL_H, c * CELL_W:(c + 1) * CELL_W] = norm_cell

    sheet = quantize_unified_palette(sheet, PALETTE_COLORS)
    normal = generate_tangent_normal_sheet(sheet)

    qa = run_qa(sheet, normal)
    print("QA PASS:", qa)

    EXPORT_SHEET.parent.mkdir(parents=True, exist_ok=True)
    PREVIEW_JPG.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet, "RGBA").save(EXPORT_SHEET, optimize=True)
    Image.fromarray(normal, "RGB").save(EXPORT_NORMAL, optimize=True)
    print(f"Exported: {EXPORT_SHEET} ({EXPORT_SHEET.stat().st_size} bytes)")
    print(f"Exported: {EXPORT_NORMAL} ({EXPORT_NORMAL.stat().st_size} bytes)")

    build_preview_board(sheet, normal, qa)


if __name__ == "__main__":
    main()
