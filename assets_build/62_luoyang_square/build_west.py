"""洛阳西坊的铺面、窄巷和暗市的门（看板 #64）：当铺、杂货铺、民居院门、巷墙、巷口石柱、暗市门框和门扇、影壁、晾衣竿、巷灯。
blender --background --factory-startup --python build_west.py [-- --preview 图.png]
引擎坐标，Y 上、+Z 朝镜头。铺面原点在正面墙脚正中、台基顶面；尺寸对应 60_luoyang_layout/layout_data.py 的 WEST。"""
import os, sys
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H)
from street_kit import *

for n, mn, p, px in (("brick", "lys_wall_brick", "lys_wall_brick", 256), ("stud", "lys_stud_door", "lys_stud_door", 57)):
    NAMES.append(n); IDX[n] = len(NAMES) - 1; SRC[n] = (AT, p, px); M[n] = hb.pixel_pbr_material(mn, AT, p, roughness=.88)


def hollow(m, x0, x1, d, h, back="wall"):
    m.box(x0, x1, -.05, .02, -d, 0, "wood"); m.box(x0, x1, 0, h, -d - .1, -d, back)
    for s, x in ((-1, x0), (1, x1)): m.box(min(x, x + s * .08), max(x, x + s * .08), 0, h, -d, -.02, "wall")
    m.box(x0, x1, h, h + .08, -d, 0, "wood")


def cap(m, x0, x1, y, z, half=.34):
    """墙头瓦：东西向，两面坡加一道脊。"""
    m.box(x0, x1, y, y + .09, z - half, z + half, "tile", .02); m.box(x0, x1, y + .09, y + .2, z - half * .6, z + half * .6, "tile", .03); m.box(x0, x1, y + .2, y + .32, z - .09, z + .09, "tile", .02)
    n = max(1, int((x1 - x0) / .29))
    for i in range(n): x = x0 + (i + .5) * (x1 - x0) / n; m.lathe([(.07, y - .05), (.07, y + .08)], 6, x, z + half - .02, "tile")


# ================================================================ 恒通当铺：7.8 × 5，青砖厚墙、小窗，正中一间高柜台带木栅
m = Mesh(); hx = 3.9; base(m, -4.3, 4.3, -5.3, 1.0, .6, 31); xs = [-3.8, -1.7, 1.7, 3.8]
for s in (-1, 1):
    a, b = sorted((s * 1.8, s * 3.7)); m.box(a, b, 0, 2.95, -.12, .02, "brick"); m.box(a, b, 0, .55, -.1, .1, "stone", .03); m.box(s * 2.75 - .62, s * 2.75 + .62, 1.25, 2.35, -.02, .1, "stone", .03); m.panel(s * 2.75 - .5, s * 2.75 + .5, 1.35, 2.25, .11, "swin")
    for i in range(5): x = s * 2.75 - .4 + i * .2; m.box(x - .022, x + .022, 1.33, 2.27, .13, .17, "wood")
hollow(m, -1.6, 1.6, 2.2, 2.7, "brick"); m.box(-1.55, 1.55, 0, 1.28, -1.25, -.85, "red", .02); m.box(-1.6, 1.6, 1.28, 1.38, -1.35, -.75, "wood", .02)
for i in range(13): x = -1.44 + i * .24; abs(x) > .3 and m.box(x - .025, x + .025, 1.38, 2.5, -.98, -.93, "wood")      # 木栅，正中留一个递东西的口
m.box(-1.55, 1.55, 2.42, 2.52, -1.0, -.9, "wood"); m.box(-.4, .4, 2.0, 2.08, -1.0, -.9, "wood")
for x, y, k, t in ((-1.1, 1.7, .5, "jar"), (-.5, 1.7, .42, "blue"), (.6, 1.7, .5, "stone"), (1.15, 1.7, .4, "jar")): m.lathe([(.16 * k, y), (.32 * k, y + .2 * k), (.30 * k, y + .5 * k), (.16 * k, y + .7 * k), (.02, y + .84 * k)], 9, x, -2.0, t)
m.box(-1.5, 1.5, 1.62, 1.7, -2.2, -1.8, "wood"); m.box(-1.7, 1.7, 2.5, 2.98, -.08, .1, "red", .02); posts(m, xs, .02, 0, 3.05, .15); shell(m, hx, 5.0, 3.05, "brick")
m.box(-4.0, 4.0, 2.86, 3.08, -.14, .2, "red", .02); saddle(m, 4.6, .95, -5.7, 3.08, 5.35, .46); done(m, "LYW_Pawn")

# ================================================================ 西坊杂货铺：7.6 × 5，三间全敞，货架顶到梁，檐下挂东西
m = Mesh(); hx = 3.8; base(m, -4.2, 4.2, -5.3, 1.0, .3, 32); xs = [-3.7, -1.25, 1.25, 3.7]
hollow(m, -3.62, 3.62, 2.5, 2.75); posts(m, xs, .02, 0, 2.95, .13); shell(m, hx, 5.0, 2.95); m.box(-3.9, 3.9, 2.62, 2.98, -.14, .2, "red", .02)
rng = random.Random(8)
for y in (.5, 1.05, 1.6, 2.1):
    m.box(-3.5, 3.5, y - .05, y, -2.45, -2.02, "wood")
    x = -3.25
    while x < 3.3:
        k = rng.uniform(.34, .5); t = rng.choice(("jar", "crate", "ochre", "blue", "jar", "stone", "rust"))
        if t in ("jar", "stone", "blue"): m.lathe([(.17 * k, y), (.34 * k, y + .2 * k), (.32 * k, y + .5 * k), (.16 * k, y + .68 * k), (.2 * k, y + .76 * k), (.02, y + .8 * k)], 8, x, -2.24, t)
        else: m.box(x - .19, x + .19, y, y + rng.uniform(.2, .36), -2.42, -2.1, t, .02)
        x += rng.uniform(.42, .62)
for x in (-3.5, -1.2, 1.2, 3.5): m.box(x - .05, x + .05, 0, 2.6, -2.45, -2.0, "wood")
for a, b, t in ((-3.4, -1.5, "blue"), (1.5, 3.4, "ochre")):      # 两边矮柜，盖着布，正中空出来进人
    m.box(a, b, 0, .74, -.95, -.4, "wood", .02); m.box(a - .06, b + .06, .74, .82, -1.02, -.33, "wood", .02); m.box(a + .1, b - .1, .3, .84, -.36, -.32, t)
    for i in range(4): x = a + .28 + i * .45; m.lathe([(.15, .82), (.19, .95), (.18, .97), (.02, 1.02)], 9, x, -.66, ("ochre", "rust", "stone", "jar")[i])
for i, x in enumerate((-3.2, -2.6, -2.0, 2.0, 2.6, 3.2)):      # 檐下挂的草绳、葫芦、斗笠
    m.box(x - .012, x + .012, 2.2, 2.62, .14, .165, "wood")
    if i % 3 == 0: m.lathe([(.02, 1.82), (.11, 1.88), (.13, 1.99), (.06, 2.08), (.085, 2.16), (.02, 2.24)], 8, x, .15, "ochre")
    elif i % 3 == 1: m.lathe([(.30, 1.98), (.18, 2.08), (.02, 2.22)], 10, x, .16, "ochre")
    else: m.lathe([(.05, 1.72), (.10, 1.78), (.10, 2.1), (.03, 2.2)], 7, x, .15, "rust")
saddle(m, 4.4, 1.05, -5.7, 3.0, 5.05, .36); done(m, "LYW_Grocer")

# ================================================================ 民居院门：7.6 宽的白墙，正中一座小门楼
m = Mesh(); base(m, -4.2, 4.2, -3.2, 1.0, .3, 33)
for s in (-1, 1):
    a, b = sorted((s * 1.3, s * 3.9)); m.box(a, b, 0, 2.3, -.5, -.14, "wall"); m.box(a, b, 0, .6, -.54, -.1, "brick", .02); cap(m, a - .05, b + .05, 2.3, -.32)
    m.box(s * 2.6 - .42, s * 2.6 + .42, 1.15, 1.8, -.16, -.08, "stone", .03); m.panel(s * 2.6 - .34, s * 2.6 + .34, 1.22, 1.73, -.07, "window")
    m.box(min(s * 3.6, s * 3.9), max(s * 3.6, s * 3.9), 0, 2.3, -3.0, -.4, "wall"); m.box(min(s * 1.12, s * 1.4), max(s * 1.12, s * 1.4), 0, 2.75, -.6, .06, "brick", .02)
m.box(-1.12, 1.12, 0, .12, -.4, .1, "stone", .02); m.panel(-1.05, 1.05, .12, 2.36, -.2, "sdoor", .02, .98); m.box(-1.12, 1.12, 2.36, 2.75, -.3, .0, "red", .02)
for x in (-.5, .5): m.lathe([(.075, 2.5), (.075, 2.51)], 6, x, .02, "ochre"); m.box(x - .07, x + .07, 2.48, 2.62, 0, .07, "red", .01)
saddle(m, 1.75, .75, -1.35, 2.78, 3.7, .3)
for s in (-1, 1): m.lathe([(.17, 0), (.24, .1), (.24, .34), (.13, .44), (.02, .46)], 10, s * 1.5, .34, "stone")      # 门墩
done(m, "LYW_Yard")

# ================================================================ 巷墙一段：沿南北 5 米，高 2 米，一面朝 +X（东墙转 180 度）
m = Mesh(); m.box(-.2, .2, 0, 1.96, -5.0, 0, "brick"); m.box(-.2, .27, 0, .42, -5.0, 0, "stone", .03)
m.box(-.34, .34, 1.96, 2.05, -5.0, 0, "tile", .02); m.box(-.2, .2, 2.05, 2.16, -5.0, 0, "tile", .03); m.box(-.08, .08, 2.16, 2.27, -5.0, 0, "tile", .02)
for z in (-4.96, -2.5): m.box(-.24, .30, 0, 1.96, z - .02, z + .16, "brick", .02)
done(m, "LYW_LaneWall")
m = Mesh()   # 巷口石柱：方柱、覆莲头
m.box(-.36, .36, 0, .3, -.36, .36, "stone", .04); m.box(-.25, .25, .3, 2.7, -.25, .25, "stone", .04); m.box(-.33, .33, 2.7, 2.86, -.33, .33, "stone", .03); m.lathe([(.16, 2.86), (.27, 2.96), (.24, 3.12), (.05, 3.24), (.01, 3.26)], 10, 0, 0, "stone"); done(m, "LYW_Pillar")

# ================================================================ 暗市的门：砖门楼，门扇另做，铰链在各自原点
m = Mesh()
for s in (-1, 1): m.box(min(s * 1.42, s * 3.1), max(s * 1.42, s * 3.1), 0, 3.4, -1.6, 0, "brick"); m.box(min(s * 1.42, s * 3.15), max(s * 1.42, s * 3.15), 0, .5, -1.6, .08, "stone", .03); m.box(min(s * 1.42, s * 1.7), max(s * 1.42, s * 1.7), 0, 2.7, -.3, .1, "stone", .03)
m.box(-1.7, 1.7, 2.62, 2.9, -.4, .14, "stone", .03); m.box(-1.6, 1.6, 2.9, 3.4, -1.6, -.04, "brick"); m.box(-1.42, 1.42, -.05, .06, -1.6, .06, "stone")
for x in [-2.7 + i * .6 for i in range(10)]: m.box(x - .1, x + .1, 3.3, 3.44, -.02, .22, "brick", .02)
saddle(m, 3.6, .62, -2.2, 3.46, 4.5, .34); done(m, "LYW_DarkGate")
m = Mesh(); m.box(0, 1.4, .06, 2.62, -.08, -.02, "wood"); m.panel(0, 1.4, .06, 2.62, -.005, "stud", .02, .98); done(m, "LYW_DarkLeaf")
m = Mesh(); m.box(-1.4, 0, .06, 2.62, -.08, -.02, "wood"); m.panel(-1.4, 0, .06, 2.62, -.005, "stud", .02, .98); done(m, "LYW_DarkLeafR")

# ================================================================ 影壁、晾衣竿、石凳、巷灯
m = Mesh(); m.box(-1.75, 1.75, 0, .45, -.3, .3, "stone", .04); m.box(-1.6, 1.6, .45, 2.5, -.2, .14, "brick"); m.box(-1.3, 1.3, .7, 2.28, .1, .17, "wall"); cap(m, -1.8, 1.8, 2.5, 0, .42)
for s in (-1, 1): m.box(s * 1.32 - .06, s * 1.32 + .06, .64, 2.34, .1, .21, "stone", .02)
for y in (.64, 2.28): m.box(-1.38, 1.38, y, y + .1, .1, .21, "stone", .02)
done(m, "LYW_Screen")
m = Mesh()   # 晾衣竿 4.8 米：三副木叉、一根竹竿、五件衣裳
for x in (-2.35, 0, 2.35): m.sweep([(x - .22, 0, .1), (x + .04, 2.12, 0)], .05, .05, "wood"); m.sweep([(x + .22, 0, -.1), (x - .04, 2.12, 0)], .05, .05, "wood")
m.box(-2.6, 2.6, 1.95, 2.01, -.03, .03, "ochre")
for x, w, y, t in ((-1.85, .34, .95, "blue"), (-.95, .42, .55, "ochre"), (.55, .34, 1.0, "rust"), (1.35, .3, .8, "blue")):
    m.box(x - w, x + w, y, 2.03, .035, .07, t); m.box(x - w, x + w, y + .25, 2.03, -.07, -.035, t); m.box(x - w, x + w, 2.0, 2.04, -.07, .07, t)
    if w == .34:
        for s in (-1, 1): m.box(min(x + s * w, x + s * (w + .26)), max(x + s * w, x + s * (w + .26)), 1.55, 2.03, .03, .07, t)      # 袖子
done(m, "LYW_Laundry")
m = Mesh(); m.box(-.85, .85, .38, .5, -.26, .26, "stone", .03); [m.box(s * .6 - .1, s * .6 + .1, 0, .38, -.2, .2, "stone", .03) for s in (-1, 1)]; done(m, "LYW_Bench")
m = Mesh()   # 挂在巷墙上的方灯架，灯芯在游戏里另放，好换颜色
m.box(-.03, .03, .30, .36, -.32, .06, "wood"); m.box(-.17, .17, .22, .28, -.17, .17, "wood", .01); m.box(-.17, .17, -.24, -.19, -.17, .17, "wood", .01); m.lathe([(.2, .28), (.02, .4)], 4, 0, 0, "tile")
for a in (-1, 1):
    for b in (-1, 1): m.box(a * .15 - .018, a * .15 + .018, -.2, .24, b * .15 - .018, b * .15 + .018, "wood")
done(m, "LYW_LaneLamp")

for o in bpy.context.scene.objects: print("[PART]", o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])
for p in ("/assets_build/exports/lyw_ward.glb", "/demos/godot-cuihu/assets/models/lyw_ward.glb"): hb.export_glb(R + p)
if "--preview" in sys.argv:
    sc = bpy.context.scene; sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x, sc.render.resolution_y = 1700, 800
    place = {"LYW_Pawn": (-10, .6, 0), "LYW_Grocer": (0, .3, 0), "LYW_Yard": (10, .3, 0), "LYW_LaneWall": (-14, 0, 12), "LYW_Pillar": (-11.5, 0, 9), "LYW_DarkGate": (-7, 0, 9), "LYW_DarkLeaf": (-8.4, 0, 9.05), "LYW_Screen": (-1, 0, 9), "LYW_Laundry": (4.5, 0, 9), "LYW_Bench": (8.5, 0, 9), "LYW_LaneLamp": (10.5, 1, 9)}
    for n, p in place.items(): bpy.data.objects[n].location = hb.v_eng(*p)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.62, .64, .62, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .8
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.4; sun.rotation_euler = (.75, .35, .3); sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 48
    cam.location = hb.v_eng(-1, 12, 38); cam.rotation_euler = (hb.v_eng(-1, 1.6, 3) - cam.location).to_track_quat("-Z", "Y").to_euler(); sc.view_settings.view_transform = "Standard"
    sc.render.filepath = sys.argv[-1]; bpy.ops.render.render(write_still=True)
