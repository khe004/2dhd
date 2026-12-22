"""太极广场的程序贴图：石嵌太极图（512 px = 8.96 m）、格子门窗、梁枋青绿彩画、朱漆柱。python3 gen_textures.py
全部 1 px = 0.0175 m；太极图放进 Godot 的 assets/textures，其余嵌进 GLB。"""
import os
import numpy as np
from PIL import Image
H = os.path.dirname(os.path.abspath(__file__)); T = H + "/textures/"; G = os.path.abspath(H + "/../../demos/godot-cuihu/assets/textures") + "/"
rng = np.random.default_rng(53)


def noise(h, w, cells):
    out = np.zeros((h, w))
    for c, k in cells:
        g = rng.random((c, c)); ys = np.arange(h) * c // h; xs = np.arange(w) * c // w
        out += (g[ys][:, xs] - .5) * k
    return out


def save(path, rgb, hgt, strength=1.2):
    rgb = np.clip(np.round(rgb / 5) * 5, 0, 255).astype(np.uint8)
    Image.fromarray(rgb).save(path + "_albedo.png")
    dx = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * strength; dy = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(hgt)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * .5 + .5) * 255).astype(np.uint8)).save(path + "_normal.png")


# ---- 太极图：外圈八卦、内圈阴阳鱼，石板拼缝，磨旧
N = 512; yy, xx = np.mgrid[0:N, 0:N]; c = (N - 1) / 2; X = (xx - c); Y = (yy - c); R = np.hypot(X, Y); A = np.arctan2(Y, X)
light, dark, ring, edge = np.array([196, 196, 184.]), np.array([66, 76, 80.]), np.array([146, 152, 146.]), np.array([98, 106, 106.])
r = 150.0
yin = np.where(np.hypot(X, Y + r / 2) < r / 2, False, np.where(np.hypot(X, Y - r / 2) < r / 2, True, X < 0))
yin = np.where(np.hypot(X, Y + r / 2) < 22, True, np.where(np.hypot(X, Y - r / 2) < 22, False, yin))
img = np.where((R < r)[..., None], np.where(yin[..., None], dark, light), ring)
hgt = np.zeros((N, N)); gap = np.zeros((N, N), bool)
gap |= (np.abs(R - r) < 2) | (np.abs(R - 162) < 1.5) | (np.abs(R - 224) < 1.5)
img[(R > 162) & (R < 224)] = ring
img[(R >= 224)] = edge
tri = [(1, 1, 1), (1, 1, 0), (1, 0, 1), (1, 0, 0), (0, 0, 0), (0, 0, 1), (0, 1, 0), (0, 1, 1)]  # 乾兑离震坤艮坎巽
order = [-90, -135, 180, 135, 90, 45, 0, -45]
for bits, deg in zip(tri, order):
    a = np.radians(deg); u = X * np.cos(a) + Y * np.sin(a); v = -X * np.sin(a) + Y * np.cos(a)
    for i, b in enumerate(bits):
        m = (np.abs(u - (178 + i * 14)) < 4) & (np.abs(v) < 27) & (u > 0)
        if not b: m &= np.abs(v) > 5
        img[m] = dark; hgt[m] = -.6
# 拼缝：圈内一米一格错缝，外圈按角度分块
row = (yy // 48); jo = ((yy % 48) < 1) | (((xx + (row % 2) * 32) % 64) < 1)
gap |= jo & (R < r - 2)
gap |= (R > 162) & (np.abs(((A + np.pi / 16) % (np.pi / 8)) * R) < 1.2)
gap |= (R > 224) & (np.abs((A % (np.pi / 12)) * R) < 1.2)
slab = noise(N, N, [(11, 12), (32, 8), (128, 14), (256, 12)])
img = img + slab[..., None]; img[gap] *= .62; hgt[gap] = -1.2; hgt += slab * .02
wear = noise(N, N, [(16, 1), (64, 1)]) > .62; img[wear] = img[wear] * .8 + ring * .2
save(G + "wt_taiji_disc", img, hgt)

# ---- 格子门窗：64 px 一扇，上格下板
def door(path, full):
    im = np.zeros((128, 64, 3)); im[:] = (104, 60, 44); hh = np.zeros((128, 64)); im += noise(128, 64, [(64, 10)])[..., None]
    y1 = 84 if full else 120
    pane = np.zeros((128, 64), bool); pane[8:y1, 7:57] = True
    yy, xx = np.mgrid[0:128, 0:64]
    bar = ((xx - 7) % 10 < 2) | ((yy - 8) % 10 < 2) | (((xx - 7) + (yy - 8)) % 20 < 2) | (((xx - 7) - (yy - 8)) % 20 < 2)
    im[pane & ~bar] = (176, 164, 132); im[pane & bar] = (78, 44, 34); hh[pane & ~bar] = -1.0
    im[pane & ~bar] += noise(128, 64, [(64, 14)])[..., None][pane & ~bar]
    if full:
        for a, b in ((90, 98), (102, 122)):
            im[a:b, 8:56] = (118, 68, 48); im[a, 8:56] = (70, 40, 32); im[b - 1, 8:56] = (142, 88, 60); hh[a:b, 8:56] = .6
    im[:, :2] = (62, 36, 30); im[:, 62:] = (62, 36, 30); im[:3] = (62, 36, 30); im[125:] = (62, 36, 30)
    save(path, im, hh)
door(T + "wt_door", True); door(T + "wt_window", False)

# ---- 梁枋彩画：低饱和青绿，64 px 一个单元
im = np.zeros((64, 64, 3)); yy, xx = np.mgrid[0:64, 0:64]; im[:] = (62, 94, 92)
d = np.abs(xx - 32) + np.abs((yy % 32) - 16) * 1.4
im[d < 22] = (74, 112, 88); im[(d >= 22) & (d < 24)] = (188, 178, 140); im[d < 9] = (156, 84, 62); im[(d >= 9) & (d < 11)] = (188, 178, 140)
im[(yy % 32) < 3] = (52, 62, 66); im[((yy % 32) == 3)] = (168, 150, 104)
save(T + "wt_paint", im + noise(64, 64, [(64, 12), (16, 8)])[..., None], np.zeros((64, 64)))
# ---- 朱漆木
im = np.zeros((64, 64, 3)); im[:] = (126, 62, 48); im += (noise(1, 64, [(1, 0)]) + np.repeat(noise(1, 64, [(1, 0)]), 64, 0) + np.tile((rng.random(64) - .5) * 16, (64, 1)))[..., None] + noise(64, 64, [(32, 8), (64, 8)])[..., None]
save(T + "wt_lacquer", im, noise(64, 64, [(64, .4)]))
print("ok")
