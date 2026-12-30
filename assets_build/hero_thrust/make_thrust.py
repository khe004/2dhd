#!/usr/bin/env python3
"""主角青锋直刺的六帧表：收剑、蓄力、蹬地、刺出、下压、收回。用法：python3 make_thrust.py [预览图路径]
raw/<朝向>.jpg 是 Kai 生成的原稿，raw/<朝向>_rough.png 是 agent-sprite-forge 缩到游戏像素的草稿（4×4 一格，见 PROMPTS.md）。
这里从草稿切出六个人，把染色的袖子和手换回原色，对齐脚，拼成 160×96 一格的表。朝左由朝右镜像。"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "11_heifeng_bandits"))
import process_bandit_sprites as pbs

TEX = HERE.parents[1] / "demos/godot-cuihu/assets/textures"
W, H, FOOT, N = 160, 96, 92, 6
OLD_W, STANCE = 128, 1
ORDER = {"side": [0, 1, 2, 3, 4, 5], "front": [0, 1, 2, 3, 4, 5], "back": [0, 3, 4, 5, 1, 2]}  # 第几个姿势在草稿的第几格
ROWS = {"front": 0, "side": 2, "back": 3}
# 染的颜色 -> 本来的颜色，从暗到亮。紫是袖子（最暗两档连着护腕），粉和蓝是握剑的手
DYES = [((74, 21, 128), (62, 40, 36)), ((106, 34, 176), (96, 62, 50)), ((138, 54, 224), (178, 152, 130)), ((166, 77, 255), (214, 190, 164)), ((214, 163, 255), (236, 220, 196)),
        ((138, 13, 114), (96, 56, 46)), ((194, 21, 158), (190, 136, 108)), ((255, 63, 216), (236, 200, 168)),
        ((4, 72, 122), (96, 56, 46)), ((6, 110, 172), (150, 100, 80)), ((10, 155, 224), (200, 150, 120)), ((31, 224, 255), (226, 184, 152)), ((140, 251, 255), (236, 204, 174))]
BELT = {"side": [(58, 72, 80, 87), (268, 292, 78, 85), (56, 76, 190, 196), (184, 204, 190, 196), (300, 312, 189, 196)]}  # 腰带也被染紫了的地方
SPECKS = {"side": [(100, 112, 84, 86)]}  # 剑下面多出来的碎点


def cut(view: str, pal: np.ndarray) -> list[np.ndarray]:
    a = np.asarray(Image.open(HERE / f"raw/{view}_rough.png").convert("RGB"))[2::4, 2::4].astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    on = ~((g > 150) & (g > r + 60) & (g > b + 60))
    for x0, x1, y0, y1 in SPECKS.get(view, []): on[y0:y1, x0:x1] = False
    dyed = on & (((b > g + 40) & (r > g + 25)) | ((b > r + 80) & (g > r + 30)))
    keys, own = (np.array([d[i] for d in DYES]) for i in (0, 1))
    out = a.copy()
    out[dyed] = own[((a[dyed][:, None] - keys[None]) ** 2).sum(2).argmin(1)]
    for x0, x1, y0, y1 in BELT.get(view, []):
        m = np.zeros_like(on); m[y0:y1, x0:x1] = True; m &= dyed
        out[m] = np.where((a[m].sum(1) > 255)[:, None], (84, 52, 44), (52, 32, 30))
    out[on] = pal[((out[on][:, None] - pal[None]) ** 2).sum(2).argmin(1)]
    rgba = np.dstack([out, on * 255]).astype(np.uint8); rgba[~on] = 0
    lab, _ = ndimage.label(ndimage.binary_dilation(on, iterations=2)); size = np.bincount(lab[on])
    ids = sorted(np.argsort(-size)[:N], key=lambda i: (ndimage.center_of_mass(lab == i)[0] > 128, ndimage.center_of_mass(lab == i)[1]))
    res = []
    for i in ids:
        f = rgba.copy(); f[lab != i] = 0
        ys, xs = np.where(f[..., 3] > 0); res.append(f[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    return [res[k] for k in ORDER[view]]


def feet(a: np.ndarray, mid: bool) -> int:
    """站的位置在第几列：侧面看后脚跟（最靠左的脚），正面和背面看两脚正中。"""
    ys = np.where(a[..., 3].any(1))[0].max(); up = 11 if mid else 4
    xs = np.where(a[ys - up:ys + 1, :, 3].any(0))[0]
    if mid:  # 剑尖会垂到脚边，只认靴子的红棕色
        p = a[ys - up:ys + 1].astype(int); xs = np.where(((p[..., 3] > 0) & (p[..., 0] > p[..., 2] + 18) & (p[..., 0] < 150)).any(0))[0]
    return int(round((xs.min() + xs.max()) / 2)) if mid else int(xs.min())


def main():
    old = np.asarray(Image.open(TEX / "swordsman_combat_sheet.png").convert("RGBA"))
    pal = np.unique(old[old[..., 3] > 0][:, :3], axis=0).astype(int)
    out = np.zeros((4 * H, N * W, 4), np.uint8)
    for view, row in ROWS.items():
        mid = view != "side"
        stance = old[row * H:row * H + H, STANCE * OLD_W:STANCE * OLD_W + OLD_W]
        stand = feet(stance, mid) + (W - OLD_W) // 2  # 站在架势那一帧的位置上，接进接出不跳
        for i, f in enumerate(cut(view, pal)):
            x, y = stand - feet(f, mid), FOOT + 1 - f.shape[0]
            assert x >= 2 and x + f.shape[1] <= W - 2 and y >= 2, f"{view} 第 {i + 1} 帧出格"
            out[row * H + y:row * H + y + f.shape[0], i * W + x:i * W + x + f.shape[1]] = f
    for i in range(N):
        out[H:2 * H, i * W:i * W + W] = out[2 * H:3 * H, i * W:i * W + W][:, ::-1]
    Image.fromarray(out).save(TEX / "swordsman_thrust_sheet.png", optimize=True)
    Image.fromarray(pbs.generate_tangent_normal_sheet_rgba(out, cell_w=W)).save(TEX / "swordsman_thrust_normal.png", optimize=True)
    print("颜色", len(np.unique(out[out[..., 3] > 0][:, :3], axis=0)), "尺寸", out.shape[1], out.shape[0])
    if len(sys.argv) > 1:
        im = Image.fromarray(out).resize((N * W * 2, 4 * H * 2), 0)
        b = Image.new("RGB", im.size, (116, 128, 112)); b.paste(im, (0, 0), im); b.save(sys.argv[1])


if __name__ == "__main__": main()
