#!/usr/bin/env python3
"""HD-2D 像素角色精灵工具（通用版）。

来源：2dhd 项目 assets_build/08_char_actions_v5/process_action_sheets.py 里验证过的几步，拆成独立子命令，
去掉了角色名、路径和动作表的硬编码。完整管线见 docs/hd2d-playbook/03-character-sprites.md。

子命令：
  key       纯品红 #FF00FF 背景原稿 → 二值 alpha RGBA（四边洪水填充 + 封闭品红洞 + 1px 去溢色）
  split     把一张抠好的大图按连通块切成单帧 PNG（按行列排序）
  pack      把若干单帧按统一缩放、脚底锁线、躯干居中排进 cols x rows 的精灵表
  palette   把精灵表颜色吸附到参考精灵的调色板（redmean 感知距离，无抖动）
  normal    由精灵表生成 OpenGL 切线空间法线（+X 右、+Y 上、+Z 朝外，背景 128,128,255）
  scale2x   EPX/Scale2x 像素放大 2 倍（斜线不发糊）

示例：
  python3 sprite_tool.py key raw/run.jpg -o work/run_keyed.png
  python3 sprite_tool.py split work/run_keyed.png -o work/run_frames --min-area 400
  python3 sprite_tool.py pack work/run_frames/*.png -o out/run_sheet.png --cell 80x96 --cols 4 \
      --foot-y 92 --scale 0.25
  python3 sprite_tool.py palette out/run_sheet.png --ref out/walk_sheet.png -o out/run_sheet.png
  python3 sprite_tool.py normal out/run_sheet.png --cell 80x96 -o out/run_normal.png
"""
from __future__ import annotations

import argparse
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

MAGENTA = np.array([255.0, 0.0, 255.0], np.float32)


# ---------------------------------------------------------------- key
def magenta_scores(rgb: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    mag = 0.5 * (rgb[..., 0] + rgb[..., 2]) - rgb[..., 1]
    dist = np.linalg.norm(rgb - MAGENTA, axis=2)
    return mag, dist


def key_magenta(rgb_u8: np.ndarray, min_island: int = 120) -> np.ndarray:
    """返回前景掩膜。背景候选从四条边洪水填充；被包住的纯品红（腋下、两腿间）单独去掉。"""
    h, w, _ = rgb_u8.shape
    rgb = rgb_u8.astype(np.float32)
    mag, dist = magenta_scores(rgb)
    cand = (mag > 58.0) | (dist < 118.0)
    bg = np.zeros((h, w), bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if cand[y, x] and not bg[y, x]:
                bg[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if cand[y, x] and not bg[y, x]:
                bg[y, x] = True
                q.append((y, x))
    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not bg[ny, nx] and cand[ny, nx]:
                bg[ny, nx] = True
                q.append((ny, nx))
    hole = (mag > 100.0) & (dist < 90.0)
    bg |= hole
    bg |= ndimage.binary_dilation(hole, iterations=1) & (mag > 50.0)
    fg = ~bg
    lab, n = ndimage.label(fg, structure=np.ones((3, 3), bool))
    if n:
        sizes = np.bincount(lab.ravel())
        sizes[0] = 0
        fg = (sizes >= min_island)[lab]
    return fg


def despill(rgb_u8: np.ndarray, fg: np.ndarray) -> np.ndarray:
    """剥掉轮廓上被 JPEG 品红污染的外圈，再把最外 2px 的残余粉色压回中性；深色描边保持深棕不变粉。"""
    rgb = rgb_u8.astype(np.float32).copy()
    fg = fg.copy()
    mag, dist = magenta_scores(rgb)
    st = np.ones((3, 3), bool)
    for _ in range(2):
        edge = fg & ~ndimage.binary_erosion(fg, st, border_value=0)
        halo = edge & ((mag > 28.0) | (dist < 148.0))
        halo &= ~((rgb[..., 1] > 185) & (rgb[..., 2] > 195) & (mag < 22))  # 亮青/白（剑气）不剥
        if not halo.any():
            break
        fg[halo] = False
    er2 = ndimage.binary_erosion(fg, st, border_value=0)
    edge1 = fg & ~er2
    edge2 = er2 & ~ndimage.binary_erosion(er2, st, border_value=0)
    for ring, thr, kr, kb in ((edge1, 5.0, 7.0, 5.0), (edge2, 14.0, 12.0, 10.0)):
        m = ring & (mag > thr)
        g = rgb[m, 1]
        rgb[m, 0] = np.minimum(rgb[m, 0], g + kr)
        rgb[m, 2] = np.minimum(rgb[m, 2], g + kb)
    lum = rgb @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    m = fg & (lum < 85.0) & (mag > 12.0)
    g = rgb[m, 1]
    rgb[m, 0] = np.minimum(rgb[m, 0], g + 10.0)
    rgb[m, 2] = np.minimum(rgb[m, 2], g + 6.0)
    out = np.zeros((*fg.shape, 4), np.uint8)
    out[fg, :3] = np.clip(np.round(rgb[fg]), 0, 255).astype(np.uint8)
    out[fg, 3] = 255
    return out


def cmd_key(a: argparse.Namespace) -> None:
    rgb = np.asarray(Image.open(a.input).convert("RGB"))
    fg = key_magenta(rgb, a.min_island)
    out = despill(rgb, fg)
    Image.fromarray(out, "RGBA").save(a.output)
    print(f"keyed {a.input} -> {a.output}  fg={fg.mean() * 100:.1f}%")


# ---------------------------------------------------------------- split
def cmd_split(a: argparse.Namespace) -> None:
    im = np.asarray(Image.open(a.input).convert("RGBA"))
    fg = im[..., 3] > 0
    # 先膨胀再分块：把剑穗、飘带这种和身体隔 1~2px 的碎片并到同一帧
    grown = ndimage.binary_dilation(fg, iterations=a.merge_gap)
    lab, n = ndimage.label(grown, structure=np.ones((3, 3), bool))
    boxes = []
    for i, sl in enumerate(ndimage.find_objects(lab), 1):
        if sl is None:
            continue
        area = int((fg[sl] & (lab[sl] == i)).sum())
        if area >= a.min_area:
            boxes.append(sl)
    # 按行（中心 y 聚类）再按列排序
    boxes.sort(key=lambda s: ((s[0].start + s[0].stop) / 2, (s[1].start + s[1].stop) / 2))
    rows: list[list] = []
    for b in boxes:
        cy = (b[0].start + b[0].stop) / 2
        if rows and abs(cy - rows[-1][0]) < a.row_tol:
            rows[-1][1].append(b)
        else:
            rows.append([cy, [b]])
    out = Path(a.output)
    out.mkdir(parents=True, exist_ok=True)
    k = 0
    for r, (_, bs) in enumerate(rows):
        for c, b in enumerate(sorted(bs, key=lambda s: s[1].start)):
            crop = im[b].copy()
            crop[~(lab[b] > 0)] = 0
            Image.fromarray(crop, "RGBA").save(out / f"r{r}_c{c}.png")
            k += 1
    print(f"split {k} frames in {len(rows)} rows -> {out}/r<row>_c<col>.png")


# ---------------------------------------------------------------- pack
def nearest_resize(rgba: np.ndarray, scale: float) -> np.ndarray:
    h, w = rgba.shape[:2]
    nw, nh = max(1, round(w * scale)), max(1, round(h * scale))
    out = np.asarray(Image.fromarray(rgba, "RGBA").resize((nw, nh), Image.NEAREST)).copy()
    out[..., 3] = np.where(out[..., 3] >= 128, 255, 0)
    out[out[..., 3] == 0, :3] = 0
    return out


def torso_center_x(rgba: np.ndarray) -> float:
    """用上半身（头+躯干）的列质心居中，伸出去的剑、飘带不把人拉偏。"""
    a = rgba[..., 3] > 0
    ys = np.where(a.any(1))[0]
    if len(ys) == 0:
        return rgba.shape[1] / 2
    top, bot = ys[0], ys[-1]
    band = a[top: top + max(1, int((bot - top) * 0.55))]
    cols = band.sum(0).astype(np.float32)
    # 只取最粗的那一段（躯干），排除细长的剑
    core = cols >= max(1.0, cols.max() * 0.35)
    xs = np.arange(len(cols))
    return float((xs[core] * cols[core]).sum() / max(cols[core].sum(), 1.0))


def cmd_pack(a: argparse.Namespace) -> None:
    cw, ch = (int(v) for v in a.cell.lower().split("x"))
    frames = [np.asarray(Image.open(p).convert("RGBA")) for p in a.frames]
    rows = (len(frames) + a.cols - 1) // a.cols
    sheet = np.zeros((rows * ch, a.cols * cw, 4), np.uint8)
    clipped = 0
    for i, f in enumerate(frames):
        s = nearest_resize(f, a.scale) if a.scale != 1.0 else f
        ys = np.where((s[..., 3] > 0).any(1))[0]
        if len(ys) == 0:
            continue
        s = s[: ys[-1] + 1]  # 裁掉脚下空行，脚底对齐 foot_y
        cx = torso_center_x(s)
        ox = int(round(cw / 2 - cx))
        oy = a.foot_y + 1 - s.shape[0]
        r, c = divmod(i, a.cols)
        cell = np.zeros((ch, cw, 4), np.uint8)
        y0, x0 = max(0, oy), max(0, ox)
        y1, x1 = min(ch, oy + s.shape[0]), min(cw, ox + s.shape[1])
        if (y0, x0, y1, x1) != (oy, ox, oy + s.shape[0], ox + s.shape[1]):
            clipped += 1
        cell[y0:y1, x0:x1] = s[y0 - oy: y1 - oy, x0 - ox: x1 - ox]
        sheet[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw] = cell
    Image.fromarray(sheet, "RGBA").save(a.output)
    print(f"packed {len(frames)} frames -> {a.output} ({a.cols}x{rows}, cell {cw}x{ch}, foot_y={a.foot_y})")
    if clipped:
        print(f"WARNING: {clipped} frames were clipped by the cell; use a wider cell or a smaller --scale")


# ---------------------------------------------------------------- palette
def nearest_palette_redmean(px: np.ndarray, pal: np.ndarray) -> np.ndarray:
    palf = pal.astype(np.float32)
    out = np.empty((len(px), 3), np.uint8)
    for i in range(0, len(px), 8192):
        p = px[i:i + 8192]
        rm = 0.5 * (p[:, None, 0] + palf[None, :, 0])
        dr, dg, db = (p[:, None, k] - palf[None, :, k] for k in range(3))
        d2 = (2 + rm / 256) * dr * dr + 4 * dg * dg + (2 + (255 - rm) / 256) * db * db
        out[i:i + 8192] = pal[np.argmin(d2, 1)]
    return out


def cmd_palette(a: argparse.Namespace) -> None:
    ref = np.asarray(Image.open(a.ref).convert("RGBA"))
    pal = np.unique(ref[ref[..., 3] > 0, :3], axis=0)
    if a.extra:
        extra = np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in (x.lstrip("#") for x in a.extra)], np.uint8)
        pal = np.vstack([pal, extra])
    im = np.asarray(Image.open(a.input).convert("RGBA")).copy()
    m = im[..., 3] > 0
    im[m, :3] = nearest_palette_redmean(im[m, :3].astype(np.float32), pal)
    Image.fromarray(im, "RGBA").save(a.output)
    print(f"snapped {int(m.sum())} px to {len(pal)}-color palette from {a.ref} -> {a.output}")


# ---------------------------------------------------------------- normal
def normal_for_cell(cell: np.ndarray, dome: float, relief: float, tilt: float) -> np.ndarray:
    mask = cell[..., 3] > 0
    out = np.zeros((*mask.shape, 3), np.uint8)
    out[:] = (128, 128, 255)
    if not mask.any():
        return out
    rgb = cell[..., :3].astype(np.float32) / 255.0
    d = ndimage.distance_transform_edt(mask).astype(np.float32)
    vol = np.sqrt(np.clip(d / max(float(d.max()), 1.0), 0, 1)) * dome  # 圆柱体鼓包
    vol = ndimage.gaussian_filter(vol, 1.05)
    lum = rgb @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    height = np.where(mask, vol + ndimage.gaussian_filter(lum, 0.55) * relief, 0.0)  # 亮度当衣褶起伏
    gy, gx = np.gradient(height)
    nx, ny, nz = -gx * tilt, gy * tilt, np.full_like(height, 1.15)  # 图像 y 向下，OpenGL +Y 向上
    ln = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    out[mask, 0] = np.clip((nx[mask] / ln[mask] * 0.5 + 0.5) * 255, 0, 255)
    out[mask, 1] = np.clip((ny[mask] / ln[mask] * 0.5 + 0.5) * 255, 0, 255)
    out[mask, 2] = np.clip((nz[mask] / ln[mask] * 0.5 + 0.5) * 255, 128, 255)
    return out


def cmd_normal(a: argparse.Namespace) -> None:
    im = np.asarray(Image.open(a.input).convert("RGBA"))
    cw, ch = (int(v) for v in a.cell.lower().split("x"))
    H, W = im.shape[:2]
    out = np.zeros((H, W, 3), np.uint8)
    for y in range(0, H, ch):
        for x in range(0, W, cw):  # 按格子单独算，避免相邻帧互相影响
            out[y:y + ch, x:x + cw] = normal_for_cell(im[y:y + ch, x:x + cw], a.dome, a.relief, a.tilt)
    Image.fromarray(out, "RGB").save(a.output)
    print(f"normal map -> {a.output} (OpenGL +Y up; Godot hint_normal 直接用，不要勾 invert)")


# ---------------------------------------------------------------- scale2x
def epx2x(img: np.ndarray) -> np.ndarray:
    h, w, c = img.shape
    out = np.zeros((h * 2, w * 2, c), np.uint8)
    p = np.pad(img, ((1, 1), (1, 1), (0, 0)))
    P, A, B, C, D = p[1:-1, 1:-1], p[:-2, 1:-1], p[1:-1, 2:], p[1:-1, :-2], p[2:, 1:-1]

    def eq(x, y):
        tt = (x[..., 3] == 0) & (y[..., 3] == 0)
        oo = (x[..., 3] > 0) & (y[..., 3] > 0) & (np.abs(x[..., :3].astype(np.int16) - y[..., :3]).sum(2) <= 18)
        return tt | oo

    cond = ~eq(C, B) & ~eq(A, D)
    out[0::2, 0::2] = np.where((cond & eq(C, A))[..., None], A, P)
    out[0::2, 1::2] = np.where((cond & eq(A, B))[..., None], B, P)
    out[1::2, 0::2] = np.where((cond & eq(C, D))[..., None], C, P)
    out[1::2, 1::2] = np.where((cond & eq(D, B))[..., None], D, P)
    return out


def cmd_scale2x(a: argparse.Namespace) -> None:
    im = np.asarray(Image.open(a.input).convert("RGBA"))
    Image.fromarray(epx2x(im), "RGBA").save(a.output)
    print(f"scale2x -> {a.output}")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)

    s = sub.add_parser("key", help="品红背景抠图")
    s.add_argument("input")
    s.add_argument("-o", "--output", required=True)
    s.add_argument("--min-island", type=int, default=120, help="小于这么多像素的孤岛当噪点删掉")
    s.set_defaults(fn=cmd_key)

    s = sub.add_parser("split", help="按连通块切帧")
    s.add_argument("input")
    s.add_argument("-o", "--output", required=True, help="输出目录")
    s.add_argument("--min-area", type=int, default=400)
    s.add_argument("--merge-gap", type=int, default=3, help="把相隔这么多像素以内的碎片并进同一帧")
    s.add_argument("--row-tol", type=float, default=40.0, help="中心 y 相差小于这个值算同一行")
    s.set_defaults(fn=cmd_split)

    s = sub.add_parser("pack", help="统一缩放 + 脚底锁线排成精灵表")
    s.add_argument("frames", nargs="+")
    s.add_argument("-o", "--output", required=True)
    s.add_argument("--cell", default="64x96")
    s.add_argument("--cols", type=int, default=4)
    s.add_argument("--foot-y", type=int, default=92)
    s.add_argument("--scale", type=float, default=1.0, help="同一角色所有动作用同一个值（按头部尺寸定）")
    s.set_defaults(fn=cmd_pack)

    s = sub.add_parser("palette", help="吸附到参考调色板")
    s.add_argument("input")
    s.add_argument("--ref", required=True, help="参考精灵（通常是已定稿的走路表）")
    s.add_argument("--extra", nargs="*", default=[], help="额外允许的颜色，如 #708094")
    s.add_argument("-o", "--output", required=True)
    s.set_defaults(fn=cmd_palette)

    s = sub.add_parser("normal", help="生成 OpenGL 法线")
    s.add_argument("input")
    s.add_argument("--cell", default="64x96")
    s.add_argument("--dome", type=float, default=4.4, help="躯干鼓包高度")
    s.add_argument("--relief", type=float, default=1.5, help="亮度衣褶起伏")
    s.add_argument("--tilt", type=float, default=1.05)
    s.add_argument("-o", "--output", required=True)
    s.set_defaults(fn=cmd_normal)

    s = sub.add_parser("scale2x", help="EPX 放大 2 倍")
    s.add_argument("input")
    s.add_argument("-o", "--output", required=True)
    s.set_defaults(fn=cmd_scale2x)

    a = ap.parse_args()
    a.fn(a)


if __name__ == "__main__":
    main()
