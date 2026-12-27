"""武当后山布局（只出图，还没建模）。单位米；x 向东，z 向南，y 向上；原点在三岔路口南边一点。
跑：python3 layout_wild.py 写出 layout_wild.json；graybox.gd 出灰模；draw_wild.py <灰模目录> <输出 jpg> 出图"""
import json, math, os, random

HERE = os.path.dirname(os.path.abspath(__file__))
FLOOR, LEAF, ROCKY, DAMP, NEEDLE, DIRT = "#5d7a4e", "#7f9455", "#8f8f80", "#6f8f6a", "#9a8a58", "#a88c66"


def blob(x, z, rx, rz, y, c, label="", seed=0, edge=0.10):
    pts = []
    for i in range(28):
        t = i * math.tau / 28
        k = 1 + edge * (math.sin(3 * t + seed) + .6 * math.sin(5 * t + seed * 2.1))
        pts.append([round(x + rx * k * math.cos(t), 2), round(z + rz * k * math.sin(t), 2)])
    return {"k": "poly", "pts": pts, "y": y, "c": c, "label": label, "x": x, "z": z}


def path(y0, y1, *pts, w=1.7):
    return {"k": "trail", "pts": [list(p) for p in pts], "y0": y0, "y1": y1, "w": w, "c": DIRT}


def rock(x, z, w, d, h, y=0.0):
    part = "WK_Cliff_B" if h > 6 else "WK_Cliff_A" if h > 3 else "WK_Boulder_A"
    return {"k": "cliff", "part": part, "x": x, "z": z, "w": w, "d": d, "h": h + 1.2, "y0": y - 1.2}


AREAS = [  # 能走的空地：x z 半宽 半深 高度
    blob(-22, -6.5, 8.2, 5.4, 0.9, LEAF, "", 1), blob(-19, -23.5, 7.4, 3.0, 3.6, ROCKY, "", 2),
    blob(1.5, -16, 8.6, 4.4, -0.8, DAMP, "", 3), blob(28, -8, 8.4, 5.4, 1.6, NEEDLE, "", 4), blob(0, 3, 3.4, 2.6, 0.0, LEAF, "", 5),
]
TRAILS = [
    path(0, 0, (0, 14.6), (0.5, 9), (0, 3)),
    path(0, .9, (0, 3), (-7, 2.2), (-12, -1.5), (-17, -4.5)),
    path(.9, 3.6, (-26, -9.5), (-29, -14), (-27.5, -19), (-23, -22)),
    path(3.6, -.8, (-14, -23), (-9.5, -22), (-7.5, -18.5), (-4.5, -17)),
    path(0, -.8, (0, 3), (1.8, -3), (-1.2, -8), (1.0, -13)),
    path(-.8, 1.6, (8, -17), (14.2, -18.5), (19.5, -18), (24, -12)),
    path(0, 1.6, (0, 3), (8, 4.2), (15.4, 3), (21, 0), (25, -5)),
    path(1.6, .4, (29.5, -4), (32, 3), (31, 9), (33, 14.6)),
]
TRAILS[5]["gap"], TRAILS[6]["gap"] = (15.0, -18.3), (16.2, 2.8)
STREAM = [(8, -25), (12.4, -22.6), (15.4, -17), (14.6, -10), (17, -4), (16.4, 3), (19, 9), (18, 17)]


def near_line(p, pts):
    best = 99.0
    for (ax, az), (bx, bz) in zip(pts, pts[1:]):
        dx, dz = bx - ax, bz - az
        t = max(0, min(1, ((p[0] - ax) * dx + (p[1] - az) * dz) / (dx * dx + dz * dz)))
        best = min(best, math.dist(p, (ax + dx * t, az + dz * t)))
    return best


def inside(p, pts, grow=0.0):
    cx, cz = sum(q[0] for q in pts) / len(pts), sum(q[1] for q in pts) / len(pts)
    d = math.dist(p, (cx, cz)); a = math.atan2(p[1] - cz, p[0] - cx)
    q = min(pts, key=lambda q: abs(math.remainder(math.atan2(q[1] - cz, q[0] - cx) - a, math.tau)))
    return d < math.dist(q, (cx, cz)) + grow


POOL = blob(1.5, -25.6, 8.2, 5.2, -1.15, "#4f8085", "", 6, .07)
ROCKS = [rock(-29, -28.5, 9, 4, 8, 1), rock(-20, -30, 11, 4.5, 9.5, 1), rock(-11, -31, 8, 5, 9, 0), rock(-4.6, -34, 8, 4, 10, -1.5), rock(8.6, -34, 8, 4, 9.5, -1.5), rock(2, -36.5, 9, 3, 9, -1.5),
         rock(16, -31, 8, 5, 7.5, -1), rock(-34, -8, 4, 8, 5), rock(-31, -21, 4, 6, 5.5), rock(25, -21, 7, 4, 4.2), rock(35, -17, 6, 4, 4.4), rock(-9.3, -26.2, 3, 2.4, 3.4, 0),
         rock(-15.6, -10.8, 2.6, 1.8, 1.8, .6), rock(9.2, -11.8, 2.4, 1.6, 1.5, -.8), rock(20.4, -11.6, 2.2, 1.6, 1.4, 1), rock(-3.6, 5.2, 1.6, 1.2, .9), rock(-6.8, -24.5, 2.2, 1.6, 1.2, -1), rock(9.8, -22.0, 2.0, 1.4, 1.0, -1)]


def forest():
    """密林：空地、路、水边让开；空地南边（靠镜头）只留矮灌木，不挡人。"""
    rnd, out, taken = random.Random(82), [], []
    lines = [t["pts"] for t in TRAILS]
    for n in range(5200):
        p = (rnd.uniform(-41, 41), rnd.uniform(-42, 18))
        if any(inside(p, a["pts"], .9) for a in AREAS + [POOL]) or min(near_line(p, l) for l in lines) < 1.5 or near_line(p, STREAM) < 1.5: continue
        if any(abs(p[0] - r["x"]) < r["w"] * .55 and abs(p[1] - r["z"]) < r["d"] * .7 for r in ROCKS): continue
        blocks = any(inside((p[0], p[1] - s), a["pts"], .3) for a in AREAS for s in (1.5, 3, 4.5, 6, 7.5, 9, 10.5, 12)) or any(near_line((p[0], p[1] - s), l) < 1.2 for l in lines for s in (1, 2.2, 3.6, 5, 6.5, 8))
        if inside((p[0], p[1] - 4), POOL['pts'], 1) or inside((p[0], p[1] - 8), POOL['pts'], -1): blocks = True  # 水面前头也只留矮的
        if abs(p[0]) < 5 and p[1] > 6: blocks = True
        big = not blocks and len(out) % 3 != 0
        gap = 2.1 if big else 1.15
        if any(math.dist(p, q) < (gap + g) * .5 for q, g in taken): continue
        west, east = p[0] < -9, p[0] > 18
        if big: t = rnd.choice(["fol_fir_spire", "fol_fir_slender", "fol_fir_spire", "fol_maple_lean"] if west else ["fol_pine_tall", "fol_pine_gnarled", "fol_pine_tall"] if east else ["fol_fir_slender", "fol_willow_bank", "fol_pine_young", "fol_fir_spire"])
        else: t = rnd.choice(["fol_bush_round", "fol_bush_sprawl", "fol_fern_broad", "fol_bush_berry", "fol_tallgrass_clump"] if not (-9 <= p[0] <= 18) else ["fol_fern_broad", "fol_tallgrass_reed", "fol_bush_sprawl", "fol_fern_small"])
        y = height(p)
        taken.append((p, gap)); out.append({"k": "tree", "x": round(p[0], 1), "z": round(p[1], 1), "y0": round(y, 2), "t": t, "r": 1.7 if big else .7, "big": big})
    return out


def height(p):
    """粗略山坡：离哪块空地近就靠近它的高度，往北往两边抬高。"""
    w = [(1 / (.5 + max(0, math.dist(p, (a["x"], a["z"])) - 6)) ** 2, a["y"]) for a in AREAS]
    y = sum(k * v for k, v in w) / sum(k for k, _ in w)
    wet = min(near_line(p, STREAM) - 1.4, math.dist(p, (POOL['x'], (p[1] - POOL['z']) * 1.5 + POOL['z'])) - 7.6)
    if wet < 2: y = min(y, -1.9 + max(0, wet) * 1.0)  # 水底挖下去
    return y + max(0, -30 - p[1]) * .35 + max(0, abs(p[0]) - 33) * .3


def herb(kind, *ps): return [{"k": "herb", "x": x, "z": z, "y0": y, "kind": kind} for x, z, y in ps]


ROUTES = [t["pts"] for t in TRAILS[:7]]
MAP = {"id": "wild", "bounds": [-40, 40, -40, 17], "items": [
    {"k": "ground"}, *AREAS, *TRAILS, POOL, {"k": "stream", "pts": [list(p) for p in STREAM], "w": 2.2, "y": -.9},
    {"k": "fall", "x": 2.0, "z": -30.8, "w": 2.4, "y0": -1.2, "y1": 8.0}, *ROCKS, *forest(),
    {"k": "gate2", "x": 0, "z": 12.6, "y0": 0}, {"k": "bridge", "x": 15.0, "z": -18.3, "l": 4.6, "w": 1.3, "y0": .2, "log": True}, {"k": "bridge", "x": 16.2, "z": 2.8, "l": 4.4, "w": 1.9, "y0": .55, "log": False},
    {"k": "hut", "x": 33.2, "z": -11.6, "y0": 1.6}, {"k": "post", "x": 2.4, "z": 1.0, "y0": 0},
    *herb("lotus", (-23.4, -25.4, 3.6), (-18.6, -25.8, 3.6), (-14.2, -25.0, 3.6)), *herb("snake", (-5.8, -19.4, -.8), (7.8, -20.4, -.8), (9.6, -14.4, -.8)), *herb("wood", (35.2, -6.0, 1.6), (22.0, -4.6, 1.6)),
], "views": [["从后院推开柴门进山", 0, 9.0, 0], ["险林：老杉树围着的空地", -22, -5.6, .9], ["采参崖坡，爬石阶上来", -19, -23.0, 3.6], ["寒潭：瀑布底下的水边", 1.5, -15.4, -.8], ["独木桥，过溪去松岭", 14.6, -18.4, .3], ["松岭：猎户棚前的空地", 27.6, -7.2, 1.6]]}

if __name__ == "__main__":
    for it in MAP["items"]:
        if it["k"] == "ground":
            it["grid"] = [[round(min(height((x, z)), *( [height((x, z))] )) - .12, 2) for x in range(-46, 47, 2)] for z in range(-48, 25, 2)]
    L = lambda pts: sum(math.dist(a, b) for a, b in zip(pts, pts[1:]))
    n = [L(t["pts"]) for t in TRAILS]
    loop = n[1] + 9 + n[2] + 10 + n[3] + 13 + n[5] + 8 + n[6]
    print("路长", [round(v) for v in n], "一圈", round(loop), "树", sum(1 for i in MAP["items"] if i["k"] == "tree" and i["big"]), "灌木", sum(1 for i in MAP["items"] if i["k"] == "tree" and not i["big"]))
    json.dump([MAP], open(os.path.join(HERE, "layout_wild.json"), "w"), ensure_ascii=False)
