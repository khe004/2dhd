"""武当木构和石件的公用建模函数（#53、#54 共用）：网格、屋顶、斗栱、隔扇、柱子。
引擎坐标，Y 上、+Z 朝镜头。"""
import math, os, random, sys
H = os.path.dirname(os.path.abspath(__file__)); R = os.path.abspath(H + "/../..")
sys.path.insert(0, R + "/tools/hd2d/blender")
import bmesh, bpy
import hd2d_blender as hb
KT, WT, T, AT = H + "/../51_wudang_mountain/textures", H + "/../13_wudang/textures", H + "/textures", R + "/demos/godot-cuihu/assets/textures"  # AT：#72 的正式贴图
hb.reset_scene()
SRC = {"stone": (KT, "wk_stone", 128), "tile": (AT, "wd2_roof_tile", 128), "wall": (AT, "wd2_plaster", 256), "wood": (WT, "wd_timber", 128), "bronze": (WT, "wd_bronze_metal", 128),
       "red": (AT, "wd2_timber", 256), "paint": (T, "wt_paint", 64), "door": (AT, "wd2_door_lattice", 64), "window": (AT, "wd2_window_lattice", 64)}
# 名字决定引擎里的四季配色和积雪：roof_tile 屋瓦、plaster 白墙、metal 铜器、wood 木头
MN = {"stone": "wk_stone", "tile": "wt_roof_tile", "wall": "wt_plaster", "wood": "wt_wood", "bronze": "wt_bronze_metal", "red": "wt_red_wood", "paint": "wt_paint", "door": "wt_door", "window": "wt_window"}
NAMES = list(SRC); IDX = {n: i for i, n in enumerate(NAMES)}
M = {n: hb.pixel_pbr_material(MN[n], d, p, roughness=.55 if n == "bronze" else .86) for n, (d, p, _) in SRC.items()}
KEEP = "KEEP"


class Mesh:
    def __init__(s): s.bm = bmesh.new(); s.uv = hb.ensure_uv(s.bm); s.keep = s.bm.faces.layers.int.new(KEEP)

    def v(s, x, y, z): return s.bm.verts.new(hb.v_eng(x, y, z))

    def face(s, pts, mat):
        f = s.bm.faces.new([s.v(*p) for p in pts]); f.material_index = IDX[mat]; return f

    def box(s, x0, x1, y0, y1, z0, z1, mat, bev=.0):
        fs = hb.add_box_eng(s.bm, x0, x1, y0, y1, z0, z1, IDX[mat], s.uv, 64)
        if bev: bmesh.ops.bevel(s.bm, geom=list({e for f in fs for e in f.edges}), offset=bev, segments=1, affect="EDGES", profile=.5, material=IDX[mat])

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
        ob = hb.bmesh_to_object(bm, name, [M[NAMES[i]] for i in used]); south = hb.v_eng(0, 0, 1)
        # 导出前统一朝向时，单片的门窗可能被翻到背面，引擎里就看不见；一律翻回朝南
        panes = {k for k, i in enumerate(used) if NAMES[i] in ("door", "window")}
        for p in ob.data.polygons:
            if p.material_index in panes and p.normal.dot(south) < 0: p.flip()
        ob.data.update(); return ob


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
    """两柱之间的隔扇：门扇、方窗按贴图原大小（1.3 米宽），上面一排横窗。"""
    for i, (a, b) in enumerate(zip(xs, xs[1:])):
        a, b = a + r * .8, b - r * .8; n = max(1, round((b - a) / 1.3)); w = (b - a) / n; d = i in door_bays
        if d: m.box(a, b, y, y + .12, z - .10, z + .10, "red")
        else: m.box(a, b, y, y + .96, z - .14, z + .12, "stone", .02)
        y0 = y + (.12 if d else .96); y1 = y + 2.36
        for k in range(n):
            u0, u1 = a + k * w, a + (k + 1) * w
            if d: m.panel(u0, u1, y0, y1, z, "door", 1 - 2.24 / 2.6, 1.)
            else: m.panel(u0, u1, y0, y1, z, "window")
            m.panel(u0, u1, y1 + .12, y1 + .80, z, "window", .5, 1.)
            if k: m.box(u0 - .035, u0 + .035, y0, y1 + .80, z - .02, z + .05, "red")
        m.box(a, b, y1, y1 + .12, z - .06, z + .08, "red")


def column(m, x, z, y0, y1, r=.19):
    m.lathe([(r + .16, y0), (r + .17, y0 + .08), (r + .05, y0 + .20)], 10, x, z, "stone"); m.lathe([(r, y0 + .18), (r, y0 + 1.6), (r * .9, y1)], 10, x, z, "red")
