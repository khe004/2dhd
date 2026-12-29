"""洛阳街面错落用的零件（样板：北街西半段）：矮院墙、单间民居、带棚小铺、草料棚、挂灯杆、木栅栏。
blender --background --factory-startup --python build_court.py [-- --preview 图.png]
引擎坐标，Y 上、+Z 朝镜头。月洞门用 wd_taiji.glb 的 WT_MoonGate。"""
import os, sys
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H)
from street_kit import *

# ================================================================ 矮院墙一段 3 米：石脚、白墙、瓦顶。站在街上看得见院里的树和半截屋子
m = Mesh(); L, TOP = 1.5, 1.86; rng = random.Random(9); x = -L
while x < L - .01:
    w = min(rng.uniform(.5, .8), L - x); w = L - x if L - x - w < .3 else w
    m.box(x + .006, x + w - .006, -.3, .5, -.28, .28, "stone", .025); x += w
m.box(-L, L, .5, TOP, -.21, .21, "wall")
for s in (1, -1):
    p = [(-L, TOP, s * .52), (L, TOP, s * .52), (L, TOP + .30, s * .08), (-L, TOP + .30, s * .08)]; m.face(p, "tile"); lo = [(q[0], q[1] - .07, q[2]) for q in p[:2]]
    m.face([p[0], p[1], lo[1], lo[0]], "tile"); m.face([lo[0], lo[1], (L, TOP - .07, 0), (-L, TOP - .07, 0)], "tile"); n = 11
    for i in range(n):
        x = -L + (i + .5) * 2 * L / n; o = ((-.07, -.01), (-.045, .055), (.045, .055), (.07, -.01)); A = [m.v(x + u, TOP + h, s * .55) for u, h in o]; B = [m.v(x + u, TOP + .30 + h, s * .08) for u, h in o]
        for t in range(3): m.bm.faces.new([A[t], A[t + 1], B[t + 1], B[t]]).material_index = IDX["tile"]
        m.bm.faces.new(A).material_index = IDX["tile"]
m.box(-L, L, TOP + .24, TOP + .44, -.10, .10, "tile"); done(m, "LYC_Wall")

# ================================================================ 单间民居：4.4 × 3.6，矮。A 门在右，B 门在左、门前搭布棚
for nm, xs, kinds in (("LYC_CottageA", [-2.1, -.35, 2.1], "WD"), ("LYC_CottageB", [-2.1, .3, 2.1], "DW")):
    m = Mesh(); hx = 2.2; hh = 2.3; m.box(-hx - .15, hx + .15, -.4, 0, -3.7, .3, "stone", .03)
    a, b = (xs[1], xs[2]) if kinds == "WD" else (xs[0], xs[1]); front(m, [a, b], 0, 0, "D", h=1.7, sash=.22, r=.1)
    a, b = (xs[0], xs[1]) if kinds == "WD" else (xs[1], xs[2]); c = (a + b) / 2
    m.box(a, b, 0, .55, -.12, .06, "stone", .02); m.box(a, b, .55, hh, -.12, .0, "wall"); m.box(c - .6, c + .6, .92, 1.0, -.04, .10, "red", .01); m.box(c - .6, c + .6, 1.86, 1.94, -.04, .08, "red", .01)
    for x in (c - .57, c + .57): m.box(x - .035, x + .035, .96, 1.9, -.04, .07, "red")
    m.panel(c - .53, c + .53, 1.0, 1.86, .03, "swin"); posts(m, xs, .02, 0, hh, .09, False); shell(m, hx, 3.6, hh); m.box(-hx - .05, hx + .05, hh - .14, hh + .04, -.12, .14, "red", .02)
    saddle(m, hx + .45, .7, -4.1, hh + .06, hh + 1.45, .28)
    if nm.endswith("B"): awning(m, -2.15, .5, 2.12, .1, 1.35, .42, "ochre")
    done(m, nm)

# ================================================================ 草料棚：3.2 × 2.4，三面敞，板顶，里头一槽草
m = Mesh(); xs = [-1.5, 1.5]
for z, y in ((0, 2.15), (-2.2, 2.7)):
    for x in xs: m.box(x - .09, x + .09, -.3, y, z - .09, z + .09, "wood", .015); m.box(x - .15, x + .15, -.1, .14, z - .15, z + .15, "stone", .02)
    m.box(-1.75, 1.75, y - .08, y + .06, z - .07, z + .07, "wood", .01)
for x in xs: m.sweep([(x, 2.2, 0), (x, 2.75, -2.2)], .1, .09, "wood"); m.box(x - .05, x + .05, .75, .84, -2.2, 0, "wood"); m.box(x - .05, x + .05, 1.25, 1.34, -2.2, 0, "wood")
for i in range(9):   # 顶板一块压一块
    x = -1.85 + i * .41; k = .02 * (i % 2); m.face([(x, 2.10 + k, .5), (x + .43, 2.10 + k, .5), (x + .43, 2.86 + k, -2.6), (x, 2.86 + k, -2.6)], "wood"); m.face([(x, 2.04 + k, .5), (x + .43, 2.04 + k, .5), (x + .43, 2.10 + k, .5), (x, 2.10 + k, .5)], "wood")
    m.face([(x, 2.80, -2.6), (x + .43, 2.80, -2.6), (x + .43, 2.04, .5), (x, 2.04, .5)], "wood")
for z, y in ((.2, 2.24), (-1.1, 2.56), (-2.3, 2.85)): m.box(-1.85, 1.85, y, y + .07, z - .05, z + .05, "wood", .01)
for i in range(7): x = -1.4 + i * .46; m.box(x - .2, x + .2, 0, 2.6, -2.3, -2.25, "wood")
m.box(-1.2, .6, .35, .72, -1.5, -.9, "wood", .03); [m.box(x - .07, x + .07, 0, .4, -1.45, -.95, "wood") for x in (-1.0, .4)]
for x, r in ((-.9, .26), (-.3, .32), (.3, .24)): m.lathe([(r, .66), (r * .9, .8), (r * .4, .92), (.02, .95)], 7, x, -1.2, "ochre")
for x, z, r in ((1.0, -1.7, .42), (.95, -.75, .32)): m.lathe([(r * .8, 0), (r, .1), (r, r * 1.5), (r * .7, r * 1.8), (.02, r * 1.9)], 9, x, z, "ochre")
done(m, "LYC_Shed")

# ================================================================ 挂灯杆：石墩、木杆、横担，两边各两盏灯
m = Mesh(); m.box(-.3, .3, -.2, .42, -.3, .3, "stone", .05); m.lathe([(.075, .4), (.06, 3.9)], 8, 0, 0, "wood"); m.box(-.95, .95, 3.45, 3.56, -.05, .05, "wood", .01); m.box(-.5, .5, 3.72, 3.80, -.04, .04, "wood", .01)
for s in (-1, 1): lantern(m, s * .78, 2.72, 0, .95); lantern(m, s * .78, 2.0, 0, .95)
done(m, "LYC_LanternPole")

# ================================================================ 木栅栏一段 2 米
m = Mesh()
for i in range(8): x = -.88 + i * .25; h = .78 + .07 * ((i * 5) % 3); m.box(x - .07, x + .07, -.15, h, -.03, .03, "wood", .012)
for y in (.25, .58): m.box(-1.0, 1.0, y, y + .07, -.075, -.03, "wood")
for x in (-1.0, 1.0): m.box(x - .07, x + .07, -.2, 1.0, -.09, .05, "wood", .015)
done(m, "LYC_Fence")

for o in bpy.context.scene.objects: print("[PART]", o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])
for p in ("/assets_build/exports/lyn_court.glb", "/demos/godot-cuihu/assets/models/lyn_court.glb"): hb.export_glb(R + p)
if "--preview" in sys.argv:
    sc = bpy.context.scene; sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x, sc.render.resolution_y = 1700, 700
    for n, p in {"LYC_Wall": (-9, 0, 0), "LYC_CottageA": (-4.6, 0, 0), "LYC_CottageB": (.9, 0, 0), "LYC_Shed": (5.4, 0, 0), "LYC_LanternPole": (8.3, 0, 0), "LYC_Fence": (10.4, 0, 0)}.items(): bpy.data.objects[n].location = hb.v_eng(*p)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.62, .64, .62, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .8
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.4; sun.rotation_euler = (.75, .35, .3); sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 40
    cam.location = hb.v_eng(.6, 8, 23); cam.rotation_euler = (hb.v_eng(.6, 1.4, 0) - cam.location).to_track_quat("-Z", "Y").to_euler(); sc.view_settings.view_transform = "Standard"
    sc.render.filepath = sys.argv[-1]; bpy.ops.render.render(write_still=True)
