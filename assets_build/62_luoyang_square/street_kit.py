"""洛阳铺面的公用建模函数（#62、#63 共用）：台基、开间、柱子、披檐、两坡顶、山墙、布棚、灯笼。
引擎坐标，Y 上、+Z 朝镜头。"""
import math, os, random, sys
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H + "/../53_wudang_taiji")
import bpy
from taiji_kit import *
import taiji_kit as tk

for n, mn, p, px in (("sdoor", "lys_shop_door", "lys_shop_door", 57), ("swin", "lys_shop_window", "lys_shop_window", 57), ("ochre", "lys_awning_ochre", "lys_awning_ochre", 128), ("rust", "lys_awning_red", "lys_awning_red", 128),
                     ("blue", "lys_awning_blue", "lys_awning_blue", 128), ("crate", "lys_crate_wood", "lys_crate", 64), ("jar", "lys_jar", "lys_jar", 64), ("paper", "lys_notice", "lys_notice", 57), ("silk", "lys_lantern_silk", "lys_lantern_silk", 32)):
    NAMES.append(n); IDX[n] = len(NAMES) - 1; SRC[n] = (AT, p, px); M[n] = hb.pixel_pbr_material(mn, AT, p, roughness=.88)
SOUTH_ONLY = ("door", "window", "sdoor", "swin", "paper", "stud", "drawers")


def done(m, name):
    """同 Mesh.done，另外把新的门窗单片也翻回朝南。"""
    ob = m.done(name); south = hb.v_eng(0, 0, 1)
    pane = {k for k, s in enumerate(ob.material_slots) if s.material in [M[n] for n in SOUTH_ONLY if n in M]}
    for p in ob.data.polygons:
        if p.material_index in pane and p.normal.dot(south) < 0: p.flip()
    ob.data.update(); return ob


def base(m, x0, x1, z0, z1, h, seed=1):
    """台基：一层错缝条石，上面压阑石。"""
    rng = random.Random(seed); m.box(x0 + .08, x1 - .08, -h - .3, -.12, z0, z1 - .08, "stone")
    n = max(1, round(h / .34))
    for r in range(n):
        x = x0; y0 = -h - (.25 if r == 0 else 0) + (h - .12) * r / n; y1 = -h + (h - .12) * (r + 1) / n
        while x < x1 - .01:
            w = min(rng.uniform(.6, 1.1), x1 - x); w = x1 - x if x1 - x - w < .35 else w
            m.box(x + .008, x + w - .008, y0, y1 - .008, z1 - .3, z1 + rng.uniform(-.02, .015), "stone", .02); x += w
    x = x0 - .05
    while x < x1 + .04:
        w = min(1.2, x1 + .05 - x); m.box(x + .006, x + w - .006, -.12, 0, z1 - .42, z1 + .06, "stone", .02); x += w
    m.box(x0, x1, -.12, -.01, z0, z1 - .4, "stone")


def front(m, xs, z, y, kinds, h=2.24, sash=.62, r=.13, wall="wall"):
    """一排开间：D 门、W 窗、P 白墙、B 砖墙。上面一条横窗。"""
    for a, b, k in zip(xs, xs[1:], kinds):
        a, b = a + r * .7, b - r * .7; n = max(1, round((b - a) / (1.65 if k == "D" else 1.4))); w = (b - a) / n
        if k == "D":
            m.box(a, b, y, y + .10, z - .1, z + .12, "red")
            for i in range(n):
                m.panel(a + i * w, a + (i + 1) * w, y + .1, y + .1 + h, z, "sdoor", .02, .98); i and m.box(a + i * w - .03, a + i * w + .03, y + .1, y + .1 + h, z - .02, z + .05, "red")
        elif k == "W":
            m.box(a, b, y, y + .86, z - .1, z + .08, "stone", .02); m.box(a - .02, b + .02, y + .86, y + .94, z - .1, z + .16, "red", .01)
            for i in range(n):
                m.panel(a + i * w, a + (i + 1) * w, y + .94, y + .1 + h, z, "swin"); i and m.box(a + i * w - .03, a + i * w + .03, y + .94, y + .1 + h, z - .02, z + .05, "red")
        else: m.box(a, b, y, y + .7, z - .1, z + .09, "stone", .02); m.box(a, b, y + .7, y + .1 + h, z - .1, z + .02, wall)
        t = y + .1 + h; m.box(a, b, t, t + .10, z - .06, z + .09, "red", .01)
        for i in range(n): m.panel(a + i * w, a + (i + 1) * w, t + .10, t + .10 + sash, z, "window", .5, 1.)
        for i in range(1, n): m.box(a + i * w - .03, a + i * w + .03, t + .1, t + .1 + sash, z - .02, z + .05, "red")
    return y + .2 + h + sash


def posts(m, xs, z, y0, y1, r=.13, base_=True):
    for x in xs: m.lathe([(r + .09, y0), (r + .10, y0 + .08), (r + .02, y0 + .16)] if base_ else [(r, y0), (r, y0 + .1)], 8, x, z, "stone" if base_ else "red"); m.lathe([(r, y0 + .1), (r * .94, y1)], 8, x, z, "red")


def pent(m, x0, x1, z1, y0, z0, y1, mat="tile"):
    """一面披檐：外沿 (z1,y0) 往里升到 (z0,y1)，带瓦垄、椽头、两头的封边。"""
    NV = 4; f = lambda v: (y0 + (y1 - y0) * (.75 * v + .25 * v * v), z1 + (z0 - z1) * v)
    for k in range(NV):
        (a, za), (b, zb) = f(k / NV), f((k + 1) / NV); m.face([(x0, a, za), (x1, a, za), (x1, b, zb), (x0, b, zb)], mat)
    m.face([(x0, y0 - .1, z1), (x1, y0 - .1, z1), (x1, y0, z1), (x0, y0, z1)], mat); m.face([(x0, y0 - .1, z0), (x1, y0 - .1, z0), (x1, y0 - .1, z1), (x0, y0 - .1, z1)], "red")
    n = int((x1 - x0) / .29)
    for i in range(n):
        x = x0 + (i + .5) * (x1 - x0) / n; pr = [[m.v(x + o, f(k / NV)[0] + h, f(k / NV)[1]) for o, h in ((-.07, -.01), (-.045, .055), (.045, .055), (.07, -.01))] for k in range(NV + 1)]
        for a_, b_ in zip(pr, pr[1:]):
            for t in range(3): m.bm.faces.new([a_[t], a_[t + 1], b_[t + 1], b_[t]]).material_index = IDX[mat]
        m.bm.faces.new(pr[0]).material_index = IDX[mat]; m.lathe([(.075, y0 - .07), (.075, y0 + .06)], 6, x, z1 - .02, mat)
    for i in range(int((x1 - x0) / .42)): x = x0 + (i + .5) * .42 * (x1 - x0) / (int((x1 - x0) / .42) * .42); m.box(x - .045, x + .045, y0 - .2, y0 - .1, z1 - .6, z1 - .05, "red")
    for x in (x0, x1): m.sweep([(x, f(k / NV)[0], f(k / NV)[1]) for k in range(NV + 1)], .22, .16, mat)


def saddle(m, hx, zf, zb, y0, y1, ridge=.4):
    """两坡顶：前后檐到正脊，前檐有椽头和滴水。"""
    cz, hz = (zf + zb) / 2, (zf - zb) / 2; gable(m, hx, hz, y0, y1, 0, cz, ridge=ridge)
    m.box(-hx, hx, y0 - .11, y0 + .0, zf - .5, zf, "tile"); m.box(-hx + .3, hx - .3, y0 - .02, y0 + .1, zf - 1.4, zf - .5, "red")
    n = int(2 * hx / .42)
    for i in range(n): x = -hx + (i + .5) * 2 * hx / n; m.box(x - .05, x + .05, y0 - .22, y0 - .11, zf - .85, zf - .07, "red")
    n = int(2 * hx / .29)
    for i in range(n): x = -hx + (i + .5) * 2 * hx / n; m.lathe([(.075, y0 - .08), (.075, y0 + .05)], 6, x, zf - .02, "tile")


def shell(m, hx, d, h, wall="wall"):
    """两边山墙和后墙，露木架。"""
    for s in (-1, 1):
        m.box(s * (hx - .14), s * (hx + .06), 0, h, -d, -.02, wall); m.box(s * (hx - .1), s * (hx + .1), 0, .7, -d, .0, "stone", .02)
        for z in (-d * .5, -.1): m.box(s * (hx + .02), s * (hx + .12), 0, h, z - .09, z + .09, "red")
        m.box(s * (hx + .02), s * (hx + .11), h * .62, h * .62 + .14, -d, 0, "red")
    m.box(-hx, hx, 0, h, -d - .1, -d + .1, wall)


def awning(m, x0, x1, y, z0, z1, drop, mat, pole=True):
    """布棚：里高外低，外沿垂下一截波浪边。"""
    n = max(4, int((x1 - x0) / .36)); rng = random.Random(int(x0 * 7 + 90))
    xs = [x0 + (x1 - x0) * i / n for i in range(n + 1)]; sag = [.05 * math.sin(i * 1.9) - .02 for i in range(n + 1)]
    top, out, low = [(x, y, z0) for x in xs], [(x, y - drop + s, z1) for x, s in zip(xs, sag)], [(x, y - drop - .24 + s - rng.uniform(0, .05), z1 + .02) for x, s in zip(xs, sag)]
    for i in range(n):
        m.face([out[i], out[i + 1], top[i + 1], top[i]], mat); m.face([low[i], low[i + 1], out[i + 1], out[i]], mat)
        a, b = [(p[0], p[1] - .03, p[2]) for p in (out[i], out[i + 1])]; c, e = [(p[0], p[1] - .03, p[2]) for p in (top[i + 1], top[i])]; m.face([e, c, b, a], mat)
    for x in (x0 + .08, x1 - .08):
        m.sweep([(x, y - .02, z0), (x, y - drop - .02, z1 - .02)], .06, .05, "wood")
        if pole: m.lathe([(.05, -.02), (.045, y - drop + .02)], 6, x, z1 - .06, "wood")


def lantern(m, x, y, z, k=1.):
    m.lathe([(.05 * k, y), (.09 * k, y + .02), (.17 * k, y + .08), (.215 * k, y + .19), (.17 * k, y + .30), (.09 * k, y + .36), (.05 * k, y + .38)], 10, x, z, "silk")
    m.lathe([(.10 * k, y + .35), (.10 * k, y + .41), (.015, y + .42), (.015, y + .62)], 8, x, z, "wood"); m.lathe([(.015, y - .22), (.05 * k, y - .16), (.02, y - .04), (.10 * k, y - .02), (.10 * k, y + .03)], 8, x, z, "ochre")
