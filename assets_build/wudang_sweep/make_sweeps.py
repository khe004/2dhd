#!/usr/bin/env python3
"""武当五个人的“扫”，每人一张六帧表。用法：python3 make_sweeps.py [预览图目录] [人…]
raw/<人>_<朝向>_rough.png 是 shrink.sh 缩到游戏像素的草稿（4×4 一格，颜色已经收到人像原来的色里，只有袖子和手是染的）。
这里切出六个人，把染色换回原色，对齐脚，拼成 160×96 一格的表，朝左由朝右镜像。"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "11_heifeng_bandits"))
import process_bandit_sprites as pbs

TEX = HERE.parents[1] / "demos/godot-cuihu/assets/textures"
W, H, FOOT, N, OLD_W, GUARD = 160, 96, 92, 6, 128, 1
ROWS = {"front": 0, "side": 2, "back": 3}
GREEN = np.array((0, 255, 0))
VIOLET = [(74, 21, 128), (106, 34, 176), (138, 54, 224), (166, 77, 255), (217, 166, 255)]
HANDS = [[(76, 4, 12), (125, 8, 20), (181, 14, 30), (255, 42, 42), (255, 138, 128)], [(102, 82, 0), (154, 124, 0), (208, 174, 0), (255, 230, 0), (255, 246, 150)],
         [(86, 6, 72), (138, 13, 114), (194, 21, 158), (255, 63, 216), (255, 156, 242)], [(22, 58, 144), (31, 79, 192), (47, 111, 232), (63, 139, 255), (143, 192, 255)]]
SKIN = [(62, 50, 56), (124, 92, 88), (200, 160, 142), (250, 206, 166), (253, 214, 176)]
STEEL = [(232, 224, 214), (150, 158, 162), (116, 128, 136)]
# file 贴图名；sleeve 袖子从暗到亮五个颜色（最暗两档连着护腕）；order 第几个姿势在草稿的第几格；shift 往前挪几格；
# blade 剑身照参考图画出了黑白斑，要重新上色的框 (x0, x1, y0, y1)
WHO = {
    "shen": {"file": "enemy_wudang_shen", "sleeve": [(58, 63, 84), (79, 91, 117), (151, 160, 184), (180, 192, 215), (227, 232, 237)]},
    "disciple": {"file": "npc_wudang_disciple", "sleeve": [(52, 54, 60), (75, 89, 97), (103, 123, 130), (140, 148, 146), (221, 199, 177)], "order": {"back": [0, 3, 1, 4, 5, 2]}},
    # 侧面第 3 个姿势剑换了手，那一拍只有 0.04 秒，用第 1 个姿势（剑还拖在身后）顶上
    "song": {"file": "npc_wudang_song", "sleeve": [(44, 55, 75), (45, 59, 85), (53, 68, 94), (63, 80, 110), (75, 95, 128)], "order": {"side": [0, 1, 0, 3, 4, 5], "back": [0, 3, 1, 4, 5, 2]}},
    "qingxu": {"file": "enemy_wudang_qingxu", "sleeve": [(57, 59, 68), (63, 74, 84), (70, 83, 93), (84, 100, 110), (96, 115, 124)], "order": {"front": [5, 1, 5, 3, 4, 5], "back": [0, 1, 3, 4, 2, 5]}},  # 正面第 1、3 个姿势漏画了拂尘，用第 6 个顶
    "enforcer": {"file": "enemy_wudang_enforcer", "sleeve": [(63, 59, 64), (82, 96, 109), (88, 105, 118), (121, 138, 147), (127, 143, 151)],
                 "blade": {"front": [(38, 59, 84, 97), (263, 284, 194, 207)], "back": [(93, 115, 81, 95)]}},
}


def undye(a: np.ndarray, sleeve: list) -> np.ndarray:
    out = a.copy()
    for ramp, own in [(VIOLET, sleeve)] + [(h, SKIN) for h in HANDS]:
        for i, c in enumerate(ramp): out[(a == c).all(2)] = own[min(i, len(own) - 1)]
    left = (np.abs(out.astype(int) - GREEN).sum(2) > 0) & (out.max(2).astype(int) - out.min(2) > 130)
    assert not left.any(), f"还有没换回来的颜色 {np.unique(out[left], axis=0)}"
    return out


def cut(who: str, view: str, pal: np.ndarray) -> list[np.ndarray]:
    w = WHO[who]
    a = np.asarray(Image.open(HERE / f"raw/{who}_{view}_rough.png").convert("RGB"))[2::4, 2::4]
    a = a.copy()
    for x0, x1, y0, y1 in w.get("blade", {}).get(view, []):
        for x in range(x0, x1):
            ys = [y for y in range(y0, y1) if (a[y, x] != GREEN).any() and a[y, x].max() - a[y, x].min() < 70]
            ink = [y for y in ys if a[y, x].max() < 105]
            for y in ink: a[y, x] = GREEN
            for k, y in enumerate([y for y in ys if y not in ink]): a[y, x] = STEEL[min(k, 2)]
    on = (a != GREEN).any(2)
    out = undye(a, w["sleeve"]).astype(int)
    out[on] = pal[((out[on][:, None] - pal[None]) ** 2).sum(2).argmin(1)]
    rgba = np.dstack([out, on * 255]).astype(np.uint8); rgba[~on] = 0
    lab, _ = ndimage.label(ndimage.binary_dilation(on, iterations=2)); size = np.bincount(lab[on])
    ids = sorted(np.argsort(-size)[:N], key=lambda i: (np.where((lab == i) & on)[0].max() > 140, ndimage.center_of_mass(lab == i)[1]))
    res = []
    for i in ids:
        f = rgba.copy(); f[lab != i] = 0
        ys, xs = np.where(f[..., 3] > 0); res.append(f[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    return [res[k] for k in w.get("order", {}).get(view, range(N))]


def feet(a: np.ndarray, mid: bool) -> int:
    """站的位置在第几列：侧面看后脚跟（最靠左的脚），正面和背面看两脚正中。剑是亮的，不算。"""
    ys = np.where(a[..., 3].any(1))[0].max(); p = a[ys - 4:ys + 1].astype(int)
    xs = np.where(((p[..., 3] > 0) & (p[..., :3].max(2) < 150)).any(0))[0]
    return int(round((xs.min() + xs.max()) / 2)) if mid else int(xs.min())


def build(who: str, preview: str = ""):
    w = WHO[who]
    old = np.asarray(Image.open(TEX / f"{w['file']}_combat_sheet.png").convert("RGBA"))
    pal = np.unique(old[old[..., 3] > 0][:, :3], axis=0).astype(int)
    out = np.zeros((4 * H, N * W, 4), np.uint8)
    for view, row in ROWS.items():
        mid = view != "side"
        stand = feet(old[row * H:row * H + H, GUARD * OLD_W:GUARD * OLD_W + OLD_W], mid) + (W - OLD_W) // 2  # 站在架势那一帧的位置上
        for i, f in enumerate(cut(who, view, pal)):
            x, y = stand - feet(f, mid) + w.get("shift", {}).get(view, {}).get(i, 0), FOOT + 1 - f.shape[0]
            assert x >= 1 and x + f.shape[1] <= W - 1 and y >= 1, f"{who} {view} 第 {i + 1} 帧出格 {x} {x + f.shape[1]} {y}"
            out[row * H + y:row * H + y + f.shape[0], i * W + x:i * W + x + f.shape[1]] = f
    for i in range(N):
        out[H:2 * H, i * W:i * W + W] = out[2 * H:3 * H, i * W:i * W + W][:, ::-1]
    Image.fromarray(out).save(TEX / f"{w['file']}_sweep_sheet.png", optimize=True)
    pbs.COLS = N
    normal = pbs.generate_tangent_normal_sheet_rgba(out, cell_w=W)
    assert ((normal[..., 3] > 0) == (out[..., 3] > 0)).all(), "法线和贴图对不上"
    Image.fromarray(normal).save(TEX / f"{w['file']}_sweep_normal.png", optimize=True)
    print(who, "颜色", len(np.unique(out[out[..., 3] > 0][:, :3], axis=0)))
    if preview:
        im = Image.fromarray(out).resize((N * W * 2, 4 * H * 2), 0)
        b = Image.new("RGB", im.size, (116, 128, 112)); b.paste(im, (0, 0), im); b.save(f"{preview}/{who}.png")


if __name__ == "__main__":
    for who in sys.argv[2:] or WHO: build(who, sys.argv[1] if len(sys.argv) > 1 else "")
