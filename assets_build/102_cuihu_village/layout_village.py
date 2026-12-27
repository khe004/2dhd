"""翠湖扩建的粗模数据：形状取自 draw_layout.py，加上高低、植被和镜头。python3 layout_village.py <输出 json>"""
import json, math, random, sys
from draw_layout import WEST, EAST, MAIN, LOOP, SPUR, HOUSES, inside, near, length, WALK_SPEED

GX0, GX1, GZ0, GZ1, STEP = -62, 52, -40, 26, .5
FALL_X, FALL_Z = -3.65, -12.6
YARDS = [(-18, 1.9, 7.2, 4.2), (25, 2.9, 4.8, 2.8), (-8.7, -5.6, 2.1, 1.5)]
ROAD = MAIN + [(-46 - i, .4 + .12 * i) for i in range(1, 16)]  # 村口外再画一段
PATHS = LOOP + SPUR
LAND = .67
ss = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(max(0, min(1, (v - a) / (b - a))))
yard = lambda p: min(math.hypot((p[0] - x) / a, (p[1] - z) / b) for x, z, a, b in YARDS)


def land(p): return inside(p, WEST) or inside(p, EAST)


def hill(x, z):
    """北坡：z=-8 起坡，到 -15 高出 3.6 米，再往北缓升；两头的地也略抬。"""
    y = LAND + 3.6 * ss(-7.5, -15, z) + max(0, -17 - z) * .22 + .25 * math.sin(x * .31) * math.sin(z * .27) * ss(-6, -11, z)
    return y + 1.2 * ss(-46, -56, x) + 1.4 * ss(34, 44, x)


EDGE = WEST + EAST


def ground(x, z):
    if abs(x - FALL_X) < 2.6 and z < FALL_Z:  # 瀑布上头的溪沟
        return hill(x, z) - 1.0 * (1 - ss(.8, 2.2, abs(x - FALL_X)))
    if not land((x, z)): return -1.3
    d = min(math.dist((x, z), q) for q in EDGE) if z > -14 else 9
    return min(hill(x, z), -.25 + d * 1.5) if d < .9 else hill(x, z)


def color(x, z, y):
    if y < .3: return "#6d6a52"
    d, l, k = near((x, z), ROAD[7:]), near((x, z), PATHS), yard((x, z))
    n = .28 * math.sin(x * 2.1 + z) + .22 * math.sin(z * 2.9 - x * 1.3)
    if d + n < 1.35 or k + n * .16 < .95: return "#a88f6a" if yard((x, z)) > .3 or (int(x * 2) + int(z * 2)) % 5 else "#a08862"
    if l + n < .85: return "#9a8765"
    if min(d - 1.35, (k - .95) * 4, l - .85) + n < .5: return "#83895a"
    return ["#68874c", "#6f8f52", "#61804a"][(int(x * 1.1 + 200) * 7 + int(z * 1.3 + 90) * 3) % 3]


def plants():
    rnd, out, taken = random.Random(102), [], {}
    def put(t, x, z, s, gap, y=None):
        c = (int(x // 3), int(z // 3))
        if any(math.dist((x, z), q[:2]) < (gap + q[2]) * .5 for i in (-1, 0, 1) for j in (-1, 0, 1) for q in taken.get((c[0] + i, c[1] + j), [])): return
        taken.setdefault(c, []).append((x, z, gap)); out.append({"t": t, "x": round(x, 2), "z": round(z, 2), "y": round(ground(x, z) if y is None else y, 2), "s": round(s, 2)})
    for x, z in ((20.2, -.4), (32.6, 5.4), (-27.5, -4), (.4, -6.8)): put("fol_willow_weeping", x, z, 1, 3)
    for n in range(48000):
        x, z = rnd.uniform(-58, 48), rnd.uniform(-34, 22); p = (x, z)
        if not land(p) or abs(x - FALL_X) < 1.9 and z < -9 or ground(x, z) < .5: continue
        d, l, k = near(p, ROAD[7:]), near(p, PATHS), yard(p)
        if d < 1.6 or l < 1.1 or k < 1.06 or -36 < x < -28.5 and 4.6 < z < 9.4 or 1 < x < 9 and -4.6 < z < 3: continue
        if any(abs(x - a) < w / 2 + .9 and -h / 2 - 1.2 < z - b < h / 2 + .7 for a, b, w, h, _ in HOUSES): continue
        # 树不能种在路、空地、门前的南边：镜头在南面 21 米
        block = any(near((x, z - s), ROAD) < 1.6 or near((x, z - s), PATHS) < 1.4 or yard((x, z - s)) < 1.1 for s in (1, 2.5, 4, 6, 8, 10.5, 13, 16)) or any(abs(x - a) < w / 2 + .6 and 0 < z - b < 5 for a, b, w, h, _ in HOUSES)
        if n < 9000:  # 先种树，再用矮的填满
            if block: continue
            if x < -20 and z < -3 or x < -50: put("bamboo_cluster", x, z, rnd.uniform(.55, .8), 2.1)
            else: put(rnd.choice(["fol_pine_tall", "fol_pine_gnarled", "fol_maple_sapling", "fol_fir_slender", "fol_pine_young"]), x, z, rnd.uniform(.85, 1.1), 3.1)
        else:
            shore = min(math.dist(p, q) for q in EDGE) < 1.8 and z > -6
            put(rnd.choice(["fol_fern_small"] if shore and -11 < x < -5 else ["fol_tallgrass_reed", "fol_tallgrass_clump", "fol_fern_small"] if shore else ["fol_bush_round", "fol_bush_sprawl", "fol_fern_broad", "fol_tallgrass_clump", "fol_wildflower_white", "fol_wildflower_gold", "fol_bush_berry", "fol_fern_small"]), x, z, rnd.uniform(.7, 1.1), .78)
    for x, z, w in ((7, 17.6, 3), (-15, 17, 2.2), (26, 18.4, 2.6)):  # 湖心小洲
        for _ in range(16): put("fol_tallgrass_reed", x + rnd.gauss(0, w / 2), z + rnd.gauss(0, .5), rnd.uniform(.9, 1.2), .5, .05)
    for q in EDGE[::2]:  # 岸边水里的芦苇
        if q[1] > 3 and not -11 < q[0] < -5 and not (22 < q[0] < 30) and not (3 < q[0] < 8) and rnd.random() < .75: put("fol_tallgrass_reed", q[0] + rnd.uniform(-.4, .4), q[1] + rnd.uniform(.3, 1.2), rnd.uniform(.8, 1.1), .7, -.1)
    return out


VIEWS = [  # 名字、站位、同框的人（精灵、x、z、朝向行、脚下高度）
    ["1 渡口靠岸", 24.9, 8.4, .74, [["npc_ly_elder_man", 26.5, 8.4, 0, .74], ["npc_envoy", 25.6, 10.2, 0, .74]]],
    ["搬药箱，沿湖岸往西", 15.6, 2.6, LAND, [["npc_ly_townswoman", 18.6, .9, 0, LAND], ["npc_civ_03", 12.8, 1.4, 0, LAND]]],
    ["过茶楼和石拱桥", .5, 1.6, .72, [["npc_envoy", 3.0, 1.4, 0, .75]]],
    ["2 车马场装车", -16.6, 2.6, LAND, [["npc_zhao", -18.2, 2.6, 0, LAND], ["npc_zhou", -20.2, 2.6, 0, LAND]]],
    ["3 黑衣人收钱", -20.8, 3.9, LAND, [["enemy_heifeng_blade_walk", -22.6, 3.9, 0, LAND], ["npc_ly_elder_man", -19.2, 3.9, 0, LAND], ["npc_zhou", -18, 2.4, 0, LAND]]],
    ["4 听水石学吐纳", -9.4, -5.4, .75, [["npc_envoy", -7.6, -5.4, 0, .75]]],
    ["北坡：独木桥，脚下是瀑布", -3.6, -16.4, "log", []],
    ["北坡：土地庙", -14.6, -14.4, None, []],
    ["6 桥头拦路", -7.6, 2.4, LAND, [["enemy_heifeng_blade_walk", -9.4, 2.4, 0, LAND]]],
    ["西村口，去黑风官道", -40.4, 2.2, LAND, []],
]

if __name__ == "__main__":
    nx, nz = int((GX1 - GX0) / STEP) + 1, int((GZ1 - GZ0) / STEP) + 1
    H = [[round(ground(GX0 + i * STEP, GZ0 + j * STEP), 2) for i in range(nx)] for j in range(nz)]
    C = [[color(GX0 + i * STEP, GZ0 + j * STEP, H[j][i]) for i in range(nx)] for j in range(nz)]
    log = round(hill(-3.6 - 2.6, -16.4) + .1, 2)
    fix = lambda x, z, y: log if y == "log" else round(ground(x, z), 2) if y is None else y
    V = [[n, x, z, fix(x, z, y), [[a, b, c, r, fix(b, c, h)] for a, b, c, r, h in who]] for n, x, z, y, who in VIEWS]
    P = plants()
    slope = max((abs(ground(*a) - ground(*b)) / math.dist(a, b), a) for a, b in zip(LOOP, LOOP[1:]) if abs(a[0] - FALL_X) > 3.2 and abs(b[0] - FALL_X) > 3.2)
    print("植物", len(P), "主路 %.0f 米 %.0f 秒" % (length(MAIN), length(MAIN) / WALK_SPEED), "小路最陡 %.0f 度，在" % math.degrees(math.atan(slope[0])), [round(v) for v in slope[1]], "独木桥高", log)
    json.dump({"x0": GX0, "z0": GZ0, "step": STEP, "h": H, "c": C, "plants": P, "views": V, "log": log, "fall": [FALL_X, FALL_Z, round(hill(FALL_X, FALL_Z) - .45, 2)], "brook": [[z, round(hill(FALL_X, z) - .45, 2)] for z in [FALL_Z - .5 * i for i in range(50)]],
               "ys": {"%g,%g" % (h[0], h[1]): round(ground(h[0], h[1]), 2) for h in HOUSES}}, open(sys.argv[1], "w"))
