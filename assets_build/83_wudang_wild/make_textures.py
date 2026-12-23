"""#83 后山贴图：agy 原稿 -> 松针地面（引擎用）、老树皮（建模用）、三种药材图集。python3 make_textures.py"""
import os, sys
import numpy as np
from PIL import Image
from scipy import ndimage
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H + "/../51_wudang_mountain")
from make_kit_textures import LUM, low, tile
ENG, LOC = H + "/../../demos/godot-cuihu/assets/textures", H + "/textures"


def box(a, w, h): return np.dstack([np.asarray(Image.fromarray(a[..., c].astype(np.float32)).resize((w, h), Image.Resampling.BOX)) for c in range(a.shape[2])]).astype(float)


def normal(q, bump, path):
    h = q @ LUM; h = (h - h.min()) / (h.max() - h.min())
    n = np.dstack([-(np.roll(h, -1, 1) - np.roll(h, 1, 1)) * bump, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * bump, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True); Image.fromarray(((n * .5 + .5) * 255).astype(np.uint8)).save(path)


def surface(src, out, size, mean, con, sat, flat, bump, cols):
    a = box(tile(np.asarray(Image.open(f"{H}/raw/{src}.jpg").convert("RGB")).astype(float), 96), size, size)
    a -= (low(a) - a.mean((0, 1))) * flat; a -= a.mean((0, 1)); l = (a @ LUM)[..., None]
    a = (l + (a - l) * sat) * con + np.array(mean)
    im = Image.fromarray(a.clip(0, 255).astype(np.uint8)).quantize(cols, Image.Quantize.MEDIANCUT, kmeans=3, dither=Image.Dither.NONE).convert("RGB")
    im.save(out + "_albedo.png"); q = np.asarray(im).astype(float); normal(q, bump, out + "_normal.png")
    print("[TEX]", src, im.size, "最大饱和度 %.2f" % ((q.max(2) - q.min(2)) / q.max(2)).max())


def herbs(cell=64, tall=(44, 40, 30)):
    a = np.asarray(Image.open(H + "/raw/ww_herbs.jpg").convert("RGB")).astype(float)
    m = np.minimum(a[..., 0], a[..., 2]) - a[..., 1] < 28
    lab, _ = ndimage.label(ndimage.binary_dilation(m, iterations=6)); sizes = ndimage.sum(m, lab, range(1, lab.max() + 1))
    ids = sorted(np.argsort(sizes)[-3:] + 1, key=lambda i: ndimage.center_of_mass(lab == i)[1])
    A = np.zeros((cell * 2, cell * 8, 4))  # 和 wd2_crag_plants 同一种图集排法，共用着色器
    A = A; A[..., :3] = (58, 68, 38)
    for k, i in enumerate(ids):
        s = m & (lab == i); ys, xs = np.where(s); sl = np.s_[ys.min():ys.max() + 1, xs.min():xs.max() + 1]; c, s = a[sl], s[sl]
        h = tall[k]; w = min(cell - 2, round(h * c.shape[1] / c.shape[0]))
        al = box(s[..., None] * 1.0, w, h)[..., 0]; rgb = box(c * s[..., None], w, h) / np.maximum(al, 1e-3)[..., None]; al = al > .45
        l = (rgb @ LUM)[..., None]; rgb = (l + (rgb - l) * .85) * 1.25
        x = k * cell + (cell - w) // 2; A[cell - h:cell, x:x + w, :3] = np.where(al[..., None], rgb, (58, 68, 38)); A[cell - h:cell, x:x + w, 3] = al * 255
    Image.fromarray(A.clip(0, 255).astype(np.uint8), "RGBA").save(ENG + "/ww_herbs_albedo.png")



def plank():
    """旧木板：用现成的木纹，去掉红色，偏灰褐。"""
    a = np.asarray(Image.open(H + "/../13_wudang/textures/wd_timber_albedo.png").convert("RGB")).astype(float); l = (a @ LUM)[..., None]
    q = (l / l.mean() * np.array([126, 106, 78]) * .92).clip(0, 255); Image.fromarray(q.astype(np.uint8)).save(LOC + "/ww_plank_albedo.png"); normal(q, 1.2, LOC + "/ww_plank_normal.png")


surface("ww_needles", ENG + "/ww_needles", 256, (112, 92, 60), .72, .8, .7, 1.2, 14)
surface("ww_bark", LOC + "/ww_bark", 128, (98, 88, 72), 1.0, .85, .6, 1.8, 14)
herbs()
plank()
