"""通用件的占位贴图（正式图由 Gemini 出，同名替换）。128 px 平铺周期 2.24 m，0.0175 m/px，四方连续。"""
import os
import numpy as np
from PIL import Image
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "textures")
G = os.path.join(D, "../../../demos/godot-cuihu/assets/textures")
N = 128


def noise(cell, seed):
    r = np.random.default_rng(seed); n = N // cell; g = r.random((n, n))
    t = (np.arange(N) + .5) / cell; i = np.floor(t).astype(int); f = t - i; f = f * f * (3 - 2 * f)
    a, b = i % n, (i + 1) % n
    r0 = g[a][:, a] * (1 - f) + g[a][:, b] * f; r1 = g[b][:, a] * (1 - f) + g[b][:, b] * f
    return r0 * (1 - f[:, None]) + r1 * f[:, None]


def save(name, pal, h, bump):
    q = np.clip((h - h.min()) / (h.max() - h.min()) * len(pal), 0, len(pal) - 1).astype(int)
    Image.fromarray(np.array(pal, np.uint8)[q]).save(f"{D}/{name}_albedo.png")
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * bump; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * bump
    n = np.dstack([-dx, dy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * .5 + .5) * 255).astype(np.uint8)).save(f"{D}/{name}_normal.png")


speck = np.random.default_rng(3).random((N, N))
save("wk_stone", [(98, 104, 88), (118, 122, 106), (134, 137, 121), (148, 150, 135), (160, 161, 147)], .5 * noise(16, 1) + .3 * noise(8, 2) + .22 * noise(4, 5) + .2 * speck, 1.6)
# 岩壁：横向层理 + 竖向裂隙，不用一块块砌石的样子
yy, xx = np.mgrid[0:N, 0:N]
warp = lambda im, dx, dy: im[(yy + dy).astype(int) % N, (xx + dx).astype(int) % N]
strat = warp(np.repeat(np.random.default_rng(5).random(N // 8), 8)[:, None] * np.ones((1, N)), 0, (noise(16, 22) - .5) * 14)
crack = np.clip(np.abs(noise(16, 25) - .5) * 14, 0, 1)
save("wk_rock", [(48, 49, 42), (66, 66, 56), (84, 83, 70), (101, 99, 83), (118, 115, 97)], .42 * strat + .30 * noise(8, 26) + .16 * noise(4, 27) + .12 * speck + .10 * crack, 2.4)
# 岩顶苔草：沿用草皮的明暗，压成橄榄绿
save("wk_grass", [(74, 82, 48), (88, 97, 56), (102, 111, 65), (117, 124, 76)], .5 * noise(16, 7) + .3 * noise(8, 8) + .35 * speck, 1.2)
print("ok")
