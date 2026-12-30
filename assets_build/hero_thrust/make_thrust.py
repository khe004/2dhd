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
SPECKS = {"side": [(100, 112, 84, 86)], "front": [(184, 185, 201, 202)]}  # 剑旁边多出来的碎点

GREEN, STEEL = (0, 255, 0), [(232, 224, 214), (184, 174, 164), (146, 168, 160)]
# 原稿里正面和背面的剑斜着刺向旁边，对手却在正前方。这里把剑（背面刺出那帧连胳膊）转到正前方，坐标是草稿的格子：
# 要转的一块 (x0, x1, y0, y1)、绕哪一点、转到哪一点、逆时针转几度（或写 "ARM"：擦掉这一块里的胳膊，换成下面重画的）；要擦掉的旧剑；新剑从哪起、朝几度、多长、多宽
AIM = {"back": [
    ("ARM", (294, 315, 163, 183), None, 0, (313, 333, 154, 168), (301, 164), 104, 18, 2),  # 刺出：胳膊和剑都朝里
    (None, None, None, 0, (189, 206, 158, 176), (188, 174), 78, 17, 2),  # 蹬地
    ((186, 197, 83, 94), (189, 87), (189, 87), 85, (195, 220, 87, 101), (190, 82), 66, 18, 2)],  # 下压
    "front": [(None, None, None, 0, (90, 115, 192, 205), (87, 197), -87, 17, 3),  # 刺出
              (None, None, None, 0, (165, 187, 199, 218), (185, 200), -95, 16, 2)]}  # 下压
# 背面刺出那帧的胳膊转过去会和肩膀脱开，照着原来的颜色重画：左上角在 (294, 165)，数字是 DYES 里第几个颜色，g 是护手
ARM = """
....ggggggg
.....abba..
.....abba..
.....9aa9..
.....0010..
.....0110..
....00110..
...134431..
..1344431..
.13444431..
134444321..
13444431...
1344432....
1244321....
123321.....
01221......
0111.......
.00........""".split()
SHIFT = {"back": {2: -4, 3: -8, 4: -4}}  # 往里刺时人往左让几格，剑才落在对手身上，不从旁边擦过去


def aim(view: str, a: np.ndarray) -> np.ndarray:
    a = a.copy()
    for box, at, to, turn, wipe, tip, deg, length, wide in AIM.get(view, []):
        old = a.copy(); solid = (old != GREEN).any(2)
        x0, x1, y0, y1 = wipe
        m = np.zeros_like(solid); m[y0:y1, x0:x1] = True
        if view == "front": m &= old.min(2) > 95  # 旧剑底下就是腿，只擦亮的
        a[m] = GREEN; solid &= ~m
        if box == "ARM":
            r, g, b = (old[..., i].astype(int) for i in range(3)); x0, x1, y0, y1 = at
            dyed = ((b > g + 40) & (r > g + 25)) | ((b > r + 80) & (g > r + 30))
            m = np.zeros_like(solid); m[y0:y1, x0:x1] = dyed[y0:y1, x0:x1]; m[y0:y1, 300:x1] = True
            a[m] = GREEN
            for y, line in enumerate(ARM):
                for x, k in enumerate(line):
                    if k != ".": a[165 + y, 294 + x] = (112, 116, 108) if k == "g" else DYES[int(k, 16)][0]
        elif box:
            x0, x1, y0, y1 = box
            arm = np.zeros_like(solid); arm[y0:y1, x0:x1] = solid[y0:y1, x0:x1]
            a[arm] = GREEN; c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn))
            for y in range(to[1] - 30, to[1] + 30):
                for x in range(to[0] - 30, to[0] + 30):
                    dx, dy = x - to[0], y - to[1]
                    u, v = round(at[0] + dx * c - dy * s), round(at[1] + dx * s + dy * c)
                    if arm[v, u] and (a[y, x] == GREEN).all(): a[y, x] = old[v, u]  # 只画在空处，胳膊在头后面
        ux, uy = np.cos(np.radians(deg)), -np.sin(np.radians(deg))
        for k in range(int(round(length * abs(uy)))):
            y = tip[1] + (k if uy > 0 else -k); x = int(round(tip[0] + k * ux / abs(uy)))
            for i in range(1 if k >= length * abs(uy) - 2 else wide):
                if view == "front" or (a[y, x + i] == GREEN).all(): a[y, x + i] = STEEL[i]
    return a


def cut(view: str, pal: np.ndarray) -> list[np.ndarray]:
    a = np.asarray(Image.open(HERE / f"raw/{view}_rough.png").convert("RGB"))[2::4, 2::4]
    a = aim(view, a).astype(int)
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


def build(name: str, preview: str = ""):
    old = np.asarray(Image.open(TEX / "swordsman_combat_sheet.png").convert("RGBA"))
    pal = np.unique(old[old[..., 3] > 0][:, :3], axis=0).astype(int)
    out = np.zeros((4 * H, N * W, 4), np.uint8)
    for view, row in ROWS.items():
        mid = view != "side"
        stance = old[row * H:row * H + H, STANCE * OLD_W:STANCE * OLD_W + OLD_W]
        stand = feet(stance, mid) + (W - OLD_W) // 2  # 站在架势那一帧的位置上，接进接出不跳
        for i, f in enumerate(cut(view, pal)):
            x, y = stand - feet(f, mid) + SHIFT.get(view, {}).get(i, 0), FOOT + 1 - f.shape[0]
            assert x >= 2 and x + f.shape[1] <= W - 2 and y >= 2, f"{view} 第 {i + 1} 帧出格 {x} {x + f.shape[1]} {y}"
            out[row * H + y:row * H + y + f.shape[0], i * W + x:i * W + x + f.shape[1]] = f
    for i in range(N):
        out[H:2 * H, i * W:i * W + W] = out[2 * H:3 * H, i * W:i * W + W][:, ::-1]
    Image.fromarray(out).save(TEX / f"swordsman_{name}_sheet.png", optimize=True)
    pbs.COLS = N  # 它默认一行四格，不改的话后两帧没有法线
    normal = pbs.generate_tangent_normal_sheet_rgba(out, cell_w=W)
    assert ((normal[..., 3] > 0) == (out[..., 3] > 0)).all(), "法线和贴图对不上"
    Image.fromarray(normal).save(TEX / f"swordsman_{name}_normal.png", optimize=True)
    print("颜色", len(np.unique(out[out[..., 3] > 0][:, :3], axis=0)), "尺寸", out.shape[1], out.shape[0])
    if preview:
        im = Image.fromarray(out).resize((N * W * 2, 4 * H * 2), 0)
        b = Image.new("RGB", im.size, (116, 128, 112)); b.paste(im, (0, 0), im); b.save(preview)


if __name__ == "__main__": build("thrust", *sys.argv[1:2])
