"""洛阳中央广场的铺面和街上的东西（看板 #62 样板）：客栈、书院、武馆、酒肆、民居、牌坊、布告栏、古井、推车、酒坛、灯笼。
blender --background --factory-startup --python build_square.py [-- --preview 图.png]
引擎坐标，Y 上、+Z 朝镜头。铺面原点在正面墙脚正中、台基顶面；尺寸对应 60_luoyang_layout/layout_data.py 的 CITY。"""
import math, os, random, sys
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H + "/../53_wudang_taiji")
import bpy
from taiji_kit import *
import taiji_kit as tk

for n, mn, p, px in (("sdoor", "lys_shop_door", "lys_shop_door", 57), ("swin", "lys_shop_window", "lys_shop_window", 57), ("ochre", "lys_awning_ochre", "lys_awning_ochre", 128), ("rust", "lys_awning_red", "lys_awning_red", 128),
                     ("blue", "lys_awning_blue", "lys_awning_blue", 128), ("crate", "lys_crate_wood", "lys_crate", 64), ("jar", "lys_jar", "lys_jar", 64), ("paper", "lys_notice", "lys_notice", 57), ("silk", "lys_lantern_silk", "lys_lantern_silk", 32)):
    NAMES.append(n); IDX[n] = len(NAMES) - 1; SRC[n] = (AT, p, px); M[n] = hb.pixel_pbr_material(mn, AT, p, roughness=.88)
SOUTH_ONLY = ("door", "window", "sdoor", "swin", "paper")


def done(m, name):
    """同 Mesh.done，另外把新的门窗单片也翻回朝南。"""
    ob = m.done(name); south = hb.v_eng(0, 0, 1)
    pane = {k for k, s in enumerate(ob.material_slots) if s.material in [M[n] for n in SOUTH_ONLY]}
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


# ================================================================ 洛水客栈：11 × 5.4，两层，楼下披檐，楼上回廊
m = Mesh(); hx = 5.5; base(m, -5.9, 5.9, -5.7, 1.0, .45, 1); xs = [-5.4, -3.6, -1.9, 1.9, 3.6, 5.4]
top = front(m, xs, 0, 0, "WWDWW", h=2.2, sash=.5); posts(m, xs, .02, 0, 3.05); shell(m, hx, 5.4, 3.05)
m.box(-5.6, 5.6, 2.9, 3.12, -.16, .2, "red", .02); m.box(-5.6, 5.6, 3.05, 3.2, -5.5, .0, "red")
pent(m, -6.0, 6.0, 1.05, 3.02, -.15, 3.72)
F = 3.74; m.box(-5.7, 5.7, F - .12, F, -5.4, .05, "red", .02)      # 楼板
xu = [-5.2, -3.1, -1.05, 1.05, 3.1, 5.2]; front(m, xu, -.95, F, "WWDWW", h=1.75, sash=.3); posts(m, xu, -.06, F, F + 2.42, .10, False)
for i in range(len(xu) - 1):   # 栏杆：上下横木、直棂
    a, b = xu[i] + .08, xu[i + 1] - .08
    for y in (.12, .62): m.box(a, b, F + y, F + y + .07, -.11, -.03, "red")
    k = int((b - a) / .2)
    for j in range(1, k): x = a + (b - a) * j / k; m.box(x - .02, x + .02, F + .15, F + .64, -.09, -.05, "red")
for s in (-1, 1): m.box(s * 5.12, s * 5.3, F, F + 2.4, -5.2, -.95, "wall"); m.box(s * 5.26, s * 5.36, F, F + 2.4, -1.05, -.88, "red")
m.box(-5.2, 5.2, F, F + 2.4, -5.3, -5.1, "wall"); m.box(-5.4, 5.4, F + 2.26, F + 2.48, -.16, .04, "red", .02); m.box(-5.3, 5.3, F + 2.4, F + 2.48, -5.2, -.05, "red")
roof(m, 6.4, 3.55, 4.6, 1.85, F + 2.62, F + 3.5, .46, 0, -2.6); gable(m, 4.7, 1.9, F + 3.46, F + 4.75, 0, -2.6, ridge=.44)
done(m, "LYS_Inn")

# ================================================================ 洛邑书院：7.2 × 5，高台基，白墙素净
m = Mesh(); hx = 3.6; base(m, -4.0, 4.0, -5.3, 1.6, .9, 2); xs = [-3.5, -1.3, 1.3, 3.5]
front(m, xs, 0, 0, "WDW", h=2.3, sash=.6); posts(m, xs, .02, 0, 3.25); posts(m, [-3.5, -1.3, 1.3, 3.5], 1.15, 0, 2.95, .11); shell(m, hx, 5.0, 3.25)
m.box(-3.75, 3.75, 2.72, 2.96, 1.04, 1.26, "red", .02); m.box(-3.7, 3.7, 3.08, 3.3, -.14, .2, "red", .02)
for x in xs: m.box(x - .07, x + .07, 2.7, 2.86, 0, 1.15, "red")
for x in xs[1:-1]:
    for s in (-1, 1): m.poly([(x + s * .1, 2.72), (x + s * .55, 2.72), (x + s * .42, 2.6), (x + s * .1, 2.38)], 1.1, 1.18, "paint")
saddle(m, 4.35, 1.95, -5.7, 2.98, 5.35, .42); done(m, "LYS_Academy")

# ================================================================ 中州武馆：10 × 5.2，朱门砖墙，歇山顶
m = Mesh(); hx = 5.0; base(m, -5.4, 5.4, -5.5, 1.4, .6, 3); xs = [-4.9, -2.8, -1.3, 1.3, 2.8, 4.9]
front(m, xs, 0, 0, "PWDWP", h=2.45, sash=.6, r=.16); posts(m, xs, .02, 0, 3.45, .16); shell(m, hx, 5.2, 3.45, "wall")
m.box(-5.1, 5.1, 3.2, 3.5, -.16, .24, "red", .02); m.box(-5.1, 5.1, 3.02, 3.2, .1, .22, "paint", .02); brackets(m, -4.9, 4.9, .2, 3.5, 11)
for s in (-1, 1):   # 白墙上挂的圆木靶和一排木钉
    m.poly([(s * 3.85 + .42 * math.cos(t), 1.75 + .42 * math.sin(t)) for t in [i * math.pi / 8 for i in range(16)]], .02, .08, "wood"); m.poly([(s * 3.85 + .27 * math.cos(t), 1.75 + .27 * math.sin(t)) for t in [i * math.pi / 8 for i in range(16)]], .08, .1, "ochre"); m.poly([(s * 3.85 + .12 * math.cos(t), 1.75 + .12 * math.sin(t)) for t in [i * math.pi / 6 for i in range(12)]], .1, .12, "rust")
roof(m, 6.2, 3.7, 4.3, 1.9, 3.86, 4.75, .5, 0, -2.4); gable(m, 4.4, 1.95, 4.7, 6.1, 0, -2.4, ridge=.5); done(m, "LYS_Wuguan")

# ================================================================ 酒肆：7.2 × 5；民居两种（广场南边和两头的街景）
m = Mesh(); base(m, -4.0, 4.0, -5.3, 1.0, .3, 4); xs = [-3.5, -1.3, 1.3, 3.5]; front(m, xs, 0, 0, "WDW", h=2.1, sash=.42); posts(m, xs, .02, 0, 2.8); shell(m, 3.6, 5.0, 2.8)
m.box(-3.7, 3.7, 2.66, 2.86, -.14, .2, "red", .02); saddle(m, 4.3, .95, -5.7, 2.86, 5.0, .38); done(m, "LYS_Tavern")
for nm, w, kinds, hh in (("LYS_HouseA", 4.0, "PWDWP", 2.6), ("LYS_HouseB", 3.6, "WPDP", 2.75)):
    m = Mesh(); n = len(kinds); xs = [-w + .1 + i * (2 * w - .2) / n for i in range(n + 1)]; m.box(-w - .15, w + .15, -.4, 0, -3.7, .3, "stone", .03)
    front(m, xs, 0, 0, kinds, h=1.95, sash=.36, r=.1); posts(m, xs, .02, 0, hh, .1, False); shell(m, w, 3.6, hh); m.box(-w - .05, w + .05, hh - .16, hh + .04, -.12, .16, "red", .02); saddle(m, w + .55, .8, -4.2, hh + .06, hh + 1.75, .34); done(m, nm)

# ================================================================ 牌坊：四柱三间木牌坊，三个瓦顶
m = Mesh(); XI, XO = 1.95, 3.75
for x, t in ((-XO, 3.9), (-XI, 5.0), (XI, 5.0), (XO, 3.9)):
    m.box(x - .34, x + .34, -.3, .3, -.5, .5, "stone", .04); m.box(x - .27, x + .27, .3, .52, -.4, .4, "stone", .04); m.lathe([(.19, .5), (.18, t)], 10, x, 0, "red")
    for s in (-1, 1): m.poly([(s * .22, .5), (s * .62, .5), (s * .58, .8), (s * .40, 1.12), (s * .22, 1.5)] , x - .09, x + .09, "stone", "zy")
def beam(a, b, y, h, t, mat): m.box(a, b, y, y + h, -t, t, mat, .02)
beam(-XI, XI, 3.55, .3, .13, "red"); beam(-XI, XI, 3.85, .82, .06, "paint"); beam(-XI - .15, XI + .15, 4.67, .26, .16, "red")
for s in (-1, 1):
    a, b = sorted((s * XI, s * XO)); beam(a, b, 2.85, .24, .12, "red"); beam(a, b, 3.09, .4, .055, "paint"); beam(a - .1, b + .1, 3.49, .22, .15, "red")
    for x, d, y in ((XI, -1, 3.55), (XI, 1, 2.85), (XO, -1, 2.85)): m.poly([(s * (x + d * .17), y), (s * (x + d * .7), y), (s * (x + d * .6), y - .14), (s * (x + d * .34), y - .2), (s * (x + d * .17), y - .5)], -.05, .05, "paint")
for cx, w, y in ((0, 2.55, 5.12), (-2.95, 1.35, 3.9), (2.95, 1.35, 3.9)):
    brackets(m, cx - w + .5, cx + w - .5, 0, y - .2, 7 if cx == 0 else 4); brackets(m, cx - w + .5, cx + w - .5, 0, y - .2, 7 if cx == 0 else 4, -1)
    roof(m, w, .95, w - .35, .1, y + .14, y + .72, .3, cx, 0); m.box(cx - w + .3, cx + w - .3, y + .68, y + .96, -.12, .12, "tile", .03)
    for s in (-1, 1): m.poly([(cx + s * (w - .75), y + .9), (cx + s * (w - .3), y + .9), (cx + s * (w - .22), y + 1.3), (cx + s * (w - .45), y + 1.42), (cx + s * (w - .5), y + 1.12)], -.09, .09, "tile")
done(m, "LYS_Paifang")

# ================================================================ 街上的东西
m = Mesh()   # 布告栏 2.6 米
for s in (-1, 1): m.box(s * 1.2 - .07, s * 1.2 + .07, -.1, 2.2, -.07, .07, "red"); m.box(s * 1.2 - .2, s * 1.2 + .2, -.1, .22, -.22, .22, "stone", .03)
m.box(-1.2, 1.2, .72, 1.98, -.05, .03, "wood"); m.panel(-1.12, 1.12, .78, 1.92, .035, "paper"); m.box(-1.3, 1.3, .62, .74, -.08, .1, "red", .01); m.box(-1.3, 1.3, 1.95, 2.1, -.08, .1, "red", .01); pent(m, -1.55, 1.55, .5, 2.12, -.02, 2.5)
m.face([(-1.55, 2.5, -.02), (1.55, 2.5, -.02), (1.55, 2.14, -.45), (-1.55, 2.14, -.45)], "tile"); m.box(-1.6, 1.6, 2.46, 2.62, -.1, .08, "tile", .02); done(m, "LYS_Notice")
m = Mesh()   # 古井：八角石栏、辘轳架、小顶
m.lathe([(.98, -.2), (.98, .1), (.82, .12), (.80, .62), (.88, .64), (.88, .76), (.58, .76), (.56, .1)], 8, 0, 0, "stone")
for s in (-1, 1): m.box(s * .98 - .07, s * .98 + .07, -.05, 2.1, -.07, .07, "wood")
m.box(-1.15, 1.15, 1.3, 1.42, -.06, .06, "wood"); m.poly([(.13 * math.cos(i * math.pi / 5), 1.36 + .13 * math.sin(i * math.pi / 5)) for i in range(10)], -.5, .5, "wood", "zy"); m.box(-.02, .02, .7, 1.3, .1, .13, "ochre"); m.lathe([(.12, .78), (.16, 1.02), (.13, 1.02), (.1, .8)], 9, 0, .12, "wood")
saddle(m, 1.45, .8, -.8, 2.1, 2.7, .2); done(m, "LYS_Well")
def wheel(x, z, r):
    ring = [(x + r * math.cos(i * math.pi / 8), r + r * math.sin(i * math.pi / 8)) for i in range(16)]; m.poly(ring, z - .04, z + .04, "wood"); m.poly([(x + (a - x) * .78, r + (b - r) * .78) for a, b in ring], z - .05, z + .05, "crate"); m.poly([(x + (a - x) * .25, r + (b - r) * .25) for a, b in ring], z - .1, z + .1, "wood")
m = Mesh()   # 两轮推车，车上摞着货箱和布包
for s in (-1, 1): wheel(-.1, s * .54, .42)
m.box(-1.0, 1.0, .46, .56, -.46, .46, "wood")
for z in (-.42, .42): m.box(-1.0, 1.0, .56, .72, z - .03, z + .03, "wood"); m.box(.9, 1.75, .5, .57, z - .03, z + .03, "wood")
m.box(1.68, 1.75, .5, .57, -.42, .42, "wood"); m.box(1.3, 1.36, 0, .5, -.4, -.34, "wood"); m.box(1.3, 1.36, 0, .5, .34, .4, "wood")
for x, z, w, h in ((-.62, -.05, .30, .52), (.02, -.08, .27, .46), (.6, .04, .24, .40)): m.box(x - w, x + w, .56, .56 + h, z - .3, z + .3, "crate", .015)
m.box(-.42, .3, 1.02, 1.3, -.28, .24, "ochre", .09); m.box(.32, .84, .96, 1.14, -.2, .26, "blue", .07); done(m, "LYS_Cart")
m = Mesh()   # 三只酒坛
for x, z, k in ((-.4, 0, 1.0), (.32, .1, .84), (0, .55, .66)):
    m.lathe([(.16 * k, 0), (.30 * k, .18 * k), (.34 * k, .42 * k), (.24 * k, .66 * k), (.15 * k, .72 * k)], 12, x, z, "jar"); m.lathe([(.19 * k, .68 * k), (.20 * k, .74 * k), (.14 * k, .84 * k), (.01, .86 * k)], 10, x, z, "rust")
done(m, "LYS_Jars")
m = Mesh()   # 一摞木箱
for x, y, z, w, r in ((-.38, 0, 0, .36, 0), (.42, 0, .06, .32, 0), (-.05, .72, -.02, .3, 0)): m.box(x - w, x + w, y, y + 2 * w, z - w, z + w, "crate", .015)
done(m, "LYS_Crates")
m = Mesh()   # 货摊：长桌、斜货板、布棚。棚布分三色
for mat, nm in (("ochre", "LYS_StallOchre"), ("rust", "LYS_StallRed"), ("blue", "LYS_StallBlue")):
    m = Mesh()
    for x in (-1.35, 1.35):
        for z in (-.45, .45): m.box(x - .04, x + .04, 0, .72, z - .04, z + .04, "wood")
    m.box(-1.5, 1.5, .70, .78, -.55, .55, "wood", .01); m.box(-1.46, 1.46, .16, .72, .5, .53, mat); m.box(-1.3, 1.3, .22, .28, -.45, .4, "wood"); m.box(-.95, -.35, .28, .66, -.3, .2, "crate", .01); m.box(.2, .9, .28, .6, -.3, .2, "crate", .01)
    for x in (-1.55, 1.55): m.lathe([(.05, 0), (.045, 2.5)], 6, x, -.7, "wood")
    awning(m, -1.75, 1.75, 2.5, -.75, .85, .42, mat); done(m, nm)
for mat, nm in (("ochre", "LYS_CounterOchre"), ("rust", "LYS_CounterRed")):   # 没有棚的矮柜台
    m = Mesh(); m.box(-1.5, 1.5, .70, .78, -.4, .5, "wood", .01); m.box(-1.52, 1.52, .30, .72, .46, .50, mat); m.box(-1.52, 1.52, .74, .795, -.2, .5, mat)
    for x in (-1.4, -.5, .5, 1.4): m.box(x - .04, x + .04, 0, .72, .36, .44, "wood"); m.box(x - .04, x + .04, 0, .72, -.36, -.28, "wood")
    for x, w in ((-1.95, .3), (1.98, .27)): m.box(x - w, x + w, 0, 2 * w, -.3, .3, "crate", .01)
    done(m, nm)
m = Mesh(); awning(m, -1.75, 1.75, 2.62, .05, 1.35, .5, "ochre", False); done(m, "LYS_AwningOchre"); m = Mesh(); awning(m, -1.2, 1.2, 2.5, .05, 1.25, .5, "blue", False); done(m, "LYS_AwningBlue")
m = Mesh(); lantern(m, 0, -.62, 0); done(m, "LYS_Lantern")
m = Mesh()   # 方桌和两条长凳（酒肆、客栈门外）
m.box(-.5, .5, .66, .73, -.5, .5, "wood", .01)
for x in (-.42, .42):
    for z in (-.42, .42): m.box(x - .04, x + .04, 0, .66, z - .04, z + .04, "wood")
for s in (-1, 1): m.box(s * .84 - .13, s * .84 + .13, .38, .44, -.5, .5, "wood", .01); m.box(s * .84 - .1, s * .84 + .1, 0, .38, -.4, -.34, "wood"); m.box(s * .84 - .1, s * .84 + .1, 0, .38, .34, .4, "wood")
m.lathe([(.07, .73), (.11, .8), (.10, .88), (.05, .92), (.05, .95)], 8, -.08, -.1, "jar"); m.lathe([(.03, .73), (.06, .79), (.05, .79)], 8, .2, .12, "stone"); m.lathe([(.03, .73), (.06, .79), (.05, .79)], 8, -.26, .2, "stone"); done(m, "LYS_Table")
m = Mesh()   # 招子的挑杆：从墙上伸出来，布幌用 SceneSign 挂
m.lathe([(.05, 0), (.045, 3.3)], 7, 0, 0, "wood"); m.box(-.06, .75, 3.1, 3.17, -.03, .03, "wood"); m.box(-.2, .2, -.1, .2, -.2, .2, "stone", .03); m.lathe([(.05, 3.3), (.08, 3.36), (.02, 3.46)], 7, 0, 0, "wood"); done(m, "LYS_FlagPole")
m = Mesh()   # 抱鼓石：武馆门口一对
m.box(-.45, .45, 0, .34, -.3, .3, "stone", .04)
for w, k in ((.14, 1.), (.18, .6)): m.poly([(k * .4 * math.cos(i * math.pi / 9), .74 + k * .4 * math.sin(i * math.pi / 9)) for i in range(18)], -w, w, "stone")
done(m, "LYS_DrumStone")

for o in bpy.context.scene.objects: print("[PART]", o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])
for p in ("/assets_build/exports/ly_square.glb", "/demos/godot-cuihu/assets/models/ly_square.glb"): hb.export_glb(R + p)
if "--preview" in sys.argv:
    sc = bpy.context.scene; sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    place = {"LYS_Inn": (-13, .45, -4), "LYS_Academy": (-2, .9, -4), "LYS_Wuguan": (9, .6, -4), "LYS_Tavern": (19, .3, -4), "LYS_HouseA": (-13, 0, 8), "LYS_HouseB": (19, 0, 8), "LYS_Paifang": (-3, 0, 5), "LYS_Notice": (4, 0, 5), "LYS_Well": (7.5, 0, 5), "LYS_Cart": (11, 0, 5), "LYS_Jars": (4, 0, 8), "LYS_Crates": (6, 0, 8),
             "LYS_StallOchre": (-6, 0, 9), "LYS_StallRed": (-2, 0, 9), "LYS_StallBlue": (2, 0, 9.5), "LYS_AwningOchre": (-13, .45, -4), "LYS_AwningBlue": (19, .3, -4), "LYS_Lantern": (-10, 3, -2.7), "LYS_Table": (8, 0, 9), "LYS_FlagPole": (14, 0, 5), "LYS_DrumStone": (13, 0, 9)}
    for n, p in place.items(): bpy.data.objects[n].location = hb.v_eng(*p)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.62, .64, .62, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .8
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.4; sun.rotation_euler = (.75, .35, .3); sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 40
    cam.location = hb.v_eng(3, 14, 40); cam.rotation_euler = (hb.v_eng(3, 2.4, 0) - cam.location).to_track_quat("-Z", "Y").to_euler(); sc.view_settings.view_transform = "Standard"
    sc.render.filepath = sys.argv[-1]; bpy.ops.render.render(write_still=True)
