"""武当后山的物件：柴门、柴篱、独木桥、石板桥、猎户棚、倒木、树桩、封路的木栅、晾皮架。
blender --background --factory-startup --python build_wild.py [-- --preview out.png]
引擎坐标，Y 上、+Z 朝镜头，原点在地面中心。桥的原点在桥面高度。"""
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


# ---------------- 柴门：两根老木柱、草顶，两扇柴扉朝里敞着。门洞净宽 1.7
m = Mesh()
for s in (-1, 1):
    pole(m, (s * 1.02, -.3, 0), (s * 1.0, 2.55, 0), .13, .11, wob=.02); m.box(s * 1.02 - .2, s * 1.02 + .2, -.2, .14, -.2, .2, "stone", .04)
    a = [(s * .92, z) for z in (-.08, -1.0)]                                              # 开着的门扇，朝北贴着门洞边
    for i in range(7): z = -.12 - i * .13; r = .042; pole(m, (s * .92, .12, z), (s * .93, 1.55 + rng.uniform(-.1, .1), z), r, r * .75, n=5)
    for y in (.45, 1.2): pole(m, (s * .98, y, -.04), (s * .98, y, -.98), .032, .03, n=5)
pole(m, (-1.4, 2.30, 0), (1.4, 2.34, 0), .09, .08); pole(m, (-1.15, 2.02, 0), (1.15, 2.02, 0), .06, .06)
for x in (-1.0, 0, 1.0): pole(m, (x, 2.40, -.62), (x, 2.40, .62), .05, .05)
thatch(m, -1.55, 1.55, 2.98, 2.42, 0, .85); thatch(m, -1.55, 1.55, 2.98, 2.42, 0, -.85); pole(m, (-1.6, 3.04, 0), (1.6, 3.04, 0), .10, .10, "thatch", cut="thatch")
m.done("WW_Gate")
m = Mesh(); brush(m, -1.0, 1.0, -.15, 1.2, 0); pole(m, (-1.0, -.2, 0), (-1.0, 1.35, 0), .07, .06, n=6); m.done("WW_Fence")

# ---------------- 独木桥：两根大杉木并着、上面削平，一边有藤绑的扶手。长 5.6
m = Mesh(); L = 2.95
pole(m, (-L, -.27, -.27), (L, -.25, -.30), .30, .25, n=9, wob=.02); pole(m, (L, -.27, .27), (-L, -.26, .30), .30, .25, n=9, wob=.02)
for i in range(13): x = -2.5 + i * 5.0 / 12; m.box(x - .15, x + .15, -.035, .02, -.62 + rng.uniform(-.05, .05), .62 + rng.uniform(-.05, .05), "plank", .01)
for x in (-2.5, -.85, .85, 2.5): pole(m, (x, -.3, -.68), (x + rng.uniform(-.05, .05), .92, -.70), .055, .045, n=6)
for a, b in ((-2.5, -.85), (-.85, .85), (.85, 2.5)): pole(m, (a - .1, .82, -.72), (b + .1, .80 + rng.uniform(-.03, .03), -.72), .045, .04, n=6)
m.done("WW_LogBridge")

# ---------------- 石板桥：三块长条石搭在两个石墩上，中间石墩入水
m = Mesh()
for i, (a, b) in enumerate(((-2.7, -.86), (-.84, .86), (.88, 2.7))):
    for z0, z1 in ((-.95, -.02), (.02, .95)): m.box(a, b, -.24, rng.uniform(-.015, .012), z0 + rng.uniform(-.03, .03), z1 + rng.uniform(-.03, .03), "stone", .035)
for x in (-.85, .87): m.box(x - .34, x + .34, -1.5, -.62, -.82, .82, "stone", .07); m.box(x - .28, x + .28, -.62, -.22, -.9, .9, "stone", .05)
for x in (-2.55, 2.55): m.box(x - .4, x + .4, -1.0, -.22, -1.05, 1.05, "stone", .06)
m.done("WW_SlabBridge")

# ---------------- 猎户棚：圆木柱、半墙，朝南敞着；里面铺草、挂皮子
m = Mesh(); W, D = 1.75, 1.15
for x in (-W, 0, W): pole(m, (x, -.3, D), (x, 1.95, D), .085, .075); pole(m, (x, -.3, -D), (x, 2.45, -D), .085, .075)
for y in range(8): pole(m, (-W - .12, .14 + y * .27, -D), (W + .12, .14 + y * .27, -D), .13, .12, n=6)
for s in (-1, 1):
    for y in range(5): pole(m, (s * W, .14 + y * .27, -D), (s * W, .14 + y * .27, D * .55), .13, .12, n=6)
pole(m, (-W - .4, 1.98, D), (W + .4, 1.98, D), .08, .08); pole(m, (-W - .4, 2.48, -D), (W + .4, 2.48, -D), .08, .08)
thatch(m, -W - .5, W + .5, 2.72, 1.98, -D - .35, D + .65, 4)
m.box(-W + .15, -.05, .0, .34, -D + .15, .15, "plank", .02); m.box(-W + .18, -.08, .34, .46, -D + .18, .12, "thatch", .05)
m.box(.55, 1.25, 0, .5, -D + .2, -D + .75, "plank", .02)
m.lathe([(.18, .5), (.24, .62), (.22, .80), (.14, .86), (.15, .92), (.10, .92)], 9, .9, -D + .48, "bronze")
m.done("WW_Hut")
# 晾皮架：两根叉木一根横杆，挂两张皮
m = Mesh()
for s in (-1, 1): pole(m, (s * .95 - .22, -.2, .2), (s * .95 + .03, 1.55, 0), .05, .04, n=6); pole(m, (s * .95 + .22, -.2, -.2), (s * .95 - .03, 1.55, 0), .05, .04, n=6)
pole(m, (-1.15, 1.46, 0), (1.15, 1.46, 0), .045, .04, n=6)
for x, c in ((-.42, "thatch"), (.42, "plank")): m.poly([(x - .30, 1.50), (x + .30, 1.50), (x + .24, 1.10), (x + .36, .82), (x + .16, .72), (x, .50), (x - .16, .74), (x - .34, .80), (x - .24, 1.12)], .05, .075, c)
m.done("WW_HideRack")

# ---------------- 倒木、树桩、封路木栅、火塘
m = Mesh(); pole(m, (-2.0, .24, 0), (1.9, .20, .1), .32, .22, n=9, wob=.04); pole(m, (-.7, .34, 0), (-.95, .95, .35), .08, .04, n=6); pole(m, (.7, .32, 0), (1.0, .72, -.4), .07, .04, n=6)
for i in range(6): a = i * math.tau / 6; pole(m, (-1.9, .24, 0), (-2.25 - rng.uniform(0, .15), .24 + math.sin(a) * .5, math.cos(a) * .5), .10, .03, n=5)
m.done("WW_Log")
m = Mesh(); m.lathe([(.48, -.15), (.36, .06), (.31, .20), (.29, .44)], 9, 0, 0, "bark"); m.lathe([(.29, .44), (.01, .46)], 9, 0, 0, "plank"); m.done("WW_Stump")
m = Mesh()
for s in (-1, 1): pole(m, (s * 1.3 - .35, -.2, .3), (s * 1.3 + .25, 1.25, -.25), .07, .05); pole(m, (s * 1.3 + .35, -.2, .3), (s * 1.3 - .25, 1.25, -.25), .07, .05)
pole(m, (-1.75, 1.05, -.1), (1.7, .98, -.1), .085, .07); pole(m, (-1.7, .52, .12), (1.75, .60, .12), .08, .07)
m.done("WW_Barrier")
m = Mesh()
for i in range(9): a = i * math.tau / 9; m.lathe([(.13, -.05), (.14, .07), (.09, .15), (.01, .17)], 6, math.cos(a) * .48, math.sin(a) * .48, "stone")
for i in range(4): a = i * math.tau / 4 + .4; pole(m, (math.cos(a) * .32, .03, math.sin(a) * .32), (-math.cos(a) * .05, .24, -math.sin(a) * .05), .05, .045, n=6)
m.done("WW_FirePit")

# ---------------- 潭边旧木箱：铜皮包角，合着、敞着各一件。宽 0.96，深 0.60
def chest_box(m):
    m.box(-.46, .46, .05, .46, -.28, .28, "wood", .02); m.box(-.48, .48, 0, .08, -.30, .30, "bark", .02)
    for x in (-.40, .40): m.box(x - .05, x + .05, .04, .47, -.295, .295, "bronze", .01)
def lid(m, at):
    """弧顶箱盖；at 把（高，前后）换成盖子转过以后的位置。"""
    prof = [(math.sin(math.pi * i / 6) * .20, -math.cos(math.pi * i / 6) * .30) for i in range(7)]
    for x0, x1, k, mat in ((-.48, .48, 1., "wood"), (-.45, -.35, 1.07, "bronze"), (.35, .45, 1.07, "bronze")):
        q = [at(y * k + .02, z * k) for y, z in prof]
        for (y0, z0), (y1, z1) in zip(q, q[1:]): m.face([(x0, y0, z0), (x1, y0, z0), (x1, y1, z1), (x0, y1, z1)], mat)
        for x in (x0, x1): m.face([(x, y, z) for y, z in q], mat)
        m.face([(x0, *q[0]), (x1, *q[0]), (x1, *q[-1]), (x0, *q[-1])], "bark")
m = Mesh(); chest_box(m); lid(m, lambda y, z: (.45 + y, z)); m.box(-.07, .07, .34, .54, .27, .33, "bronze", .01); m.done("WW_Chest")
m = Mesh(); chest_box(m); m.box(-.40, .40, .455, .47, -.23, .23, "bark")
lid(m, lambda y, z: (.41 + (z + .30) * .97 - y * .26, -.30 - (z + .30) * .26 - y * .97)); m.box(-.17, .13, .47, .51, -.12, .12, "thatch", .01); m.done("WW_Chest_Open")

for o in bpy.context.scene.objects: print("[PART]", o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])
for p in ("/assets_build/exports/wd_wild.glb", "/demos/godot-cuihu/assets/models/wd_wild.glb"): hb.export_glb(R + p)
if "--preview" in sys.argv:
    sc = bpy.context.scene; sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x, sc.render.resolution_y = 1280, 720
    for n, p in {"WW_Gate": (-4.5, 0, 0), "WW_Fence": (-1.8, 0, 0), "WW_Hut": (2, 0, 0), "WW_HideRack": (6, 0, 0), "WW_LogBridge": (-3.6, .6, 4), "WW_SlabBridge": (3.4, .9, 4), "WW_Log": (-5, 0, 7), "WW_Stump": (-1.4, 0, 7), "WW_Barrier": (1.6, 0, 7), "WW_FirePit": (4.6, 0, 7), "WW_Chest": (-2.6, 0, 9), "WW_Chest_Open": (1.2, 0, 9)}.items(): bpy.data.objects[n].location = hb.v_eng(*p)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .62, .66, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .7
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.2; sun.rotation_euler = (.75, .35, .3); sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 45
    cam.location = hb.v_eng(0, 8, 18); cam.rotation_euler = (hb.v_eng(0, .6, 3) - cam.location).to_track_quat("-Z", "Y").to_euler(); sc.view_settings.view_transform = "Standard"
    sc.render.filepath = sys.argv[-1]; bpy.ops.render.render(write_still=True)
