"""洛阳定鼎门外（看板 #62）：两层城楼的定鼎门、城墙、马面、石桥栏板头、歇脚茶棚、草料、路口石碑。
blender --background --factory-startup --python build_south.py [-- --preview 图.png]
引擎坐标，Y 上、+Z 朝镜头。城门原点在门洞正中、墙面脚下；尺寸对应 60_luoyang_layout/layout_data.py 的 SOUTH。车、桌子、灯笼用 ly_square.glb。"""
import os, sys
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H)
from street_kit import *

for n, mn, p, px in (("brick", "lys_wall_brick", "lys_wall_brick", 256),):
    NAMES.append(n); IDX[n] = len(NAMES) - 1; SRC[n] = (AT, p, px); M[n] = hb.pixel_pbr_material(mn, AT, p, roughness=.88)


def crest(m, x0, x1, y, z, step=.9):
    """墙头的垛口。"""
    n = max(1, round((x1 - x0) / step)); w = (x1 - x0) / n
    for i in range(n): x = x0 + (i + .5) * w; m.box(x - .28, x + .28, y, y + .6, z - .36, z, "brick", .02); m.box(x - .31, x + .31, y + .6, y + .68, z - .39, z + .03, "stone", .01)


# ================================================================ 定鼎门：砖城台 15 × 5，门洞开着，上面两层五开间城楼
m = Mesh(); W, HH, D = 7.5, 5.6, 5.0; r, sp = 2.2, 1.9; N = 14
arch = [(r * math.cos(i * math.pi / N), sp + r * math.sin(i * math.pi / N)) for i in range(N + 1)]
m.poly([(-W, 0), (-W, HH), (W, HH), (W, 0), (r, 0)] + arch + [(-r, 0)], -D, 0, "brick")
for i in range(N):   # 券石两道
    a, b = [i * math.pi / N + .02, (i + 1) * math.pi / N - .02]; m.poly([(q * math.cos(t), sp + q * math.sin(t)) for q, t in ((r, a), (r + .36, a), (r + .36, b), (r, b))], -.05, .08, "stone")
    m.poly([(q * math.cos(t), sp + q * math.sin(t)) for q, t in ((r + .38, a), (r + .52, a), (r + .52, b), (r + .38, b))], -.05, .04, "stone")
for s in (-1, 1):
    m.box(min(s * r, s * (r + .36)), max(s * r, s * (r + .36)), 0, sp, -.05, .08, "stone", .02); m.box(min(s * (r + .36), s * (W + .12)), max(s * (r + .36), s * (W + .12)), 0, .62, -.1, .14, "stone", .03)
    m.box(min(s * (r - .10), s * (r - .02)), max(s * (r - .10), s * (r - .02)), .06, 3.0, -3.0, -.95, "red", .01)       # 敞开贴在洞壁上的门扇
    for y in (.5, 1.0, 1.5, 2.0, 2.5):
        for z in (-2.7, -2.3, -1.9, -1.5, -1.15): m.box(min(s * (r - .15), s * (r - .10)), max(s * (r - .15), s * (r - .10)), y - .05, y + .05, z - .05, z + .05, "bronze", .015)
    m.box(min(s * (W - .02), s * (W + .1)), max(s * (W - .02), s * (W + .1)), 0, HH, -D, 0, "brick")
m.box(-W - .14, W + .14, HH - .5, HH - .36, -.02, .10, "stone", .02); m.box(-W - .2, W + .2, HH, HH + .18, -D, .18, "stone", .03); T = HH + .18; crest(m, -W, W, T, .1)
xs = [-5.4, -3.5, -1.4, 1.4, 3.5, 5.4]; front(m, xs, -1.5, T, "WWDWW", h=1.75, sash=.36, r=.14); posts(m, xs, -1.48, T, T + 2.5, .14, False); posts(m, xs, -.62, T, T + 2.35, .12)
for s in (-1, 1): m.box(min(s * 5.3, s * 5.5), max(s * 5.3, s * 5.5), T, T + 2.5, -4.3, -1.5, "wall"); m.box(s * 5.5 - .06, s * 5.5 + .06, T, T + 2.5, -3.0, -2.8, "red")
m.box(-5.4, 5.4, T, T + 2.5, -4.4, -4.2, "wall"); m.box(-5.6, 5.6, T + 2.16, T + 2.42, -.76, -.48, "red", .02); m.box(-5.5, 5.5, T + 1.98, T + 2.16, -.68, -.56, "paint", .02); m.box(-5.5, 5.5, T + 2.3, T + 2.5, -1.6, -1.3, "red", .02)
brackets(m, -5.3, 5.3, -.5, T + 2.42, 11); roof(m, 6.9, 3.0, 5.1, 1.35, T + 2.78, T + 3.75, .5, 0, -2.85); F = T + 3.72
m.box(-5.0, 5.0, F - .1, F + .06, -4.1, -1.35, "red", .02); xu = [-4.7, -2.9, -1.1, 1.1, 2.9, 4.7]; front(m, xu, -1.75, F + .05, "WWWWW", h=1.5, sash=.3, r=.12); posts(m, xu, -1.72, F, F + 2.2, .12, False)
for a, b in zip(xu, xu[1:]):      # 楼上的栏杆
    for t in (.12, .56): m.box(a, b, F + t, F + t + .06, -1.44, -1.37, "red")
    k = int((b - a) / .2); [m.box(a + (b - a) * j / k - .02, a + (b - a) * j / k + .02, F + .14, F + .58, -1.42, -1.39, "red") for j in range(1, k)]
for s in (-1, 1): m.box(min(s * 4.6, s * 4.78), max(s * 4.6, s * 4.78), F, F + 2.2, -4.0, -1.75, "wall")
m.box(-4.7, 4.7, F, F + 2.2, -4.1, -3.95, "wall"); m.box(-4.9, 4.9, F + 1.98, F + 2.24, -1.9, -1.58, "red", .02); brackets(m, -4.6, 4.6, -1.56, F + 2.24, 11)
roof(m, 6.2, 2.65, 4.3, 1.2, F + 2.62, F + 3.5, .55, 0, -2.85); gable(m, 4.4, 1.3, F + 3.45, F + 4.7, 0, -2.85, ridge=.55); done(m, "LYSG_Gate")

# ================================================================ 城墙一段 8 米；马面 3.6 米宽，往外凸 1.3 米
m = Mesh(); m.box(-4, 4, 0, 4.7, -3.2, 0, "brick"); m.box(-4, 4, 0, .55, 0, .10, "stone", .03); m.box(-4, 4, 4.24, 4.36, -.02, .07, "stone", .02); m.box(-4, 4, 4.7, 4.86, -3.2, .12, "stone", .02); crest(m, -4, 4, 4.86, .06); done(m, "LYSG_Wall")
m = Mesh(); m.box(-1.8, 1.8, 0, 4.95, -.2, 1.3, "brick"); m.box(-1.9, 1.9, 0, .6, -.2, 1.42, "stone", .03); m.box(-1.86, 1.86, 4.46, 4.58, -.2, 1.38, "stone", .02); m.box(-1.92, 1.92, 4.95, 5.11, -.2, 1.44, "stone", .02); crest(m, -1.8, 1.8, 5.11, 1.36); done(m, "LYSG_Bastion")

# ================================================================ 歇脚茶棚：5.6 × 3，布棚、灶台、碗架，后面半截板墙
m = Mesh(); X = 2.8
for x in (-X, 0, X): m.lathe([(.075, 0), (.07, 2.75)], 7, x, -1.5, "wood")
for x in (-X, X): m.lathe([(.07, 0), (.065, 2.32)], 7, x, 1.3, "wood")
for i in range(18): x = -X + (i + .5) * 2 * X / 18; m.box(x - .145, x + .145, .06, 1.15 + .05 * ((i * 7) % 3), -1.56, -1.50, "wood", .01)
m.box(-X, X, 2.62, 2.72, -1.55, -1.45, "wood"); m.box(-X, X, 2.2, 2.3, 1.25, 1.35, "wood"); awning(m, -X - .3, X + .3, 2.78, -1.75, 1.65, .52, "ochre", False)
m.box(-2.5, -.9, 0, .78, -1.25, -.55, "stone", .03); m.box(-2.55, -.85, .78, .86, -1.3, -.5, "stone", .02); m.box(-1.95, -1.45, .12, .5, -.56, -.53, "tile")     # 灶台、灶口、两把大茶壶
for x, k in ((-2.05, 1.), (-1.3, .8)): m.lathe([(.14 * k, .86), (.22 * k, .94), (.23 * k, 1.1), (.14 * k, 1.24), (.05 * k, 1.27), (.05 * k, 1.33), (.01, 1.35)], 9, x, -.9, "jar"); m.box(x + .2 * k, x + .38 * k, 1.08, 1.14, -.93, -.87, "jar")
m.box(.2, 2.4, .86, .92, -1.4, -.95, "wood", .01); m.box(.2, 2.4, .3, .36, -1.4, -.95, "wood", .01)
for x in (.24, 2.36): m.box(x - .04, x + .04, 0, 1.3, -1.4, -1.32, "wood"); m.box(x - .04, x + .04, 0, .9, -1.03, -.95, "wood")
for i in range(6): m.lathe([(.05, .92), (.09, .98), (.095, 1.02), (.05, 1.02)], 8, .45 + i * .34, -1.15, "stone" if i % 2 else "blue")
for x in (.6, 1.3, 2.0): m.lathe([(.10, .36), (.17, .44), (.17, .62), (.09, .70), (.02, .71)], 9, x, -1.18, "jar")
done(m, "LYSG_TeaShed")

# ================================================================ 零碎：草料垛、路口石碑、桥头石墩
m = Mesh(); rng = random.Random(5)
for x, y, z in ((-.6, 0, .05), (.1, 0, 0), (.75, 0, .06), (-.25, .44, .02), (.45, .44, .03), (.1, .84, .02)): a = rng.uniform(-.05, .05); m.box(x - .37, x + .37, y + a * .2, y + .46, z - .42, z + .42, "ochre", .11); m.box(x - .385, x + .385, y + .2, y + .26, z - .435, z + .435, "wood", .01)
done(m, "LYSG_Hay")
m = Mesh(); m.box(-.62, .62, -.2, .22, -.32, .32, "stone", .05); m.box(-.42, .42, .22, 1.62, -.13, .13, "stone", .03); m.poly([(-.50, 1.62), (.50, 1.62), (.40, 1.80), (0, 1.92), (-.40, 1.80)], -.17, .17, "stone"); done(m, "LYSG_Stele")
m = Mesh(); m.box(-.26, .26, -.5, 1.05, -.26, .26, "stone", .04); m.box(-.32, .32, 1.05, 1.16, -.32, .32, "stone", .02); m.lathe([(.22, 1.16), (.27, 1.28), (.24, 1.44), (.12, 1.54), (.02, 1.6)], 9, 0, 0, "stone"); done(m, "LYSG_BridgePost")

for o in bpy.context.scene.objects: print("[PART]", o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])
for p in ("/assets_build/exports/lysg_south_gate.glb", "/demos/godot-cuihu/assets/models/lysg_south_gate.glb"): hb.export_glb(R + p)
if "--preview" in sys.argv:
    sc = bpy.context.scene; sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x, sc.render.resolution_y = 1700, 900
    place = {"LYSG_Gate": (0, 0, 0), "LYSG_Wall": (-11.5, 0, -.6), "LYSG_Bastion": (13.0, 0, -.6), "LYSG_TeaShed": (-9, 0, 9), "LYSG_Hay": (-3, 0, 9), "LYSG_Stele": (0, 0, 9), "LYSG_BridgePost": (3, 0, 9)}
    for n, p in place.items(): bpy.data.objects[n].location = hb.v_eng(*p)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.62, .64, .62, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .8
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.4; sun.rotation_euler = (.75, .35, .3); sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 40
    cam.location = hb.v_eng(1, 11, 36); cam.rotation_euler = (hb.v_eng(0, 5.4, 0) - cam.location).to_track_quat("-Z", "Y").to_euler(); sc.view_settings.view_transform = "Standard"
    sc.render.filepath = sys.argv[-1]; bpy.ops.render.render(write_still=True)
