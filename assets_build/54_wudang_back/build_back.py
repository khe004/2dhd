"""武当后院：丹房、厢房、悬崖静室的亭子、水井、水缸、柴堆、药圃木框、晒药架。
blender --background --factory-startup --python build_back.py [-- --preview out.png]
引擎坐标，Y 上、+Z 朝镜头，原点在地面中心。尺寸对应 51_wudang_mountain/layout 的 BACK。"""
import math, os, random, sys
H0 = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H0 + "/../53_wudang_taiji")
import bpy
from taiji_kit import *

# ================================================================ 丹房：面宽 9、五间、前廊，单檐歇山，脊上开气楼散烟。原点在台面中心
m = Mesh(); xs = [-4.4, -2.7, -.95, .95, 2.7, 4.4]; ZF, ZW, ZB, HW = 2.5, 1.1, -2.5, 3.3
m.box(-5.4, 5.4, -.7, -.16, -3.7, 3.5, "stone", .03); m.box(-5.46, 5.46, -.16, 0, -3.76, 3.56, "stone", .04)
for x in xs: column(m, x, ZF, 0, HW, .16); m.box(x - .13, x + .13, 0, HW, ZW - .13, ZW + .13, "red")
bays(m, xs, ZW, 0, (2,), .16)
for s in (-1, 1): m.box(s * 4.3, s * 4.54, 0, HW, ZB, ZW, "wall"); m.box(s * 4.24, s * 4.6, 0, .7, ZB, ZW, "stone", .02); m.box(s * 4.32, s * 4.5, 2.85, 3.15, ZW, ZF, "red")
m.box(-4.5, 4.5, 0, HW, ZB - .12, ZB + .12, "wall"); m.box(-4.6, 4.6, 2.86, 3.24, ZF - .12, ZF + .12, "paint", .02); m.box(-4.5, 4.5, 3.18, HW, ZB, ZF, "red")
brackets(m, -4.4, 4.4, ZF, 3.24, 9); m.box(-4.5, 4.5, 3.24, 3.72, ZF - .10, ZF - .02, "wall")
roof(m, 5.8, 4.0, 4.0, 1.8, 3.62, 4.72, .48); # 上层：一圈横窗，重檐歇山，脊上开气楼散烟，葫芦宝顶
m.box(-3.95, 3.95, 4.3, 6.55, -1.7, 1.7, "wall")
for x in (-3.9, -2.6, -1.3, 0, 1.3, 2.6, 3.9): m.box(x - .10, x + .10, 4.4, 6.3, 1.62, 1.84, "red")
for k in range(6): m.panel(-3.9 + k * 1.3, -2.6 + k * 1.3, 4.80, 6.10, 1.74, "window")
for s in (-1, 1): m.box(s * 3.95 - .06, s * 3.95 + .06, 4.4, 6.3, 1.5, 1.72, "red")
m.box(-4.1, 4.1, 6.12, 6.46, 1.62, 1.86, "paint", .02); brackets(m, -3.9, 3.9, 1.76, 6.46, 7)
roof(m, 5.3, 3.5, 3.5, 1.6, 6.86, 7.82, .46); gable(m, 3.55, 1.7, 7.76, 8.95, ridge=.44)
m.box(-.95, .95, 8.4, 9.62, -.55, .55, "red", .02)
for k in range(3): m.box(-.80 + k * .56, -.32 + k * .56, 9.08, 9.50, .54, .58, "wood")
gable(m, 1.35, .95, 9.56, 10.20, pitch=.27, ridge=.26)
m.lathe([(.16, 10.3), (.30, 10.45), (.26, 10.65), (.10, 10.78), (.19, 10.92), (.06, 11.08), (.01, 11.2)], 10, 0, 0, "bronze")
m.done("WB_Alchemy")

# ================================================================ 厢房：面宽 11，五间，前廊
m = Mesh(); xs = [-5.2, -3.3, -1.1, 1.1, 3.3, 5.2]
for x in xs: column(m, x, 1.75, .25, 2.95, .13); m.box(x - .11, x + .11, .25, 2.95, .75, .97, "red")
bays(m, xs, .86, .25, (1, 3), .13); m.box(-5.35, 5.35, 2.70, 2.95, .72, 1.0, "wood")
m.box(-5.6, 5.6, -.3, .25, -2.1, 2.2, "stone", .03)
for c in (-2.2, 2.2): m.box(c - .9, c + .9, -.3, .12, 2.2, 2.55, "stone", .03)
for s in (-1, 1): m.box(s * 5.14, s * 5.34, .25, 2.95, -1.9, .86, "wall")
m.box(-5.3, 5.3, .25, 2.95, -2.0, -1.84, "wall"); m.box(-5.4, 5.4, 2.62, 2.90, 1.66, 1.84, "wood", .02); m.box(-5.3, 5.3, 2.86, 2.95, -1.9, 1.8, "wood")
roof(m, 6.25, 2.85, 5.0, 1.35, 3.02, 3.72, .34); gable(m, 5.05, 1.42, 3.68, 4.75, ridge=.34)
m.done("WB_Wing")

# ================================================================ 悬崖静室：四柱攒尖亭，南、西敞开，北、东有坐凳栏杆
m = Mesh(); C = 2.15
m.box(-2.75, 2.75, -.4, .02, -2.75, 2.75, "stone", .03); m.box(-2.8, 2.8, .02, .14, -2.8, 2.8, "stone", .04)
for x in (-C, C):
    for z in (-C, C): column(m, x, z, .14, 2.95, .15)
for s in (-1, 1):
    m.box(-C - .2, C + .2, 2.55, 2.86, s * C - .09, s * C + .09, "paint", .02); m.box(s * C - .09, s * C + .09, 2.55, 2.86, -C - .2, C + .2, "paint", .02)
    for x in (-C, C): m.poly([(x - math.copysign(.12, x), 2.55), (x - math.copysign(.72, x), 2.55), (x - math.copysign(.5, x), 2.42), (x - math.copysign(.12, x), 2.10)], s * C - .04, s * C + .04, "red")
    brackets(m, -C, C, s * C, 2.86, 5, s)
m.box(-C - .3, C + .3, 2.86, 2.98, -C - .3, C + .3, "red", .02)
for a in ("n", "e"):
    if a == "n": m.box(-C + .2, C - .2, .54, .62, -C - .20, -C + .22, "wood", .02)
    else: m.box(C - .22, C + .20, .54, .62, -C + .2, C - .2, "wood", .02)
    for k in range(9):
        t = -C + .3 + k * (2 * C - .6) / 8
        if a == "n": m.box(t - .04, t + .04, .14, 1.0, -C - .22, -C - .15, "red")
        else: m.box(C + .15, C + .22, .14, 1.0, t - .04, t + .04, "red")
    if a == "n": m.box(-C, C, 1.0, 1.08, -C - .25, -C - .12, "red", .01)
    else: m.box(C + .12, C + .25, 1.0, 1.08, -C, C, "red", .01)
roof(m, 3.35, 3.35, .16, .16, 3.22, 5.05, .52)
m.lathe([(.30, 5.0), (.34, 5.12), (.16, 5.22), (.26, 5.40), (.20, 5.62), (.08, 5.74), (.12, 5.84), (.01, 6.08)], 10, 0, 0, "bronze")
m.done("WB_Pavilion")

# ================================================================ 水井、水缸、柴堆、药圃木框、晒药架
m = Mesh()
m.lathe([(.82, -.1), (.82, .10), (.70, .12), (.70, .58), (.78, .62), (.78, .74), (.50, .74), (.50, .12), (.01, .12)], 8, 0, 0, "stone")
for s in (-1, 1): m.box(s * .92 - .06, s * .92 + .06, -.1, 1.95, -.06, .06, "wood")
m.box(-1.0, 1.0, 1.30, 1.42, -.06, .06, "wood"); m.box(-.42, .42, 1.25, 1.47, -.11, .11, "wood", .03); m.box(-.02, .02, .85, 1.28, .09, .12, "wood")
m.lathe([(.12, .72), (.15, .96), (.13, .96), (.11, .78)], 8, 0, .10, "wood")
m.box(-1.0, 1.0, 1.90, 2.0, -.05, .05, "wood"); gable(m, 1.28, .72, 1.88, 2.34, ridge=.18)
m.done("WB_Well")
m = Mesh(); m.lathe([(.26, -.05), (.44, .26), (.49, .52), (.42, .76), (.47, .80), (.47, .86), (.38, .86)], 14, 0, 0, "bronze"); m.lathe([(.44, .85), (.44, .90), (.06, .91), (.06, .98), (.01, .99)], 14, 0, 0, "wood"); m.done("WB_Jar")
m = Mesh(); rng = random.Random(3)
for r in range(5):
    for i in range(9 - r % 2):
        x = -.72 + i * .18 + (r % 2) * .09; y = r * .155; d = rng.uniform(-.05, .05); m.poly([(x + .082 * math.cos(math.radians(30 + 60 * k)), y + .08 + .082 * math.sin(math.radians(30 + 60 * k))) for k in range(6)], -.32 + d, .32 + d, "wood")
for s in (-1, 1): m.box(s * .88 - .04, s * .88 + .04, -.1, 1.05, -.05, .05, "wood")
m.done("WB_Firewood")
m = Mesh(); W, D = 1.25, .52
for s in (-1, 1): m.box(-W, W, -.1, .20, s * D - .05, s * D + .05, "wood", .02); m.box(s * W - .05, s * W + .05, -.1, .20, -D, D, "wood", .02)
for sx in (-1, 1):
    for sz in (-1, 1): m.box(sx * W - .06, sx * W + .06, -.1, .30, sz * D - .06, sz * D + .06, "wood", .02)
m.done("WB_HerbFrame")
m = Mesh()
for s in (-1, 1):
    m.box(s * 1.1 - .04, s * 1.1 + .04, -.1, 1.45, -.36, -.28, "wood"); m.box(s * 1.1 - .04, s * 1.1 + .04, -.1, .70, .28, .36, "wood")
    for y in (.45, 1.05): m.box(s * 1.1 - .03, s * 1.1 + .03, y, y + .06, -.34, .34 if y < 1 else .02, "wood")
for y, z in ((.50, .02), (1.10, -.20)):
    for d in (-.24, .24) if y < 1 else (-.12, .12): m.box(-1.2, 1.2, y, y + .05, z + d - .03, z + d + .03, "wood")
    for i in range(3):
        x = -.74 + i * .74; m.lathe([(.27, y + .05), (.33, y + .14), (.30, y + .14), (.26, y + .09)], 12, x, z, "wood"); m.lathe([(.26, y + .10), (.16, y + .13), (.01, y + .15)], 10, x, z, ("red", "bronze", "wood")[(i + (y > 1)) % 3])
m.done("WB_DryRack")

m = Mesh()                                         # 门前一对三足铜鼎
for q in range(3): t = 2 * math.pi * (q + .5) / 3; m.lathe([(.12, 0), (.08, .10), (.09, .42), (.15, .60)], 8, .36 * math.sin(t), .36 * math.cos(t), "bronze")
m.lathe([(.10, .44), (.42, .54), (.56, .80), (.52, 1.04), (.62, 1.12), (.62, 1.22), (.48, 1.22), (.44, 1.02), (.01, 1.00)], 14, 0, 0, "bronze")
for s in (-1, 1):
    for z in (-.18, .18): m.box(s * .56 - .05, s * .56 + .05, 1.16, 1.56, z - .05, z + .05, "bronze", .02)
    m.box(s * .56 - .06, s * .56 + .06, 1.50, 1.64, -.24, .24, "bronze", .02)
m.done("WB_Ding")

for o in bpy.context.scene.objects: print("[PART]", o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])
for p in ("/assets_build/exports/wd_back.glb", "/demos/godot-cuihu/assets/models/wd_back.glb"): hb.export_glb(R + p)
if "--preview" in sys.argv:
    sc = bpy.context.scene; sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x, sc.render.resolution_y = 1280, 720
    place = {"WB_Alchemy": (0, .7, 0), "WB_Wing": (-13, 0, 3), "WB_Pavilion": (11.5, 0, 3), "WB_Well": (-4, 0, 8), "WB_Jar": (-1.5, 0, 8.5), "WB_Firewood": (.6, 0, 8.5), "WB_HerbFrame": (3.4, 0, 8.5), "WB_DryRack": (6.8, 0, 8.5)}
    for n, p in place.items(): bpy.data.objects[n].location = hb.v_eng(*p)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .62, .66, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .7
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.2; sun.rotation_euler = (.75, .35, .3); sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 45
    cam.location = hb.v_eng(0, 12, 34); cam.rotation_euler = (hb.v_eng(0, 2.2, 2) - cam.location).to_track_quat("-Z", "Y").to_euler(); sc.view_settings.view_transform = "Standard"
    sc.render.filepath = sys.argv[-1]; bpy.ops.render.render(write_still=True)
