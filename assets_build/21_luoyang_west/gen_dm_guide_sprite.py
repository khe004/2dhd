#!/usr/bin/env python3
"""生成洛阳西坊偏巷暗市无名接引人像素精灵表与 OpenGL 法线图。

严格遵循项目角色像素规范：
  - 256x384 RGBA (4x4, 每格 64x96), rows = [front, left, right, back]
  - foot_y = 92, 二值 alpha {0, 255}, 透明像素 RGB=(0,0,0)
  - 低饱和国风暗巷配色 (HSV S <= 0.48), 玄青斗篷 + 宽檐暗竹斗笠 + 遮面玄巾 + 竹杖
  - 独立轮廓与配色，绝不撞脸具名 NPC
  - 使用 tools/hd2d/sprite/sprite_tool.py 生成 OpenGL 切线空间法线
"""
from __future__ import annotations

from pathlib import Path
import sys

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
TEX_DIR = ROOT / "demos/godot-cuihu/assets/textures"
OUT_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "tools/hd2d/sprite"))
from sprite_tool import normal_for_cell  # noqa: E402

CELL_W, CELL_H = 64, 96
COLS, ROWS = 4, 4
FOOT_Y = 92
OUTLINE = (24, 24, 28)


def rgb_to_hsv(rgb_u8: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    f = rgb_u8.astype(np.float32) / 255.0
    r, g, b = f[..., 0], f[..., 1], f[..., 2]
    cmax = np.maximum(np.maximum(r, g), b)
    cmin = np.minimum(np.minimum(r, g), b)
    d = cmax - cmin
    h = np.zeros_like(cmax)
    m = d > 1e-6
    rm = m & (cmax == r)
    gm = m & (cmax == g)
    bm = m & (cmax == b)
    h[rm] = ((g[rm] - b[rm]) / d[rm]) % 6.0
    h[gm] = ((b[gm] - r[gm]) / d[gm]) + 2.0
    h[bm] = ((r[bm] - g[bm]) / d[bm]) + 4.0
    h /= 6.0
    s = np.where(cmax > 1e-6, d / np.maximum(cmax, 1e-6), 0.0)
    return h, s, cmax


def hsv_to_rgb_u8(h: np.ndarray, s: np.ndarray, v: np.ndarray) -> np.ndarray:
    h = h % 1.0
    s = np.clip(s, 0.0, 0.48)
    v = np.clip(v, 0.0, 0.85)
    i = np.floor(h * 6.0).astype(np.int32)
    f = h * 6.0 - i
    p = v * (1.0 - s)
    q = v * (1.0 - f * s)
    t = v * (1.0 - (1.0 - f) * s)
    r, g, b = np.zeros_like(v), np.zeros_like(v), np.zeros_like(v)
    for k, (rk, gk, bk) in enumerate([(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)]):
        mk = (i % 6) == k
        r[mk], g[mk], b[mk] = rk[mk], gk[mk], bk[mk]
    return np.clip(np.stack([r, g, b], axis=-1) * 255.0 + 0.5, 0, 255).astype(np.uint8)


def paint_px(cell: np.ndarray, x: int, y: int, col: tuple[int, int, int]) -> None:
    if 0 <= x < CELL_W and 0 <= y < CELL_H:
        cell[y, x, :3] = col
        cell[y, x, 3] = 255


def head_cx(cell: np.ndarray, y0: int, y1: int) -> int:
    band = cell[y0:y1, :, 3] > 0
    if not band.any():
        return CELL_W // 2
    _, bx = np.where(band)
    return int(round(float(bx.mean())))


def style_guide_cell(cell: np.ndarray, row: int, col: int) -> np.ndarray:
    out = cell.copy()
    fg = out[..., 3] > 0
    if not fg.any():
        return out
    ys, xs = np.mgrid[0:CELL_H, 0:CELL_W]
    h, s, v = rgb_to_hsv(out[..., :3])

    # 1. 重染为玄青夜行长袍 + 暗幽青腰带 + 墨灰裤靴
    is_outline = v < 0.22
    is_face = ys < 42
    clothes = fg & ~is_outline & ~is_face
    nh, ns, nv = h.copy(), s.copy(), v.copy()
    nh[clothes] = 0.56  # 玄青蓝灰
    ns[clothes] = np.clip(0.24 + (s[clothes] - 0.15) * 0.15, 0.14, 0.34)
    nv[clothes] = np.clip(v[clothes] * 0.58, 0.16, 0.46)
    # 幽青玉带（移至腰际呼应暗市鬼灯）
    belt = clothes & (ys >= 64) & (ys <= 68)
    nh[belt] = 0.49
    ns[belt] = 0.40
    nv[belt] = np.clip(v[belt] * 0.85, 0.28, 0.56)
    # 长斗篷下摆更深沉
    hem = clothes & (ys >= 74)
    nv[hem] = np.clip(nv[hem] * 0.78, 0.14, 0.34)

    out[clothes, :3] = hsv_to_rgb_u8(nh, ns, nv)[clothes]

    # 2. 正面/侧面添加玄色蒙面巾（彻底区别于任何具名 NPC，保持神秘无名感）
    brim_y = 33
    cx = head_cx(out, brim_y, brim_y + 10)
    if row in (0, 1, 2):
        veil_mask = fg & (ys >= 34) & (ys <= 46)
        out[veil_mask, :3] = (46, 54, 60)
        # 上缘暗影压在帽檐下
        shadow_band = fg & (ys >= 33) & (ys <= 36)
        out[shadow_band, :3] = (28, 34, 40)

    # 3. 宽檐玄竹斗笠（完全覆盖头顶，压低遮蔽额眉）
    out[0:brim_y, :, :] = 0
    hat_h = 13
    half_w = 21 if row in (0, 3) else 19
    hi, mid, lo = (118, 114, 96), (86, 84, 72), (58, 56, 48)
    rim_c = (44, 68, 68)  # 幽青细缘
    for dy in range(hat_h + 1):
        y = brim_y - hat_h + dy
        t = dy / max(hat_h, 1)
        hw = int(round(1.5 + t * (half_w - 1.5)))
        for x in range(cx - hw, cx + hw + 1):
            if abs(x - cx) == hw or dy == 0:
                paint_px(out, x, y, OUTLINE)
            elif dy == hat_h:
                paint_px(out, x, y, rim_c if abs(x - cx) % 3 == 0 else lo)
            elif (x - cx + dy) % 3 == 0 and x < cx:
                paint_px(out, x, y, hi)
            else:
                paint_px(out, x, y, mid)
    for x in range(cx - half_w + 1, cx + half_w):
        paint_px(out, x, brim_y + 1, OUTLINE)

    # 4. 手持一柄细长青竹引路杖（带微小幽青灯坠）
    bob = 1 if (col % 2 == 1) else 0
    staff_x = (cx + 15) if row != 1 else (cx - 15)
    staff_x = int(np.clip(staff_x, 4, CELL_W - 5))
    for y in range(44 + bob, FOOT_Y):
        paint_px(out, staff_x - 1, y, OUTLINE)
        paint_px(out, staff_x, y, (98, 92, 68))
        paint_px(out, staff_x + 1, y, OUTLINE)
    # 杖头小灯穗
    if row != 3:
        lx = staff_x + (2 if row != 1 else -2)
        for dy in range(5):
            paint_px(out, lx, 44 + bob + dy, (86, 168, 162) if dy in (1, 2, 3) else (46, 62, 62))

    # 5. 二值 alpha + 清除透明区 RGB
    a_bin = np.where(out[..., 3] >= 128, 255, 0).astype(np.uint8)
    out[..., 3] = a_bin
    out[a_bin == 0, :3] = 0

    # 6. 精确脚底对齐 foot_y = 92
    ys_fg, _ = np.where(a_bin > 0)
    if ys_fg.size > 0:
        cur_foot = int(ys_fg.max())
        shift = FOOT_Y - cur_foot
        if shift != 0:
            shifted = np.zeros_like(out)
            for y in range(CELL_H):
                ny = y + shift
                if 0 <= ny < CELL_H:
                    shifted[ny] = out[y]
            out = shifted
    return out


def main() -> None:
    base_path = TEX_DIR / "npc_luoyang_scholar_sheet.png"
    base_img = np.array(Image.open(base_path).convert("RGBA"))
    sheet = np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), np.uint8)
    norm = np.zeros((ROWS * CELL_H, COLS * CELL_W, 3), np.uint8)
    for r in range(ROWS):
        for c in range(COLS):
            y0, y1 = r * CELL_H, (r + 1) * CELL_H
            x0, x1 = c * CELL_W, (c + 1) * CELL_W
            cell = style_guide_cell(base_img[y0:y1, x0:x1], r, c)
            sheet[y0:y1, x0:x1] = cell
            norm[y0:y1, x0:x1] = normal_for_cell(cell, dome=1.6, relief=1.8, tilt=0.0)

    sheet_out = TEX_DIR / "npc_west_dm_guide_sheet.png"
    norm_out = TEX_DIR / "npc_west_dm_guide_normal.png"
    Image.fromarray(sheet, "RGBA").save(sheet_out)
    Image.fromarray(norm, "RGB").save(norm_out)

    # 校验统计
    fg = sheet[..., 3] > 0
    _, s, _ = rgb_to_hsv(sheet[..., :3])
    sat_max = float(s[fg].max()) if fg.any() else 0.0
    foot_ys = []
    for r in range(ROWS):
        for c in range(COLS):
            cell_a = sheet[r * CELL_H:(r + 1) * CELL_H, c * CELL_W:(c + 1) * CELL_W, 3]
            ys_f, _ = np.where(cell_a > 0)
            foot_ys.append(int(ys_f.max()))
    print(f"wrote {sheet_out.name} & {norm_out.name} sat_max={sat_max:.3f} foot_ys={set(foot_ys)}")


if __name__ == "__main__":
    main()
