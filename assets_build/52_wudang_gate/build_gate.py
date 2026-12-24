"""武当山门：冲天柱石牌坊、院墙段、歇脚草亭。blender --background --factory-startup --python build_gate.py
引擎坐标，Y 上、+Z 朝镜头，原点在地面中心。尺寸对应 51_wudang_mountain/layout。"""
import math, os, random, sys
H = os.path.dirname(os.path.abspath(__file__)); R = os.path.abspath(H + "/../..")
sys.path.insert(0, R + "/tools/hd2d/blender")
import bmesh, bpy
import hd2d_blender as hb
from mathutils import Vector
KT, WT, TP = H + "/../51_wudang_mountain/textures", H + "/../13_wudang/textures", 128
AT, SIZE = R + "/demos/godot-cuihu/assets/textures", {"wall": 256}  # AT：#72 的正式贴图
hb.reset_scene()
M = {n: hb.pixel_pbr_material(m, d, p, roughness=.88) for n, m, d, p in (
    ("stone", "wk_stone", KT, "wk_stone"), ("tile", "wt_roof_tile", AT, "wd2_roof_tile"), ("wall", "wt_plaster", AT, "wd2_plaster"),
    ("wood", "wd_timber_wood", WT, "wd_timber"), ("brick", "wd_bluestone", WT, "wd_bluestone"), ("thatch", "wg_thatch", H + "/textures", "wg_thatch"))}


def block(bm, x0, x1, y0, y1, z0, z1, bev=.02, mi=0):
    uv = hb.ensure_uv(bm); fs = hb.add_box_eng(bm, x0, x1, y0, y1, z0, z1, mi, uv, TP)
    if bev: bmesh.ops.bevel(bm, geom=list({e for f in fs for e in f.edges}), offset=bev, segments=1, affect="EDGES", profile=.5)


def poly(bm, pts, z0, z1, mi=0):
    """xy 轮廓挤出成板（用于雀替、云板、抱鼓石）。"""
    fr = [bm.verts.new(hb.v_eng(x, y, z1)) for x, y in pts]; bk = [bm.verts.new(hb.v_eng(x, y, z0)) for x, y in pts]; n = len(pts)
    fs = [bm.faces.new(fr), bm.faces.new(bk[::-1])] + [bm.faces.new([fr[i], bk[i], bk[(i + 1) % n], fr[(i + 1) % n]]) for i in range(n)]
    for f in fs: f.material_index = mi
    bmesh.ops.triangulate(bm, faces=fs[:2])


def finish(bm, name, mats):
    bm.normal_update(); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); uv = hb.ensure_uv(bm)
    for i, n in enumerate(mats): hb.box_uv([f for f in bm.faces if f.material_index == i], uv, SIZE.get(n, TP))
    return hb.bmesh_to_object(bm, name, [M[m] for m in mats])


def arc(cx, cy, r, a0, a1, n): return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


# ---------------------------------------------------------------- 牌坊：四柱三间，中间净高 4.2，两侧 3.3
bm = bmesh.new(); uv = hb.ensure_uv(bm)
XI, XO = 2.48, 4.6
for x, top in ((-XO, 4.95), (-XI, 6.0), (XI, 6.0), (XO, 4.95)):
    block(bm, x - .42, x + .42, -.3, .32, -.62, .62, .03); block(bm, x - .34, x + .34, .32, .52, -.5, .5, .04)
    block(bm, x - .24, x + .24, .5, top, -.24, .24, .035)
    for y in (top - .62, top - .10): block(bm, x - .30, x + .30, y, y + .11, -.30, .30, .02)     # 柱身箍
    block(bm, x - .27, x + .27, top - .46, top - .14, -.27, .27, .05)
    hb.add_lathe_eng(bm, [(.24, top), (.30, top + .07), (.20, top + .14), (.25, top + .24), (.27, top + .36), (.20, top + .48), (.08, top + .58), (.015, top + .64)], 10, x, 0, 0, uv, TP)
    for s in (-1, 1):   # 抱鼓石：前后各一面，鼓面朝左右
        c = bm.verts; n0 = len(c); r = .30; cy = .86; cz = s * .56
        ring = [(cz + r * math.cos(t), cy + r * math.sin(t)) for t in [i * 2 * math.pi / 14 for i in range(14)]]
        for x0, x1, k in ((x - .13, x + .13, 1.0), (x - .165, x + .165, .62)):
            A = [bm.verts.new(hb.v_eng(x0, cy + (b - cy) * k, cz + (a - cz) * k)) for a, b in ring]; B = [bm.verts.new(hb.v_eng(x1, cy + (b - cy) * k, cz + (a - cz) * k)) for a, b in ring]
            bm.faces.new(A[::-1]); bm.faces.new(B)
            for i in range(14): bm.faces.new([A[i], A[(i + 1) % 14], B[(i + 1) % 14], B[i]])
        block(bm, x - .15, x + .15, .46, .64, cz - .30, cz + .30, .03)
# 中间：下枋、匾板、上枋、脊饰
block(bm, -XI + .2, XI - .2, 4.20, 4.42, -.19, .19, .03); block(bm, -XI + .2, XI - .2, 4.42, 5.36, -.10, .10, .015)
block(bm, -XI + .2, XI - .2, 5.36, 5.60, -.21, .21, .03); block(bm, -XI + .05, XI - .05, 5.60, 5.70, -.29, .29, .02)
for s in (-1, 1): block(bm, s * 1.86 - .30, s * 1.86 + .30, 4.52, 5.26, -.135, .135, .035); block(bm, s * 1.86 - .18, s * 1.86 + .18, 4.66, 5.12, -.165, .165, .03)
poly(bm, [(-1.25, 5.70), (-1.15, 5.88), (-.85, 5.86), (-.72, 6.04), (-.42, 6.02), (-.28, 6.24), (0, 6.42), (.28, 6.24), (.42, 6.02), (.72, 6.04), (.85, 5.86), (1.15, 5.88), (1.25, 5.70)], -.09, .09)
hb.add_lathe_eng(bm, [(.05, 6.34), (.13, 6.42), (.15, 6.52), (.10, 6.62), (.02, 6.72)], 10, 0, 0, 0, uv, TP)
# 两侧间
for s in (-1, 1):
    a, b = sorted((s * (XI + .2), s * (XO - .2)))
    block(bm, a, b, 3.30, 3.50, -.17, .17, .03); block(bm, a, b, 3.50, 4.06, -.09, .09, .015); block(bm, a, b, 4.06, 4.26, -.19, .19, .03); block(bm, a - .05, b + .05, 4.26, 4.34, -.25, .25, .02)
    c = (a + b) / 2; block(bm, c - .55, c + .55, 3.60, 3.96, -.125, .125, .03)
    poly(bm, [(c - .7, 4.34), (c - .6, 4.48), (c - .3, 4.46), (c, 4.66), (c + .3, 4.46), (c + .6, 4.48), (c + .7, 4.34)], -.07, .07)
# 雀替
def queti(x, y, d, w, h): poly(bm, [(x, y), (x + d * w, y), (x + d * w * .92, y - h * .16), (x + d * w * .66, y - h * .20), (x + d * w * .56, y - h * .42), (x + d * w * .32, y - h * .50), (x + d * w * .22, y - h * .80), (x, y - h)], -.075, .075)
queti(-XI + .24, 4.20, 1, .82, .62); queti(XI - .24, 4.20, -1, .82, .62)
for s in (-1, 1): queti(s * (XI + .24), 3.30, s, .5, .42); queti(s * (XO - .24), 3.30, -s, .5, .42)
# 云板：四根柱子外侧上部斜出一朵卷云
def cloud(x, y, d, k): poly(bm, [(x, y - .22 * k), (x + d * .30 * k, y - .20 * k), (x + d * .46 * k, y - .06 * k), (x + d * .78 * k, y + .02 * k), (x + d * .98 * k, y + .22 * k), (x + d * .92 * k, y + .40 * k), (x + d * .74 * k, y + .40 * k), (x + d * .70 * k, y + .24 * k), (x + d * .52 * k, y + .28 * k), (x + d * .36 * k, y + .16 * k), (x, y + .20 * k)], -.07, .07)
for s in (-1, 1): cloud(s * (XI + .24), 5.25, s, .85); cloud(s * (XO + .24), 4.20, s, .80)
finish(bm, "WG_Paifang", ["stone"])

# ---------------------------------------------------------------- 院墙：每段 3.0 米，石脚、白灰墙、筒瓦压顶
bm = bmesh.new(); uv = hb.ensure_uv(bm); rng = random.Random(3); L = 1.5
x = -L
while x < L - .01:
    w = min(rng.uniform(.5, .85), L - x); w = L - x if L - x - w < .3 else w
    for y0, y1 in ((-.3, .36), (.36, .64)): block(bm, x + .006, x + w - .006, y0, y1, -.34, .34 + rng.uniform(-.015, .02), .025)
    x += w
hb.add_box_eng(bm, -L, L, .64, 2.40, -.26, .26, 1, uv, TP); block(bm, -L, L, 2.36, 2.48, -.34, .34, .0)
def slope(s):  # 一面瓦坡
    zs, ys = (s * .62, s * .10), (2.44, 2.80)
    vs = [bm.verts.new(hb.v_eng(*p)) for p in ((-L, ys[0], zs[0]), (L, ys[0], zs[0]), (L, ys[1], zs[1]), (-L, ys[1], zs[1]))]
    bm.faces.new(vs).material_index = 2
    lo = [bm.verts.new(hb.v_eng(*p)) for p in ((-L, ys[0] - .07, zs[0]), (L, ys[0] - .07, zs[0]), (L, ys[0] - .07, 0), (-L, ys[0] - .07, 0))]
    bm.faces.new(lo).material_index = 2; bm.faces.new([vs[0], vs[1], lo[1], lo[0]]).material_index = 2
    n = 11
    for i in range(n):  # 筒瓦垄和瓦当
        cx = -L + (i + .5) * 2 * L / n; r = .062; pr = []
        for t in range(5): a = math.pi * t / 4; pr.append((cx + r * math.cos(a), r * math.sin(a)))
        A = [bm.verts.new(hb.v_eng(px, ys[0] + py - .01, zs[0] + s * .03)) for px, py in pr]; B = [bm.verts.new(hb.v_eng(px, ys[1] + py - .01, zs[1])) for px, py in pr]
        for t in range(4): bm.faces.new([A[t], A[t + 1], B[t + 1], B[t]]).material_index = 2
        bm.faces.new(A).material_index = 2
slope(1); slope(-1)
fs = hb.add_box_eng(bm, -L, L, 2.74, 2.92, -.13, .13, 2, uv, TP); block(bm, -L, L, 2.92, 2.98, -.09, .09, .0, 2)
finish(bm, "WG_Wall", ["stone", "wall", "tile"])

# ---------------------------------------------------------------- 草亭：四柱、坐凳、茅草四坡顶
bm = bmesh.new(); uv = hb.ensure_uv(bm); W, D = 1.25, .95
for sx in (-1, 1):
    for sz in (-1, 1):
        block(bm, sx * W - .16, sx * W + .16, -.2, .14, sz * D - .16, sz * D + .16, .03, 2)
        hb.add_lathe_eng(bm, [(.085, .12), (.075, 2.05)], 8, sx * W, sz * D, 0, uv, TP)
for z in (-D, D): block(bm, -W - .28, W + .28, 1.90, 2.02, z - .06, z + .06, .015)
for x in (-W, W): block(bm, x - .06, x + .06, 1.98, 2.10, -D - .28, D + .28, .015)
for x0, x1, z0, z1 in ((-W, W, -D - .14, -D + .16), (-W - .14, -W + .16, -D, D)): block(bm, x0, x1, .40, .47, z0, z1, .01)
for x in (-.5, .5): block(bm, x - .05, x + .05, 0, .40, -D - .06, -D + .06, 0)
rng = random.Random(8)
def ring(hw, hd, y, j):
    out = []
    for (ax, az), (bx, bz) in zip(((-1, 1), (1, 1), (1, -1), (-1, -1)), ((1, 1), (1, -1), (-1, -1), (-1, 1))):
        for i in range(6): t = i / 6; out.append(bm.verts.new(hb.v_eng((ax + (bx - ax) * t) * hw + rng.uniform(-j, j), y + rng.uniform(-j, j), (az + (bz - az) * t) * hd + rng.uniform(-j, j))))
    return out
y = 1.98; hw, hd = W + .62, D + .62
for k in range(4):   # 一层层茅草，下缘参差
    a = ring(hw, hd, y - .10, .045); b = ring(hw - .02, hd - .02, y + .06, .02); c = ring(hw * .70, hd * .66, y + .42, .02); u = ring(hw * .9, hd * .9, y - .02, .0)
    for p, q in ((u, a), (a, b), (b, c)):
        for i in range(24): bm.faces.new([p[i], p[(i + 1) % 24], q[(i + 1) % 24], q[i]]).material_index = 1
    if k == 3: bm.faces.new(c).material_index = 1
    y += .30; hw *= .74; hd *= .70
hb.add_lathe_eng(bm, [(.16, y + .02), (.20, y + .14), (.10, y + .30), (.02, y + .40)], 8, 0, 0, 1, uv, TP)
finish(bm, "WG_Shelter", ["wood", "thatch", "stone"])
# ---------------------------------------------------------------- 石灯：灯室四面开口，灯芯由引擎按昼夜点亮
bm = bmesh.new(); uv = hb.ensure_uv(bm)
block(bm, -.30, .30, -.15, .14, -.30, .30, .03); block(bm, -.22, .22, .14, .26, -.22, .22, .04)
hb.add_lathe_eng(bm, [(.13, .24), (.10, .55), (.13, .88)], 8, 0, 0, 0, uv, TP); block(bm, -.24, .24, .86, .98, -.24, .24, .035)
for sx in (-1, 1):
    for sz in (-1, 1): block(bm, sx * .17 - .035, sx * .17 + .035, .97, 1.29, sz * .17 - .035, sz * .17 + .035, .0)
block(bm, -.22, .22, 1.28, 1.34, -.22, .22, .01)
lo = [bm.verts.new(hb.v_eng(x, 1.33, z)) for x, z in ((-.36, .36), (.36, .36), (.36, -.36), (-.36, -.36))]; md = [bm.verts.new(hb.v_eng(x, 1.44, z)) for x, z in ((-.24, .24), (.24, .24), (.24, -.24), (-.24, -.24))]; hi = [bm.verts.new(hb.v_eng(x, 1.60, z)) for x, z in ((-.07, .07), (.07, .07), (.07, -.07), (-.07, -.07))]
bm.faces.new(lo[::-1]); bm.faces.new(hi)
for a, b in ((lo, md), (md, hi)):
    for i in range(4): bm.faces.new([a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]])
hb.add_lathe_eng(bm, [(.05, 1.59), (.08, 1.66), (.05, 1.73), (.01, 1.78)], 8, 0, 0, 0, uv, TP)
finish(bm, "WG_Lamp", ["stone"])

for o in bpy.context.scene.objects: print("[PART]", o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])
for p in ("/assets_build/exports/wd_gate.glb", "/demos/godot-cuihu/assets/models/wd_gate.glb"): hb.export_glb(R + p)
