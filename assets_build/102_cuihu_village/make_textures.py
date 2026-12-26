"""#102 翠湖物件的三种贴图，全是算出来的：风吹雨打的灰木板、深色竹篾席、褪色蓝布。128 像素铺 2.24 米。python3 make_textures.py"""
import os
import numpy as np
from PIL import Image
H = os.path.dirname(os.path.abspath(__file__)); LUM = np.array([.299, .587, .114]); N = 128; rng = np.random.default_rng(102)


def save(name, l, dark, light, bump, cols=10):
    """l 是 0..1 的明暗，压成十来级色阶。"""
    l = np.round(np.clip(l, 0, 1) * (cols - 1)) / (cols - 1); q = np.array(dark) + (np.array(light) - np.array(dark)) * l[..., None]
    Image.fromarray(q.astype(np.uint8)).save(f"{H}/textures/{name}_albedo.png")
    n = np.dstack([-(np.roll(l, -1, 1) - np.roll(l, 1, 1)) * bump, (np.roll(l, -1, 0) - np.roll(l, 1, 0)) * bump, np.ones_like(l)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * .5 + .5) * 255).astype(np.uint8)).save(f"{H}/textures/{name}_normal.png")


def blur(a, k, ax):
    return sum(np.roll(a, i, ax) for i in range(-k, k + 1)) / (2 * k + 1)


p = np.asarray(Image.open(H + "/../83_wudang_wild/textures/ww_plank_albedo.png").convert("RGB")).astype(float) @ LUM
p = (p - p.min()) / (p.max() - p.min()); blot = blur(blur(rng.random((N, N)), 9, 0), 9, 1); blot = (blot - blot.min()) / (blot.max() - blot.min())
save("cv_board", p * .8 + blot * .25, (52, 50, 46), (142, 137, 124), 1.2)
# 竹篾席：四格宽的篾条，横竖各压两条
y, x = np.mgrid[0:N, 0:N]; a, b = x // 4, y // 4; over = (a + b) % 4 < 2; u = np.where(over, y % 4, x % 4)
strip = np.where(over, rng.random((32, 32))[b, a // 2], rng.random((32, 32))[b // 2, a])
save("cv_mat", np.choose(u, [.55, .75, .55, .08]) * (.75 + .5 * strip) + (blot - .5) * .25 + over * .10, (38, 32, 24), (124, 104, 72), 1.0)
c = blur(rng.random((N, N)), 6, 0); c = (c - c.min()) / (c.max() - c.min())
save("cv_cloth", .35 + c * .35 + blot * .3 + ((x + y) % 2) * .06, (44, 58, 72), (118, 134, 142), .7)
