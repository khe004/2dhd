#!/usr/bin/env python3
"""
Generate high-resolution stylized HD-2D face albedo & feature protection mask
for UV-mapped projection onto the sculpted 3D swordsman head (Round 2 polished).
"""

from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

OUT_DIR = Path("/Users/kaihe/projects/2dhd/assets_build/06_char_3d2px/textures")


def draw_ellipse_aa(img_arr, cx, cy, rx, ry, color, alpha=1.0, tilt=0.0):
    h, w, _ = img_arr.shape
    y0 = max(0, int(cy - max(rx, ry) - 4))
    y1 = min(h, int(cy + max(rx, ry) + 5))
    x0 = max(0, int(cx - max(rx, ry) - 4))
    x1 = min(w, int(cx + max(rx, ry) + 5))
    yy, xx = np.mgrid[y0:y1, x0:x1]
    dx = xx - cx
    dy = yy - cy
    ct, st = np.cos(tilt), np.sin(tilt)
    ux = dx * ct + dy * st
    uy = -dx * st + dy * ct
    d = (ux / rx) ** 2 + (uy / ry) ** 2
    mask = np.clip((1.0 - d) * 6.0, 0.0, 1.0) * alpha
    col = np.array(color, dtype=np.float32)
    region = img_arr[y0:y1, x0:x1]
    region[:, :, :3] = region[:, :, :3] * (1.0 - mask[:, :, None]) + col[None, None, :] * mask[:, :, None]


def generate_face_textures(size=512):
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    skin_base = np.array([242, 206, 174], dtype=np.float32)
    albedo = np.zeros((size, size, 4), dtype=np.float32)
    albedo[:, :, :3] = skin_base
    albedo[:, :, 3] = 255.0

    feat_mask = np.zeros((size, size, 4), dtype=np.float32)
    feat_mask[:, :, 3] = 255.0

    # Slightly lower & wider eye placement so bangs never cover eyebrows and side profile shows eye crisply!
    eye_y = 0.598 * size
    eye_dx = 0.146 * size  # ~26.3 deg azimuth -> crisp front gaze + clearly visible side profile eye!

    # Warm subtle peach cheek tint
    for sgn in (-1, 1):
        cx = 0.5 * size + sgn * (eye_dx + 0.048 * size)
        cy = eye_y + 0.098 * size
        draw_ellipse_aa(albedo, cx, cy, 0.064 * size, 0.036 * size, (234, 166, 144), alpha=0.38)

    # Subtle nose bridge & tip hint
    nose_x = 0.5 * size
    nose_y = eye_y + 0.088 * size
    draw_ellipse_aa(albedo, nose_x, nose_y - 0.015 * size, 0.016 * size, 0.026 * size, (254, 232, 206), alpha=0.50)
    draw_ellipse_aa(albedo, nose_x, nose_y + 0.014 * size, 0.014 * size, 0.010 * size, (196, 144, 118), alpha=0.65)

    mouth_y = eye_y + 0.178 * size
    pil_alb = Image.fromarray(np.clip(albedo, 0, 255).astype(np.uint8), "RGBA")
    pil_msk = Image.fromarray(np.clip(feat_mask, 0, 255).astype(np.uint8), "RGBA")
    da = ImageDraw.Draw(pil_alb)
    dm = ImageDraw.Draw(pil_msk)

    # Calm heroic wuxia mouth
    mw = 0.054 * size
    pts_m = [
        (nose_x - mw, mouth_y - 2),
        (nose_x - mw * 0.35, mouth_y + 2),
        (nose_x + mw * 0.35, mouth_y + 2),
        (nose_x + mw, mouth_y - 2),
    ]
    da.line(pts_m, fill=(142, 86, 68, 255), width=max(6, size // 78))
    dm.line(pts_m, fill=(190, 190, 190, 255), width=max(6, size // 78))

    # Stylized 《逸剑风云决》/HD-2D tall expressive wuxia eyes
    for sgn in (-1, 1):
        ex = 0.5 * size + sgn * eye_dx
        ey = eye_y
        ew = 0.072 * size
        eh = 0.078 * size

        # Clean sclera
        sclera_box = [ex - ew, ey - eh * 0.85, ex + ew, ey + eh * 0.88]
        da.rounded_rectangle(sclera_box, radius=int(ew * 0.42), fill=(252, 248, 242, 255))
        dm.rounded_rectangle(sclera_box, radius=int(ew * 0.42), fill=(255, 255, 255, 255))

        # Deep expressive iris (slightly inward gaze for natural focus)
        ix = ex - sgn * (0.008 * size)
        iy = ey + 0.004 * size
        iw = 0.052 * size
        ih = 0.068 * size
        da.ellipse([ix - iw, iy - ih, ix + iw, iy + ih], fill=(38, 26, 24, 255))

        # Warm chestnut lower iris ring
        da.ellipse(
            [ix - iw * 0.72, iy + ih * 0.05, ix + iw * 0.72, iy + ih * 0.88],
            fill=(112, 74, 52, 255),
        )
        # Deep ink pupil
        pw, ph = iw * 0.48, ih * 0.48
        da.ellipse([ix - pw, iy - ph * 0.78, ix + pw, iy + ph * 0.78], fill=(22, 16, 18, 255))

        # Crisp upper-left catchlight (reads as 1 crisp bright highlight pixel at 64x96!)
        cx1 = ix - 0.017 * size
        cy1 = iy - 0.025 * size
        cr1 = 0.020 * size
        da.ellipse([cx1 - cr1, cy1 - cr1, cx1 + cr1, cy1 + cr1], fill=(255, 253, 248, 255))

        # Bold crisp upper eyelash arch
        lash_pts = [
            (ex - sgn * ew * 0.98, ey - eh * 0.50),
            (ex - sgn * ew * 0.18, ey - eh * 0.88),
            (ex + sgn * ew * 0.68, ey - eh * 0.82),
            (ex + sgn * ew * 1.12, ey - eh * 0.52),
        ]
        da.line(lash_pts, fill=(28, 18, 18, 255), width=max(11, size // 40))
        dm.line(lash_pts, fill=(255, 255, 255, 255), width=max(11, size // 40))

        # Heroic sword-eyebrow (剑眉) positioned cleanly below bangs!
        by = ey - eh * 1.38
        brow_pts = [
            (ex - sgn * ew * 0.90, by + 0.014 * size),
            (ex + sgn * ew * 0.15, by - 0.008 * size),
            (ex + sgn * ew * 1.08, by - 0.020 * size),
        ]
        da.line(brow_pts, fill=(40, 26, 22, 255), width=max(11, size // 42))
        dm.line(brow_pts, fill=(255, 255, 255, 255), width=max(11, size // 42))

    alb_path = OUT_DIR / "face_albedo.png"
    msk_path = OUT_DIR / "face_mask.png"
    pil_alb.save(alb_path)
    pil_msk.save(msk_path)
    print(f"Saved polished Round 2 face textures: {alb_path}, {msk_path}")


if __name__ == "__main__":
    generate_face_textures(512)
