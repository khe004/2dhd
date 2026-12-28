"""洛阳北街的铺面和城门（看板 #63）：布庄、药铺、镖局、六扇门、铁匠铺、北邙门、城墙和几样街上的东西。
blender --background --factory-startup --python build_north.py [-- --preview 图.png]
引擎坐标，Y 上、+Z 朝镜头。铺面原点在正面墙脚正中、台基顶面；尺寸对应 60_luoyang_layout/layout_data.py 的 NORTH。车、酒坛、灯笼这些和广场共用 ly_square.glb。"""
import os, sys
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H)
from street_kit import *

for n, mn, p, px in (("brick", "lys_wall_brick", "lys_wall_brick", 256), ("stud", "lys_stud_door", "lys_stud_door", 57), ("drawers", "lys_medicine", "lys_medicine", 128)):
    NAMES.append(n); IDX[n] = len(NAMES) - 1; SRC[n] = (AT, p, px); M[n] = hb.pixel_pbr_material(mn, AT, p, roughness=.88)


def studs(m, a, b, y, z, h=2.24):
    """朱漆门钉大门，一扇贴图是一对门。"""
    n = max(1, round((b - a) / 1.65)); w = (b - a) / n; m.box(a, b, y, y + .12, z - .1, z + .16, "stone", .02)
    for i in range(n): m.panel(a + i * w, a + (i + 1) * w, y + .12, y + .12 + h, z, "stud", .02, .98); i and m.box(a + i * w - .05, a + i * w + .05, y + .12, y + .12 + h, z - .02, z + .08, "red")


def hollow(m, x0, x1, d, h, back="wall"):
    """敞开的一间：地面、后墙、两边隔墙，站在街上能看进去。"""
    m.box(x0, x1, -.05, .02, -d, 0, "wood"); m.box(x0, x1, 0, h, -d - .1, -d, back)
    for s, x in ((-1, x0), (1, x1)): m.box(min(x, x + s * .08), max(x, x + s * .08), 0, h, -d, -.02, "wall")
    m.box(x0, x1, h, h + .08, -d, 0, "wood")



# ================================================================ 织锦布庄：7.4 × 5，两层小楼，楼上晾着布
m = Mesh(); hx = 3.7; base(m, -4.1, 4.1, -5.3, 1.0, .3, 11); xs = [-3.6, -1.35, 1.35, 3.6]
front(m, xs, 0, 0, "WDW", h=2.1, sash=.4); posts(m, xs, .02, 0, 2.85); shell(m, hx, 5.0, 2.9); m.box(-3.8, 3.8, 2.7, 2.94, -.16, .2, "red", .02); m.box(-3.8, 3.8, 2.9, 3.05, -5.1, 0, "red")
pent(m, -4.3, 4.3, 1.05, 2.86, -.3, 3.5); F = 3.52; xu = [-3.3, -1.1, 1.1, 3.3]
front(m, xu, -.6, F, "WWW", h=1.5, sash=.2); posts(m, xu, -.55, F, F + 2.0, .1, False); m.box(-3.4, 3.4, F + 1.9, F + 2.08, -.7, -.4, "red", .02)
for s in (-1, 1): m.box(s * 3.2, s * 3.38, F - .5, F + 2.0, -5.0, -.6, "wall")
m.box(-3.4, 3.4, F - .5, F + 2.0, -5.1, -4.9, "wall"); saddle(m, 4.0, .3, -5.6, F + 2.1, F + 3.6, .36)
for x, mat, w in ((-2.2, "rust", .5), (-.75, "blue", .42), (.75, "ochre", .46), (2.2, "blue", .5)): m.box(x - w, x + w, F + .25, F + 1.7, -.42, -.38, mat)   # 栏杆上搭下来的布
m.box(-3.3, 3.3, F + 1.66, F + 1.73, -.46, -.36, "wood"); done(m, "LYN_Cloth")

# ================================================================ 回春药铺：7.2 × 5，中间敞着，看得见一整面药柜
m = Mesh(); hx = 3.6; base(m, -4.0, 4.0, -5.3, 1.0, .3, 12); xs = [-3.5, -1.7, 1.7, 3.5]
front(m, [-3.5, -1.7], 0, 0, "W", h=2.1, sash=.5); front(m, [1.7, 3.5], 0, 0, "W", h=2.1, sash=.5); hollow(m, -1.6, 1.6, 1.7, 2.7)
m.panel(-1.15, 1.15, .5, 2.6, -1.6, "drawers"); m.box(-1.5, 1.5, 0, .5, -1.65, -1.4, "red", .02); [m.box(s * 1.32 - .17, s * 1.32 + .17, .5, 2.7, -1.68, -1.5, "red", .02) for s in (-1, 1)]; m.box(-1.25, 1.25, 0, .92, -.95, -.55, "red", .02); m.box(-1.35, 1.35, .92, 1.0, -1.02, -.46, "wood", .02)
for x, k in ((-.9, .5), (-.5, .38), (.75, .45)): m.lathe([(.16 * k, 1.0), (.32 * k, 1.0 + .2 * k), (.30 * k, 1.0 + .5 * k), (.16 * k, 1.0 + .7 * k), (.18 * k, 1.0 + .78 * k), (.02, 1.0 + .84 * k)], 10, x, -.72, "jar")
m.box(-1.7, 1.7, 2.5, 2.98, -.08, .1, "red", .02); posts(m, xs, .02, 0, 3.0); shell(m, hx, 5.0, 3.0); m.box(-3.7, 3.7, 2.84, 3.04, -.14, .2, "red", .02); saddle(m, 4.3, .95, -5.7, 3.04, 5.2, .4)
for x in (-.55, .55): m.lathe([(.02, 2.05), (.10, 2.1), (.12, 2.2), (.055, 2.3), (.08, 2.38), (.02, 2.46)], 8, x, .1, "ochre")   # 檐下挂的药葫芦
done(m, "LYN_Apothecary")

# ================================================================ 威远镖局：10.6 × 6，砖墙、朱漆门钉大门、歇山顶
m = Mesh(); hx = 5.3; base(m, -5.7, 5.7, -6.3, 1.2, .45, 13); xs = [-5.2, -3.5, -1.8, 1.8, 3.5, 5.2]
front(m, xs[:3], 0, 0, "PW", h=2.4, sash=.55, r=.17, wall="brick"); front(m, xs[3:], 0, 0, "WP", h=2.4, sash=.55, r=.17, wall="brick"); studs(m, -1.66, 1.66, 0, 0)
m.box(-1.66, 1.66, 2.36, 2.5, -.06, .1, "red", .01); m.box(-1.66, 1.66, 2.5, 3.2, -.06, .02, "red")
posts(m, xs, .02, 0, 3.5, .17); shell(m, hx, 6.0, 3.5, "brick"); m.box(-5.4, 5.4, 3.24, 3.54, -.16, .26, "red", .02); m.box(-5.4, 5.4, 3.06, 3.24, .1, .22, "paint", .02); brackets(m, -5.1, 5.1, .2, 3.54, 11)
roof(m, 6.5, 4.0, 4.6, 2.1, 3.9, 4.85, .5, 0, -2.7); gable(m, 4.7, 2.15, 4.8, 6.3, 0, -2.7, ridge=.5); done(m, "LYN_Escort")

# ================================================================ 六扇门衙署：12 × 6，高台基，正中三对门钉大门，前廊
m = Mesh(); hx = 6.0; base(m, -6.4, 6.4, -6.3, 1.8, 1.2, 14); xs = [-5.8, -4.2, -2.6, 2.6, 4.2, 5.8]
front(m, xs[:3], 0, 0, "BW", h=2.5, sash=.6, r=.18, wall="brick"); front(m, xs[3:], 0, 0, "WB", h=2.5, sash=.6, r=.18, wall="brick"); studs(m, -2.46, 2.46, 0, 0)
m.box(-2.46, 2.46, 2.36, 2.52, -.06, .1, "red", .01); m.box(-2.46, 2.46, 2.52, 3.4, -.06, .02, "red"); posts(m, xs, .02, 0, 3.6, .18); posts(m, xs, 1.3, 0, 3.3, .15); shell(m, hx, 6.0, 3.6, "brick")
m.box(-6.1, 6.1, 3.05, 3.32, 1.18, 1.44, "red", .02); m.box(-6.1, 6.1, 2.86, 3.05, 1.25, 1.37, "paint", .02); m.box(-6.1, 6.1, 3.4, 3.64, -.14, .2, "red", .02)
for x in xs: m.box(x - .07, x + .07, 3.0, 3.16, 0, 1.3, "red")
brackets(m, -5.7, 5.7, 1.38, 3.32, 13); roof(m, 7.2, 4.75, 5.2, 2.3, 3.68, 4.8, .55, 0, -2.2); gable(m, 5.3, 2.35, 4.75, 6.4, 0, -2.2, ridge=.55); done(m, "LYN_Yamen")

# ================================================================ 百炼铁匠铺：8.4 × 5，整面敞开，砖炉和烟囱
m = Mesh(); hx = 4.2; base(m, -4.6, 4.6, -5.3, 1.0, .3, 15); xs = [-4.1, -1.4, 1.4, 4.1]
hollow(m, -4.05, 4.05, 2.9, 2.75, "brick"); posts(m, xs, .02, 0, 2.95, .14); m.box(-4.3, 4.3, 2.6, 2.98, -.14, .18, "red", .02); shell(m, hx, 5.0, 2.95, "brick"); saddle(m, 4.8, .95, -5.7, 3.0, 5.0, .36)
m.box(-3.7, -1.7, 0, .95, -2.8, -1.4, "brick", .03); m.box(-3.8, -1.6, .95, 1.05, -2.85, -1.3, "stone", .03); m.box(-3.5, -1.9, 1.05, 2.0, -2.85, -2.2, "brick"); m.box(-3.2, -2.2, 2.0, 6.2, -2.85, -2.2, "brick"); m.box(-3.3, -2.1, 6.1, 6.28, -2.95, -2.1, "stone", .03)
m.box(-3.2, -2.2, 1.05, 1.13, -2.15, -1.5, "rust"); m.box(-1.55, -.75, .3, .9, -2.6, -1.9, "wood", .03); m.box(-.75, -.2, .55, .62, -2.3, -2.2, "wood")   # 炭火、风箱
m.box(1.7, 3.8, .74, .82, -2.5, -1.8, "wood", .01)
for x in (1.8, 3.7): m.box(x - .05, x + .05, 0, .74, -2.4, -2.3, "wood"); m.box(x - .05, x + .05, 0, .74, -1.95, -1.85, "wood")
for i in range(6): x = 1.6 + i * .42; m.box(x - .03, x + .03, 1.5, 2.15, -2.86, -2.82, "wood"); m.box(x - .1, x + .1, 1.3, 1.52, -2.88, -2.82, "tile")   # 墙上挂的锤和锄
done(m, "LYN_Smith")

# ================================================================ 北邙门：砖城台、券门、门楼。门关着
m = Mesh(); W, HH, D = 4.7, 4.9, 3.0; r = 1.9; sp = 1.75
arch = [(r * math.cos(i * math.pi / 12), sp + r * math.sin(i * math.pi / 12)) for i in range(13)]
m.poly([(-W, 0), (-W, HH), (W, HH), (W, 0), (r, 0)] + arch + [(-r, 0)], -D, 0, "brick")
for i in range(12):   # 券石
    a, b = [i * math.pi / 12 + .02, (i + 1) * math.pi / 12 - .02]; m.poly([(r * math.cos(a), sp + r * math.sin(a)), ((r + .34) * math.cos(a), sp + (r + .34) * math.sin(a)), ((r + .34) * math.cos(b), sp + (r + .34) * math.sin(b)), (r * math.cos(b), sp + r * math.sin(b))], -.05, .06, "stone")
for s in (-1, 1): m.box(min(s * r, s * (r + .3)), max(s * r, s * (r + .3)), 0, sp, -.05, .06, "stone", .02); m.box(min(s * (r + .3), s * (W + .1)), max(s * (r + .3), s * (W + .1)), 0, .5, -.1, .1, "stone", .03)
studs(m, -r, r, 0, -1.2, 2.24); m.box(-r, r, 2.36, 3.8, -1.3, -1.16, "red"); m.box(-r, r, -.05, .02, -1.2, .2, "stone")
m.box(-W - .1, W + .1, HH, HH + .16, -D, .12, "stone", .03)
for i in range(11): x = -W + .3 + i * (2 * W - .6) / 10; m.box(x - .28, x + .28, HH + .16, HH + .75, -.28, .08, "brick", .02)
ty = HH + .16; xs = [-3.3, -1.1, 1.1, 3.3]; front(m, xs, -1.0, ty, "WWW", h=1.5, sash=.3); posts(m, xs, -.95, ty, ty + 2.2, .12); m.box(-3.4, 3.4, ty, ty + 2.2, -2.7, -2.5, "wall")
for s in (-1, 1): m.box(s * 3.2, s * 3.4, ty, ty + 2.2, -2.6, -1.0, "wall")
m.box(-3.5, 3.5, ty + 2.05, ty + 2.3, -1.2, -.8, "red", .02); roof(m, 4.3, 2.0, 3.0, .15, ty + 2.4, ty + 3.6, .4, 0, -1.7); m.box(-3.0, 3.0, ty + 3.55, ty + 3.95, -1.85, -1.55, "tile", .03); done(m, "LYN_Gate")
m = Mesh(); m.box(-4, 4, 0, 4.4, -2.4, 0, "brick"); m.box(-4, 4, 0, .5, 0, .08, "stone", .03); m.box(-4, 4, 4.4, 4.54, -2.4, .1, "stone", .02)   # 城墙一段 8 米
for i in range(9): x = -3.6 + i * .9; m.box(x - .27, x + .27, 4.54, 5.1, -.3, .06, "brick", .02)
done(m, "LYN_Wall")

# ================================================================ 街上的东西
m = Mesh(); m.lathe([(.32, 0), (.30, .5), (.34, .52), (.02, .53)], 9, 0, 0, "wood"); m.box(-.34, .28, .53, .60, -.12, .12, "tile", .01); m.box(-.16, .16, .60, .70, -.08, .08, "tile"); m.box(-.30, .34, .70, .84, -.13, .13, "tile", .02); m.poly([(-.30, .84), (-.30, .72), (-.58, .82)], -.08, .08, "tile"); done(m, "LYN_Anvil")
m = Mesh(); m.box(-1.1, 1.1, .12, .56, -.4, .4, "stone", .04); m.box(-.98, .98, .5, .565, -.28, .28, "blue")
for x in (-.8, .8): m.box(x - .14, x + .14, 0, .14, -.36, .36, "stone", .02)
done(m, "LYN_Trough")
m = Mesh()   # 拴马桩
for x in (-1.5, 0, 1.5): m.box(x - .11, x + .11, 0, 1.05, -.11, .11, "stone", .03); m.lathe([(.07, 1.05), (.14, 1.12), (.15, 1.24), (.02, 1.34)], 8, x, 0, "stone")
m.box(-1.5, 1.5, .72, .80, -.035, .035, "wood"); done(m, "LYN_Hitch")
m = Mesh()   # 登闻鼓
for s in (-1, 1): m.box(s * .62 - .05, s * .62 + .05, 0, 1.75, -.05, .05, "red"); m.box(s * .62 - .07, s * .62 + .07, 0, .1, -.4, .4, "red", .02)
m.box(-.75, .75, 1.7, 1.8, -.06, .06, "red", .01); ring = lambda q, y: [(q * math.cos(i * math.pi / 8), y + q * math.sin(i * math.pi / 8)) for i in range(16)]
m.poly(ring(.46, 1.05), -.24, .24, "red"); m.poly(ring(.42, 1.05), .24, .27, "ochre"); m.poly(ring(.48, 1.05), .18, .22, "bronze"); done(m, "LYN_Drum")
m = Mesh()   # 晾布架：一根横杆搭着三匹布
for s in (-1, 1): m.box(s * 1.15 - .045, s * 1.15 + .045, 0, 1.95, -.045, .045, "wood"); m.box(s * 1.15 - .05, s * 1.15 + .05, 0, .08, -.35, .35, "wood")
m.box(-1.3, 1.3, 1.88, 1.95, -.04, .04, "wood")
for x, w, y, mat in ((-.72, .33, .5, "rust"), (.02, .33, .3, "blue"), (.74, .30, .62, "ochre")):
    m.box(x - w, x + w, y, 1.97, .045, .075, mat); m.box(x - w, x + w, y + .3, 1.97, -.075, -.045, mat); m.box(x - w, x + w, 1.95, 1.98, -.075, .075, mat)
done(m, "LYN_ClothRack")
m = Mesh()   # 镖箱：两只落锁的箱子，上面一只
for x, y, w in ((-.55, 0, .48), (.55, 0, .48), (-.1, .62, .46)): m.box(x - w, x + w, y, y + .6, -.34, .34, "crate", .015); m.box(x - w - .01, x + w + .01, y + .38, y + .44, -.355, .355, "bronze"); m.box(x - .07, x + .07, y + .32, y + .48, .34, .38, "bronze", .01)
done(m, "LYN_Chests")

for o in bpy.context.scene.objects: print("[PART]", o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])
for p in ("/assets_build/exports/lyn_street.glb", "/demos/godot-cuihu/assets/models/lyn_street.glb"): hb.export_glb(R + p)
if "--preview" in sys.argv:
    sc = bpy.context.scene; sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x, sc.render.resolution_y = 1700, 800
    place = {"LYN_Cloth": (-19, .3, 0), "LYN_Apothecary": (-10.5, .3, 0), "LYN_Escort": (0, .45, 0), "LYN_Yamen": (13, 1.2, 0), "LYN_Smith": (24, .3, 0), "LYN_Gate": (0, 0, 12), "LYN_Wall": (-9, 0, 12), "LYN_Anvil": (6, 0, 12), "LYN_Trough": (8, 0, 12), "LYN_Hitch": (11, 0, 12), "LYN_Drum": (14, 0, 12), "LYN_ClothRack": (17, 0, 12), "LYN_Chests": (20.5, 0, 12)}
    for n, p in place.items(): bpy.data.objects[n].location = hb.v_eng(*p)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.62, .64, .62, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .8
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.4; sun.rotation_euler = (.75, .35, .3); sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 40
    cam.location = hb.v_eng(2, 15, 48); cam.rotation_euler = (hb.v_eng(2, 2.6, 0) - cam.location).to_track_quat("-Z", "Y").to_euler(); sc.view_settings.view_transform = "Standard"
    sc.render.filepath = sys.argv[-1]; bpy.ops.render.render(write_still=True)
