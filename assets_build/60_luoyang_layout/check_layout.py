"""检查布局：默认跟随镜头下侠客会不会被挡、交互点和出入口走不走得到。python3 check_layout.py"""
import collections, json, math, os, sys
from layout_data import MAPS
DIST, PITCH, LOOK, STEP = 22.8, math.radians(19), 1.1, .2
HEAD, RADIUS, CLIMB = 1.25, .24, .2  # 看得见脸的高度、角色碰撞半径、相邻两格最多差多高
CAT = {a["id"]: a for a in json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../demos/godot-cuihu/data/foliage_catalog.json")))["assets"]}


def solids(m):
    """[(x0,x1,y0,y1,z0,z1,名字,挡路)]"""
    s = []
    def add(x0, x1, y0, y1, z0, z1, n, block=True): s.append((x0, x1, y0, y1, z0, z1, n, block))
    for o in m["items"]:
        k = o["k"]
        if k == "box" and o["y1"] - o["y0"] > .05: add(o["x0"], o["x1"], o["y0"], o["y1"], o["z0"], o["z1"], o["label"] or "墙台")
        if k == "house":
            v, h, y = o["over"], o["y0"] + o["h"], o["y0"]
            add(o["x0"], o["x1"], y, h, o["z0"], o["z1"], o["label"])
            zc = (o["z0"] + o["z1"]) / 2; top = 2.4
            if o["two"]: add(o["x0"] + .7, o["x1"] - .7, h, h + 2.8, o["z0"] + .6, o["z1"] - .5, o["label"], False); add(o["x0"] - .1, o["x1"] + .1, h + 2.8, h + 3.2, o["z0"] - .2, o["z1"] + .3, o["label"], False); add(o["x0"] + 1.5, o["x1"] - 1.5, h + 3.2, h + 5.2, zc - 1, zc + 1, o["label"], False); top = 1.4
            if o.get("awn"):
                w = (o["x1"] - o["x0"])
                for sx in (-1, 1): c = o["x0"] + w * (.5 + sx * .33); add(c - w * .135, c + w * .135, y + 2.2, y + 2.7, o["z1"], o["z1"] + 1.25, o["label"] + "雨棚", False)
            for i in range(6): f = i / 6; add(o["x0"] - v, o["x1"] + v, h + top * f, h + top * (i + 1) / 6, (o["z0"] - v) * (1 - f) + zc * f, (o["z1"] + v) * (1 - f) + zc * f, o["label"], False)
        if k == "prop": add(o["x"] - o["w"] / 2, o["x"] + o["w"] / 2, o["y0"], o["y0"] + o["h"], o["z"] - o["d"] / 2, o["z"] + o["d"] / 2, o["label"] or "小物", o["solid"])
        if k == "lamp": add(o["x"] - .27, o["x"] + .27, o["y0"], o["y0"] + 1.05, o["z"] - .27, o["z"] + .27, "石灯")
        if k == "banner": add(o["x"] - .1, o["x"] + .8, o["y0"] + 1.6, o["y0"] + 3, o["z"] - .1, o["z"] + .1, "布幌", False)
        if k == "rail": add(min(o["x0"], o["x1"]) - .1, max(o["x0"], o["x1"]) + .1, o["y0"], o["y0"] + .95, min(o["z0"], o["z1"]) - .1, max(o["z0"], o["z1"]) + .1, "石栏")
        if k == "tree":
            a = CAT.get(o["t"]); q, h = (a["canopy_radius_m"], a["height_m"]) if a else (o["r"], o["h"])
            add(o["x"] - .3, o["x"] + .3, o["y0"], o["y0"] + 2, o["z"] - .3, o["z"] + .3, "树")
            for lo, hi, f in ((.32, .5, .75), (.5, .75, .9), (.75, 1, .5)): add(o["x"] - q * f, o["x"] + q * f, o["y0"] + h * lo, o["y0"] + h * hi, o["z"] - q * f, o["z"] + q * f, "树冠", False)
        if k == "citygate":
            for sx in (-1, 1): a, b = sorted((o["x"] + sx * o["open"] / 2, o["x"] + sx * o["w"] / 2)); add(a, b, o["y0"] - 1, o["y0"] + o["h"], o["z"] - o["d"] / 2, o["z"] + o["d"] / 2, o["label"])
            add(o["x"] - o["w"] / 2, o["x"] + o["w"] / 2, o["y0"] + o["h"] * .72, o["y0"] + o["h"] + (5 if o["tower"] else 0), o["z"] - o["d"] / 2, o["z"] + o["d"] / 2, o["label"], False)
        if k == "paifang":
            for q in (-.5, -.29, .29, .5): add(o["x"] + o["w"] * q - .25, o["x"] + o["w"] * q + .25, 0, o["clear"], o["z"] - .25, o["z"] + .25, o["label"])
            add(o["x"] - o["w"] / 2, o["x"] + o["w"] / 2, o["clear"], o["h"], o["z"] - .5, o["z"] + .5, o["label"], False)
        if k == "stall": add(o["x"] - 1.6, o["x"] + 1.6, o["y0"], o["y0"] + .65, o["z"] - .1, o["z"] + .8, o["label"]); add(o["x"] - 1.7, o["x"] + 1.7, o["y0"] + 2.1, o["y0"] + 2.75, o["z"] - 1.2, o["z"] + 1, o["label"], False)
        if k == "awning":
            add(o["x0"], o["x1"], o["y0"] + o["h"] - .3, o["y0"] + o["h"] + .3, o["z0"], o["z1"], o["label"], False)
            for x in (o["x0"] + .2, o["x1"] - .2):
                for z in (o["z0"] + .2, o["z1"] - .2): add(x - .07, x + .07, o["y0"], o["y0"] + o["h"], z - .07, z + .07, o["label"])
        if k == "laundry": add(o["x0"], o["x1"], o["y0"], o["y0"] + 1.95, o["z"] - .1, o["z"] + .1, "晾衣竿")
        if k == "plaque": add(o["x"] - .9, o["x"] + .9, o["y"] - .35, o["y"] + .35, o["z"] - .1, o["z"] + .1, "巷名匾", False)
    return s


def height(m, x, z):
    best = None
    if "_w" not in m: m["_w"] = [o for o in m["items"] if o["k"] in ("walk", "stairs", "stairsx")]
    for o in m["_w"]:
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
    x0, x1, z0, z1 = m["bounds"]; S = solids(m); cells = {}; FADE = {o["label"] for o in m["items"] if o.get("fade")}; block = [b for b in S if b[7]]
    n = lambda a, b: int(round((b - a) / STEP)); at = lambda c: (x0 + c[0] * STEP, z0 + c[1] * STEP)
    for i in range(n(x0, x1) + 1):
        for j in range(n(z0, z1) + 1):
            x, z = at((i, j)); y = height(m, x, z)
            if y is None or any(b[0] - RADIUS < x < b[1] + RADIUS and b[4] - RADIUS < z < b[5] + RADIUS and b[2] < y + 1 and b[3] > y + .25 for b in block): continue
            cells[i, j] = y

    def joined(a, b):
        """两格之间走得过去：高差不大，中间也不断。断缝比一格窄也能查出来。"""
        if abs(cells[a] - cells[b]) > CLIMB: return False
        (ax, az), (bx, bz) = at(a), at(b)
        return all(height(m, ax + (bx - ax) * f, az + (bz - az) * f) is not None for f in (.2, .4, .6, .8))

    ends = [(o["name"], o["x"], o["z"], o["y"]) for o in m["items"] if o["k"] == "point"] + [(o["label"], o["x"], o["z"], o["y0"]) for o in m["items"] if o["k"] == "portal"]
    # 先按连通分块，最大的一块算主路，其余的算孤岛
    comp, parts = {}, []
    for s0 in cells:
        if s0 in comp: continue
        comp[s0] = len(parts); dq, part = collections.deque([s0]), [s0]
        while dq:
            c = dq.popleft()
            for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                e = (c[0] + d[0], c[1] + d[1])
                if e in cells and e not in comp and joined(c, e): comp[e] = comp[s0]; dq.append(e); part.append(e)
        parts.append(part)
    seen = set(max(parts, key=len))
    for nme, x, z, y in ends:
        ok = any(math.hypot(at(c)[0] - x, at(c)[1] - z) < .8 and abs(cells[c] - y) < .25 for c in seen)
        if not ok: print("  走不到:", m["id"], nme); bad += 1
    lost = [p for p in parts if p[0] not in seen and len(p) * STEP ** 2 > .5]
    for p in lost: print("  孤岛:", m["id"], "%.1f 平方米，在 (%.1f, %.1f) 附近" % (len(p) * STEP ** 2, *at(p[len(p) // 2]))); bad += 1
    for t in (o for o in m["items"] if o["k"] == "tree"):
        for o in m["items"]:
            if (o["k"] == "house" or o["k"] == "box" and o["y1"] > t["y0"] + .15) and o["x0"] - .1 < t["x"] < o["x1"] + .1 and o["z0"] - .1 < t["z"] < o["z1"] + .1: print("  树长在房子或台基里:", m["id"], (t["x"], t["z"]), o["label"]); bad += 1
    by, where = collections.Counter(), {}
    for c in seen:
        (x, z), y = at(c), cells[c]
        cam = (x, y + LOOK + math.sin(PITCH) * DIST, z + math.cos(PITCH) * DIST)
        # 脸的左右两侧都被挡才算；标了 fade 的牌坊进游戏后会自动淡出，不算（不管是不是同一样东西挡的）；一根细柱子遮不住人
        front = [b for b in S if b[5] >= z and b[6] not in FADE and b[0] <= x + .12 and b[1] >= x - .12]
        both = [next((b for b in front if hit((x + dx, y + HEAD, z), cam, b)), None) for dx in (-.12, .12)]
        if all(both): by[both[0][6]] += 1; where.setdefault(both[0][6], []).append((round(x, 1), round(z, 1)))
    hid = sum(by.values()); bad += hid
    print("%-6s 能走 %4d 平方米，被挡 %d 格 %s" % (m["id"], len(seen) * STEP ** 2, hid, {k: (v, where[k][0], where[k][-1]) for k, v in by.items()}))
print("通过" if not bad else "有问题 %d 处" % bad); sys.exit(bool(bad))
