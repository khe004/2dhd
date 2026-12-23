"""#69 通用件贴图：agy 原稿 -> 128x128 无缝像素贴图 + OpenGL 法线。python3 make_kit_textures.py [名字=原稿 ...]"""
import os, sys
import numpy as np
from PIL import Image
H = os.path.dirname(os.path.abspath(__file__)); N = 128  # 默认边长；崖壁用整张原稿出 256
SIZE = {"wk_rock": 256}
# 名字: (原稿, 目标平均色, 对比, 饱和度倍数, 压平大块明暗的比例, 颜色数, 法线强度)
CFG = {"wk_stone": ("wk_stone.jpg", (140, 143, 130), .95, 1.2, .85, 12, 1.0),
       "wk_rock": ("wk_rock.jpg", (98, 95, 81), .85, .8, .5, 12, 1.8),
       "wk_grass": ("wk_grass.jpg", (97, 104, 62), .85, .9, .5, 10, 1.3)}
LUM = np.array([.299, .587, .114])


def tile(a, m):
    """右、下多取 m 像素，和左、上边交叉淡化，首尾相接。"""
    n = a.shape[0] - m; w = np.linspace(0, 1, m)
    b = a[:, :n].copy(); b[:, :m] = b[:, :m] * w[None, :, None] + a[:, n:] * (1 - w)[None, :, None]
    c = b[:n].copy(); c[:m] = c[:m] * w[:, None, None] + b[n:] * (1 - w)[:, None, None]
    return c


def pick(a, s):
    """挑一块大面积明暗最均匀的。"""
    best = None
    for y in range(0, a.shape[0] - s + 1, 32):
        for x in range(0, a.shape[1] - s + 1, 32):
            c = a[y:y + s, x:x + s] @ LUM; k = s // 4
            v = np.std([c[i * k:(i + 1) * k, j * k:(j + 1) * k].mean() for i in range(4) for j in range(4)])
            if best is None or v < best[0]: best = (v, x, y)
    return a[best[2]:best[2] + s, best[1]:best[1] + s]


def low(a, cut=3):
    """四方连续的低频部分（周期大于 N/cut 像素）。"""
    N = a.shape[0]
    f = np.fft.fft2(a, axes=(0, 1)); k = np.fft.fftfreq(N) * N
    return np.fft.ifft2(f * np.exp(-(k[:, None] ** 2 + k[None] ** 2) / (2 * cut ** 2))[..., None], axes=(0, 1)).real


def make(name, src, out):
    f, mean, con, sat, flat, cols, bump = CFG[name]
    a = np.asarray(Image.open(src).convert("RGB")).astype(float)
    # 原稿一颗像素约 4 px：128 取 512 加 64 的重叠带；256 用整张 1024（960 加 64）
    n = SIZE.get(name, N); a = tile(pick(a, 576) if n == 128 else a, 64)
    a = np.dstack([np.asarray(Image.fromarray(a[..., c].astype(np.float32)).resize((n, n), Image.Resampling.BOX)) for c in range(3)]).astype(float)
    a -= (low(a) - a.mean((0, 1))) * flat
    a -= a.mean((0, 1)); l = (a @ LUM)[..., None]; a = (l + (a - l) * sat) * con + np.array(mean)
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).quantize(cols, Image.Quantize.MEDIANCUT, kmeans=3, dither=Image.Dither.NONE).convert("RGB")
    im.save(f"{out}/{name}_albedo.png")
    q = np.asarray(im).astype(float); h = (q @ LUM); h = (h - h.min()) / (h.max() - h.min())
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * bump; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * bump
    n = np.dstack([-dx, dy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * .5 + .5) * 255).astype(np.uint8)).save(f"{out}/{name}_normal.png")
    g = q @ LUM; seam = max(np.abs(g[0] - g[-1]).mean() / np.abs(np.diff(g, axis=0)).mean(), np.abs(g[:, 0] - g[:, -1]).mean() / np.abs(np.diff(g, axis=1)).mean())
    s = (q.max(2) - q.min(2)) / np.maximum(q.max(2), 1)
    print(f"[TEX] {name} 接缝比 {seam:.2f}（接近 1 为无缝） 最大饱和度 {s.max():.2f} 平均色 {q.mean((0, 1)).round()}")


if __name__ == "__main__":
    over = dict(x.split("=") for x in sys.argv[1:] if "=" in x)
    out = os.environ.get("OUT", H + "/textures")
    for k, v in CFG.items(): make(k, over.get(k, f"{H}/raw_agy/{v[0]}"), out)
