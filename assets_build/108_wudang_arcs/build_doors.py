"""猎户棚的前墙和门、后院柴门关上的样子（看板 #108）。
blender --background --factory-startup --python build_doors.py [-- --preview out.png]
引擎坐标，Y 上、+Z 朝镜头。前墙和猎户棚同一个原点；门扇的原点在门轴脚下，关着时朝 +X 伸。"""
import math, os, random, sys
H0 = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H0 + "/../83_wudang_wild")
from wild_kit import *
rng.seed(108)
W, D = 1.75, 1.15


def boards(m, x0, x1, y0, y1, z, step=.17):
    n = max(1, round((x1 - x0) / step)); w = (x1 - x0) / n
    for i in range(n):
        a = x0 + i * w; m.box(a + .006, a + w - .006, y0 + rng.uniform(-.01, .01), y1 + rng.uniform(-.03, .02), z - .03 + rng.uniform(-.008, .008), z + .03, "plank", .008)


# 前墙：左半开门，右半木板带一扇小窗
m = Mesh()
boards(m, -W + .08, -.98, .0, 1.92, D)
for x in (-.93, -.02): pole(m, (x, -.2, D), (x, 1.96, D), .065, .06, n=6)
pole(m, (-1.0, 1.80, D), (.05, 1.80, D), .05, .05, n=6)
boards(m, .06, W - .08, .0, .88, D); boards(m, .06, .50, .88, 1.92, D); boards(m, 1.22, W - .08, .88, 1.92, D); boards(m, .50, 1.22, 1.48, 1.92, D)
for x in (.62, .77, .92, 1.07): pole(m, (x, .84, D), (x, 1.52, D), .022, .02, n=5)
for y in (.88, 1.48): m.box(.44, 1.28, y - .035, y + .035, D - .05, D + .07, "bark", .01)
m.box(-.98, .02, -.02, .07, D - .12, D + .14, "bark", .015)
m.done("WW_HutFront")
# 门扇
m = Mesh(); boards(m, .02, .84, .08, 1.74, 0)
for y in (.42, 1.36): m.box(.03, .83, y - .05, y + .05, .03, .07, "bark", .01)
m.box(.70, .76, .84, 1.0, .06, .11, "bronze", .01)
m.done("WW_HutDoor")
# 柴门关上：两扇柴扉合拢，中间横一根门闩
m = Mesh()
for s in (-1, 1):
    for i in range(6): x = s * (.09 + i * .148); pole(m, (x, .10, 0), (x, 1.55 + rng.uniform(-.1, .1), 0), .042, .032, n=5)
    for y in (.45, 1.2): pole(m, (s * .03, y, .05), (s * .92, y, .05), .032, .03, n=5)
pole(m, (-.62, .86, .11), (.62, .86, .11), .055, .05, n=6)
m.done("WW_GateShut")
R = os.path.abspath(H0 + "/../..")
for o in bpy.context.scene.objects: print("[PART]", o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])
for p in ("/assets_build/exports/wd_doors.glb", "/demos/godot-cuihu/assets/models/wd_doors.glb"): hb.export_glb(R + p)
