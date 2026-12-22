"""太极广场和玉虚宫：重檐大殿、弟子房、月洞门、院墙、香炉、丹炉、兵器架、木桩。
blender --background --factory-startup --python build_taiji.py
引擎坐标，Y 上、+Z 朝镜头，原点在地面中心。尺寸对应 51_wudang_mountain/layout 的 MAIN。"""
import math, os, random, sys
H = os.path.dirname(os.path.abspath(__file__)); R = os.path.abspath(H + "/../..")
sys.path.insert(0, R + "/tools/hd2d/blender")
import bmesh, bpy
import hd2d_blender as hb
KT, WT, T = H + "/../51_wudang_mountain/textures", H + "/../13_wudang/textures", H + "/textures"
hb.reset_scene()
SRC = {"stone": (KT, "wk_stone", 128), "tile": (WT, "wd_roof_tile", 128), "wall": (WT, "wd_plaster", 128), "wood": (WT, "wd_timber", 128), "bronze": (WT, "wd_bronze_metal", 128),
       "red": (T, "wt_lacquer", 64), "paint": (T, "wt_paint", 64), "door": (T, "wt_door", 64), "window": (T, "wt_window", 64)}
NAMES = list(SRC); IDX = {n: i for i, n in enumerate(NAMES)}
M = {n: hb.pixel_pbr_material("wt_" + n if n not in ("stone",) else "wk_stone", d, p, roughness=.55 if n == "bronze" else .86) for n, (d, p, _) in SRC.items()}
KEEP = "KEEP"


class Mesh:
    def __init__(s): s.bm = bmesh.new(); s.uv = hb.ensure_uv(s.bm); s.keep = s.bm.faces.layers.int.new(KEEP)

    def v(s, x, y, z): return s.bm.verts.new(hb.v_eng(x, y, z))

    def face(s, pts, mat):
        f = s.bm.faces.new([s.v(*p) for p in pts]); f.material_index = IDX[mat]; return f

    def box(s, x0, x1, y0, y1, z0, z1, mat, bev=.0):
        fs = hb.add_box_eng(s.bm, x0, x1, y0, y1, z0, z1, IDX[mat], s.uv, 64)
        if bev: bmesh.ops.bevel(s.bm, geom=list({e for f in fs for e in f.edges}), offset=bev, segments=1, affect="EDGES", profile=.5)

    def lathe(s, prof, n, x, z, mat): hb.add_lathe_eng(s.bm, prof, n, x, z, IDX[mat], s.uv, 64)

    def panel(s, x0, x1, y0, y1, z, mat, v0=0., v1=1.):
        """正面贴一整扇门窗，UV 铺满。"""
        f = s.face([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], mat); f[s.keep] = 1
        for l, q in zip(f.loops, ((0, v0), (1, v0), (1, v1), (0, v1))): l[s.uv].uv = q

    def poly(s, pts, z0, z1, mat, plane="xy", at=0.):
        """轮廓挤出成板；plane="zy" 时轮廓在 zy 面，z0/z1 当 x。"""
        g = (lambda a, b, t: (a, b, t)) if plane == "xy" else (lambda a, b, t: (t, b, a))
        fr = [s.v(*g(a, b, z1)) for a, b in pts]; bk = [s.v(*g(a, b, z0)) for a, b in pts]; n = len(pts)
        caps = [s.bm.faces.new(fr), s.bm.faces.new(bk[::-1])]
        fs = caps + [s.bm.faces.new([fr[i], bk[i], bk[(i + 1) % n], fr[(i + 1) % n]]) for i in range(n)]
        for f in fs: f.material_index = IDX[mat]
        bmesh.ops.triangulate(s.bm, faces=caps)

    def sweep(s, path, w, h, mat):
        """沿折线放一条脊：宽 w、高 h，底边在线上。"""
        rings = []
        for i, p in enumerate(path):
            a, b = path[max(0, i - 1)], path[min(len(path) - 1, i + 1)]; dx, dz = b[0] - a[0], b[2] - a[2]; L = math.hypot(dx, dz) or 1; nx, nz = -dz / L * w / 2, dx / L * w / 2
            rings.append([s.v(p[0] - nx, p[1] - .06, p[2] - nz), s.v(p[0] + nx, p[1] - .06, p[2] + nz), s.v(p[0] + nx * .7, p[1] + h, p[2] + nz * .7), s.v(p[0] - nx * .7, p[1] + h, p[2] - nz * .7)])
        for a, b in zip(rings, rings[1:]):
            for i in range(4): s.bm.faces.new([a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]]).material_index = IDX[mat]
        for r in (rings[0], rings[-1]): s.bm.faces.new(r).material_index = IDX[mat]

    def done(s, name):
        bm = s.bm; bm.normal_update()
        for i, n in enumerate(NAMES): hb.box_uv([f for f in bm.faces if f.material_index == i and not f[s.keep]], s.uv, SRC[n][2])
        used = sorted({f.material_index for f in bm.faces}); re = {o: k for k, o in enumerate(used)}
        for f in bm.faces: f.material_index = re[f.material_index]
        return hb.bmesh_to_object(bm, name, [M[NAMES[i]] for i in used])


def roof(m, ex, ez, ix, iz, y0, y1, flare, cx=0., cz=0., pitch=.29, back=True):
    """四面坡：檐口半宽 ex、ez，上口半宽 ix、iz；角上起翘。返回四条角脊折线。"""
    NV = 6
    def surf(side, a, v):   # side 0 南 1 北 2 东 3 西；a 沿檐口的坐标
        e_al, e_out, i_al, i_out = (ex, ez, ix, iz) if side < 2 else (ez, ex, iz, ix)
        w = e_al + (i_al - e_al) * v; out = e_out + (i_out - e_out) * v
        k = max(0., 1 - (w - abs(a)) / 2.6) ** 2 * (1 - v) ** 2
        y = y0 + (y1 - y0) * (.62 * v + .38 * v * v) + flare * k; out += .22 * k
        s = 1 if side in (0, 2) else -1
        return (cx + a, y, cz + s * out) if side < 2 else (cx + s * out, y, cz + a)
    for side in range(4):
        e_al, i_al = (ex, ix) if side < 2 else (ez, iz)
        NU = max(8, int(e_al * 2 / .8)); grid = []
        for k in range(NV + 1):
            v = k / NV; w = e_al + (i_al - e_al) * v; grid.append([surf(side, w * (2 * u / NU - 1), v) for u in range(NU + 1)])
        for k in range(NV):
            for u in range(NU):
                a, b, c, d = grid[k][u], grid[k][u + 1], grid[k + 1][u + 1], grid[k + 1][u]
                m.face([a, b, c, d], "tile")
        lip = [(p[0], p[1] - .10, p[2]) for p in grid[0]]
        inn = [(cx + (p[0] - cx) * (1 - 1.5 / ex), y0 + .16, cz + (p[2] - cz) * (1 - 1.5 / ez)) for p in grid[0]]
        for u in range(NU):
            m.face([grid[0][u], grid[0][u + 1], lip[u + 1], lip[u]], "tile"); m.face([lip[u], lip[u + 1], inn[u + 1], inn[u]], "red")
        if side == 1 and not back: continue
        n = int(e_al * 2 / pitch)   # 筒瓦垄
        for i in range(n):
            a = -e_al + (i + .5) * 2 * e_al / n; vmax = 1. if abs(a) <= i_al else (e_al - abs(a)) / (e_al - i_al)
            if vmax < .06: continue
            pr = []
            for k in range(NV + 1):
                p = surf(side, a, vmax * k / NV); off = [(-.07, -.01), (-.045, .055), (.045, .055), (.07, -.01)]
                pr.append([m.v(p[0] + (o if side < 2 else 0), p[1] + h, p[2] + (0 if side < 2 else o)) for o, h in off])
            for a_, b_ in zip(pr, pr[1:]):
                for t in range(3): m.bm.faces.new([a_[t], a_[t + 1], b_[t + 1], b_[t]]).material_index = IDX["tile"]
            m.bm.faces.new(pr[0]).material_index = IDX["tile"]
        nr = int(e_al * 2 / .42)    # 檐下椽头
        for i in range(nr):
            a = -e_al + (i + .5) * 2 * e_al / nr; p = surf(side, a, 0.)
            if side < 2: s = 1 if side == 0 else -1; m.box(p[0] - .05, p[0] + .05, p[1] - .22, p[1] - .11, p[2] - s * .75, p[2] - s * .06, "red")
            else: s = 1 if side == 2 else -1; m.box(p[0] - s * .75, p[0] - s * .06, p[1] - .22, p[1] - .11, p[2] - .05, p[2] + .05, "red")
    out = []
    for sx in (-1, 1):
        for sz in (-1, 1):
            path = [surf(0 if sz > 0 else 1, sx * (ex + (ix - ex) * v), v) for v in [i / 6 for i in range(7)]]
            m.sweep(path, .26, .20, "tile"); e = path[0]; m.lathe([(.05, e[1] + .16), (.11, e[1] + .24), (.08, e[1] + .36), (.10, e[1] + .44), (.01, e[1] + .56)], 6, e[0] - sx * .12, e[2] - sz * .12, "tile"); out.append(path)
    return out


def gable(m, hx, hz, y0, y1, cx=0., cz=0., pitch=.29, ridge=.46):
    """歇山的上半段：前后两坡、山花、正脊、垂脊、鸱吻。"""
    NV = 5; f = lambda v: y0 + (y1 - y0) * (.72 * v + .28 * v * v)
    for s in (1, -1):
        for k in range(NV):
            a, b = k / NV, (k + 1) / NV
            m.face([(cx - hx, f(a), cz + s * hz * (1 - a)), (cx + hx, f(a), cz + s * hz * (1 - a)), (cx + hx, f(b), cz + s * hz * (1 - b)), (cx - hx, f(b), cz + s * hz * (1 - b))], "tile")
        n = int(2 * hx / pitch)
        for i in range(n if s > 0 else 0):
            x = cx - hx + (i + .5) * 2 * hx / n; pr = [[m.v(x + o, f(k / NV) + h, cz + s * hz * (1 - k / NV)) for o, h in ((-.07, -.01), (-.045, .055), (.045, .055), (.07, -.01))] for k in range(NV + 1)]
            for a_, b_ in zip(pr, pr[1:]):
                for t in range(3): m.bm.faces.new([a_[t], a_[t + 1], b_[t + 1], b_[t]]).material_index = IDX["tile"]
        for sx in (-1, 1): m.sweep([(cx + sx * (hx - .12), f(k / NV), cz + s * hz * (1 - k / NV)) for k in range(NV + 1)], .24, .20, "tile")
    for sx in (-1, 1):
        m.poly([(cz + hz * (1 - k / NV), f(k / NV) - .04) for k in range(NV + 1)] + [(cz - hz * (1 - k / NV), f(k / NV) - .04) for k in range(NV, -1, -1)][1:], cx + sx * (hx - .42), cx + sx * (hx - .34), "red", "zy")
    m.box(cx - hx, cx + hx, y1 - .10, y1 + ridge * .7, cz - .15, cz + .15, "tile", .02); m.box(cx - hx, cx + hx, y1 + ridge * .7, y1 + ridge * .92, cz - .20, cz + .20, "tile", .03)
    for sx in (-1, 1):
        q = [(0, 0), (.62, 0), (.66, .40), (.50, .62), (.58, .90), (.40, 1.18), (.12, 1.20), (.02, 1.02), (.20, .98), (.26, .82), (.08, .62)]; k = ridge / .46
        m.poly([(cx + sx * (hx - .5 + a * k), y1 - .05 + b * k) for a, b in q], cz - .14, cz + .14, "tile")


def brackets(m, x0, x1, z, y, n, s=1):
    """一排斗栱：三层木块往外挑。"""
    for i in range(n):
        x = x0 + (x1 - x0) * i / (n - 1)
        m.box(x - .11, x + .11, y, y + .13, z - .06, z + s * .16, "red"); m.box(x - .24, x + .24, y + .13, y + .24, z - .04, z + s * .24, "paint"); m.box(x - .09, x + .09, y + .13, y + .24, z, z + s * .42, "red")
        m.box(x - .34, x + .34, y + .24, y + .36, z + s * .16, z + s * .32, "paint"); m.box(x - .10, x + .10, y + .24, y + .36, z, z + s * .62, "red")


def bays(m, xs, z, y, door_bays, r=.19):
    """两柱之间的隔扇：门扇 2.24 高，上面一排横窗。"""
    for i, (a, b) in enumerate(zip(xs, xs[1:])):
        a, b = a + r * .8, b - r * .8; n = max(1, round((b - a) / 1.0)); w = (b - a) / n; d = i in door_bays
        if d: m.box(a, b, y, y + .12, z - .10, z + .10, "red")
        else: m.box(a, b, y, y + .80, z - .14, z + .12, "stone", .02)
        y0 = y + (.12 if d else .80); y1 = y + 2.36
        for k in range(n):
            u0, u1 = a + k * w, a + (k + 1) * w
            if d: m.panel(u0, u1, y0, y1, z, "door")
            else: m.panel(u0, u1, y0, y1, z, "window", 1 - (y1 - y0) / 2.24, 1.)
            m.panel(u0, u1, y1 + .12, y1 + .80, z, "window", 1 - .68 / 2.24, 1.)
            if k: m.box(u0 - .035, u0 + .035, y0, y1 + .80, z - .02, z + .05, "red")
        m.box(a, b, y1, y1 + .12, z - .06, z + .08, "red")


def column(m, x, z, y0, y1, r=.19):
    m.lathe([(r + .16, y0), (r + .17, y0 + .08), (r + .05, y0 + .20)], 10, x, z, "stone"); m.lathe([(r, y0 + .18), (r, y0 + 1.6), (r * .9, y1)], 10, x, z, "red")


# ================================================================ 玉虚宫：面宽 18、进深 6.8，七间，前廊，重檐歇山
m = Mesh(); xs = [-8.8, -6.9, -4.4, -1.7, 1.7, 4.4, 6.9, 8.8]; ZF, ZW, ZB, HW = 3.2, 1.7, -3.2, 3.55
for x in xs: column(m, x, ZF, 0, HW); m.box(x - .15, x + .15, 0, HW, ZW - .15, ZW + .15, "red")
bays(m, xs, ZW, 0, (2, 3, 4))
for s in (-1, 1): m.box(s * 8.68, s * 8.92, 0, HW, ZB, ZW, "wall"); m.box(s * 8.62, s * 8.98, 0, .8, ZB, ZW, "stone", .02); m.box(s * 8.7, s * 8.9, 3.0, 3.35, ZW, ZF, "red")
m.box(-8.9, 8.9, 0, HW, ZB - .12, ZB + .12, "wall"); m.box(-8.8, 8.8, 3.28, HW, ZW - .1, ZW + .1, "red")
m.box(-9.0, 9.0, 3.08, 3.52, ZF - .13, ZF + .13, "paint", .02); m.box(-9.1, 9.1, 3.52, 3.66, ZF - .20, ZF + .20, "red", .02)
m.box(-8.9, 8.9, 3.45, 3.58, ZB, ZF, "red")     # 廊顶
for x in xs[1:-1]:                                # 雀替
    for s in (-1, 1): m.poly([(x + s * .15, 3.08), (x + s * .75, 3.08), (x + s * .62, 2.94), (x + s * .36, 2.90), (x + s * .15, 2.62)], ZF - .05, ZF + .05, "paint")
brackets(m, -8.8, 8.8, ZF, 3.66, 17); m.box(-9.0, 9.0, 3.66, 4.25, ZF - .10, ZF - .02, "wall")
roof(m, 10.5, 4.9, 7.6, 2.35, 4.10, 5.35, .62)
m.box(-7.7, 7.7, 5.1, 6.62, -2.4, 2.4, "wall"); m.box(-7.8, 7.8, 5.30, 5.52, -2.52, 2.52, "tile", .04)
for x in (-7.5, -5.4, -3.3, -1.15, 1.15, 3.3, 5.4, 7.5): m.box(x - .13, x + .13, 5.4, 6.4, 2.38, 2.52, "red")
m.box(-7.75, 7.75, 6.12, 6.48, 2.38, 2.58, "paint", .02); brackets(m, -7.5, 7.5, 2.46, 6.48, 15)
roof(m, 9.3, 4.1, 6.9, 2.1, 6.98, 7.95, .66); gable(m, 7.0, 2.2, 7.9, 9.75, ridge=.56)
m.done("WT_Hall")

# ================================================================ 台基：须弥座，21 × 9.4，高 0.5
m = Mesh()
m.box(-10.5, 10.5, -.3, .12, -4.7, 4.7, "stone", .03); m.box(-10.38, 10.38, .12, .34, -4.58, 4.58, "stone"); m.box(-10.52, 10.52, .34, .50, -4.72, 4.72, "stone", .04)
for i in range(30): x = -10.1 + i * 20.2 / 29; (abs(x) > 2.7) and m.box(x - .05, x + .05, .12, .34, 4.56, 4.64, "stone")
m.done("WT_Base")

# ================================================================ 弟子房：面宽 6.3，单檐歇山，前廊
m = Mesh(); xs = [-2.9, -1.0, 1.0, 2.9]
for x in xs: column(m, x, 1.75, .25, 2.95, .13); m.box(x - .11, x + .11, .25, 2.95, .75, .97, "red")
bays(m, xs, .86, .25, (1,), .13); m.box(-3.05, 3.05, 2.70, 2.95, .72, 1.0, "wood")
m.box(-3.3, 3.3, -.3, .25, -2.1, 2.2, "stone", .03); m.box(-1.0, 1.0, -.3, .12, 2.2, 2.55, "stone", .03)
for s in (-1, 1): m.box(s * 2.84, s * 3.04, .25, 2.95, -1.9, .86, "wall")
m.box(-3.0, 3.0, .25, 2.95, -2.0, -1.84, "wall"); m.box(-3.1, 3.1, 2.62, 2.90, 1.66, 1.84, "wood", .02); m.box(-3.0, 3.0, 2.86, 2.95, -1.9, 1.8, "wood")
roof(m, 3.95, 2.85, 2.7, 1.35, 3.02, 3.72, .34); gable(m, 2.75, 1.42, 3.68, 4.75, ridge=.34)
m.done("WT_Dorm")


# ================================================================ 院墙和月洞门：墙面朝 ±Z，瓦顶压檐
def wall_top(m, a, b, y):
    m.box(a, b, y - .08, y + .04, -.34, .34, "wall")
    for s in (1, -1):
        p = [(a, y, s * .62), (b, y, s * .62), (b, y + .36, s * .10), (a, y + .36, s * .10)]; m.face(p, "tile"); lo = [(q[0], y - .07, q[2]) for q in p[:2]]
        m.face([p[0], p[1], lo[1], lo[0]], "tile"); m.face([lo[0], lo[1], (b, y - .07, 0), (a, y - .07, 0)], "tile")
        n = round((b - a) / .273)
        for i in range(n):
            x = a + (i + .5) * (b - a) / n; o = ((-.07, -.01), (-.045, .055), (.045, .055), (.07, -.01)); A = [m.v(x + u, y + h, s * .65) for u, h in o]; B = [m.v(x + u, y + .36 + h, s * .10) for u, h in o]
            for t in range(3): m.bm.faces.new([A[t], A[t + 1], B[t + 1], B[t]]).material_index = IDX["tile"]
            m.bm.faces.new(A).material_index = IDX["tile"]
    m.box(a, b, y + .30, y + .54, -.12, .12, "tile")
rng = random.Random(5); m = Mesh(); L = 1.05; x = -L
while x < L - .01:
    w = min(rng.uniform(.5, .8), L - x); w = L - x if L - x - w < .3 else w
    for y0, y1 in ((-.3, .36), (.36, .64)): m.box(x + .006, x + w - .006, y0, y1, -.34, .34, "stone", .025)
    x += w
m.box(-L, L, .64, 2.40, -.26, .26, "wall"); wall_top(m, -L, L, 2.44); m.done("WT_Wall")
m = Mesh(); L, CY, RR, TOP = 1.7, 1.30, 1.22, 2.95; N = 28
arc = [(RR * math.sin(t), CY - RR * math.cos(t)) for t in [math.radians(20 + 320 * i / N) for i in range(N + 1)]]
for z in (.26, -.26):     # 墙面：圆洞往外连到方框
    def frame(p):
        a, b = p[0], p[1] - CY; k = min(L / max(abs(a), 1e-6), ((TOP - CY) if b > 0 else CY + .3) / max(abs(b), 1e-6)); return (a * k, CY + b * k, z)
    corners = [math.atan2(L, CY + .3), math.pi - math.atan2(L, TOP - CY)]; corners += [2 * math.pi - c for c in corners[::-1]]
    ts = sorted([math.radians(20 + 320 * i / N) for i in range(N + 1)] + corners); pts = [(RR * math.sin(t), CY - RR * math.cos(t)) for t in ts]
    for p, q in zip(pts, pts[1:]): m.face([(p[0], p[1], z), (q[0], q[1], z), frame(q), frame(p)], "wall")
    a = pts[0]; b = pts[-1]; m.face([(a[0], a[1], z), frame(a), frame(b), (b[0], b[1], z)], "wall")
rim = [[m.v(p[0] * k, CY + (p[1] - CY) * k, z) for k, z in ((1, .33), (1.12, .33), (1.12, -.33), (1, -.33))] for p in arc]
for a, b in zip(rim, rim[1:]):
    for t in range(4): m.bm.faces.new([a[t], a[(t + 1) % 4], b[(t + 1) % 4], b[t]]).material_index = IDX["stone"]
for s in (-1, 1): m.box(s * L - .02 * s, s * L, -.3, TOP, -.26, .26, "wall"); m.box(s * .46, s * L, -.3, .16, -.35, .35, "stone", .02)
m.box(-.6, .6, -.3, .10, -.5, .5, "stone", .03); wall_top(m, -L, L, TOP); m.done("WT_MoonGate")
m = Mesh()   # 月洞门的两扇木门：后院开放前先关着
for s in (-1, 1): m.box(s * .02, s * 1.12, .10, 2.5, -.05, .05, "red"); m.lathe([(.05, 1.18), (.09, 1.22), (.05, 1.26)], 8, s * .16, .08, "bronze")
for y in (.55, 2.0): m.box(-1.1, 1.1, y, y + .10, .05, .08, "wood")
m.done("WT_MoonDoor")

# ================================================================ 铜香炉：三足、双耳、两层小顶
m = Mesh()
m.box(-.62, .62, -.1, .22, -.62, .62, "stone", .04); m.box(-.5, .5, .22, .34, -.5, .5, "stone", .04)
for a in (90, 210, 330): x, z = .34 * math.cos(math.radians(a)), .34 * math.sin(math.radians(a)); m.lathe([(.09, .33), (.07, .45), (.09, .60), (.14, .80)], 8, x, z, "bronze")
m.lathe([(.20, .68), (.46, .78), (.58, 1.0), (.56, 1.20), (.48, 1.30), (.60, 1.36), (.60, 1.44), (.44, 1.44)], 16, 0, 0, "bronze")
for s in (-1, 1): m.box(s * .56, s * .66, 1.30, 1.74, -.13, .13, "bronze", .02)
for a in range(6): x, z = .36 * math.cos(math.radians(a * 60)), .36 * math.sin(math.radians(a * 60)); m.lathe([(.04, 1.42), (.04, 1.84)], 6, x, z, "bronze")
m.lathe([(.44, 1.80), (.70, 1.86), (.40, 2.02), (.24, 2.14)], 12, 0, 0, "bronze"); m.lathe([(.22, 2.10), (.22, 2.26)], 12, 0, 0, "bronze"); m.lathe([(.22, 2.24), (.44, 2.28), (.20, 2.44), (.07, 2.54), (.12, 2.62), (.02, 2.76)], 12, 0, 0, "bronze")
m.done("WT_Censer")
m = Mesh()   # 丹炉：矮胖，炉门朝南
m.lathe([(.62, -.1), (.62, .16), (.54, .22)], 8, 0, 0, "stone"); m.lathe([(.40, .20), (.52, .42), (.50, .78), (.38, .96), (.46, 1.02), (.30, 1.20), (.12, 1.30), (.16, 1.40), (.02, 1.52)], 14, 0, 0, "bronze")
m.box(-.17, .17, .36, .66, .42, .56, "stone", .03); m.box(-.10, .10, .42, .58, .55, .575, "red")
for s in (-1, 1): m.box(s * .48, s * .58, .66, .94, -.09, .09, "bronze", .02)
m.done("WT_Furnace")

# ================================================================ 兵器架（沿 X 2.6 米）、木桩阵、蒲团
m = Mesh()
for s in (-1, 1):
    m.box(s * 1.3 - .05, s * 1.3 + .05, 0, 1.35, -.05, .05, "wood"); m.box(s * 1.3 - .06, s * 1.3 + .06, 0, .10, -.34, .34, "wood")
for y in (.45, 1.15): m.box(-1.36, 1.36, y, y + .08, -.05, .05, "wood")
rng = random.Random(9)
for i in range(9):
    x = -1.1 + i * .275; h = rng.uniform(1.75, 2.15) if i % 3 == 0 else rng.uniform(1.25, 1.5); m.box(x - .022, x + .022, .05, h, .05, .094, "wood" if i % 3 == 0 else "red")
    if i % 3 == 0: m.poly([(x - .02, h), (x + .02, h), (x + .055, h + .12), (x, h + .34), (x - .055, h + .12)], .06, .084, "stone")
    else: m.box(x - .08, x + .08, h - .32, h - .28, .04, .105, "bronze"); m.lathe([(.035, h), (.02, h + .06)], 6, x, .072, "bronze")
m.done("WT_WeaponRack")
m = Mesh(); rng = random.Random(4)
for x, z in ((-.9, -.5), (0, -.7), (.9, -.4), (-.5, .5), (.5, .6), (0, 0)): h = rng.uniform(.7, 1.3); m.lathe([(.14, -.1), (.135, h - .03), (.11, h)], 9, x, z, "wood"); m.lathe([(.15, h * .7), (.15, h * .7 + .06)], 9, x, z, "red")
m.done("WT_Stakes")
m = Mesh(); m.lathe([(.36, 0), (.42, .07), (.40, .14), (.20, .17)], 14, 0, 0, "wood"); m.done("WT_Cushion")

for o in bpy.context.scene.objects: print("[PART]", o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])
for p in ("/assets_build/exports/wd_taiji.glb", "/demos/godot-cuihu/assets/models/wd_taiji.glb"): hb.export_glb(R + p)
if "--preview" in sys.argv:
    import mathutils
    sc = bpy.context.scene; sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x, sc.render.resolution_y = 1280, 720
    place = {"WT_Hall": (0, .5, 0), "WT_Base": (0, 0, 0), "WT_Dorm": (-15, 0, 6), "WT_Wall": (11.8, 0, 6), "WT_MoonGate": (14.6, 0, 6), "WT_MoonDoor": (14.6, 0, 6), "WT_Censer": (-5, 0, 8), "WT_Furnace": (5, 0, 8), "WT_WeaponRack": (-8.5, 0, 9), "WT_Stakes": (8.5, 0, 8.5), "WT_Cushion": (2.5, 0, 9)}
    for n, p in place.items(): bpy.data.objects[n].location = hb.v_eng(*p)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .62, .66, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .7
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.2; sun.rotation_euler = (.75, .35, .3); sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 45
    cam.location = hb.v_eng(0, 14, 36); cam.rotation_euler = (hb.v_eng(0, 3.4, 0) - cam.location).to_track_quat("-Z", "Y").to_euler(); sc.view_settings.view_transform = "Standard"
    sc.render.filepath = sys.argv[-1]; bpy.ops.render.render(write_still=True)
