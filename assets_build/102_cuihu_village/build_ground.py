"""翠湖新手村的地形表和植物表：形状取自 draw_layout.py，算好存进 data/cuihu_village.json，游戏里只查表。
python3 build_ground.py            坐标和游戏一致：x 向东、z 向南，单位米。需要 numpy
表：h 地面高度，s 到岸线的距离（岸上为正），w 离能走的地方多远（能走的为负），都是毫米的 int16、逐行存。"""
import base64, json, math, os, random
import numpy as np
from draw_layout import WEST, EAST, MAIN, LOOP, SPUR
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE + "/../../demos/godot-cuihu/data/cuihu_village.json"
X0, X1, Z0, Z1, STEP = -62, 54, -46, 28, .5
FALL_X, FALL_Z = -3.65, -13.6
# 官道到村口拐向北，正对着门楼穿过去，再钻进竹林
ROAD = [p for p in MAIN if p[0] > -38.5] + [(-40.2, 2.0), (-41.7, 1.5), (-42.6, .6), (-43, -.6), (-43, -3.4), (-42.7, -5.4), (-41.6, -8), (-41.2, -11), (-42.4, -15)]
# 空地：x、z、半宽、半深
YARDS = [(-18, 1.9, 7.2, 4.2), (25.6, 2.7, 5.4, 2.9), (17.2, 1.9, 3.2, 1.3), (-8.9, -4.4, 2.0, 1.5),
         (-25.4, .3, 2.0, 1.6), (-38, .8, 1.6, 1.2), (-16.3, -14.8, 1.2, 1.0), (22.8, -.3, 1.7, 1.4)]
# 房子占的地（不种东西、不能走）：x、z、半宽、半深
SOLID = [(4.2, -1.4, 3.2, 2.6), (17, -2.2, 3.4, 2.1), (23, -3.6, 3.0, 2.2), (30.6, -1.0, 3.4, 2.1), (-15, -4, 3.0, 2.0), (-24.8, -3, 2.7, 2.0), (-16.4, -16.6, 1.2, 1.1), (-38, -1.4, 1.8, 1.6)]
STONE = (-8.5, -6.1)                           # 听水石
JETTY = [(24.8, 27.2, 4.4, 10.2), (24.8, 29.4, 9.9, 12.2)]
# 崖壁和大石头：x、z、宽、深、高出地面、转角
ROCKS = [(-7.6, -12.7, 5.6, 3.2, 1.5, 8), (.3, -12.5, 5.4, 3.0, 1.5, -8), (-13.6, -20.6, 7, 3.6, 4.2, 6), (6.4, -19.6, 9, 4, 4.4, -6), (2.4, -25, 7.6, 4, 4.6, 5), (-9.6, -26, 8, 4, 4.6, -7), (15, -17, 8, 3.8, 4.2, 10), (24.6, -17.6, 9, 4.4, 4.8, -5), (34.4, -11.4, 7.4, 4, 4.2, -10),
         (-26.6, -18.6, 8, 4.4, 4.4, -6), (-37, -15.6, 7.2, 4, 4.0, 8), (-47.6, -10, 6, 4, 4.0, 12), (43, -6, 6, 4, 4.2, 14), (-11.8, -7.3, 1.9, 1.4, 1.1, 30), (-5.9, -9.9, 1.5, 1.2, 1.2, 60), (-1.3, -9.4, 1.8, 1.3, 1.3, -20), (13.9, -5.6, 2.0, 1.5, 1.4, 40), (37.4, 5.4, 1.9, 1.4, 1.2, 15), (14.6, 4.0, 1.3, 1.0, .8, 70), (-10.8, 5.9, 1.4, 1.1, .8, 20)]
DOCK = [(1.2, 7.8, -4.2, 2.6), (4.5, 6.4, 2.4, 5.5)]    # 茶楼平台和老栈桥，走原来的高度表

gx = np.arange(X0, X1 + STEP / 2, STEP); gz = np.arange(Z0, Z1 + STEP / 2, STEP); X, Z = np.meshgrid(gx, gz)
ss = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))


def seg_dist(line, x=X, z=Z):
    d = np.full(np.shape(x), 1e9)
    for (ax, az), (bx, bz) in zip(line, line[1:]):
        vx, vz = bx - ax, bz - az; L = max(vx * vx + vz * vz, 1e-9); t = np.clip(((x - ax) * vx + (z - az) * vz) / L, 0, 1)
        d = np.minimum(d, np.hypot(x - ax - vx * t, z - az - vz * t))
    return d


def in_poly(poly):
    r = np.zeros(X.shape, bool)
    for (x1, z1), (x2, z2) in zip(poly, poly[1:] + poly[:1]):
        if z1 != z2: r ^= ((z1 > Z) != (z2 > Z)) & (X < (x2 - x1) * (Z - z1) / (z2 - z1) + x1)
    return r


wob = .22 * np.sin(X * 1.7 + .6 * Z) + .16 * np.sin(Z * 2.3 - X * .8) + .10 * np.sin(X * 3.9 + 1.1)
hillw = .30 * np.sin(X * .43 + .7) * np.cos(Z * .37) + .20 * np.sin(X * .91 + Z * .53)
def shore(poly):                               # 图边上的轮廓线不是岸
    d = np.full(X.shape, 1e9)
    for a, b_ in zip(poly, poly[1:] + poly[:1]):
        if all(-55 < q[0] < 49 and q[1] > -33 for q in (a, b_)): d = np.minimum(d, seg_dist([a, b_]))
    return d


land = in_poly(WEST) | in_poly(EAST) | (X < -55) & (Z < 24) | (X > 49) & (Z < 17) | (Z < -32)
S = np.minimum(shore(WEST), shore(EAST)) * np.where(land, 1, -1) + wob * .8
S[Z < -15] = 9
road, loop, spur = seg_dist(ROAD), seg_dist(LOOP), seg_dist(SPUR)
yard = np.min([np.hypot((X - x) / a, (Z - z) / b) * min(a, b) - min(a, b) for x, z, a, b in YARDS], axis=0)
walk = np.min([road - 1.9, loop - 1.05, spur - 1.05, yard], axis=0)
hill = .67 + 3.6 * ss(-7.5, -15, Z) + np.maximum(0, -17 - Z) * .24 + 1.2 * ss(-46, -56, X) + 1.4 * ss(36, 46, X)
hill += ss(.4, 5, walk) * ss(-5, -9, Z) * hillw * .9 + ss(.6, 4, walk) * ss(1.2, 3, S) * (.12 + .5 * hillw).clip(-.05, .4)
hill = np.where((np.abs(X - 4) < 6) & (np.abs(Z + .5) < 5), np.maximum(hill, .70), hill)
# 岸：有的地方缓、有的地方陡；水下先浅后深
run = 1.0 + .5 * np.sin(X * .37 + 1) + .25 * np.sin(Z * .9)
run = np.where((X > -8) & (X < 9) & (Z > -1) & (Z < 4), .45, run)      # 桥头、茶楼前沿收得陡些，和老平台接上
H = np.where(S > 0, .02 + (hill - .02) * ss(-.1, 1, S / run), np.maximum(-1.45, .02 + S * .42 - .02 * S * S))
# 瀑布上头的溪沟，瀑布脚下的深潭
b = np.abs(X - FALL_X - .35 * np.sin(Z * .35)); up = Z < FALL_Z
H = np.where(up, hill - 1.05 * (1 - ss(.75, 2.1, b)), H)
H = np.where((Z >= FALL_Z) & (Z < -8) & (b < 2.2), np.minimum(H, -.7 + 9 * ss(1.3, 2.2, b)), H)
S = np.where(up, b - 1.35, S); S = np.where((Z >= FALL_Z) & (Z < -8), np.minimum(S, b - 1.7), S)
# 听水石：石面 0.80 平，底下的地略低
st = np.hypot((X - STONE[0]) / 1.95, (Z - STONE[1]) / 1.25); stone = (st - 1) * 1.25
H = np.where(st < 1.15, np.minimum(H, .55), H)
W = np.maximum(walk, .55 - S); W = np.minimum(W, stone + .1)
for x, z, a, c in SOLID: W = np.maximum(W, -np.maximum(np.abs(X - x) - a, np.abs(Z - z) - c))
for x0, x1, z0, z1 in JETTY: W = np.minimum(W, np.maximum(np.maximum(x0 - X, X - x1), np.maximum(z0 - Z, Z - z1)) + .12)
W = np.where(X < -39.8, np.maximum(W, -4.6 - Z), W)   # 出了门楼走几步就到头
W = np.where((np.abs(Z + 16.4) < 1.2) & (np.abs(X - FALL_X) < 2.6), np.minimum(W, np.abs(Z + 16.4) - .6), W)   # 独木桥


def at(T, x, z):
    fx, fz = (x - X0) / STEP, (z - Z0) / STEP; i, j = int(np.clip(fx, 0, T.shape[1] - 2)), int(np.clip(fz, 0, T.shape[0] - 2)); fx -= i; fz -= j
    a, b_, c, d = T[j, i], T[j, i + 1], T[j + 1, i + 1], T[j + 1, i]
    return float(a + (b_ - a) * fx + (c - b_) * fz if fx >= fz else a + (c - d) * fx + (d - a) * fz)


# ---------------------------------------------------------------- 植物
rnd = random.Random(102); U = rnd.uniform; plants = {"tree": [], "wood": [], "bed": []}; taken = {}


def put(kind, t, x, z, s, gap, y=None):
    c = (int(x // 3), int(z // 3))
    if any(math.dist((x, z), q[:2]) < (gap + q[2]) * .5 for i in (-1, 0, 1) for j in (-1, 0, 1) for q in taken.get((c[0] + i, c[1] + j), [])): return False
    taken.setdefault(c, []).append((x, z, gap)); r = .8 if kind != "bed" else .25
    if y is None: y = min(at(H, x + a, z + b_) for a, b_ in ((0, 0), (r, 0), (-r, 0), (0, r))) - .03
    plants[kind].append([t, round(x, 2), round(z, 2), round(y, 2), round(s, 2), rnd.randrange(360)]); return True


def solid(x, z, g, south=0.): return any(abs(x - a) < w + g and -d - g < z - b_ < d + g + south for a, b_, w, d in SOLID) or math.hypot((x - STONE[0]) / (1.95 + g), (z - STONE[1]) / (1.25 + g + south)) < 1


def rocky(x, z, g): return any(abs(x - r[0]) < r[2] / 2 + g and abs(z - r[1]) < r[3] / 2 + g for r in ROCKS)


def slope(x, z): v = [at(H, x + a, z + b_) for a, b_ in ((1, 0), (-1, 0), (0, 1), (0, -1))]; return max(v) - min(v)


def view(x, z):
    """高树种在这里挡不挡镜头：2 正挡着路或房子，不种；1 边上可能扫到，单棵种、会淡出；0 不挡。"""
    out = 0
    for s in range(1, 20):
        for dx in (0, -2.4, 2.4, -4.8, 4.8):
            if abs(dx) > 1.6 + .24 * max(0, 21.5 - s): continue
            if at(W, x + dx, z - s) < .2:
                if s <= 7 and abs(dx) < 3: return 2
                out = 1
        if s < 7 and solid(x, z - s, .4): return 2
    # 听水石和渡口是演戏的地方，前头整片让开；瀑布也不能挡
    if -13.5 < x < -2 and -6 < z < 14 or 17 < x < 35 and -1 < z: return 2
    return out


FIELD = (-36, -28.5, 4.6, 9.4)
for t, x, z, s in (("fol_willow_weeping", 20.1, -.9, .92), ("fol_willow_bank", 35.4, 3.0, 1.), ("fol_willow_weeping", -27.6, -4.4, 1.), ("fol_willow_bank", 3.0, -8.2, .9), ("fol_maple_lean", -11.6, -9.4, .8), ("fol_pine_gnarled", 26.8, -4.6, .9), ("fol_pine_gnarled", -8.4, -14.6, .85)): put("tree", t, x, z, s, 2.6)
PINE = ["fol_pine_tall", "fol_fir_slender", "fol_pine_tall", "fol_fir_spire", "fol_pine_young", "fol_pine_gnarled", "fol_maple_full"]
for n in range(16000):
    x, z = U(-60, 52), U(-44, 24); s_, w_ = at(S, x, z), at(W, x, z)
    if s_ < 1.4 or w_ < 1.4 or solid(x, z, 1.5) or rocky(x, z, .5) or slope(x, z) > 2.2 or FIELD[0] - 1 < x < FIELD[1] + 1 and FIELD[2] < z < FIELD[3] + 1: continue
    v = view(x, z)
    if v == 2 or -3 < x < 3 and -12 < z < -5: continue
    bam = x < -20 and -13 < z < -3 or -50 < x < -42 or 8 < x < 14 and -10 < z < -4
    t, g, s = ("bamboo_cluster", 1.9, U(.75, 1.05)) if bam else (rnd.choice(PINE), 2.7, U(.86, 1.12))
    put("wood" if v == 0 else "tree", t, x, z, s, g)
SHADE = ["fol_fern_broad", "fol_bush_sprawl", "fol_fern_small", "fol_bush_round", "fol_tallgrass_clump", "fol_fern_broad", "fol_bush_berry", "fol_wildflower_white"]
LOW = ["fol_fern_small", "fol_wildflower_white", "fol_tallgrass_clump", "fol_wildflower_gold", "fol_fern_small"]
for n in range(60000):
    x, z = U(-60, 52), U(-40, 24); s_, w_ = at(S, x, z), at(W, x, z)
    if s_ < .35 or w_ < .45 or solid(x, z, .15, .35) or rocky(x, z, 0) or FIELD[0] < x < FIELD[1] and FIELD[2] < z < FIELD[3]: continue
    if any(x0 - .5 < x < x1 + .5 and z0 - .5 < z < z1 + .5 for x0, x1, z0, z1 in JETTY + DOCK): continue
    if s_ < 1.5 and rnd.random() < .45: put("bed", "fol_tallgrass_reed", x, z, U(.7, 1.0), .8); continue
    if w_ > 6 and rnd.random() < .35: continue
    put("bed", rnd.choice(LOW if w_ < 1.0 or -12 < x < -5 and z > -6 else SHADE), x, z, U(.85, 1.2), .74)
for r in range(5):                              # 菜地：五垄，菜和葱隔着种
    x = FIELD[0] + .4
    while x < FIELD[1] - .3: put("bed", ("fol_bush_round", "fol_fern_small")[r % 2], x, 5.2 + r * .9, (.34, .62)[r % 2] * U(.85, 1.15), .3); x += U(.5, .62)
for n in range(5000):                          # 水里的芦苇：成片，让开桥、栈桥和船
    x, z = U(-58, 50), U(-2, 24); s_ = at(S, x, z)
    if not -1.7 < s_ < .2 or math.sin(x * .55 + 1.3) + .5 * math.sin(x * 1.7) < .15: continue
    if -9.5 < x < 9.5 and z < 6 or 18.4 < x < 34.5 and z < 13: continue
    put("bed", "fol_tallgrass_reed", x, z, U(.85, 1.2), .62, max(at(H, x, z), -.35) - .05)

for t in plants["bed"]:                        # 桥头西边是演戏的地方，镜头前不留高草，换成矮的
    if -15.8 < t[1] < -6.5 and 3.6 < t[2] < 8.6 and t[0] in ("fol_tallgrass_reed", "fol_tallgrass_clump", "fol_bush_round"): t[0] = "fol_fern_small"
# ---------------------------------------------------------------- 岸边散石、坡上石板
stones = []                                    # 件名、x、y、z、转角、三个方向的缩放
for n in range(16000):
    x, z = U(-50, 44), U(-31, 17); s_, w_ = at(S, x, z), at(W, x, z)
    if not -.75 < s_ < .45 or w_ < .3 or any(x0 - .4 < x < x1 + .4 and z0 - .4 < z < z1 + .4 for x0, x1, z0, z1 in JETTY + DOCK) or abs(x + 3.2) < 3.1 and .3 < z < 2.9: continue
    near_fall = math.hypot(x + 4, z + 9) < 7
    if rnd.random() > (.95 if near_fall else .16 + .34 * (math.sin(x * .6) > .35)): continue
    k = U(.30, .85) * (1.15 if near_fall else 1)
    if any(math.dist((x, z), (q[1], q[3])) < (k + q[6]) * .62 for q in stones): continue
    stones.append([rnd.choice(["WK_Boulder_A", "WK_Boulder_B"]), round(x, 2), round(at(H, x, z) + .02, 2), round(z, 2), rnd.randrange(360), round(k, 2), round(k * .85, 2), round(k, 2)])
for line in (LOOP, SPUR):                      # 陡的地方垫石板
    acc = 0.
    for a, b_ in zip(line, line[1:]):
        L = math.dist(a, b_); acc += L
        if abs(at(H, *a) - at(H, *b_)) / max(L, .01) < .16 or acc < .62: continue
        acc = 0.; x, z = b_[0] + U(-.1, .1), b_[1] + U(-.05, .05)
        if abs(x - FALL_X) > 3.2: stones.append([rnd.choice(["WK_Slab_A", "WK_Slab_B", "WK_Slab_C"]), round(x, 2), round(at(H, x, z) + .05, 2), round(z, 2), round(math.degrees(math.atan2(b_[0] - a[0], b_[1] - a[1])) + U(-12, 12)), round(U(1.0, 1.4), 2), 1.4, round(U(.55, .72), 2)])

# 后山土地庙背后敞开（看板 #132）：过了崖沿直落下去，往北看得见湖和远山。草木石头先按原样种完再拿掉，别处一棵不变
def opened(x, z): return ss(-24.5 - .5 * np.maximum(0, -18 - z), -22 - .5 * np.maximum(0, -18 - z), x) * (1 - ss(-8.6, -6.9, x)) * (1 - ss(-19.8, -18.0, z))
H = H + (-8 - H) * opened(X, Z)
level = lambda x, z: all(opened(x + a, z + c) == 0 for a in (-.6, .6) for c in (-.6, .6))
for kind in plants: plants[kind] = [q for q in plants[kind] if level(q[1], q[2]) and not (kind != "bed" and -24 < q[1] < -7 and q[2] < -16.2)]
stones = [q for q in stones if level(q[1], q[3])]
MOVED = {(-13.6, -20.6): (-9.2, -22.6, 8.4, 3.6, 5.3, 82), (-9.6, -26): (-8.6, -30.8, 9, 4, 7.6, 84)}   # 挡在口子上的两块崖壁挪到溪沟这边，贴着陡坡；第五个数先写顶面高度
MOVED = {k: (*r[:4], r[4] - at(H, r[0], r[1]), r[5]) for k, r in MOVED.items()}
ROCKS = [MOVED.get(r[:2], r) for r in ROCKS]
# 溪沟西边那面陡坡光秃秃的，贴一排高低不一的崖壁，一块比一块高
ROCKS += [(x, z, w, d, top - at(H, x, z), r) for x, z, w, d, top, r in [(-8.0, -19.6, 3.4, 2.6, 4.6, 20), (-8.3, -26.6, 6.0, 3.4, 7.0, 78), (-7.8, -34.6, 7.0, 4.0, 9.4, 86)]]
pts = lambda line, half, tol=.16: simplify([(x, z, half) for x, z in line], tol)


def simplify(p, tol):                          # 折线抽稀，着色器里点越少越快
    if len(p) < 3: return p
    (ax, az, _), (bx, bz, _) = p[0], p[-1]; L = math.dist(p[0][:2], p[-1][:2]) or 1e-9
    d = [abs((bx - ax) * (az - q[1]) - (ax - q[0]) * (bz - az)) / L for q in p[1:-1]]; k = max(range(len(d)), key=d.__getitem__) + 1
    return [p[0], p[-1]] if d[k - 1] < tol else simplify(p[:k + 1], tol)[:-1] + simplify(p[k:], tol)


PATHS = [pts(ROAD, 1.05), pts(LOOP, .62), pts(SPUR, .62)] + [[(x - a * .62, z, b_ * .62), (x + a * .62, z, b_ * .62)] for x, z, a, b_ in YARDS] + [[(FIELD[0] + .1, 5.2 + r * .9, .22), (FIELD[1] - .1, 5.2 + r * .9, .22)] for r in range(5)]
enc = lambda T: base64.b64encode(np.clip(np.round(T * 1000), -32000, 32000).astype("<i2").tobytes()).decode()
data = {"_说明": "由 assets_build/102_cuihu_village/build_ground.py 生成，不要手改", "x0": X0, "z0": Z0, "step": STEP, "nx": len(gx), "nz": len(gz), "h": enc(H), "s": enc(S), "w": enc(W),
        "paths": [[[round(v, 2) for v in q] for q in p] for p in PATHS], "plants": plants, "stones": stones, "rocks": [[x, z, w, d, round(at(H, x, z) + up_, 2), yaw] for x, z, w, d, up_, yaw in ROCKS],
        "solid": SOLID}
json.dump(data, open(OUT, "w"), ensure_ascii=False, separators=(",", ":"))
print("格点", H.shape, "单棵树", len(plants["tree"]), "成林", len(plants["wood"]), "矮丛", len(plants["bed"]), "石头", len(stones), "路点", [len(p) for p in PATHS], "%.0f KB" % (os.path.getsize(OUT) / 1024))
