"""#72 武当场景图：agy 原稿 -> 植物图集和地面贴图。python3 make_scene_art.py
植物原稿一张 2x2 四株，纯 #FF00FF 底。图集 512x128，一格 64：上排往上长（根在格底），下排往下垂（根在格顶或格中）。"""
import os, sys
import numpy as np
from PIL import Image
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H + "/../51_wudang_mountain")
from make_kit_textures import LUM, low, tile
OUT = H + "/../../demos/godot-cuihu/assets/textures"
CELL = 64
# 原稿, 行, 起始列, 对齐, 四株的目标高度（像素，0 = 不用）, 往橄榄绿收的比例, 亮度倍数
OLIVE = np.array([1.02, 1.08, .58])
PLANTS = [("pl_grass", 0, 0, "bottom", (24, 28, 22, 26), .8, 1.25), ("pl_flower", 0, 4, "bottom", (40, 30, 27, 32), 0, 1.1),
          ("pl_hang", 1, 0, "top", (40, 56, 48, 46), .3, 1.0),
          ("pl_hang", 1, 4, "center", (26, 34, 24, 28), .3, 1.1)]  # 石缝草：同一批垂草缩小


def cut(path):
    a = np.asarray(Image.open(path).convert("RGB")).astype(float); h, w = a.shape[0] // 2, a.shape[1] // 2
    for q in range(4):
        c = a[q // 2 * h:(q // 2 + 1) * h, q % 2 * w:(q % 2 + 1) * w]
        solid = np.minimum(c[..., 0], c[..., 2]) - c[..., 1] < 28  # 红蓝都明显高过绿就是底色或染边
        # 去掉零星杂点：一行一列里至少有 3 个实心像素才算内容
        ys, xs = np.where(solid.sum(1) > 3)[0], np.where(solid.sum(0) > 3)[0]
        yield c[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1], solid[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1]


def shrink(c, m, h):
    w = max(1, round(c.shape[1] * h / c.shape[0]))
    if w > CELL - 2: h, w = round(h * (CELL - 2) / w), CELL - 2
    r = lambda x: np.asarray(Image.fromarray(x.astype(np.float32)).resize((w, h), Image.Resampling.BOX))
    al = r(m * 1.0); rgb = np.dstack([r(c[..., k] * m) for k in range(3)]) / np.maximum(al, 1e-3)[..., None]
    return rgb, al > .42


def plants():
    A = np.zeros((CELL * 2, CELL * 8, 4))
    for f, row, col, align, hs, olive, gain in PLANTS:
        for k, (c, m) in enumerate(cut(f"{H}/raw_agy/{f}.jpg")):
            if not hs[k]: continue
            rgb, al = shrink(c, m, hs[k]); h, w = al.shape
            rgb = (rgb * (1 - olive) + (rgb @ LUM)[..., None] * OLIVE * olive) * gain
            x = (col + k) * CELL + (CELL - w) // 2
            y = row * CELL + {"bottom": CELL - h, "top": 0, "center": (CELL - h) // 2}[align]
            A[y:y + h, x:x + w, :3] = np.where(al[..., None], rgb, 0); A[y:y + h, x:x + w, 3] = al * 255
    solid = A[..., 3] > 0; px = A[..., :3][solid]
    # 收颜色：和场景统一的有限色板，透明处铺暗绿，边上不出杂色
    pal = Image.fromarray(px[None].clip(0, 255).astype(np.uint8)).quantize(40, Image.Quantize.MEDIANCUT, kmeans=3, dither=Image.Dither.NONE).convert("RGB")
    A[..., :3] = (58, 68, 38); A[..., :3][solid] = np.asarray(pal)[0]
    Image.fromarray(A.astype(np.uint8), "RGBA").save(OUT + "/wd2_crag_plants.png"); print("[ATLAS]", solid.sum(), "px")


def ground(src, name, mean, con, sat, flat, bump):
    a = tile(np.asarray(Image.open(f"{H}/raw_agy/{src}.jpg").convert("RGB")).astype(float), 64)
    a = np.dstack([np.asarray(Image.fromarray(a[..., c].astype(np.float32)).resize((256, 256), Image.Resampling.BOX)) for c in range(3)]).astype(float)
    a -= (low(a) - a.mean((0, 1))) * flat; a -= a.mean((0, 1)); l = (a @ LUM)[..., None]
    a = (l + (a - l) * sat) * con + np.array(mean)
    im = Image.fromarray(a.clip(0, 255).astype(np.uint8)).quantize(16, Image.Quantize.MEDIANCUT, kmeans=3, dither=Image.Dither.NONE).convert("RGB")
    im.save(f"{OUT}/{name}_albedo.png"); q = np.asarray(im).astype(float); h = q @ LUM; h = (h - h.min()) / (h.max() - h.min())
    n = np.dstack([-(np.roll(h, -1, 1) - np.roll(h, 1, 1)) * bump, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * bump, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True); Image.fromarray(((n * .5 + .5) * 255).astype(np.uint8)).save(f"{OUT}/{name}_normal.png")
    print("[TEX]", name, "最大饱和度 %.2f" % ((q.max(2) - q.min(2)) / np.maximum(q.max(2), 1)).max())


plants()
ground("gr_grass", "wd2_turf", (84, 90, 52), .9, 1.0, .5, 1.3)
ground("gr_dirt", "wd2_trail", (132, 106, 74), .9, .9, .6, 1.6)
