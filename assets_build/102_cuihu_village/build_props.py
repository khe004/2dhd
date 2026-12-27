"""翠湖新手村的物件：渡口栈桥、客船、渔家草屋、网架、鱼架、登记桌、听水石。
blender --background --factory-startup --python build_props.py [-- --preview out.png]
引擎坐标，Y 上、+Z 朝镜头。栈桥原点在水面高度（y=0），桥面 0.74；房子和小物件原点在地面中心；船的原点在水线，船头朝 +X。"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE + "/../83_wudang_wild")
from wild_kit import *
rng.seed(102); U = rng.uniform
for n, mn, p in (("board", "cv_board_wood", "cv_board"), ("mat", "cv_mat_wood", "cv_mat"), ("cloth", "cv_cloth", "cv_cloth")):
    SRC[n] = (HERE + "/textures", p, 128); NAMES.append(n); IDX[n] = len(NAMES) - 1; M[n] = hb.pixel_pbr_material(mn, HERE + "/textures", p, roughness=.92)
DECK = .74; R_ = os.path.abspath(HERE + "/../..")


def rope(m, a, b, sag=.12, r=.022, n=8):
    pts = [tuple(p + (q - p) * i / n - (sag * math.sin(math.pi * i / n) if k == 1 else 0) for k, (p, q) in enumerate(zip(a, b))) for i in range(n + 1)]
    for p, q in zip(pts, pts[1:]): pole(m, p, q, r, r, "thatch", n=4, cut="thatch")


def coil(m, x, y, z, r=.11, k=3):
    """柱子上缠的几圈缆绳。"""
    for i in range(k): m.lathe([(r, y + i * .05), (r + .03, y + .025 + i * .05), (r, y + .05 + i * .05)], 8, x, z, "thatch")


def boards(m, x0, x1, ridge, eave, zr, zf, stones=5):
    """一面木板坡：两层顺坡的旧木板，上层压下层，横两道竹竿，再压几块石头。"""
    s = 1 if zf > zr else -1; f = lambda t, up=0.: (ridge + (eave - ridge) * t + up, zr + (zf - zr) * t)
    for t0, t1, up in ((.46, 1., .05), (0., .56, .10)):
        x = x0
        while x < x1 - .05:
            w = min(U(.20, .30), x1 - x); (ya, za), (yb, zb) = f(t0, up), f(t1 + U(-.02, .03), up + U(0, .02)); g = .012
            m.poly([(za, ya), (zb, yb), (zb, yb - .05), (za, ya - .05)], x + g, x + w - g, "board", "zy"); x += w
    a, b = f(0), f(1); m.face([(x0, a[0], a[1]), (x1, a[0], a[1]), (x1, b[0], b[1]), (x0, b[0], b[1])], "wood")
    for t in (.30, .80):
        y, z = f(t, .15 if t < .5 else .10); pole(m, (x0 - .06, y, z), (x1 + .06, y, z), .035, .03, "bark", n=6)
        for i in range(stones):
            x = x0 + (x1 - x0) * (i + U(.25, .75)) / stones; q = U(.09, .14); m.lathe([(q * .8, y - .06), (q, y + .02), (q * .7, y + .10), (.01, y + .12)], 6, x, z - s * .10, "stone")


def tiles(m, x0, x1, ridge, eave, zr, zf):
    """一面灰瓦坡：底瓦一片，盖瓦一垄一垄，檐口有瓦头。"""
    n = round((x1 - x0) / .27); a, b = (ridge + .07, zr), (eave + .07, zf)
    m.poly([(a[1], a[0]), (b[1], b[0]), (b[1], b[0] - .09), (a[1], a[0] - .09)], x0, x1, "tile", "zy")
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        for k in range(4):
            t0, t1 = k / 4, (k + 1) / 4; g = lambda t, u: (x, a[0] + (b[0] - a[0]) * t + u, a[1] + (b[1] - a[1]) * t); pole(m, g(t0, .01), g(t1, .035), .062, .070, "tile", n=6, cut="tile")


# ---------------- 栈桥：直段 2.4 宽，从岸上伸到水里，头上朝东拐出一段横台，西边留给客船靠
m = Mesh(); Z0, Z1, ZT = -3.5, 1.9, 4.0   # 直段、横台的 z；原点是直段中心
z = Z0
while z < Z1:                             # 桥板一块块横铺，宽窄长短不齐
    w = U(.20, .29); o = U(-.07, .07); m.box(-1.2 + o, 1.2 + U(-.07, .07), DECK - .07, DECK + U(-.012, .012), z + .012, min(z + w, Z1) - .008, "board", .012); z += w
x = -1.25
while x < 3.5:
    w = U(.20, .29); m.box(x + .012, min(x + w, 3.5) - .008, DECK - .07, DECK + U(-.012, .012), Z1 + .02 + U(-.05, .03), ZT + U(-.05, .08), "board", .012); x += w
for sx in (-1, 1):
    pole(m, (sx * .98, DECK - .19, Z0), (sx * .98, DECK - .19, Z1 + .3), .10, .10); pole(m, (-1.2, DECK - .19, Z1 + 1.05 + sx * .8), (3.45, DECK - .19, Z1 + 1.05 + sx * .8), .10, .10)
    for zz in (-2.2, -.4, 1.4): pole(m, (sx * 1.06, -1.6, zz), (sx * 1.04, DECK + (.42 if zz > -1 and (sx > 0 or zz < 1) else -.08), zz), .10, .085, n=8, wob=.012)
for zz in (-2.2, -.4, 1.4): pole(m, (-1.1, .28, zz + .1), (1.1, .30, zz + .1), .06, .06, n=6)
for x in (-1.12, 1.15, 3.3):
    for zz, up in ((Z1 + .25, .0), (ZT - .12, .55)): pole(m, (x, -1.6, zz), (x + U(-.03, .03), DECK + (up if zz > 3 else -.1), zz), .11, .09, n=8, wob=.012)
    pole(m, (x + .06, .22, Z1 + .2), (x + .06, .26, ZT - .1), .055, .055, n=6)
pole(m, (1.15, .06, ZT - .1), (3.3, .56, ZT - .06), .05, .045, n=6); pole(m, (-1.12, .06, ZT - .1), (1.15, .52, ZT - .06), .05, .045, n=6)
rope(m, (1.15, DECK + .42, ZT - .12), (3.3, DECK + .42, ZT - .12), .16)
for x, zz in ((3.3, ZT - .12), (-1.12, ZT - .12), (1.04, -.4)): coil(m, x, DECK + .16, zz)
m.done("CV_Jetty")
# 上下船的跳板，原点在桥这头
m = Mesh(); m.poly([(0, .02), (0, .08), (-1.5, .16), (-1.5, .10)], -.30, .30, "board")
for i in range(5): m.box(-.2 - i * .28, -.15 - i * .28, .08 + i * .015, .125 + i * .015, -.28, .28, "bark")
m.done("CV_Gangplank")


# ---------------- 船壳：沿船长放样。L 全长，W 最宽，每站 (半宽, 舷高, 底高)
def hull(m, L, W, H, draft, bow=.75, n=15):
    st = []
    for i in range(n):
        t = i / (n - 1) * 2 - 1; full = max(.0, 1 - abs(t) ** 3.0); w = W / 2 * (.30 + .70 * full) if t < 0 else W / 2 * (.12 + .88 * full)
        rise = (abs(t) ** 2.6) * (bow if t > 0 else bow * .72); st.append((t * L / 2, w, H + rise, -draft + (abs(t) ** 3) * (draft + H * .35)))
    prof = lambda w, h, b: [(-w, h), (-w * .97, h - .16), (-w * .86, b + (h - b) * .34), (-w * .5, b + .03), (0, b), (w * .5, b + .03), (w * .86, b + (h - b) * .34), (w * .97, h - .16), (w, h)]
    P = [[(x, y, z) for z, y in prof(w, h, b)] for x, w, h, b in st]
    for a, b in zip(P, P[1:]):
        for j in range(8): m.face([a[j], a[j + 1], b[j + 1], b[j]], "plank" if j in (0, 7) else "wood")
    for x, w, h, b in (st[0], st[-1]): m.face([(x, y, z) for z, y in prof(w, h, b)], "wood")
    for s in (-1, 1):                     # 船帮上一条压条
        for a, b in zip(st, st[1:]): pole(m, (a[0], a[2], s * a[1]), (b[0], b[2], s * b[1]), .065, .065, "plank", n=6)
    return st


def deck(m, st, y, x0, x1, step=.27):
    x = x0
    while x < x1:
        w = next((a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0]) for a, b in zip(st, st[1:]) if a[0] <= x <= b[0]), .4) * .92
        m.box(x + .012, min(x + step, x1) - .01, y - .05, y + U(-.01, .01), -w, w, "board", .01); x += step


# 客船：8.6 米长，竹篾拱篷，尾橹，船头插篙
m = Mesh(); st = hull(m, 8.6, 2.3, .62, .42); deck(m, st, .46, -3.7, 3.5)
A = [(math.cos(math.pi * i / 10) * 1.02, .50 + math.sin(math.pi * i / 10) * 1.32) for i in range(11)]
for k, (x0, x1, r) in enumerate(((-2.2, -.75, 1.0), (-.85, .65, 1.035), (.55, 1.75, 1.0))):   # 三张拱篷搭接
    for (za, ya), (zb, yb) in zip(A, A[1:]):
        f = lambda x, y, z, q: (x, .5 + (y - .5) * r * q, z * r * q)
        m.face([f(x0, ya, za, 1), f(x1, ya, za, 1), f(x1, yb, zb, 1), f(x0, yb, zb, 1)], "mat"); m.face([f(x0, ya, za, .95), f(x0, yb, zb, .95), f(x1, yb, zb, .95), f(x1, ya, za, .95)], "plank")
        for x in (x0, x1): m.face([f(x, ya, za, 1), f(x, yb, zb, 1), f(x, yb, zb, .95), f(x, ya, za, .95)], "bark")
for x in (-2.2, -.8, .6, 1.75):           # 竹箍
    for (za, ya), (zb, yb) in zip(A, A[1:]): pole(m, (x, .5 + (ya - .5) * 1.06, za * 1.06), (x, .5 + (yb - .5) * 1.06, zb * 1.06), .035, .035, "plank", n=5)
for s in (-.6, 0, .6): pole(m, (-2.3, .5 + 1.32 * 1.07 * math.sqrt(1 - (s / 1.09) ** 2), s), (1.85, .5 + 1.32 * 1.07 * math.sqrt(1 - (s / 1.09) ** 2), s), .03, .03, "plank", n=5)
pole(m, (-3.2, .5, .3), (-3.2, 1.05, .3), .06, .05); pole(m, (-2.7, 1.15, .22), (-6.0, -.35, .5), .045, .05, "plank"); m.box(-6.5, -5.4, -.52, -.30, .44, .52, "plank", .02)   # 橹
pole(m, (3.3, .3, -.5), (3.05, 3.5, -.72), .035, .025, "plank", n=6); pole(m, (3.5, .5, 0), (3.5, 1.08, 0), .08, .07); coil(m, 3.5, .78, 0, .08)
for x, z, w in ((2.4, .35, .5), (2.5, -.35, .42), (-2.75, -.45, .46)): m.box(x - w / 2, x + w / 2, .46, .46 + w * .8, z - w * .4, z + w * .4, "plank", .02)
m.box(-1.6, 1.2, .46, .66, -.86, -.5, "plank", .02); m.box(-1.6, 1.2, .46, .66, .5, .86, "plank", .02)
m.done("CV_Ferry")

# 渔船：4.2 米，小半截篷，舱里堆着网
m = Mesh(); st = hull(m, 4.2, 1.15, .36, .22, .42, 11); deck(m, st, .24, -1.75, 1.6)
B = [(math.cos(math.pi * i / 8) * .52, .28 + math.sin(math.pi * i / 8) * .72) for i in range(9)]
for (za, ya), (zb, yb) in zip(B, B[1:]):
    m.face([(-1.15, ya, za), (.15, ya, za), (.15, yb, zb), (-1.15, yb, zb)], "mat"); m.face([(-1.15, ya * .97, za * .94), (-1.15, yb * .97, zb * .94), (.15, yb * .97, zb * .94), (.15, ya * .97, za * .94)], "plank")
for x in (-1.15, .15):
    for (za, ya), (zb, yb) in zip(B, B[1:]): pole(m, (x, ya, za), (x, yb, zb), .03, .03, "plank", n=5)
m.lathe([(.36, .22), (.38, .34), (.24, .46), (.01, .50)], 9, .75, .02, "thatch"); pole(m, (-1.4, .42, .3), (1.7, .58, .34), .025, .02, "plank", n=5)
m.done("CV_Skiff")


# ---------------- 渔家草屋：石脚、白灰墙、木柱、草顶。w 半宽，d 半深；朝南开门
def house(name, w, d, door, wins, eave=2.05, ridge=3.35, porch=0., top="thatch"):
    m = Mesh(); m.box(-w - .12, w + .12, -.35, .22, -d - .12, d + .12, "stone", .04)
    m.box(-w, w, .22, eave + .05, -d, d, "wall"); m.box(-w - .03, w + .03, .22, .78, -d - .03, d + .03, "plank")
    for s in (-1, 1): m.poly([(-d, eave), (d, eave), (0, ridge - .06)], s * w - .06, s * w + .06, "wall", "zy")
    xs = [-w, w] + [door - .5, door + .5]
    for x in xs: pole(m, (x, .1, d + .03), (x, eave + .02, d + .03), .085, .08)
    for x in (-w, w): pole(m, (x, .1, -d), (x, eave, -d), .085, .08); pole(m, (x * 1.01, eave - .02, -d - .3), (x * 1.01, eave - .02, d + .4), .07, .07); pole(m, (x * 1.01, eave + .0, d), (x * 1.01, ridge - .1, 0), .06, .06)
    pole(m, (-w - .25, eave, d + .05), (w + .25, eave, d + .05), .085, .085); pole(m, (-w - .45, ridge - .12, 0), (w + .45, ridge - .12, 0), .09, .09)
    m.box(door - .44, door + .44, .22, 1.86, d - .02, d + .04, "plank"); m.box(door - .62, door + .62, .0, .14, d + .1, d + .55, "stone", .03)
    for k in range(4): x = door - .40 + k * .22; m.box(x, x + .19, .28, 1.80, d + .03, d + .065, "wood", .008)
    for y in (.6, 1.45): m.box(door - .42, door + .42, y, y + .09, d + .06, d + .09, "bark")
    for x in wins:
        m.box(x - .50, x + .50, .92, 1.76, d + .01, d + .07, "bark", .01); m.panel(x - .42, x + .42, 1.0, 1.68, d + .085, "window", .3, .82)
        m.box(x - .58, x + .58, .84, .92, d, d + .16, "plank", .01)
    if top == "tile":
        tiles(m, -w - .42, w + .42, ridge, eave - .06, 0, d + .62); tiles(m, -w - .42, w + .42, ridge, eave - .06, 0, -d - .45)
        m.sweep([(-w - .5, ridge + .22, 0), (-w - .1, ridge + .13, 0), (w + .1, ridge + .13, 0), (w + .5, ridge + .22, 0)], .20, .17, "tile")
    elif top == "board":
        boards(m, -w - .45, w + .45, ridge, eave - .08, 0, d + .68); boards(m, -w - .45, w + .45, ridge, eave - .08, 0, -d - .5); pole(m, (-w - .5, ridge + .10, 0), (w + .5, ridge + .10, 0), .09, .09, "bark")
    else:
        thatch(m, -w - .5, w + .5, ridge, eave - .12, 0, d + .72, 5); thatch(m, -w - .5, w + .5, ridge, eave - .12, 0, -d - .5, 3)
        for i in range(int((w * 2 + 1) / .55)):                                      # 脊上压草的竹夹
            x = -w - .35 + i * .55; pole(m, (x - .2, ridge + .18, .24), (x + .2, ridge + .02, -.26), .03, .025, "bark", n=5); pole(m, (x + .2, ridge + .18, .24), (x - .2, ridge + .02, -.26), .03, .025, "bark", n=5)
        pole(m, (-w - .52, ridge + .09, 0), (w + .52, ridge + .09, 0), .13, .13, "thatch", n=8, cut="thatch", wob=.02)
        for s, z0 in ((1, d + .45), (1, d + .15)):                                    # 屋面上两道压草的竹竿
            t = z0 / (d + .72); y = ridge + (eave - .12 - ridge) * t + .16; pole(m, (-w - .5, y, z0), (w + .5, y, z0), .03, .03, "plank", n=5)
    if porch:                                                                    # 东头搭出去的棚子，晾网放桨
        x1 = w + porch; pole(m, (x1, -.2, d + .1), (x1, 1.62, d + .1), .07, .06); pole(m, (x1, -.2, -d + .3), (x1, 1.62, -d + .3), .07, .06); pole(m, (x1, 1.62, -d), (x1, 1.62, d + .5), .06, .06)
        N = 5
        for i in range(N):
            a, b = i / N, (i + 1) / N; ya, yb = 1.98 - .34 * a, 1.98 - .34 * b
            m.box(w + porch * a - .04, w + porch * b + .06, yb - .02, ya + .06, -d - .1, d + .5, "thatch" if top == "thatch" else "board", .02)
        for k in range(3): pole(m, (w + .35 + k * .16, .0, d - .3), (w + .22 + k * .14, 1.75, d - .75), .035, .03, "plank", n=6)
        m.lathe([(.26, 0), (.32, .22), (.30, .46), (.24, .48)], 9, w + porch * .62, d - .1, "thatch")
    m.done(name)


house("CV_House_A", 2.15, 1.45, -.55, (1.05,), porch=1.25)
house("CV_House_B", 2.5, 1.55, .0, (-1.55, 1.55), 2.12, 3.45, top="tile")
house("CV_House_D", 2.0, 1.45, .35, (-1.05,), 2.08, 3.3, porch=.9, top="tile")
house("CV_House_C", 2.15, 1.45, -.55, (1.05,), 2.05, 3.0, porch=1.25, top="board")

# ---------------- 晾网架：三根叉木一根横杆，两幅网垂下来，底下堆一团
m = Mesh()
for x in (-1.7, 0, 1.7): pole(m, (x - .06, -.2, .28), (x, 1.75, 0), .05, .04, n=6); pole(m, (x + .06, -.2, -.28), (x, 1.75, 0), .05, .04, n=6)
pole(m, (-1.95, 1.70, 0), (1.95, 1.72, 0), .05, .045, n=6)
for c, w in ((-.86, .74), (.86, .70)):
    f = lambda a, b: (c + a * w * (1 - .16 * b), 1.70 - b * 1.28 - .16 * (1 - a * a) * b, .06 + .05 * math.sin(a * 7) * b)
    N, K = 9, 7
    for i in range(N + 1):
        for k in range(K):
            for s in (-1, 1):
                j = i + s
                if 0 <= j <= N: pole(m, f(i / N * 2 - 1, k / K), f(j / N * 2 - 1, (k + 1) / K), .014, .014, "thatch", n=3, cut="thatch")
    for i in range(N): pole(m, f(i / N * 2 - 1, 1), f((i + 1) / N * 2 - 1, 1), .03, .03, "bark", n=4)
m.lathe([(.42, 0), (.40, .14), (.22, .24), (.01, .27)], 9, 1.5, .55, "thatch")
m.done("CV_NetRack")

# ---------------- 晒鱼架
m = Mesh()
for x in (-1.1, 1.1): pole(m, (x, -.2, 0), (x, 1.45, 0), .05, .045, n=6)
for y in (1.38, .86): pole(m, (-1.3, y, 0), (1.3, y + .02, 0), .035, .03, n=6)
for y in (1.36, .84):
    for i in range(8):
        x = -.88 + i * .25 + U(-.03, .03); L = U(.30, .40); q = [(0, 0), (.05, -.05), (.075, -.15), (.05, -L + .08), (.09, -L), (0, -L + .035), (-.09, -L), (-.05, -L + .08), (-.075, -.15), (-.05, -.05)]
        m.poly([(x + a, y + b) for a, b in q], .035, .065, "bronze" if i % 3 else "wall")
m.done("CV_FishRack")

# ---------------- 登记桌：桌子、条凳、账册、笔架，蓝布篷撑在四根竹竿上
m = Mesh()
for x in (-.62, .62):
    for z in (-.26, .26): m.box(x - .035, x + .035, 0, .68, z - .035, z + .035, "wood", .008)
m.box(-.76, .76, .66, .72, -.38, .38, "plank", .012); m.box(-.62, .62, .50, .58, -.27, .27, "wood")
m.box(-.24, .16, .72, .745, -.14, .16, "wall"); m.box(-.02, 0, .72, .76, -.14, .16, "bark"); m.box(.30, .46, .72, .78, -.10, .08, "stone", .01); m.lathe([(.05, .72), (.06, .80), (.05, .86)], 7, -.48, .02, "bark")
for a in (-.02, .02, .05): pole(m, (-.48 + a, .80, .02), (-.48 + a * 2.4, 1.04, .02 + a), .010, .008, "plank", n=4)
m.box(-.5, .5, .36, .42, -.86, -.62, "plank", .01)
for x in (-.4, .4): m.box(x - .03, x + .03, 0, .36, -.80, -.68, "wood")
for x in (-1.25, 1.25):
    for z, h in ((-1.05, 2.25), (.75, 1.95)): pole(m, (x, -.2, z), (x, h, z), .045, .035, "plank", n=6)
pole(m, (-1.4, 1.95, .75), (1.4, 1.95, .75), .035, .035, "plank", n=6); pole(m, (-1.4, 2.25, -1.05), (1.4, 2.25, -1.05), .035, .035, "plank", n=6)
N = 8
for i in range(N):
    for k in range(4):
        g = lambda a, b: (-1.45 + 2.9 * a, 2.27 - .32 * b - .09 * math.sin(math.pi * b) - .05 * math.sin(math.pi * a), -1.12 + 1.98 * b)
        a0, a1, b0, b1 = i / N, (i + 1) / N, k / 4, (k + 1) / 4; m.face([g(a0, b0), g(a1, b0), g(a1, b1), g(a0, b1)][::-1], "cloth"); m.face([tuple(c - (.03 if j == 1 else 0) for j, c in enumerate(p)) for p in (g(a0, b0), g(a1, b0), g(a1, b1), g(a0, b1))], "cloth")
    a0, a1 = i / N, (i + 1) / N; p, q = g(a0, 1), g(a1, 1); m.face([p, q, (q[0], q[1] - U(.16, .22), q[2] + .02), (p[0], p[1] - .19, p[2] + .02)], "cloth")
m.done("CV_Desk")

# ---------------- 马棚：木板顶、木柱，后墙和两侧半截板壁，里头一条食槽、一堆草料
m = Mesh(); W, D = 2.7, 1.35
for x in (-W, -W / 3, W / 3, W): pole(m, (x, -.3, D), (x, 2.05, D), .10, .085, wob=.015); pole(m, (x, -.3, -D), (x, 2.05, -D), .10, .085)
pole(m, (-W - .4, 2.05, D), (W + .4, 2.05, D), .09, .09); pole(m, (-W - .4, 2.05, -D), (W + .4, 2.05, -D), .09, .09); pole(m, (-W - .5, 2.98, 0), (W + .5, 2.98, 0), .09, .09)
for x in (-W, 0, W):
    for s in (-1, 1): pole(m, (x, 2.05, s * D), (x, 2.98, 0), .06, .06, n=6)
for i in range(18): x = -W + i * W * 2 / 18; m.box(x + .01, x + W * 2 / 18 - .01, .05, 1.75 + U(-.04, .04), -D - .05, -D + .02, "plank", .008)
for s in (-1, 1):
    for y in (.45, .85, 1.25): pole(m, (s * W, y, -D), (s * W, y + .02, D), .055, .05, n=6)
pole(m, (-W, .95, D), (-W / 3, .97, D), .05, .05, n=6); pole(m, (W / 3, .95, D), (W, .97, D), .05, .05, n=6)
boards(m, -W - .5, W + .5, 3.06, 2.06, 0, D + .6, 6); boards(m, -W - .5, W + .5, 3.06, 2.06, 0, -D - .5, 6); pole(m, (-W - .55, 3.16, 0), (W + .55, 3.16, 0), .09, .09, "bark")
m.box(-W + .3, W - .9, .42, .50, -D + .15, -D + .75, "plank"); m.box(-W + .3, W - .9, .50, .78, -D + .68, -D + .76, "plank", .01); m.box(-W + .4, W - 1., .50, .70, -D + .2, -D + .68, "thatch", .05)
for x in (-W + .5, -.4, W - 1.1): m.box(x - .06, x + .06, 0, .44, -D + .2, -D + .7, "wood", .01)
m.lathe([(.62, 0), (.60, .30), (.40, .62), (.12, .80), (.01, .82)], 10, W - .75, .1, "thatch"); m.lathe([(.38, 0), (.34, .2), (.01, .36)], 8, W - 1.35, .55, "thatch")
m.done("CV_Stable")


# ---------------- 镖车：双轮，车辕朝 -X 搁在地上，车上两只箱子几只麻袋
m = Mesh()
for z in (-.62, .62):
    ring = [(math.cos(i * math.tau / 14) * .52, .52 + math.sin(i * math.tau / 14) * .52, z) for i in range(14)]
    for a, b in zip(ring, ring[1:] + ring[:1]): pole(m, a, b, .055, .055, "wood", n=6)
    for i in range(7): t = i * math.tau / 7; pole(m, (0, .52, z), (math.cos(t) * .5, .52 + math.sin(t) * .5, z), .03, .025, "plank", n=5)
    pole(m, (0, .52, z - .08), (0, .52, z + .08), .10, .10, "bark", n=8)
pole(m, (0, .52, -.6), (0, .52, .6), .05, .05, "bark", n=6)
for z in (-.38, .38): pole(m, (1.1, .72, z), (-2.3, .16, z * .8), .05, .04, "wood", n=6)
g = lambda x: .66 + x * .165
for i in range(8): x = -1.0 + i * .26; m.box(x, x + .24, g(x) + .06, g(x) + .11, -.5, .5, "board", .01)
for z in (-.5, .5): pole(m, (-1.0, g(-1) + .32, z), (1.08, g(1.08) + .32, z), .03, .03, "wood", n=5); [pole(m, (x, g(x), z), (x, g(x) + .34, z), .028, .028, "wood", n=5) for x in (-.95, 0, 1.0)]
m.box(-.75, -.12, g(-.4) + .1, g(-.4) + .56, -.36, .10, "plank", .02); m.box(.02, .62, g(.3) + .1, g(.3) + .52, -.38, .05, "wood", .02)
for x, z in ((-.3, .3), (.25, .28), (.75, .15)): m.lathe([(.20, g(x) + .08), (.24, g(x) + .22), (.17, g(x) + .40), (.05, g(x) + .46), (.09, g(x) + .52)], 8, x, z, "cloth")
m.done("CV_Cart")
# 拴马桩：两根石柱一根横木；饮马石槽
m = Mesh()
for x in (-1.1, 1.1): m.box(x - .10, x + .10, -.2, 1.02, -.10, .10, "stone", .03); m.lathe([(.10, 1.02), (.13, 1.10), (.09, 1.20), (.01, 1.24)], 8, x, 0, "stone")
pole(m, (-1.35, .78, 0), (1.35, .80, 0), .05, .045); m.done("CV_Hitch")
m = Mesh(); m.box(-.75, .75, -.1, .16, -.28, .28, "stone", .03); m.box(-.75, .75, .16, .44, -.28, -.18, "stone", .02); m.box(-.75, .75, .16, .44, .18, .28, "stone", .02); m.box(-.75, -.64, .16, .44, -.18, .18, "stone", .02); m.box(.64, .75, .16, .44, -.18, .18, "stone", .02); m.box(-.64, .64, .16, .34, -.18, .18, "mat"); m.done("CV_Trough")
# 石锁和梅花桩：周家门口练功用的
m = Mesh()
for x, z, h in ((-.7, -.3, .5), (-.1, .25, .62), (.5, -.25, .44), (1.0, .3, .56)): pole(m, (x, -.2, z), (x, h, z), .12, .11, wob=.01)
for x, z in ((-1.5, .3), (-1.35, -.25)): m.box(x - .2, x + .2, 0, .16, z - .10, z + .10, "stone", .02); m.box(x - .2, x - .10, .16, .30, z - .06, z + .06, "stone"); m.box(x + .10, x + .2, .16, .30, z - .06, z + .06, "stone"); m.box(x - .2, x + .2, .28, .36, z - .06, z + .06, "stone", .01)
m.done("CV_Training")

# ---------------- 土地庙：一人来高的小庙，石台、灰墙、红门框、灰瓦，门口一只香炉
m = Mesh(); m.box(-1.05, 1.05, -.4, .26, -.85, .95, "stone", .04); m.box(-.5, .5, -.3, .13, .95, 1.25, "stone", .03)
for a, b in ((-.78, -.36), (.36, .78)): m.box(a, b, .26, 1.45, -.60, .42, "wall")
m.box(-.36, .36, .26, 1.45, -.60, -.42, "wall"); m.box(-.36, .36, 1.22, 1.45, -.42, .42, "wall")
for s in (-1, 1): m.poly([(-.6, 1.45), (.42, 1.45), (-.09, 2.0)], s * .72 - .06, s * .72 + .06, "wall", "zy"); m.box(s * .40 - .05, s * .40 + .05, .26, 1.24, .40, .50, "red", .01); m.box(s * .74 - .05, s * .74 + .05, .26, 1.45, .40, .49, "red", .01)
m.box(-.46, .46, 1.18, 1.28, .40, .50, "red", .01); m.box(-.84, .84, 1.42, 1.50, .38, .50, "red", .01)
m.box(-.34, .34, .26, .48, -.42, -.05, "red", .01); m.lathe([(.17, .48), (.19, .66), (.13, .82), (.10, .86), (.11, .98), (.02, 1.08)], 9, 0, -.24, "stone")
tiles(m, -1.0, 1.0, 2.06, 1.42, -.09, .72); tiles(m, -1.0, 1.0, 2.06, 1.42, -.09, -.90); m.sweep([(-1.08, 2.25, -.09), (-.8, 2.17, -.09), (.8, 2.17, -.09), (1.08, 2.25, -.09)], .15, .12, "tile")
m.lathe([(.10, .26), (.17, .34), (.16, .46), (.19, .48), (.13, .47)], 9, 0, .74, "bronze")
for a in (-.05, 0, .05): pole(m, (a, .46, .74), (a * 1.3, .72, .74), .008, .006, "red", n=4)
m.done("CV_Shrine")

# ---------------- 歇脚亭：四根木柱、灰瓦，三面坐凳
m = Mesh(); m.box(-1.65, 1.65, -.35, .14, -1.35, 1.35, "stone", .04)
for x in (-1.35, 1.35):
    for z in (-1.05, 1.05): m.lathe([(.17, .14), (.18, .22), (.13, .27)], 9, x, z, "stone"); pole(m, (x, .2, z), (x, 2.3, z), .10, .09, "wood", cut="wood")
    pole(m, (x, 2.26, -1.35), (x, 2.26, 1.35), .075, .075, "wood", cut="wood"); pole(m, (x, 2.26, 0), (x, 3.05, 0), .07, .07, "wood", cut="wood"); m.box(x - .16, x + .16, .52, .60, -.95, .95, "board", .01); m.box(x - .05, x + .05, .14, .52, -.1, .1, "wood")
for z in (-1.05, 1.05): pole(m, (-1.6, 2.22, z), (1.6, 2.22, z), .08, .08, "wood", cut="wood"); m.box(-1.3, 1.3, 1.95, 2.02, z - .03, z + .03, "wood")
m.box(-1.25, 1.25, .52, .60, -1.2, -.88, "board", .01); [m.box(x - .05, x + .05, .14, .52, -1.12, -.96, "wood") for x in (-.7, .7)]
for i in range(9): x = -1.12 + i * .28; m.box(x - .02, x + .02, .60, .98, -1.20, -1.16, "wood")
pole(m, (-1.3, 1.0, -1.18), (1.3, 1.0, -1.18), .04, .04, "wood", cut="wood")
tiles(m, -1.85, 1.85, 3.1, 2.2, 0, 1.75); tiles(m, -1.85, 1.85, 3.1, 2.2, 0, -1.75); m.sweep([(-1.95, 3.34, 0), (-1.55, 3.23, 0), (1.55, 3.23, 0), (1.95, 3.34, 0)], .19, .16, "tile")
m.done("CV_Pavilion")

# ---------------- 西村口的木牌门：两根大柱、两道枋、窄窄一溜灰瓦；字牌另挂
m = Mesh()
for x in (-2.35, 2.35): m.lathe([(.34, -.3), (.34, .18), (.26, .30), (.18, .32)], 9, x, 0, "stone"); pole(m, (x, .2, 0), (x, 3.55, 0), .16, .14, "wood", n=9, cut="wood"); pole(m, (x, .3, .75), (x, 1.7, .05), .07, .06, "wood", cut="wood"); pole(m, (x, .3, -.75), (x, 1.7, -.05), .07, .06, "wood", cut="wood")
m.box(-2.6, 2.6, 2.52, 2.70, -.08, .08, "wood", .01); m.box(-2.75, 2.75, 3.22, 3.42, -.09, .09, "wood", .01)
for x in (-1.55, -1.1, 1.1, 1.55): m.box(x - .04, x + .04, 2.70, 3.22, -.03, .03, "wood")
tiles(m, -2.85, 2.85, 3.86, 3.50, 0, .55); tiles(m, -2.85, 2.85, 3.86, 3.50, 0, -.55); m.sweep([(-2.95, 4.10, 0), (-2.5, 3.98, 0), (2.5, 3.98, 0), (2.95, 4.10, 0)], .16, .14, "tile")
m.done("CV_Gate")

# ---------------- 竹筐、鱼篓、陶缸、木墩小件
m = Mesh(); m.lathe([(.20, 0), (.27, .16), (.29, .34), (.26, .35), (.22, .20)], 10, 0, 0, "thatch"); m.lathe([(.02, .30), (.24, .26)], 10, 0, 0, "bark"); m.done("CV_Basket")
m = Mesh(); m.lathe([(.18, 0), (.28, .16), (.30, .36), (.21, .54), (.23, .60), (.18, .60), (.17, .50)], 10, 0, 0, "bark"); m.lathe([(.01, .53), (.18, .52)], 10, 0, 0, "wood"); m.done("CV_Jar")


# ---------------- 听水石：伸到潭边的一整块平石，顶面被坐得光滑，侧面分两层
m = Mesh(); N = 18; R = [(1 + .09 * math.sin(3 * t + .6) + .06 * math.sin(5 * t + 2) + U(-.03, .03)) for t in [i * math.tau / N for i in range(N)]]
ring = lambda k, y, j=0.: [(math.cos(i * math.tau / N) * 1.95 * R[i] * k + U(-j, j), y + U(-j, j) * .5, math.sin(i * math.tau / N) * 1.25 * R[i] * k + U(-j, j)) for i in range(N)]
rs = [ring(.86, .0), ring(.97, -.05), ring(1.0, -.17, .03), ring(.93, -.24, .03), ring(1.05, -.34, .05), ring(1.08, -.62, .05), ring(1.16, -1.5, .08)]
m.face(rs[0][::-1], "stone")
for a, b in zip(rs, rs[1:]):
    for i in range(N): j = (i + 1) % N; m.face([a[i], a[j], b[j]], "stone"); m.face([a[i], b[j], b[i]], "stone")
m.done("CV_ListenStone")

for o in bpy.context.scene.objects: print("[PART]", o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])
for p in ("/assets_build/exports/cv_village.glb", "/demos/godot-cuihu/assets/models/cv_village.glb"): hb.export_glb(R_ + p)
if "--preview" in sys.argv:
    sc = bpy.context.scene; sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    for n, p in {"CV_House_A": (-6.4, 0, -3), "CV_House_B": (.6, 0, -3), "CV_House_C": (12, 0, 4), "CV_House_D": (-13, 0, -3), "CV_Shrine": (-12, 0, 2), "CV_Pavilion": (-9, 0, 2), "CV_Gate": (0, 0, -8), "CV_Cart": (-9, 0, 5.5), "CV_Hitch": (-12, 0, 5), "CV_Trough": (-12, 0, 6.5), "CV_Training": (-6.5, 0, 8), "CV_NetRack": (5.4, 0, -2.4), "CV_FishRack": (8.6, 0, -1.6), "CV_Desk": (5, 0, 1.6), "CV_Jetty": (-4.6, 0, 5), "CV_Ferry": (4, .3, 6.6), "CV_Skiff": (8.6, .2, 3.2), "CV_ListenStone": (1.4, .3, 2.4), "CV_Stable": (12, 0, -3), "CV_Gangplank": (9, 0, 5), "CV_Basket": (7.4, 0, 1), "CV_Jar": (8.1, 0, 1)}.items(): bpy.data.objects[n].location = hb.v_eng(*p)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .62, .66, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .7
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.2; sun.rotation_euler = (.75, .35, .3); sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 40
    cam.location = hb.v_eng(.8, 10, 19); cam.rotation_euler = (hb.v_eng(.8, .6, 1.2) - cam.location).to_track_quat("-Z", "Y").to_euler(); sc.view_settings.view_transform = "Standard"
    sc.render.filepath = sys.argv[-1]; bpy.ops.render.render(write_still=True)
