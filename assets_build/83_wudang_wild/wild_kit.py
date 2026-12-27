"""山野木作的公用建模函数（#83、#102 共用）：圆木、茅草坡、柴篱，外加茅草、树皮、木板三种材质。引擎坐标，Y 上、+Z 朝镜头。"""
import math, os, random, sys
H0 = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H0 + "/../53_wudang_taiji")
import bpy
import taiji_kit as tk
from taiji_kit import *
for n, mn, d, p in (("thatch", "wg_thatch", H0 + "/../52_wudang_gate/textures", "wg_thatch"), ("bark", "ww_bark_wood", H0 + "/textures", "ww_bark"), ("plank", "ww_plank_wood", H0 + "/textures", "ww_plank")):
    SRC[n] = (d, p, 128); NAMES.append(n); IDX[n] = len(NAMES) - 1; M[n] = hb.pixel_pbr_material(mn, d, p, roughness=.92)
rng = random.Random(83)


def pole(m, a, b, r0, r1, mat="bark", n=7, cut="plank", wob=.0):
    """两点之间一根圆木，两头截面用浅色木头。"""
    a, b = [__import__("mathutils").Vector(q) for q in (a, b)]; d = (b - a).normalized()
    u = d.cross((0, 0, 1) if abs(d.z) < .8 else (1, 0, 0)).normalized(); w = d.cross(u); k = max(2, int((b - a).length / .9) + 1); rings = []
    for i in range(k + 1):
        t = i / k; c = a.lerp(b, t); r = r0 + (r1 - r0) * t; o = (rng.uniform(-wob, wob), rng.uniform(-wob, wob)) if 0 < i < k else (0, 0)
        rings.append([c + u * (math.cos(2 * math.pi * j / n) * r + o[0]) + w * (math.sin(2 * math.pi * j / n) * r + o[1]) for j in range(n)])
    vs = [[m.v(*q) for q in ring] for ring in rings]
    for p, q in zip(vs, vs[1:]):
        for j in range(n): m.bm.faces.new([p[j], p[(j + 1) % n], q[(j + 1) % n], q[j]]).material_index = IDX[mat]
    m.bm.faces.new(vs[0][::-1]).material_index = IDX[cut]; m.bm.faces.new(vs[-1]).material_index = IDX[cut]


def thatch(m, x0, x1, ridge, eave, zr, zf, layers=3):
    """一面茅草坡：从 zr（屋脊）到 zf（檐口），一层压一层，下缘参差。"""
    N = max(6, int((x1 - x0) / .34)); s = 1 if zf > zr else -1
    for k in range(layers):
        t0, t1 = max(0, k / layers - .06), (k + 1) / layers; up = .05 + .05 * (layers - k) / layers
        f = lambda t: (ridge + (eave - ridge) * t, zr + (zf - zr) * t)
        (ya, za), (yb, zb) = f(t0), f(t1); top, bot, low_ = [], [], []
        for i in range(N + 1):
            x = x0 + (x1 - x0) * i / N; j = rng.uniform(-.05, .05); top.append((x, ya + up * .5, za)); bot.append((x, yb + up + j * .4, zb + s * (j + .04))); low_.append((x, yb - .09 + j, zb + s * j))
        for i in range(N): m.face([top[i], top[i + 1], bot[i + 1], bot[i]], "thatch"); m.face([bot[i], bot[i + 1], low_[i + 1], low_[i]], "thatch")
    a, b = (x0, ridge, zr), (x1, ridge, zr); m.face([a, b, (x1, eave - .05, zf), (x0, eave - .05, zf)], "plank")
    for x in (x0, x1): m.face([(x, ridge + .10, zr), (x, eave + .06, zf), (x, eave - .10, zf), (x, ridge - .10, zr)], "thatch")


def brush(m, x0, x1, y0, y1, z, step=.13):
    """一排劈柴扎的篱：高矮粗细不一，两道横木捆住。"""
    x = x0 + .05
    while x < x1:
        r = rng.uniform(.035, .055); pole(m, (x, y0, z + rng.uniform(-.02, .02)), (x + rng.uniform(-.04, .04), y1 + rng.uniform(-.16, .12), z + rng.uniform(-.03, .03)), r, r * .7, n=5); x += step * rng.uniform(.8, 1.2)
    for y in (y0 + (y1 - y0) * .25, y0 + (y1 - y0) * .72): pole(m, (x0, y, z + .07), (x1, y + .02, z + .07), .035, .03, n=5)
