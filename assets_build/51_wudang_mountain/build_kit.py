"""武当通用件：石阶块、石栏、垂带压顶、层状崖壁。blender --background --factory-startup --python build_kit.py
每个件单独一个物体，由 mountain_kit.gd 按布局拼接。引擎坐标：Y 上，+Z 朝镜头。"""
import math, os, random, sys
H = os.path.dirname(os.path.abspath(__file__)); R = os.path.abspath(H + "/../..")
sys.path.insert(0, R + "/tools/hd2d/blender")
import bmesh, bpy
import hd2d_blender as hb
from mathutils import Vector
T = H + "/textures"; TP = 128; ROCK_PX = 256  # 崖壁贴图 256 px，平铺周期 4.48 m，重复少一半
hb.reset_scene()
STONE = hb.pixel_pbr_material("wk_stone", T, "wk_stone", roughness=.88)
ROCK = hb.pixel_pbr_material("wk_rock", T, "wk_rock", roughness=.94)
GRASS = hb.pixel_pbr_material("wk_grass", T, "wk_grass", roughness=.95)


def reuv(bm, uv, off=(0.0, 0.0)):
    bm.normal_update(); hb.box_uv(bm.faces, uv, TP)
    for f in bm.faces:
        for l in f.loops: l[uv].uv += Vector(off)


def stone(bm, x0, x1, y0, y1, z0, z1, rng, bev=.018, jit=.012):
    """一块带磨圆棱角的石头。"""
    uv = hb.ensure_uv(bm); fs = hb.add_box_eng(bm, x0, x1, y0, y1, z0, z1, 0, uv, TP)
    vs = {v for f in fs for v in f.verts}
    for v in vs:
        v.co.x += rng.uniform(-jit, jit) * .6
        if v.co.z > (y0 + y1) / 2: v.co.z += rng.uniform(-jit, jit * .3)
        v.co.y += rng.uniform(-jit, jit) * .5
    es = list({e for f in fs for e in f.edges})
    if bev: bmesh.ops.bevel(bm, geom=es, offset=bev, segments=1, affect="EDGES", profile=.5)


def finish(bm, name, mats, off=(0, 0)):
    reuv(bm, hb.ensure_uv(bm), off); return hb.bmesh_to_object(bm, name, mats)


# 石阶：长 1.2、高 0.15、进深 0.5（每级踏面 0.44，后面压在上一级下）。原点在底边前沿中点
for k, cuts in enumerate([(-.6, -.12, .6), (-.6, .05, .6), (-.6, -.27, .2, .6), (-.6, .6)]):
    rng = random.Random(40 + k); bm = bmesh.new()
    for a, b in zip(cuts, cuts[1:]): stone(bm, a + .006, b - .006, 0, .15, -.5, rng.uniform(-.012, .006), rng)
    finish(bm, f"WK_Step_{'ABCD'[k]}", [STONE], (k * .23, k * .37))

# 压顶石：长 0.8、宽 0.5、厚 0.16，垂带和台边共用
for k in range(2):
    bm = bmesh.new(); stone(bm, -.395, .395, 0, .16, -.25, .25, random.Random(60 + k), .025); finish(bm, f"WK_Cope_{'AB'[k]}", [STONE], (k * .4, .1))

# 望柱：0.24 方柱，海棠线脚，莲苞柱头
bm = bmesh.new(); uv = hb.ensure_uv(bm); rng = random.Random(7)
stone(bm, -.15, .15, 0, .10, -.15, .15, rng, .015, .004); stone(bm, -.115, .115, .10, .74, -.115, .115, rng, .022, .003)
for s in (-1, 1):
    stone(bm, -.065, .065, .20, .64, s * .115 - .012, s * .115 + .012, rng, .008, 0)
stone(bm, -.135, .135, .74, .80, -.135, .135, rng, .012, 0)
hb.add_lathe_eng(bm, [(.07, .80), (.085, .83), (.115, .88), (.12, .93), (.095, .99), (.05, 1.04), (0.012, 1.07)], 10, 0, 0, 0, uv, TP)
finish(bm, "WK_Post", [STONE], (.3, .2))

# 栏板：长 1.5（柱心到柱心 1.74），下枋、中间栏板带云纹浮雕、净瓶撑、上扶手
bm = bmesh.new(); uv = hb.ensure_uv(bm); rng = random.Random(9); L = .755
stone(bm, -L, L, .02, .13, -.085, .085, rng, .012, .003); stone(bm, -L, L, .13, .40, -.05, .05, rng, .008, 0)
for cx in (-.5, 0, .5):
    for s in (-1, 1):
        stone(bm, cx - .215, cx + .215, .165, .365, s * .05 - .012, s * .05 + .012, rng, .010, 0)
        stone(bm, cx - .10, cx + .10, .215, .315, s * .066 - .012, s * .066 + .012, rng, .012, 0)
for cx in (-.5, 0, .5):
    hb.add_lathe_eng(bm, [(.05, .39), (.075, .45), (.045, .51), (.085, .565)], 8, cx, 0, 0, uv, TP)
stone(bm, -L, L, .555, .68, -.075, .075, rng, .03, .004)
finish(bm, "WK_Panel", [STONE], (.1, .6))


# 铺地石板：1.0 见方、厚 0.12，顶面在 y=0；甬道条石：1.2 × 0.42
for k in range(3):
    bm = bmesh.new(); stone(bm, -.488, .488, -.12, 0, -.488, .488, random.Random(80 + k), .022, .010); finish(bm, f"WK_Slab_{'ABC'[k]}", [STONE], (k * .31, k * .17))
for k in range(2):
    bm = bmesh.new(); rng = random.Random(90 + k); c = (-.13, .17)[k]
    for a, b in ((-.6, c), (c, .6)): stone(bm, a + .008, b - .008, -.12, 0, -.203, .203, rng, .022, .010)
    finish(bm, f"WK_Bar_{'AB'[k]}", [STONE], (k * .41, k * .29))


def cliff(name, w, d, h, seed, count):
    """参差的岩体：一堆削过角、微微倾斜的多边形岩柱，中后部高、边缘低；顶上平缓处长草。往下埋 0.6 m。"""
    rng = random.Random(seed); bm = bmesh.new()
    for i in range(count):
        # 黄金角铺开，越靠外越矮；靠镜头一侧（z 大）再矮一些
        t = math.sqrt((i + .35) / count); a = i * 2.39996 + rng.uniform(-.3, .3)
        cx, cz = w / 2 * .74 * t * math.cos(a), d / 2 * .74 * t * math.sin(a)
        ht = h * (1 - .78 * t ** 1.4) * rng.uniform(.72, 1.0) * (1 - .22 * cz / (d / 2)); ht = max(ht, h * .12)
        rw, rd = w * rng.uniform(.15, .25) * (1.15 - .3 * t), d * rng.uniform(.17, .27) * (1.15 - .3 * t)
        n = rng.choice([5, 6, 6, 7]); a0 = rng.uniform(0, 6.28); lean = (rng.uniform(-.10, .10), rng.uniform(-.04, .12))
        angs = [a0 + (k + rng.uniform(-.28, .28)) * 2 * math.pi / n for k in range(n)]; rad = [rng.uniform(.82, 1.12) for _ in angs]
        tilt = (rng.uniform(-.16, .16), rng.uniform(-.05, .22)); mid = rng.uniform(.45, .75)
        def ring(f, s):
            out = []
            for ag, r in zip(angs, rad):
                x, z = rw * r * s * math.cos(ag), rd * r * s * math.sin(ag)
                y = -.6 + (ht + .6) * f + (tilt[0] * x + tilt[1] * z if f > .9 else 0)
                out.append(bm.verts.new(hb.v_eng(cx + x + lean[0] * ht * f, y, cz + z - lean[1] * ht * f)))
            return out
        rs = [ring(0, 1.16), ring(mid, rng.uniform(1.0, 1.10)), ring(mid + .02, rng.uniform(.90, .98)), ring(1.0, rng.uniform(.80, .92))]
        fs = []
        for p, q in zip(rs, rs[1:]):
            for k in range(n): fs.append(bm.faces.new([p[k], p[(k + 1) % n], q[(k + 1) % n], q[k]]))
        top = bm.faces.new(rs[-1]); r = bmesh.ops.inset_region(bm, faces=[top], thickness=min(rw, rd) * .16, depth=.03); top.material_index = 1
        c = Vector((cx, -cz, ht * .4))
        for f in fs + list(r["faces"]) + [top]:
            f.normal_update(); o = f.calc_center_median() - c
            if f.normal.dot(o) < 0: f.normal_flip()
    uv = hb.ensure_uv(bm); reuv(bm, uv); hb.box_uv([f for f in bm.faces if f.material_index == 0], uv, ROCK_PX); me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in (ROCK, GRASS): me.materials.append(m)
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o


cliff("WK_Cliff_A", 6.4, 4.6, 4.4, 11, 17); cliff("WK_Cliff_B", 8, 5, 7.0, 23, 22); cliff("WK_Cliff_C", 4.4, 3.6, 2.6, 35, 12); cliff("WK_Boulder_A", 2.4, 1.9, 1.15, 47, 6); cliff("WK_Boulder_B", 1.5, 1.3, .7, 59, 4)
for o in bpy.context.scene.objects: print("[PART]", o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])
hb.export_glb(R + "/assets_build/exports/wd_kit.glb")
hb.export_glb(R + "/demos/godot-cuihu/assets/models/wd_kit.glb")
