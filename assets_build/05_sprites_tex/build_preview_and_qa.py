#!/usr/bin/env python3
"""
Verify all 9 exported PNGs in /Users/kaihe/projects/2dhd/assets_build/exports/textures/
against parts.json contracts and render checkerboard overview board
/Users/kaihe/projects/2dhd/assets_build/previews/05_sprites_tex_preview.jpg (<500 KB).
"""

from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

EXPORTS_DIR = Path("/Users/kaihe/projects/2dhd/assets_build/exports/textures")
PREVIEW_PATH = Path("/Users/kaihe/projects/2dhd/assets_build/previews/05_sprites_tex_preview.jpg")

EXPECTED_SPECS = {
    "swordsman_sheet.png": (256, 384),
    "plaque_cuihu.png": (256, 80),
    "lotus_flower.png": (128, 128),
    "lotus_bud.png": (96, 128),
    "lotus_pad.png": (128, 128),
    "willow_leaves.png": (128, 256),
    "bamboo_leaves.png": (128, 128),
    "shrub_leaves.png": (128, 128),
    "bush_fg.png": (256, 192),
}


def make_checkerboard(w: int, h: int, sq: int = 16) -> Image.Image:
    ys, xs = np.indices((h, w))
    chk = ((xs // sq) + (ys // sq)) % 2
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    arr[chk == 0] = (206, 210, 216, 255)
    arr[chk == 1] = (172, 178, 186, 255)
    return Image.fromarray(arr, "RGBA")


def run_qa() -> dict:
    results = {}
    for fname, exp_size in EXPECTED_SPECS.items():
        p = EXPORTS_DIR / fname
        assert p.exists(), f"Missing export: {p}"
        im = Image.open(p)
        assert im.size == exp_size, f"{fname} size {im.size} != {exp_size}"
        assert im.mode == "RGBA", f"{fname} mode {im.mode} != RGBA"
        arr = np.array(im)
        alpha = arr[:, :, 3]
        uniq_a = set(np.unique(alpha).tolist())
        assert uniq_a.issubset({0, 255}), f"{fname} has non-binary alpha: {sorted(uniq_a)}"
        if 0 in uniq_a:
            transp_rgb = arr[alpha == 0][:, :3]
            assert np.all(transp_rgb == 0), f"{fname} has non-zero RGB in transparent pixels!"

        info = {"size": im.size, "alpha_values": sorted(uniq_a), "opaque_pct": round(float((alpha == 255).mean() * 100), 1)}
        if fname == "swordsman_sheet.png":
            feet_ys = []
            for r in range(4):
                for c in range(4):
                    cell_a = alpha[r * 96:(r + 1) * 96, c * 64:(c + 1) * 64]
                    ys, _ = np.where(cell_a > 0)
                    assert ys.max() == 92, f"swordsman r{r}c{c} bottom={ys.max()} != 92"
                    feet_ys.append(int(ys.max()))
            info["feet_y_all_16"] = feet_ys
        if fname == "willow_leaves.png":
            top_band = (alpha[:12, :] == 255).mean() * 100
            edge_top = (alpha[:30, :18] == 255).sum() + (alpha[:30, -18:] == 255).sum()
            assert edge_top == 0, f"willow_leaves has hard top-corner pixels: {edge_top}"
            info["top_12px_opaque_pct"] = round(float(top_band), 2)
        results[fname] = info
        print(f"QA PASS: {fname:20s} {info}")
    return results


def build_preview():
    imgs = {fname: Image.open(EXPORTS_DIR / fname) for fname in EXPECTED_SPECS}

    # Canvas: Left column = 3x Swordsman Sheet (768 x 1152 + header),
    # Right column = 1:1 textures + 2x plaque closeup
    W, H = 1480, 1260
    board = make_checkerboard(W, H, sq=16)
    draw = ImageDraw.Draw(board)

    # Subtle dark header bar
    draw.rectangle([0, 0, W, 44], fill=(28, 32, 38, 255))
    draw.text((20, 14), "Cuihu Teahouse (05_sprites_tex) - Commercial HD-2D Sprites & Foliage QA Board (Binary Alpha 0/255)", fill=(242, 232, 200, 255))

    # Left panel: Swordsman 3x (768x1152)
    sx0, sy0 = 64, 84
    sw3 = imgs["swordsman_sheet.png"].resize((256 * 3, 384 * 3), Image.Resampling.NEAREST)
    draw.rectangle([sx0 - 2, sy0 - 2, sx0 + 768 + 1, sy0 + 1152 + 1], outline=(50, 56, 66, 255), width=2)
    board.alpha_composite(sw3, (sx0, sy0))

    # Grid lines & row/col labels + y=92 baseline guides
    col_labels = ["Col 0: Idle", "Col 1: Walk 1", "Col 2: Walk 2", "Col 3: Walk 3"]
    row_labels = ["Row 0\nDown", "Row 1\nLeft", "Row 2\nRight", "Row 3\nUp"]
    for c in range(4):
        cx = sx0 + c * 192
        draw.text((cx + 52, sy0 - 22), col_labels[c], fill=(24, 28, 34, 255))
        if c > 0:
            draw.line([(cx, sy0), (cx, sy0 + 1152)], fill=(90, 100, 120, 160), width=1)
    for r in range(4):
        ry = sy0 + r * 288
        draw.text((8, ry + 120), row_labels[r], fill=(24, 28, 34, 255))
        if r > 0:
            draw.line([(sx0, ry), (sx0 + 768, ry)], fill=(90, 100, 120, 160), width=1)
        # y=92 anchor guide
        gy = ry + 92 * 3
        draw.line([(sx0, gy), (sx0 + 768, gy)], fill=(220, 48, 48, 190), width=1)
    draw.text((sx0, sy0 + 1156), "swordsman_sheet.png (256x384 -> shown 3x, red line = y=92 anchor)", fill=(24, 28, 34, 255))

    # Right panel: 1:1 exact textures + 2x plaque inspect
    rx0 = 880
    # 1. Plaque 1:1 + 2x
    draw.text((rx0, 66), "plaque_cuihu.png (256x80) - 1:1 & 2x crispness check", fill=(24, 28, 34, 255))
    board.alpha_composite(imgs["plaque_cuihu.png"], (rx0, 84))
    plaque_2x = imgs["plaque_cuihu.png"].resize((512, 160), Image.Resampling.NEAREST)
    board.alpha_composite(plaque_2x, (rx0, 178))

    # 2. Lotus & Bamboo & Shrub 1:1 row
    ry_mid = 376
    items_row1 = [
        ("lotus_flower.png", rx0, ry_mid),
        ("lotus_bud.png", rx0 + 150, ry_mid),
        ("lotus_pad.png", rx0 + 270, ry_mid),
        ("bamboo_leaves.png", rx0 + 420, ry_mid),
    ]
    for fname, px, py in items_row1:
        im = imgs[fname]
        draw.text((px, py - 18), f"{fname} {im.size}", fill=(24, 28, 34, 255))
        board.alpha_composite(im, (px, py))

    # 3. Shrub, Bush FG, Willow 1:1 row
    ry_bot = 550
    draw.text((rx0, ry_bot - 18), "shrub_leaves.png (128x128)", fill=(24, 28, 34, 255))
    board.alpha_composite(imgs["shrub_leaves.png"], (rx0, ry_bot))

    draw.text((rx0 + 160, ry_bot - 18), "bush_fg.png (256x192)", fill=(24, 28, 34, 255))
    board.alpha_composite(imgs["bush_fg.png"], (rx0 + 160, ry_bot))

    draw.text((rx0 + 440, ry_bot - 18), "willow_leaves.png (128x256)", fill=(24, 28, 34, 255))
    board.alpha_composite(imgs["willow_leaves.png"], (rx0 + 440, ry_bot))

    # 4. Also show 2x zoomed foliage samples in bottom-right for crisp pixel verification
    ry_zoom = 840
    draw.text((rx0, ry_zoom - 22), "2x Nearest Detail Check (Lotus, Bamboo, Willow Top Arch)", fill=(24, 28, 34, 255))
    board.alpha_composite(imgs["lotus_flower.png"].resize((256, 256), Image.Resampling.NEAREST), (rx0, ry_zoom))
    board.alpha_composite(imgs["bamboo_leaves.png"].resize((256, 256), Image.Resampling.NEAREST), (rx0 + 270, ry_zoom))
    # Top 160px of willow at 2x to verify arched natural crown
    willow_top = imgs["willow_leaves.png"].crop((0, 0, 128, 160)).resize((256, 320), Image.Resampling.NEAREST)
    # Wait: keep inside 1480 width: rx0=880, +270=1150, +256=1406 -> fits! Wait: let's place willow top at (rx0, 1110)? Or resize slightly smaller.
    # Actually let's check height: ry_zoom=840 + 256 = 1096 < 1260! Put willow top crop 128x160 at 1.5x or put all 3 cleanly:
    # lotus 2x (200x200? no, keep integer 2x!) -> use 128*2=256 at y=840, and willow top (128x128) 2x at x=880+536? 880+536+256=1672 > 1480!
    # So let's widen canvas W=1680!
    W2, H2 = 1680, 1260
    board2 = make_checkerboard(W2, H2, sq=16)
    board2.paste(board, (0, 0))
    draw2 = ImageDraw.Draw(board2)
    draw2.rectangle([W, 0, W2, 44], fill=(28, 32, 38, 255))
    willow_top_crop = imgs["willow_leaves.png"].crop((0, 0, 128, 160)).resize((256, 320), Image.Resampling.NEAREST)
    board2.alpha_composite(willow_top_crop, (rx0 + 540, ry_zoom))

    PREVIEW_PATH.parent.mkdir(parents=True, exist_ok=True)
    # Save JPG under 500 KB
    for q in (88, 82, 76, 70):
        board2.convert("RGB").save(PREVIEW_PATH, "JPEG", quality=q, optimize=True)
        kb = PREVIEW_PATH.stat().st_size / 1024.0
        if kb < 500:
            print(f"Saved {PREVIEW_PATH} ({board2.size}, q={q}, {kb:.1f} KB)")
            break


if __name__ == "__main__":
    run_qa()
    build_preview()
