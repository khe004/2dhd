#!/usr/bin/env python3
"""草土混合地面的贴图（任务 #40 第一版），全部程序生成，没有外部素材。

输出到 demos/godot-cuihu/assets/textures/：
- dirt_albedo / dirt_normal：踩实的黄土，碎土块大小不一，128 px 四方连续（0.0175 m/px，约 2.24 m 一循环）
- rock_albedo / rock_normal：岩台侧面和地上露出的石头，128 px 四方连续
- grass_tuft：矮草丛图集，4 格 32x16，透明底
"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "../../demos/godot-cuihu/assets/textures")
N = 128
rng = np.random.default_rng(4036)


def dirt():
    pts = []
    for gy in range(11):  # 抖动网格保证土块大小接近，又看不出格子
        for gx in range(9):
            pts.append(((gx + 0.5 + rng.uniform(-0.38, 0.38)) * N / 9, (gy + 0.5 + rng.uniform(-0.38, 0.38)) * N / 11))
    pts = np.array(pts)
    shade = rng.uniform(-1, 1, len(pts))
    yy, xx = np.mgrid[0:N, 0:N].astype(float)
    dx = np.abs(xx[..., None] - pts[:, 0]); dx = np.minimum(dx, N - dx)
    dy = np.abs(yy[..., None] - pts[:, 1]); dy = np.minimum(dy, N - dy) * 1.2
    d = np.sqrt(dx ** 2 + dy ** 2)
    o = np.argsort(d, axis=-1)
    d1 = np.take_along_axis(d, o[..., :1], -1)[..., 0]
    d2 = np.take_along_axis(d, o[..., 1:2], -1)[..., 0]
    gap = d2 - d1
    h = np.clip(gap / 3.2, 0, 1)
    v = 3.6 + shade[o[..., 0]] * 0.9 + rng.normal(0, 0.45, (N, N))
    v = np.where(gap < 1.1, 1.0 + rng.uniform(0, 0.9, (N, N)), np.where(gap < 2.2, v - 1.0, v))
    ramp = np.array([[88, 68, 38], [106, 83, 46], [122, 97, 54], [136, 109, 61], [148, 120, 69], [160, 131, 78], [171, 142, 88]], np.uint8)
    Image.fromarray(ramp[np.clip(np.round(v), 0, 6).astype(int)]).save(f"{OUT}/dirt_albedo.png")
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.55
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.55
    n = np.dstack([-gx, gy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(np.round((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(f"{OUT}/dirt_normal.png")


def rock():
    """岩面：斜裂成大块，块面朝上的一边亮、朝下的一边暗；灰里带一点黄绿，和崖壁、河石接得上"""
    r = np.random.default_rng(4041)
    pts = np.array([((gx + 0.5 + r.uniform(-0.42, 0.42)) * N / 5, (gy + 0.5 + r.uniform(-0.42, 0.42)) * N / 7) for gy in range(7) for gx in range(5)])
    shade = r.uniform(-1.1, 1.1, len(pts))
    yy, xx = np.mgrid[0:N, 0:N].astype(float)
    dx = xx[..., None] - pts[:, 0]; dx -= N * np.round(dx / N)
    dy = yy[..., None] - pts[:, 1]; dy -= N * np.round(dy / N)
    d = np.abs(dx + dy * 0.25) + np.abs(dy) * 1.35  # 菱角块面，比圆形的土块硬
    o = np.argsort(d, axis=-1)
    take = lambda a, k: np.take_along_axis(a, o[..., k:k + 1], -1)[..., 0]
    gap = take(d, 1) - take(d, 0)
    ly = take(dy, 0)
    v = 3.0 + shade[o[..., 0]] - np.clip(ly / 7.0, -1.3, 1.3) + r.normal(0, 0.42, (N, N))
    v = np.where(gap < 1.6, 0.2 + r.uniform(0, 0.9, (N, N)), np.where((gap < 3.4) & (ly < 0), v + 1.0, v))
    ramp = np.array([[42, 44, 38], [58, 60, 50], [74, 75, 62], [90, 90, 74], [107, 105, 87], [124, 121, 101], [141, 137, 116]], np.uint8)
    Image.fromarray(ramp[np.clip(np.round(v), 0, 6).astype(int)]).save(f"{OUT}/rock_albedo.png")
    h = np.clip(gap / 4.0, 0, 1)
    n = np.dstack([-(np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.6, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.6, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(np.round((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(f"{OUT}/rock_normal.png")


def tufts():
    ramp = [(44, 62, 30), (62, 86, 38), (84, 110, 48), (112, 134, 62)]
    W, H = 32, 16
    im = np.zeros((H, W * 4, 4), np.uint8)
    for k in range(4):
        for _ in range(17 + k * 2):
            x = rng.normal(W / 2, 6.0)
            tall = int(np.clip(rng.normal(8.5, 3.0) - abs(x - W / 2) * 0.28, 3, 14))
            lean = rng.uniform(-0.38, 0.38)
            c0 = rng.integers(0, 2)
            for t in range(tall):
                px = int(round(x + lean * t))
                if 1 <= px < W - 1:
                    c = ramp[min(3, c0 + int(2.6 * t / tall))]
                    im[H - 1 - t, k * W + px] = (*c, 255)
    Image.fromarray(im).save(f"{OUT}/grass_tuft.png")


dirt()
rock()
tufts()
