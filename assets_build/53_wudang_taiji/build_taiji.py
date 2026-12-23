"""太极广场和玉虚宫：重檐大殿、弟子房、月洞门、院墙、香炉、丹炉、兵器架、木桩。
blender --background --factory-startup --python build_taiji.py
引擎坐标，Y 上、+Z 朝镜头，原点在地面中心。尺寸对应 51_wudang_mountain/layout 的 MAIN。"""
import math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from taiji_kit import *

# ================================================================ 玉虚宫：面宽 18、进深 6.8，七间，前廊，重檐歇山
m = Mesh(); xs = [-8.8, -6.9, -4.4, -1.7, 1.7, 4.4, 6.9, 8.8]; ZF, ZW, ZB, HW = 3.2, 1.7, -3.2, 3.55
for x in xs: column(m, x, ZF, 0, HW); m.box(x - .15, x + .15, 0, HW, ZW - .15, ZW + .15, "red")
bays(m, xs, ZW, 0, (2, 3, 4))
for s in (-1, 1): m.box(s * 8.68, s * 8.92, 0, HW, ZB, ZW, "wall"); m.box(s * 8.62, s * 8.98, 0, .8, ZB, ZW, "stone", .02); m.box(s * 8.7, s * 8.9, 3.0, 3.35, ZW, ZF, "red")
m.box(-8.9, 8.9, 0, HW, ZB - .12, ZB + .12, "wall"); m.box(-8.8, 8.8, 3.28, HW, ZW - .1, ZW + .1, "red")
m.box(-9.0, 9.0, 3.08, 3.52, ZF - .13, ZF + .13, "paint", .02); m.box(-9.1, 9.1, 3.52, 3.66, ZF - .20, ZF + .20, "red", .02)
m.box(-8.9, 8.9, 3.45, 3.58, ZB, ZF, "red")     # 廊顶
for x in xs[1:-1]:                                # 雀替
    for s in (-1, 1): m.poly([(x + s * .15, 3.08), (x + s * .75, 3.08), (x + s * .62, 2.94), (x + s * .36, 2.90), (x + s * .15, 2.62)], ZF - .05, ZF + .05, "paint")
brackets(m, -8.8, 8.8, ZF, 3.66, 17); m.box(-9.0, 9.0, 3.66, 4.25, ZF - .10, ZF - .02, "wall")
roof(m, 10.5, 4.9, 7.6, 2.35, 4.10, 5.35, .62)
m.box(-7.7, 7.7, 5.1, 6.62, -2.4, 2.4, "wall"); m.box(-7.8, 7.8, 5.30, 5.52, -2.52, 2.52, "tile", .04)
for x in (-7.5, -5.4, -3.3, -1.15, 1.15, 3.3, 5.4, 7.5): m.box(x - .13, x + .13, 5.4, 6.4, 2.38, 2.52, "red")
m.box(-7.75, 7.75, 6.12, 6.48, 2.38, 2.58, "paint", .02); brackets(m, -7.5, 7.5, 2.46, 6.48, 15)
roof(m, 9.3, 4.1, 6.9, 2.1, 6.98, 7.95, .66); gable(m, 7.0, 2.2, 7.9, 9.75, ridge=.56)
m.done("WT_Hall")

# ================================================================ 台基：须弥座，21 × 9.4，高 0.5
m = Mesh()
m.box(-10.5, 10.5, -.3, .12, -4.7, 4.7, "stone", .03); m.box(-10.38, 10.38, .12, .34, -4.58, 4.58, "stone"); m.box(-10.52, 10.52, .34, .50, -4.72, 4.72, "stone", .04)
for i in range(30): x = -10.1 + i * 20.2 / 29; (abs(x) > 2.7) and m.box(x - .05, x + .05, .12, .34, 4.56, 4.64, "stone")
m.done("WT_Base")

# ================================================================ 弟子房：面宽 6.3，单檐歇山，前廊
m = Mesh(); xs = [-2.9, -1.0, 1.0, 2.9]
for x in xs: column(m, x, 1.75, .25, 2.95, .13); m.box(x - .11, x + .11, .25, 2.95, .75, .97, "red")
bays(m, xs, .86, .25, (1,), .13); m.box(-3.05, 3.05, 2.70, 2.95, .72, 1.0, "wood")
m.box(-3.3, 3.3, -.3, .25, -2.1, 2.2, "stone", .03); m.box(-1.0, 1.0, -.3, .12, 2.2, 2.55, "stone", .03)
for s in (-1, 1): m.box(s * 2.84, s * 3.04, .25, 2.95, -1.9, .86, "wall")
m.box(-3.0, 3.0, .25, 2.95, -2.0, -1.84, "wall"); m.box(-3.1, 3.1, 2.62, 2.90, 1.66, 1.84, "wood", .02); m.box(-3.0, 3.0, 2.86, 2.95, -1.9, 1.8, "wood")
roof(m, 3.95, 2.85, 2.7, 1.35, 3.02, 3.72, .34); gable(m, 2.75, 1.42, 3.68, 4.75, ridge=.34)
m.done("WT_Dorm")


# ================================================================ 院墙和月洞门：墙面朝 ±Z，瓦顶压檐
def wall_top(m, a, b, y):
    m.box(a, b, y - .08, y + .04, -.34, .34, "wall")
    for s in (1, -1):
        p = [(a, y, s * .62), (b, y, s * .62), (b, y + .36, s * .10), (a, y + .36, s * .10)]; m.face(p, "tile"); lo = [(q[0], y - .07, q[2]) for q in p[:2]]
        m.face([p[0], p[1], lo[1], lo[0]], "tile"); m.face([lo[0], lo[1], (b, y - .07, 0), (a, y - .07, 0)], "tile")
        n = round((b - a) / .273)
        for i in range(n):
            x = a + (i + .5) * (b - a) / n; o = ((-.07, -.01), (-.045, .055), (.045, .055), (.07, -.01)); A = [m.v(x + u, y + h, s * .65) for u, h in o]; B = [m.v(x + u, y + .36 + h, s * .10) for u, h in o]
            for t in range(3): m.bm.faces.new([A[t], A[t + 1], B[t + 1], B[t]]).material_index = IDX["tile"]
            m.bm.faces.new(A).material_index = IDX["tile"]
    m.box(a, b, y + .30, y + .54, -.12, .12, "tile")
rng = random.Random(5); m = Mesh(); L = 1.05; x = -L
while x < L - .01:
    w = min(rng.uniform(.5, .8), L - x); w = L - x if L - x - w < .3 else w
    for y0, y1 in ((-.3, .36), (.36, .64)): m.box(x + .006, x + w - .006, y0, y1, -.34, .34, "stone", .025)
    x += w
m.box(-L, L, .64, 2.40, -.26, .26, "wall"); wall_top(m, -L, L, 2.44); m.done("WT_Wall")
m = Mesh(); L, CY, RR, TOP = 1.7, 1.30, 1.22, 2.95; N = 28
arc = [(RR * math.sin(t), CY - RR * math.cos(t)) for t in [math.radians(20 + 320 * i / N) for i in range(N + 1)]]
for z in (.26, -.26):     # 墙面：圆洞往外连到方框
    def frame(p):
        a, b = p[0], p[1] - CY; k = min(L / max(abs(a), 1e-6), ((TOP - CY) if b > 0 else CY + .3) / max(abs(b), 1e-6)); return (a * k, CY + b * k, z)
    corners = [math.atan2(L, CY + .3), math.pi - math.atan2(L, TOP - CY)]; corners += [2 * math.pi - c for c in corners[::-1]]
    ts = sorted([math.radians(20 + 320 * i / N) for i in range(N + 1)] + corners); pts = [(RR * math.sin(t), CY - RR * math.cos(t)) for t in ts]
    for p, q in zip(pts, pts[1:]): m.face([(p[0], p[1], z), (q[0], q[1], z), frame(q), frame(p)], "wall")
    a = pts[0]; b = pts[-1]; m.face([(a[0], a[1], z), frame(a), frame(b), (b[0], b[1], z)], "wall")
rim = [[m.v(p[0] * k, CY + (p[1] - CY) * k, z) for k, z in ((1, .33), (1.12, .33), (1.12, -.33), (1, -.33))] for p in arc]
for a, b in zip(rim, rim[1:]):
    for t in range(4): m.bm.faces.new([a[t], a[(t + 1) % 4], b[(t + 1) % 4], b[t]]).material_index = IDX["stone"]
for s in (-1, 1): m.box(s * L - .02 * s, s * L, -.3, TOP, -.26, .26, "wall"); m.box(s * .46, s * L, -.3, .16, -.35, .35, "stone", .02)
m.box(-.6, .6, -.3, .10, -.5, .5, "stone", .03); wall_top(m, -L, L, TOP); m.done("WT_MoonGate")
m = Mesh()   # 月洞门的两扇木门：后院开放前先关着
for s in (-1, 1): m.box(s * .02, s * 1.12, .10, 2.5, -.05, .05, "red"); m.lathe([(.05, 1.18), (.09, 1.22), (.05, 1.26)], 8, s * .16, .08, "bronze")
for y in (.55, 2.0): m.box(-1.1, 1.1, y, y + .10, .05, .08, "wood")
m.done("WT_MoonDoor")

# ================================================================ 铜香炉：三足、双耳、两层小顶
m = Mesh()
m.box(-.62, .62, -.1, .22, -.62, .62, "stone", .04); m.box(-.5, .5, .22, .34, -.5, .5, "stone", .04)
for a in (90, 210, 330): x, z = .34 * math.cos(math.radians(a)), .34 * math.sin(math.radians(a)); m.lathe([(.09, .33), (.07, .45), (.09, .60), (.14, .80)], 8, x, z, "bronze")
m.lathe([(.20, .68), (.46, .78), (.58, 1.0), (.56, 1.20), (.48, 1.30), (.60, 1.36), (.60, 1.44), (.44, 1.44)], 16, 0, 0, "bronze")
for s in (-1, 1): m.box(s * .56, s * .66, 1.30, 1.74, -.13, .13, "bronze", .02)
for a in range(6): x, z = .36 * math.cos(math.radians(a * 60)), .36 * math.sin(math.radians(a * 60)); m.lathe([(.04, 1.42), (.04, 1.84)], 6, x, z, "bronze")
m.lathe([(.44, 1.80), (.70, 1.86), (.40, 2.02), (.24, 2.14)], 12, 0, 0, "bronze"); m.lathe([(.22, 2.10), (.22, 2.26)], 12, 0, 0, "bronze"); m.lathe([(.22, 2.24), (.44, 2.28), (.20, 2.44), (.07, 2.54), (.12, 2.62), (.02, 2.76)], 12, 0, 0, "bronze")
m.done("WT_Censer")
m = Mesh()   # 丹炉：矮胖，炉门朝南
m.lathe([(.62, -.1), (.62, .16), (.54, .22)], 8, 0, 0, "stone"); m.lathe([(.40, .20), (.52, .42), (.50, .78), (.38, .96), (.46, 1.02), (.30, 1.20), (.12, 1.30), (.16, 1.40), (.02, 1.52)], 14, 0, 0, "bronze")
m.box(-.17, .17, .36, .66, .42, .56, "stone", .03); m.box(-.10, .10, .42, .58, .55, .575, "red")
for s in (-1, 1): m.box(s * .48, s * .58, .66, .94, -.09, .09, "bronze", .02)
m.done("WT_Furnace")

# ================================================================ 兵器架（沿 X 2.6 米）、木桩阵、蒲团
m = Mesh()
for s in (-1, 1):
    m.box(s * 1.3 - .05, s * 1.3 + .05, 0, 1.35, -.05, .05, "wood"); m.box(s * 1.3 - .06, s * 1.3 + .06, 0, .10, -.34, .34, "wood")
for y in (.45, 1.15): m.box(-1.36, 1.36, y, y + .08, -.05, .05, "wood")
rng = random.Random(9)
for i in range(9):
    x = -1.1 + i * .275; h = rng.uniform(1.75, 2.15) if i % 3 == 0 else rng.uniform(1.25, 1.5); m.box(x - .022, x + .022, .05, h, .05, .094, "wood" if i % 3 == 0 else "red")
    if i % 3 == 0: m.poly([(x - .02, h), (x + .02, h), (x + .055, h + .12), (x, h + .34), (x - .055, h + .12)], .06, .084, "stone")
    else: m.box(x - .08, x + .08, h - .32, h - .28, .04, .105, "bronze"); m.lathe([(.035, h), (.02, h + .06)], 6, x, .072, "bronze")
m.done("WT_WeaponRack")
m = Mesh(); rng = random.Random(4)
for x, z in ((-.9, -.5), (0, -.7), (.9, -.4), (-.5, .5), (.5, .6), (0, 0)): h = rng.uniform(.7, 1.3); m.lathe([(.14, -.1), (.135, h - .03), (.11, h)], 9, x, z, "wood"); m.lathe([(.15, h * .7), (.15, h * .7 + .06)], 9, x, z, "red")
m.done("WT_Stakes")
m = Mesh(); m.lathe([(.36, 0), (.42, .07), (.40, .14), (.20, .17)], 14, 0, 0, "wood"); m.done("WT_Cushion")

for o in bpy.context.scene.objects: print("[PART]", o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])
for p in ("/assets_build/exports/wd_taiji.glb", "/demos/godot-cuihu/assets/models/wd_taiji.glb"): hb.export_glb(R + p)
if "--preview" in sys.argv:
    import mathutils
    sc = bpy.context.scene; sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x, sc.render.resolution_y = 1280, 720
    place = {"WT_Hall": (0, .5, 0), "WT_Base": (0, 0, 0), "WT_Dorm": (-15, 0, 6), "WT_Wall": (11.8, 0, 6), "WT_MoonGate": (14.6, 0, 6), "WT_MoonDoor": (14.6, 0, 6), "WT_Censer": (-5, 0, 8), "WT_Furnace": (5, 0, 8), "WT_WeaponRack": (-8.5, 0, 9), "WT_Stakes": (8.5, 0, 8.5), "WT_Cushion": (2.5, 0, 9)}
    for n, p in place.items(): bpy.data.objects[n].location = hb.v_eng(*p)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .62, .66, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .7
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.2; sun.rotation_euler = (.75, .35, .3); sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 45
    cam.location = hb.v_eng(0, 14, 36); cam.rotation_euler = (hb.v_eng(0, 3.4, 0) - cam.location).to_track_quat("-Z", "Y").to_euler(); sc.view_settings.view_transform = "Standard"
    sc.render.filepath = sys.argv[-1]; bpy.ops.render.render(write_still=True)
