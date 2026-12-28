"""洛阳东市的铺面和码头上的东西（看板 #64）：清茗茶楼、粮行、瓷器铺、粮包、系船桩、石阶码头用的木栈台。
blender --background --factory-startup --python build_east.py [-- --preview 图.png]
引擎坐标，Y 上、+Z 朝镜头。铺面原点在正面墙脚正中、台基顶面；尺寸对应 60_luoyang_layout/layout_data.py 的 EAST。
城门和城墙用北街的 lyn_street.glb，摊子、推车、灯笼用 ly_square.glb，船用翠湖的 cv_village.glb。"""
import os, sys
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H)
from street_kit import *


def hollow(m, x0, x1, d, h, back="wall"):
    """敞开的一间：地面、后墙、两边隔墙。"""
    m.box(x0, x1, -.05, .02, -d, 0, "wood"); m.box(x0, x1, 0, h, -d - .1, -d, back)
    for s, x in ((-1, x0), (1, x1)): m.box(min(x, x + s * .08), max(x, x + s * .08), 0, h, -d, -.02, "wall")
    m.box(x0, x1, h, h + .08, -d, 0, "wood")


def table(m, x, z, y=0.):
    """茶桌：方桌、两条凳、一壶两盏。"""
    m.box(x - .42, x + .42, y + .62, y + .69, z - .38, z + .38, "wood", .01)
    for a in (-.34, .34):
        for b in (-.3, .3): m.box(x + a - .035, x + a + .035, y, y + .62, z + b - .035, z + b + .035, "wood")
    for s in (-1, 1): m.box(x + s * .68 - .11, x + s * .68 + .11, y + .36, y + .42, z - .36, z + .36, "wood"); m.box(x + s * .68 - .08, x + s * .68 + .08, y, y + .36, z - .3, z - .24, "wood"); m.box(x + s * .68 - .08, x + s * .68 + .08, y, y + .36, z + .24, z + .3, "wood")
    m.lathe([(.06, y + .69), (.10, y + .76), (.09, y + .84), (.03, y + .88)], 8, x - .06, z, "jar")
    for s in (-1, 1): m.lathe([(.03, y + .69), (.05, y + .75), (.04, y + .75)], 7, x + s * .24, z + s * .1, "stone")


def railing(m, xs, y, z, h=.62):
    """直棂栏杆，两根横木。"""
    for a, b in zip(xs, xs[1:]):
        for t in (.12, h): m.box(a, b, y + t, y + t + .07, z - .04, z + .04, "red")
        k = max(2, int((b - a) / .2)); [m.box(a + (b - a) * j / k - .02, a + (b - a) * j / k + .02, y + .15, y + h + .02, z - .02, z + .02, "red") for j in range(1, k)]


# ================================================================ 清茗茶楼：12.6 × 5.6，楼下正中三间敞开摆茶桌，楼上整排敞廊，歇山顶
m = Mesh(); hx = 6.3; base(m, -6.7, 6.7, -5.9, 1.6, .6, 21); xs = [-6.1, -4.3, -1.9, 1.9, 4.3, 6.1]
front(m, xs[:2], 0, 0, "W", h=2.2, sash=.55, r=.15); front(m, xs[4:], 0, 0, "W", h=2.2, sash=.55, r=.15); hollow(m, -4.2, 4.2, 3.4, 2.9)
for a, b in ((-3.9, -2.2), (2.2, 3.9)): m.panel(a, b, .6, 2.5, -3.38, "swin")
m.box(-1.2, 1.2, 0, 1.0, -3.0, -2.6, "red", .02); m.box(-1.3, 1.3, 1.0, 1.08, -3.08, -2.52, "wood", .02)      # 柜台、茶叶罐
for i in range(5): m.lathe([(.10, 1.08), (.15, 1.16), (.15, 1.36), (.09, 1.42), (.10, 1.47), (.02, 1.5)], 8, -.9 + i * .45, -2.8, "jar")
table(m, -3.0, -1.5); table(m, 3.0, -1.5); table(m, 0, -1.2)
posts(m, xs, .02, 0, 3.15, .15); posts(m, [-6.1, -4.3, -1.9, 1.9, 4.3, 6.1], 1.2, 0, 2.95, .12); shell(m, hx, 5.6, 3.2)
m.box(-6.4, 6.4, 2.84, 3.14, -.16, .2, "red", .02); m.box(-6.4, 6.4, 2.74, 2.96, 1.1, 1.32, "red", .02); m.box(-6.4, 6.4, 3.1, 3.26, -5.7, 0, "red")
pent(m, -7.0, 7.0, 2.05, 2.98, -.1, 3.86); F = 3.86; m.box(-6.4, 6.4, F - .12, F, -5.6, .1, "red", .02)
xu = [-5.9, -3.55, -1.2, 1.2, 3.55, 5.9]; front(m, xu, -1.5, F, "WWDWW", h=1.7, sash=.34); posts(m, xu, 0, F, F + 2.5, .11, False); railing(m, xu, F, -.02)
for x, s in ((-4.7, 1), (0, 1), (4.7, 1)): table(m, x, -.72, F)
for x in xu[1:-1]:      # 廊檐挂落：两根柱子之间的花板
    for s in (-1, 1): m.poly([(x + s * .1, F + 2.36), (x + s * .62, F + 2.36), (x + s * .5, F + 2.24), (x + s * .1, F + 1.96)], -.04, .04, "paint")
for s in (-1, 1): m.box(min(s * 5.8, s * 5.98), max(s * 5.8, s * 5.98), F, F + 2.5, -5.4, -1.5, "wall"); m.box(s * 5.98 - .08, s * 5.98 + .08, F, F + 2.5, -1.6, -1.4, "red")
m.box(-5.9, 5.9, F, F + 2.5, -5.5, -5.3, "wall"); m.box(-6.1, 6.1, F + 2.34, F + 2.58, -.14, .12, "red", .02); m.box(-6.0, 6.0, F + 2.5, F + 2.58, -5.4, -.05, "red")
brackets(m, -5.7, 5.7, .1, F + 2.58, 11); roof(m, 7.1, 3.75, 5.2, 1.95, F + 2.92, F + 3.85, .5, 0, -2.7); gable(m, 5.3, 2.0, F + 3.8, F + 5.2, 0, -2.7, ridge=.48); done(m, "LYE_Teahouse")

# ================================================================ 粮行、青瓷坊：各 6.4 × 4，敞着门脸，货摆在里面
for nm, seed, mat, goods in (("LYE_Grain", 22, "ochre", "grain"), ("LYE_Porcelain", 23, "blue", "pots")):
    m = Mesh(); base(m, -3.6, 3.6, -4.3, .9, .15, seed); xs = [-3.1, -1.6, 1.6, 3.1]
    front(m, xs[:2], 0, 0, "W", h=2.0, sash=.42); front(m, xs[2:], 0, 0, "W", h=2.0, sash=.42); hollow(m, -1.52, 1.52, 1.9, 2.5)
    if goods == "grain":
        for x, z, y in ((-1.0, -1.4, 0), (-.35, -1.45, 0), (.9, -1.4, 0), (-.7, -1.42, .42)): m.box(x - .32, x + .32, y, y + .44, z - .26, z + .26, "ochre", .12)
        for x in (-.75, .1, .95): m.box(x - .36, x + .36, 0, .5, -.75, -.2, "crate", .02); m.box(x - .31, x + .31, .5, .56, -.7, -.25, "ochre", .02)
    else:
        for y in (.55, 1.15, 1.75): m.box(-1.45, 1.45, y - .05, y, -1.85, -1.45, "wood")
        for r, y in enumerate((.0, .55, 1.15, 1.75)):
            for i in range(5):
                k = .62 + .1 * ((i * 3 + r) % 4); x = -1.16 + i * .58; m.lathe([(.13 * k, y), (.24 * k, y + .14 * k), (.25 * k, y + .3 * k), (.10 * k, y + .46 * k), (.13 * k, y + .54 * k), (.02, y + .54 * k)], 9, x, -1.62, ("stone", "blue", "jar")[(i + r) % 3])
        m.box(-1.2, 1.2, .0, .62, -.72, -.34, "red", .02); m.box(-1.28, 1.28, .62, .69, -.78, -.28, "wood", .01)
        for x in (-.8, -.1, .7): m.lathe([(.07, .69), (.15, .78), (.13, .92), (.06, .98), (.09, 1.04), (.02, 1.04)], 9, x, -.52, "stone")
    m.box(-1.6, 1.6, 2.3, 2.8, -.08, .1, "red", .02); posts(m, xs, .02, 0, 2.8); shell(m, 3.2, 4.0, 2.8); m.box(-3.3, 3.3, 2.64, 2.84, -.14, .2, "red", .02)
    saddle(m, 3.9, .85, -4.6, 2.86, 4.7, .36); done(m, nm)

# ================================================================ 码头上的东西
m = Mesh()   # 粮包堆：六只麻袋
for x, y, z in ((-.62, 0, -.05), (.05, 0, .02), (.72, 0, -.04), (-.3, .36, 0), (.4, .36, -.02), (.04, .70, 0)): m.box(x - .33, x + .33, y, y + .38, z - .3, z + .3, "ochre", .13)
done(m, "LYE_Bales")
m = Mesh(); m.lathe([(.17, -.2), (.16, .5), (.20, .55), (.20, .66), (.10, .72), (.01, .73)], 9, 0, 0, "stone"); m.lathe([(.19, .22), (.215, .27), (.19, .32), (.215, .37), (.19, .42)], 9, 0, 0, "ochre"); done(m, "LYE_Mooring")
m = Mesh()   # 伸进水里的木栈台 3.2 × 2.6
for i in range(9): x = -1.6 + i * .356; m.box(x + .008, x + .348, -.09, 0, 0, 2.6, "wood", .01)
m.box(-1.6, 1.6, -.2, -.09, .25, .4, "wood"); m.box(-1.6, 1.6, -.2, -.09, 2.2, 2.35, "wood")
for x in (-1.45, 1.45):
    for z in (.35, 2.28): m.lathe([(.09, -1.3), (.085, .02 if z < 1 else .5)], 7, x, z, "wood")
done(m, "LYE_Jetty")

for o in bpy.context.scene.objects: print("[PART]", o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])
for p in ("/assets_build/exports/lye_market.glb", "/demos/godot-cuihu/assets/models/lye_market.glb"): hb.export_glb(R + p)
if "--preview" in sys.argv:
    sc = bpy.context.scene; sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x, sc.render.resolution_y = 1700, 800
    place = {"LYE_Teahouse": (0, .6, 0), "LYE_Grain": (-13, .15, 0), "LYE_Porcelain": (13, .15, 0), "LYE_Bales": (-8, 0, 8), "LYE_Mooring": (-4, 0, 8), "LYE_Jetty": (2, 1.2, 7)}
    for n, p in place.items(): bpy.data.objects[n].location = hb.v_eng(*p)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.62, .64, .62, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .8
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.4; sun.rotation_euler = (.75, .35, .3); sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 48
    cam.location = hb.v_eng(1, 11, 38); cam.rotation_euler = (hb.v_eng(0, 3, 0) - cam.location).to_track_quat("-Z", "Y").to_euler(); sc.view_settings.view_transform = "Standard"
    sc.render.filepath = sys.argv[-1]; bpy.ops.render.render(write_still=True)
