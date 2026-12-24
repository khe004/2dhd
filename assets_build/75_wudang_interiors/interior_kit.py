"""室内公用建模函数：房壳、灯架、软垫体块。丹房（#74）、大殿（#75）、弟子房（#76）共用。
房间原点在地面中心，南面敞开给镜头，只留门槛。"""
import math, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../53_wudang_taiji"))
import mathutils
import taiji_kit
from taiji_kit import *
C = os.path.dirname(os.path.abspath(__file__)) + "/textures"
for n in ("red", "blue"):      # 布料加进材质表，done() 会按名字取用
    k = "cloth_" + n; SRC[k] = (C, "wi_cloth_" + n, 64); MN[k] = "wi_cloth_" + n; IDX[k] = len(NAMES); NAMES.append(k); M[k] = hb.pixel_pbr_material(MN[k], C, "wi_cloth_" + n, roughness=.92)


def shell(name, W, zn, zs, ht, cols, wins, door, side_posts, r=.20):
    """cols 北墙柱子的 x；wins 开窗的 (左, 右) 区间；door 门洞半宽；side_posts 山墙立柱的 z。"""
    m = Mesh(); beam = ht - .95; x = -W
    for a, b in list(wins) + [(W, W)]:
        if a > x: m.box(x, a, 0, ht, zn - .24, zn, "wall"); m.box(x, a, 0, .62, zn - .02, zn + .07, "stone", .02)
        x = b
        if a == b: break
        n = round((b - a) / 1.3); w = (b - a) / n; rows = max(1, int((beam - .5 - .96) // 1.54)); top = .96 + rows * 1.54
        m.box(a, b, top, ht, zn - .24, zn, "wall"); m.box(a, b, 0, .96, zn - .24, zn + .05, "stone", .02)
        for j in range(rows):
            for k in range(n): m.panel(a + k * w, a + (k + 1) * w, .96 + j * 1.54, 2.36 + j * 1.54, zn - .06, "window")
            m.box(a, b, 2.36 + j * 1.54, 2.50 + j * 1.54, zn - .12, zn + .04, "red")
    for c in cols: column(m, c, zn + .16, 0, ht, r)
    m.box(-W, W, beam, beam + .43, zn + .02, zn + .30, "paint", .02); m.box(-W, W, beam + .43, beam + .59, zn, zn + .36, "red", .02); brackets(m, -W + .6, W - .6, zn + .16, beam + .59, round(W * 1.3))
    for s in (-1, 1):
        a, b = sorted((s * W, s * (W + .24))); m.box(a, b, 0, ht, zn - .24, zs, "wall"); a, b = sorted((s * (W - .07), s * W)); m.box(a, b, 0, .62, zn, zs, "stone", .02)
        for z in side_posts: m.box(s * (W - .14) - .14, s * (W - .14) + .14, 0, ht, z - .14, z + .14, "red")
        a, b = sorted((s * (W - .28), s * W)); m.box(a, b, beam, beam + .40, zn, zs, "paint", .02); m.box(a, b, beam * .56, beam * .56 + .15, zn, zs, "red")
    for a, b in ((-W - .24, -door), (door, W + .24)): m.box(a, b, -.3, .34, zs, zs + .30, "stone", .03)
    m.box(-door, door, -.3, .02, zs, zs + .9, "stone", .02); m.done(name)


def blob(m, x, y, z, rx, ry, rz, mat, seg=14, ring=9):
    q = mathutils.Matrix.LocRotScale(hb.v_eng(x, y, z), None, mathutils.Vector([abs(c) for c in hb.v_eng(rx, ry, rz)]))
    vs = bmesh.ops.create_uvsphere(m.bm, u_segments=seg, v_segments=ring, radius=1, matrix=q)["verts"]
    for f in {f for v in vs for f in v.link_faces}: f.material_index = IDX[mat]


def lamp_stand(name):
    m = Mesh(); m.lathe([(.26, 0), (.24, .06), (.06, .12), (.05, 1.50), (.16, 1.58), (.18, 1.62), (.01, 1.62)], 10, 0, 0, "bronze"); m.box(-.17, .17, 2.02, 2.08, -.17, .17, "red", .02)
    for sx in (-1, 1):
        for sz in (-1, 1): m.box(sx * .14 - .015, sx * .14 + .015, 1.62, 2.02, sz * .14 - .015, sz * .14 + .015, "red")
    m.done(name)


def export(stem):
    for o in bpy.context.scene.objects: print("[PART]", o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])
    for p in ("/assets_build/exports/", "/demos/godot-cuihu/assets/models/"): hb.export_glb(R + p + stem + ".glb")
