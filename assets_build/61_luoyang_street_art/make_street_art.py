"""#61 洛阳街市贴图：raw_agy/ 原稿 -> demos/godot-cuihu/assets/textures/lys_*。python3 make_street_art.py
像素密度 0.0175 米/像素，限色、点采样，做法和 72_wudang_scene_art 一样。"""
import os, sys
import numpy as np
from PIL import Image
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H + "/../72_wudang_scene_art")
import make_scene_art as sa
from make_scene_art import LUM, box, cut, finish, low
OUT, RAW = sa.OUT, H + "/raw_agy/"
load = lambda n: np.asarray(Image.open(RAW + n + ".jpg").convert("RGB")).astype(float)


def tone(a, mean, con, sat, flat):
    a = a - (low(a) - a.mean((0, 1))) * flat; a = a - a.mean((0, 1)); l = (a @ LUM)[..., None]
    return (l + (a - l) * sat) * con + np.array(mean, float)


def tiled(src, name, w, h, mean, con=1., sat=.9, flat=.6, bump=1.6, cols=18, crop=None):
    a = load(src); a = a[crop[1]:crop[3], crop[0]:crop[2]] if crop else a
    finish(tone(box(a, w, h), mean, con, sat, flat), name, cols, bump)


def pane(src, name, w, h, gain=1., sat=.9, crop=0.):
    """满幅的门窗、木箱、告示：裁掉边上 crop 比例再缩小。"""
    a = load(src); y, x = int(a.shape[0] * crop), int(a.shape[1] * crop); a = box(a[y:a.shape[0] - y, x:a.shape[1] - x], w, h); l = (a @ LUM)[..., None]
    finish((l + (a - l) * sat) * gain, name, 24, 1.4)


def sheet(src, name, cell, hs):
    """品红底四件 -> 一行四格，每件缩到 hs 像素高，脚底贴着格底。"""
    A, B = np.full((cell, cell * 4, 3), 70.), np.zeros((cell, cell * 4), bool)
    for k, (c, m) in enumerate(cut(RAW + src + ".jpg")):
        h = hs[k]; w = max(1, round(c.shape[1] * h / c.shape[0]))
        if w > cell - 2: h, w = round(h * (cell - 2) / w), cell - 2
        al = box(m[..., None] * 1., w, h)[..., 0]; rgb = box(c * m[..., None], w, h) / np.maximum(al, 1e-3)[..., None]; al = al > .5; x = k * cell + (cell - w) // 2
        l = (rgb @ LUM)[..., None]; rgb = l + (rgb - l) * .85
        A[cell - h:, x:x + w] = np.where(al[..., None], rgb, 70); B[cell - h:, x:x + w] = al
    finish(A, name, 40, 1.2, B)


def main():
    tiled("road", "lys_road", 256, 256, (134, 129, 114), 1.0, .9, .5, 1.5, 20)
    tiled("road_side", "lys_road_side", 256, 256, (92, 99, 103), 1., 1., .5, 1.5, 20)
    for n, c in (("ochre", (164, 142, 104)), ("red", (124, 74, 60)), ("blue", (74, 96, 110))): tiled("awning", "lys_awning_" + n, 128, 128, c, .75, .35, .6, 1.2, 14)
    silk()
    jar()
    pane("shop_door", "lys_shop_door", 94, 128, 1.12, .95, .025); pane("shop_window", "lys_shop_window", 80, 80, 1.1, .95, .02)
    pane("crate", "lys_crate", 48, 48, 1., .85, .01); pane("notice", "lys_notice", 128, 65, 1., .8)
    sheet("goods", "lys_goods", 64, (40, 34, 38, 42)); sheet("sundries", "lys_sundries", 64, (46, 50, 58, 46))
    tiled("road_side", "lys_wall_brick", 256, 256, (118, 112, 99), 1.05, .8, .6, 1.8, 20)
    pane("stud_door", "lys_stud_door", 94, 128, 1.05, .9, .02); pane("medicine", "lys_medicine", 128, 128, 1.15, .9); sheet("north_goods", "lys_north_goods", 64, (62, 60, 58, 34))
    sheet("market", "lys_market", 64, (62, 60, 60, 50)); sheet("yard", "lys_yard", 64, (28, 34, 32, 40))
    lion()


def lion():
    """石狮：一行两格，右边一格是左右镜像。"""
    c = load("lion"); m = np.minimum(c[..., 0], c[..., 2]) - c[..., 1] < 28; ys, xs = np.where(m.sum(1) > 20)[0], np.where(m.sum(0) > 20)[0]
    c, m = c[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1], m[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1]; h = 92; w = round(c.shape[1] * h / c.shape[0]); al = box(m[..., None] * 1., w, h)[..., 0]; rgb = box(c * m[..., None], w, h) / np.maximum(al, 1e-3)[..., None]; al = al > .5
    A, B = np.full((96, 128, 3), 70.), np.zeros((96, 128), bool); x = (64 - w) // 2; l = (rgb @ LUM)[..., None]; rgb = (l + (rgb - l) * .7) * .92
    A[4:, x:x + w] = np.where(al[..., None], rgb, 70); B[4:, x:x + w] = al; A[:, 64:], B[:, 64:] = A[:, 63::-1], B[:, 63::-1]; finish(A, "lys_lion", 20, 1.4, B)


def silk():
    """灯笼绸面：竖骨之间中间亮两边暗。"""
    x = np.arange(32); rib = np.where(x % 8 == 0, .62, .86 + .14 * np.sin((x % 8) / 8 * np.pi)); a = rib[None, :, None] * np.ones((32, 1, 1)) * np.array([186, 62, 46.])
    finish(a, "lys_lantern_silk", 6, .8)


def jar():
    """酱釉：深褐，几道流釉。"""
    rng = np.random.default_rng(6); a = np.zeros((64, 64, 3)) + np.array([84, 58, 42.]); f = low(np.repeat(rng.normal(0, 1, (64, 64, 1)), 3, 2)); a += f * 60
    for _ in range(9): x, h = rng.integers(0, 64), rng.integers(12, 40); a[:h, x:x + 2] *= .8
    finish(a, "lys_jar", 8, .8)


if __name__ == "__main__": main()
