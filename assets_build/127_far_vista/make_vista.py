"""远景和前景剪影：agy 原稿（白底）-> 半透明贴图。python3 make_vista.py
远景：和天空连通的白色抠掉，下缘渐隐进云雾，左右接缝或渐隐。前景：按黑白抠，边缘一刀切，不留白边。"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage
H = os.path.dirname(os.path.abspath(__file__))
OUT = H + "/../../demos/godot-cuihu/assets/textures"
#        原稿      成品             宽    颜色数  左右怎么收       下缘渐隐占几成
FAR = [("peaks", "far_wudang_peaks", 1024, 24, "clear", .30), ("peaks2", "far_karst_range", 1024, 16, "wrap", .30),
       ("fort", "far_heifeng_fort", 1024, 32, "fade", .34), ("lake", "far_lake_hills", 1024, 24, "wrap", .22),
       ("city", "far_luoyang_city", 1024, 32, "wrap", .20), ("hills", "far_mang_hills", 1024, 16, "wrap", .28)]
FRONT = [("pinefg", "front_pine", 640), ("bamboofg", "front_bamboo", 640), ("grassfg", "front_grass", 640)]


def box(a, w, h):
    return np.dstack([np.asarray(Image.fromarray(a[..., c].astype(np.float32)).resize((w, h), Image.Resampling.BOX)) for c in range(a.shape[2])]).astype(float)


def far(src, name, w, cols, side, fade):
    a = np.asarray(Image.open(f"{H}/raw_agy/{src}.jpg").convert("RGB")).astype(float)
    if side == "wrap":
        k = 90; t = np.linspace(0, 1, k)[None, :, None]
        a = np.concatenate([a[:, -k:] * (1 - t) + a[:, :k] * t, a[:, k:-k]], 1)
    white = a.min(2) > 243
    lab, _ = ndimage.label(white); top = np.unique(lab[0]); sky = np.isin(lab, top[top > 0])
    if side != "wrap":  # 箭楼、吊桥缝里圈住的白也是天；下半截的白是雾，留着
        hole = a.min(2) > 226; hole[int(a.shape[0] * .62):] = False; sky |= hole
    m = ~ndimage.binary_dilation(sky, iterations=1)
    low = np.where(m.mean(1) > .5)[0]; a, m = (a[:low[-1] - 6], m[:low[-1] - 6]) if side == "wrap" else (a, m)
    h = round(a.shape[0] * w / a.shape[1]); al = box(m[..., None] * 1.0, w, h)[..., 0]
    c = box(a * m[..., None], w, h) / np.maximum(al, 1e-3)[..., None]
    al = np.where(al > .45, 1.0, 0.0)
    ramp = np.clip((h - np.arange(h)) / (h * fade), 0, 1)[:, None] ** 1.3; al = al * ramp
    if side == "fade":
        x = np.arange(w); al = al * np.clip(np.minimum(x, w - 1 - x) / (w * .10), 0, 1)[None, :]
    al = np.round(al * 16) / 16
    solid = al > 0; ys = np.where(solid.any(1))[0]; y0 = max(0, ys[0] - 4); c, al, solid = c[y0:], al[y0:], solid[y0:]
    c[~solid] = c[solid].mean(0)
    im = Image.fromarray(c.clip(0, 255).astype(np.uint8)).quantize(cols, Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    im.putalpha(Image.fromarray((al * 255).astype(np.uint8))); im.save(f"{OUT}/{name}.png"); print("[FAR]", name, im.size)


def front(src, name, w):
    a = np.asarray(Image.open(f"{H}/raw_agy/{src}.jpg").convert("L")).astype(float)
    h = round(a.shape[0] * w / a.shape[1]); al = box((a < 128)[..., None] * 1.0, w, h)[..., 0] > .5
    v = box(a[..., None], w, h)[..., 0].clip(0, 70)
    ys, xs = np.where(al.any(1))[0], np.where(al.any(0))[0]
    al, v = al[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1], v[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1]
    v = np.where(al, np.round(v / 12) * 12, 20); rgb = np.dstack([v * .55, v * .75, v * .72])
    Image.fromarray(np.dstack([rgb, al * 255]).astype(np.uint8), "RGBA").save(f"{OUT}/{name}.png"); print("[FRONT]", name, al.shape[::-1])


if __name__ == "__main__":
    for r in FAR: far(*r)
    for r in FRONT: front(*r)
