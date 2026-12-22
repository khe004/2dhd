"""检查布局：默认跟随镜头下侠客会不会被挡、交互点和出入口走不走得到。python3 check_layout.py"""
import collections, math, sys
from layout_data import MAPS
DIST, PITCH, LOOK, STEP = 22.8, math.radians(19), 1.1, .4


def solids(m):
    """[(x0,x1,y0,y1,z0,z1,名字,挡路)]"""
    s = []
    def add(x0, x1, y0, y1, z0, z1, n, block=True): s.append((x0, x1, y0, y1, z0, z1, n, block))
    for o in m["items"]:
        k = o["k"]
        if k == "box" and o["y1"] - o["y0"] > .5: add(o["x0"], o["x1"], o["y0"], o["y1"], o["z0"], o["z1"], o["label"] or "墙台", False)
        if k == "house":
            v, h, y = o["over"], o["y0"] + o["h"], o["y0"]
            add(o["x0"], o["x1"], y, h, o["z0"], o["z1"], o["label"])
            zc = (o["z0"] + o["z1"]) / 2; top = 2.4 if not o["two"] else 5.2
            for i in range(6): f = i / 6; add(o["x0"] - v, o["x1"] + v, h + top * f, h + top * (i + 1) / 6, (o["z0"] - v) * (1 - f) + zc * f, (o["z1"] + v) * (1 - f) + zc * f, o["label"], False)
        if k == "prop": add(o["x"] - o["w"] / 2, o["x"] + o["w"] / 2, o["y0"], o["y0"] + o["h"], o["z"] - o["d"] / 2, o["z"] + o["d"] / 2, o["label"] or "小物", o["solid"])
        if k == "lamp": add(o["x"] - .27, o["x"] + .27, o["y0"], o["y0"] + 1.05, o["z"] - .27, o["z"] + .27, "石灯")
        if k == "banner": add(o["x"] - .1, o["x"] + .8, o["y0"] + 1.6, o["y0"] + 3, o["z"] - .1, o["z"] + .1, "布幌", False)
        if k == "rail": add(min(o["x0"], o["x1"]) - .1, max(o["x0"], o["x1"]) + .1, o["y0"], o["y0"] + .8, min(o["z0"], o["z1"]) - .1, max(o["z0"], o["z1"]) + .1, "石栏")
        if k == "tree":
            q = o["r"] * .7; add(o["x"] - .3, o["x"] + .3, o["y0"], o["y0"] + 2, o["z"] - .3, o["z"] + .3, "树"); add(o["x"] - q, o["x"] + q, o["y0"] + o["h"] * .32, o["y0"] + o["h"], o["z"] - q, o["z"] + q, "树冠", False)
        if k == "citygate":
            for sx in (-1, 1): a, b = sorted((o["x"] + sx * o["open"] / 2, o["x"] + sx * o["w"] / 2)); add(a, b, -1, o["h"], o["z"] - o["d"] / 2, o["z"] + o["d"] / 2, o["label"])
            add(o["x"] - o["w"] / 2, o["x"] + o["w"] / 2, o["h"] * .75, o["h"] + (5 if o["tower"] else 0), o["z"] - o["d"] / 2, o["z"] + o["d"] / 2, o["label"], False)
        if k == "paifang":
            for q in (-.5, -.29, .29, .5): add(o["x"] + o["w"] * q - .25, o["x"] + o["w"] * q + .25, 0, o["clear"], o["z"] - .25, o["z"] + .25, o["label"])
            add(o["x"] - o["w"] / 2, o["x"] + o["w"] / 2, o["clear"], o["h"], o["z"] - .5, o["z"] + .5, o["label"], False)
        if k == "stall": add(o["x"] - 1.6, o["x"] + 1.6, 0, .65, o["z"] - .1, o["z"] + .8, o["label"]); add(o["x"] - 1.7, o["x"] + 1.7, 2.1, 2.6, o["z"] - 1.2, o["z"] + 1, o["label"], False)
        if k == "awning": add(o["x0"], o["x1"], o["h"] - .2, o["h"] + .3, o["z0"], o["z1"], o["label"], False)
        if k == "laundry": add(o["x0"], o["x1"], .7, 1.9, o["z"] - .1, o["z"] + .1, "晾衣竿")
    return s


def height(m, x, z):
    best = None
    for o in m["items"]:
        y = None
        if o["k"] == "walk" and o["x0"] <= x <= o["x1"] and o["z0"] <= z <= o["z1"]: y = o["y"]
        if o["k"] == "stairs" and o["go"] and o["x0"] <= x <= o["x1"] and min(o["zb"], o["zt"]) <= z <= max(o["zb"], o["zt"]): y = o["yb"] + (o["yt"] - o["yb"]) * (z - o["zb"]) / (o["zt"] - o["zb"])
        if o["k"] == "stairsx" and o["z0"] <= z <= o["z1"] and min(o["xb"], o["xt"]) <= x <= max(o["xb"], o["xt"]): y = o["yb"] + (o["yt"] - o["yb"]) * (x - o["xb"]) / (o["xt"] - o["xb"])
        if y is not None and (best is None or y > best): best = y
    return best


def hit(p, q, b):
    t0, t1 = 0.0, 1.0
    for a, d, lo, hi in ((p[0], q[0] - p[0], b[0], b[1]), (p[1], q[1] - p[1], b[2], b[3]), (p[2], q[2] - p[2], b[4], b[5])):
        if abs(d) < 1e-9:
            if a < lo or a > hi: return False
        else:
            u, v = sorted(((lo - a) / d, (hi - a) / d)); t0, t1 = max(t0, u), min(t1, v)
            if t0 > t1: return False
    return True


bad = 0
for m in MAPS:
    x0, x1, z0, z1 = m["bounds"]; S = solids(m); cells = {}
    block = [b for b in S if b[7]]
    n = lambda a, b: int(round((b - a) / STEP))
    for i in range(n(x0, x1) + 1):
        for j in range(n(z0, z1) + 1):
            x, z = x0 + i * STEP, z0 + j * STEP; y = height(m, x, z)
            if y is None: continue
            if any(b[0] - .22 < x < b[1] + .22 and b[4] - .18 < z < b[5] + .18 and b[2] < y + 1 and b[3] > y + .25 for b in block): continue
            cells[i, j] = y
    ends = [(o["name"], o["x"], o["z"]) for o in m["items"] if o["k"] == "point"] + [(o["label"], o["x"], o["z"]) for o in m["items"] if o["k"] == "portal"]
    near = lambda x, z: min(cells, key=lambda c: (x0 + c[0] * STEP - x) ** 2 + (z0 + c[1] * STEP - z) ** 2)
    start = near(ends[-1][1], ends[-1][2]); seen = {start}; dq = collections.deque([start])
    while dq:
        c = dq.popleft()
        for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            e = (c[0] + d[0], c[1] + d[1])
            if e in cells and e not in seen and abs(cells[e] - cells[c]) < .32: seen.add(e); dq.append(e)
    for nme, x, z in ends:
        c = near(x, z); far = math.hypot(x0 + c[0] * STEP - x, z0 + c[1] * STEP - z)
        if c not in seen or far > .8: print("  走不到:", m["id"], nme, "最近可走点差 %.1f 米" % far); bad += 1
    by = collections.Counter()
    for c in seen:
        x, z, y = x0 + c[0] * STEP, z0 + c[1] * STEP, cells[c]
        cam = (x, y + LOOK + math.sin(PITCH) * DIST, z + math.cos(PITCH) * DIST)
        for b in S:
            if b[5] < z: continue  # 在身后（北边）的挡不住
            if all(hit((x + dx, y + hy, z), cam, b) for dx, hy in ((0, .75), (0, 1.25))): by[b[6]] += 1
    hid = sum(by.values()); bad += hid
    print("%-6s 能走 %4d 平方米，走不到的角落 %d 格，被挡 %d 格 %s" % (m["id"], len(seen) * STEP ** 2, len(cells) - len(seen), hid, dict(by)))
print("通过" if not bad else "有问题 %d 处" % bad); sys.exit(bool(bad))
