"""#72 武当场景图：agy 原稿 -> 植物图集和地面贴图。python3 make_scene_art.py
植物原稿一张 2x2 四株，纯 #FF00FF 底。图集 512x128，一格 64：上排往上长（根在格底），下排往下垂（根在格顶或格中）。"""
import os, sys
import numpy as np
from PIL import Image
from scipy import ndimage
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


def box(a, w, h):
    return np.dstack([np.asarray(Image.fromarray(a[..., c].astype(np.float32)).resize((w, h), Image.Resampling.BOX)) for c in range(a.shape[2])]).astype(float)


def finish(a, name, cols, bump, alpha=None, normal=True):
    """限色、存 albedo，按明暗出 OpenGL 法线。alpha 是布尔遮罩。"""
    im = Image.fromarray(a.clip(0, 255).astype(np.uint8)).quantize(cols, Image.Quantize.MEDIANCUT, kmeans=3, dither=Image.Dither.NONE).convert("RGB")
    q = np.asarray(im).astype(float); wrap = alpha is None
    if not wrap: im.putalpha(Image.fromarray((alpha * 255).astype(np.uint8)))
    im.save(f"{OUT}/{name}_albedo.png")
    if normal:
        h = q @ LUM; h = (h - h.min()) / (h.max() - h.min())
        if not wrap: h = np.where(alpha, h, h[alpha].mean())
        n = np.dstack([-(np.roll(h, -1, 1) - np.roll(h, 1, 1)) * bump, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * bump, np.ones_like(h)])
        n /= np.linalg.norm(n, axis=2, keepdims=True); Image.fromarray(((n * .5 + .5) * 255).astype(np.uint8)).save(f"{OUT}/{name}_normal.png")
    g = q @ LUM; seam = max(np.abs(g[0] - g[-1]).mean() / np.abs(np.diff(g, axis=0)).mean(), np.abs(g[:, 0] - g[:, -1]).mean() / np.abs(np.diff(g, axis=1)).mean())
    m = q if wrap else q[alpha][None]
    print(f"[TEX] {name} {im.size} 接缝比 {seam:.2f} 最大饱和度 {((m.max(2) - m.min(2)) / np.maximum(m.max(2), 1)).max():.2f}")


def surface(src, name, size, mean, con, sat, flat, bump, blend=True, cols=16):
    """平铺贴图。blend：首尾交叉淡化；规则砖瓦本来就对得上格子，不淡化。"""
    a = np.asarray(Image.open(f"{H}/raw_agy/{src}.jpg").convert("RGB")).astype(float)
    a = box(tile(a, 64) if blend else a, size, size)
    a -= (low(a) - a.mean((0, 1))) * flat; a -= a.mean((0, 1)); l = (a @ LUM)[..., None]
    finish((l + (a - l) * sat) * con + np.array(mean), name, cols, bump)


def cutout(src, name, w, h, canvas=None, bump=1.4, gain=1.0, sat=.9, square=False):
    """品红底上的单件，裁边后缩到 w x h；canvas 给了就居中放进透明大图。"""
    c = np.asarray(Image.open(f"{H}/raw_agy/{src}.jpg").convert("RGB")).astype(float)
    m = np.minimum(c[..., 0], c[..., 2]) - c[..., 1] < 28
    ys, xs = np.where(m.sum(1) > 40)[0], np.where(m.sum(0) > 40)[0]
    c, m = c[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1], m[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1]
    al = box(m[..., None] * 1.0, w, h)[..., 0]; a = box(c * m[..., None], w, h) / np.maximum(al, 1e-3)[..., None]
    l = (a @ LUM)[..., None]; a = (l + (a - l) * sat) * gain; al = al > .5
    if square: al[:] = True  # 门窗是满幅矩形
    if canvas:
        A, B = np.full((canvas, canvas, 3), 90.0), np.zeros((canvas, canvas), bool); y, x = (canvas - h) // 2, (canvas - w) // 2
        A[y:y + h, x:x + w] = np.where(al[..., None], a, 90); B[y:y + h, x:x + w] = al; a, al = A, B
    finish(a, name, 20, bump, None if square else al)


def herbs():
    for k, (c, m) in enumerate(cut(f"{H}/raw_agy/wd2_herb.jpg")):
        if k == 3: continue  # 只要三种
        h = min(44, int(30 * c.shape[0] / c.shape[1])); rgb, al = shrink(c, m, h); h, w = al.shape
        A = np.zeros((48, 32, 4)); A[..., :3] = (58, 68, 38); y, x = 48 - h, (32 - w) // 2
        A[y:, x:x + w, :3] = np.where(al[..., None], rgb * .9, (58, 68, 38)); hi = A[..., :3].max(2, keepdims=True)
        A[..., :3] = np.maximum(A[..., :3], hi * .4)  # 红果压到饱和度 0.6 以内
        A[y:, x:x + w, 3] = al * 255
        Image.fromarray(A.clip(0, 255).astype(np.uint8), "RGBA").save(f"{OUT}/wd2_herb_{'abc'[k]}_albedo.png")


def backdrop(src, name, w, h, white, deep=1.0):
    """远景层：白底（远山）或深蓝底（云海）换成半透明，左右首尾交叉淡化，下缘渐隐。"""
    a = np.asarray(Image.open(f"{H}/raw_agy/{src}.jpg").convert("RGB")).astype(float)
    k = 48; t = np.linspace(0, 1, k)[None, :, None]  # 只接左右
    a = np.concatenate([a[:, -k:] * (1 - t) + a[:, :k] * t, a[:, k:-k]], 1)
    ink = (255 - a.min(2)) / 60 if white else (a @ LUM - 34) / 110
    ink = np.where(ink < .08, 0, ink).clip(0, 1)
    if white:  # 和天空连通的浅色才透明，山体里的留白保持不透
        sky, n = ndimage.label(ink < .12); top = np.unique(sky[0]); ink = np.where(np.isin(sky, top[top > 0]), 0, np.maximum(ink, .92))
    bg = np.array([255.0] * 3) if white else np.array([16.0, 24, 40])
    c = a if white else bg + (a - bg) / np.maximum(ink, .25)[..., None]
    l = (c @ LUM)[..., None]; c = l + (c - l) * (.9 if white else .55)
    c = 255 - (255 - c) * deep if white else c
    ph = round(a.shape[0] * w / a.shape[1]); al = box(ink[..., None], w, ph)[..., 0]
    c = box(c * ink[..., None], w, ph) / np.maximum(al, 1e-3)[..., None]
    solid = box(((255 - a.min(2)) > 14)[..., None] * 1.0, w, ph)[..., 0] if white else al
    ys = np.where((solid > .1).sum(1) > w * .02)[0]; bot = min(ys[-1] + 1, ph); c, al = c[:bot][-h:], al[:bot][-h:]
    if al.shape[0] < h: pad = h - al.shape[0]; c = np.pad(c, ((pad, 0), (0, 0), (0, 0)), mode="edge"); al = np.pad(al, ((pad, 0), (0, 0)))
    if white: al = al * np.clip((h - np.arange(h)) / (h * .38), 0, 1)[:, None] ** 1.2
    al = np.round(al * 12) / 12  # 透明度分级，保住像素感
    im = Image.fromarray(np.where(al[..., None] > 0, c, c[al > 0].mean(0)).clip(0, 255).astype(np.uint8)).quantize(20, Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    im.putalpha(Image.fromarray((al * 255).astype(np.uint8))); im.save(f"{OUT}/{name}_albedo.png")
    print(f"[BACK] {name} {im.size} 内容起始行 {np.where(al.max(1) > 0)[0][0]}")


def main():
    plants(); herbs()
    #        原稿              成品          边长  平均色            对比 饱和 压平 法线
    surface("gr_grass", "wd2_turf", 256, (84, 90, 52), .9, 1.0, .5, 1.3)
    surface("gr_dirt", "wd2_trail", 256, (132, 106, 74), .9, .9, .6, 1.6)
    surface("wd2_paving", "wd2_paving", 256, (88, 96, 97), 1.05, .8, .5, 1.8, blend=False)
    surface("wd2_path_stone", "wd2_path_stone", 128, (118, 119, 108), 1.0, .8, .3, 1.5, blend=False)
    surface("wd2_wall_brick", "wd2_wall_brick", 256, (102, 102, 90), 1.0, .85, .6, 2.0)
    surface("wd2_plaster", "wd2_plaster", 256, (172, 166, 148), .9, .9, .7, 1.0)
    surface("wd2_roof_tile", "wd2_roof_tile", 128, (62, 70, 74), 1.0, 1.0, .4, 2.0, blend=False)
    surface("wd2_timber", "wd2_timber", 256, (108, 58, 46), .85, .76, .6, 1.2)
    surface("wd2_bronze", "wd2_bronze", 256, (84, 78, 58), .85, .6, .75, 1.2)
    cutout("wd2_taiji", "wd2_taiji", 457, 457, canvas=512, bump=1.2, gain=.7)
    cutout("wd2_window_lattice", "wd2_window_lattice", 74, 80, square=True)
    cutout("wd2_door_lattice", "wd2_door_lattice", 74, 149, square=True)
    backdrop("wd2_far_ridge_a", "wd2_far_ridge_a", 1024, 384, True)  # 山峰高，256 装不下
    backdrop("wd2_far_ridge_b", "wd2_far_ridge_b", 1024, 256, True, deep=1.7)
    backdrop("wd2_cloud_sea_a", "wd2_cloud_sea_a", 512, 256, False)
    backdrop("wd2_cloud_sea_b", "wd2_cloud_sea_b", 512, 256, False)


if __name__ == "__main__": main()
