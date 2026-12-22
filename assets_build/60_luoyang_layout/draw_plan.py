"""布局图：上面平面图，下面默认镜头灰模和说明；另出一张全城总图。python3 draw_plan.py <灰模目录> <输出目录>"""
import json, math, os, sys
from PIL import Image, ImageDraw, ImageFont
H = os.path.dirname(os.path.abspath(__file__))
def F(n, w="Medium"):
    for p in ("~/Library/Fonts/NotoSansCJKsc-%s.otf" % w, "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc", "/System/Library/Fonts/PingFang.ttc", "/System/Library/Fonts/STHeiti Medium.ttc"):
        if os.path.exists(os.path.expanduser(p)): return ImageFont.truetype(os.path.expanduser(p), n)
    sys.exit("找不到中文字体，装 Noto Sans CJK SC 再跑")
INK, RED, BLUE, GOLD, BG, PAPER = "#23292b", "#c0392b", "#2f5d8a", "#e8b84a", "#f3efe4", "#fffdf5"
GREEN = "#2e7d4f"
W = 2400
MAPS = json.load(open(os.path.join(H, "layout.json")))


def shade(c, k): c = c.lstrip("#"); return tuple(max(0, min(255, int(int(c[i:i + 2], 16) * k))) for i in (0, 2, 4))


def plan(m, s, full=True):
    """按每米 s 像素画平面图。full=False 只画形体，给总图用。"""
    x0, x1, z0, z1 = m["bounds"]; im = Image.new("RGB", (int((x1 - x0) * s), int((z1 - z0) * s)), "#66795c"); d = ImageDraw.Draw(im)
    P = lambda x, z: ((x - x0) * s, (z - z0) * s); labels = []
    lab = lambda x, z, t, c=INK: t and labels.append((x, z, t, c))
    B = lambda a, b, c, e: [*P(max(x0, min(a, b)), max(z0, min(c, e))), *P(min(x1, max(a, b)), min(z1, max(c, e)))]
    lw = max(1, int(s / 14)); items = m["items"]
    for o in items:
        k = o["k"]
        if k == "box":
            hi = o["y1"] - o["y0"] > .5 and o["y1"] > .2; d.rectangle(B(o["x0"], o["x1"], o["z0"], o["z1"]), fill=o["c"], outline=shade(o["c"], .65) if hi else None, width=lw)
            lab((o["x0"] + o["x1"]) / 2 if abs(o["x0"] + o["x1"]) > .1 or "桥" in o["label"] or "巷" in o["label"] else x0 + 7, (o["z0"] + o["z1"]) / 2, o["label"])
        elif k == "path": d.line([P(*p) for p in o["pts"]], fill=o["c"], width=int(o["w"] * s), joint="curve")
        elif k in ("stairs", "stairsx"):
            b = B(o["x0"], o["x1"], o["zt"], o["zb"]) if k == "stairs" else B(o["xb"], o["xt"], o["z0"], o["z1"]); d.rectangle(b, fill="#d5d6cb", outline=INK, width=lw)
            L = b[3] - b[1] if k == "stairs" else b[2] - b[0]; n = max(3, int(L / (s * .34)))
            for i in range(1, n):
                q = L * i / n; d.line([b[0], b[1] + q, b[2], b[1] + q] if k == "stairs" else [b[0] + q, b[1], b[0] + q, b[3]], fill="#85877e", width=lw)
            lab((b[0] + b[2]) / 2 / s + x0, (b[1] + b[3]) / 2 / s + z0, o["label"])
        elif k == "house":
            v = o["over"]; b = B(o["x0"] - v, o["x1"] + v, o["z0"] - v, o["z1"] + v); d.rectangle(b, fill="#5d717b" if o["sign"] or "门" in o["label"] else "#84918f", outline=INK, width=lw + 1)
            my = (b[1] + b[3]) / 2; q = (b[3] - b[1]) * .3; c = "#2f3d44"
            for a, e in (((b[0], b[1]), (b[0] + q, my)), ((b[0], b[3]), (b[0] + q, my)), ((b[2], b[1]), (b[2] - q, my)), ((b[2], b[3]), (b[2] - q, my)), ((b[0] + q, my), (b[2] - q, my))): d.line([a, e], fill=c, width=lw)
            if "街景" not in o["label"]: cx = (b[0] + b[2]) / 2; d.rectangle([cx - s, b[3] - s * .22, cx + s, b[3] + s * .12], fill="#c0563c")
            lab((o["x0"] + o["x1"]) / 2, max(z0 + .8, o["z0"] + (o["z1"] - o["z0"]) * .45), o["label"])
        elif k == "citygate":
            d.rectangle(B(o["x"] - o["w"] / 2, o["x"] + o["w"] / 2, o["z"] - o["d"] / 2, o["z"] + o["d"] / 2), fill="#6f7674", outline=INK, width=lw + 1)
            d.rectangle(B(o["x"] - o["open"] / 2, o["x"] + o["open"] / 2, o["z"] - o["d"] / 2, o["z"] + o["d"] / 2), fill="#4a3024"); lab(o["x"], o["z"] - .2, o["label"])
        elif k == "paifang":
            d.line([P(o["x"] - o["w"] / 2, o["z"]), P(o["x"] + o["w"] / 2, o["z"])], fill="#8a3b2c", width=lw * 4)
            for q in (-.5, -.29, .29, .5): d.rectangle(B(o["x"] + o["w"] * q - .3, o["x"] + o["w"] * q + .3, o["z"] - .3, o["z"] + .3), fill="#8a3b2c", outline=INK, width=lw)
            lab(o["x"] - o["w"] / 2 - .2, o["z"] - 1.5, o["label"])
        elif k == "rail": a, b = P(o["x0"], o["z0"]), P(o["x1"], o["z1"]); d.line([a, b], fill="#ffffff", width=lw * 3); d.line([a, b], fill="#7b7d74", width=lw)
        elif k == "prop": d.rectangle(B(o["x"] - o["w"] / 2, o["x"] + o["w"] / 2, o["z"] - o["d"] / 2, o["z"] + o["d"] / 2), fill=o["c"], outline=INK, width=lw); lab(o["x"], o["z"] + (o["d"] / 2 + .65) * (1 if o["z"] > -2 else -1) * (-1 if o["z"] > 2.4 else 1), o["label"])
        elif k in ("stall", "awning"):
            b = B(o["x"] - 1.8, o["x"] + 1.8, o["z"] - 1.3, o["z"] + 1) if k == "stall" else B(o["x0"], o["x1"], o["z0"], o["z1"]); d.rectangle(b, fill=o["c"], outline=INK, width=lw)
            for i in range(1, 6): q = b[0] + (b[2] - b[0]) * i / 6; d.line([q, b[1], q, b[3]], fill=shade(o["c"], .75), width=lw)
            lab((b[0] + b[2]) / 2 / s + x0, (b[1] + b[3]) / 2 / s + z0 - (2.0 if k == "stall" else 0), o["label"])
        elif k == "boat": c = P(o["x"], o["z"]); d.ellipse([c[0] - 3.1 * s, c[1] - .85 * s, c[0] + 3.1 * s, c[1] + .85 * s], fill="#6f4f38", outline=INK, width=lw); d.rectangle(B(o["x"] - 1.2, o["x"] + 1.2, o["z"] - .65, o["z"] + .65), fill="#4a4a40"); lab(o["x"], o["z"] + 1.6, o["label"])
        elif k == "laundry": d.line([P(o["x0"], o["z"]), P(o["x1"], o["z"])], fill="#d8cfb8", width=lw * 3); lab((o["x0"] + o["x1"]) / 2, o["z"] + .7, o["label"])
        elif k == "lamp": c = P(o["x"], o["z"]); q = .28 * s; d.ellipse([c[0] - q, c[1] - q, c[0] + q, c[1] + q], fill="#f0d28a", outline=INK, width=lw)
        elif k == "banner": d.rectangle(B(o["x"], o["x"] + .8, o["z"] - .12, o["z"] + .12), fill="#a5301f")
        elif k == "bed":
            for i in range(o["n"]):
                u, v = (math.sin(i * 12.9898 + o["x0"]) * 43758.5453) % 1, (math.sin(i * 78.233 + o["z0"]) * 12543.123) % 1
                c = P(o["x0"] + u * (o["x1"] - o["x0"]), o["z0"] + v * (o["z1"] - o["z0"])); q = s * (.2 + .16 * ((i * 7) % 3) / 2); d.ellipse([c[0] - q, c[1] - q, c[0] + q, c[1] + q], fill=("#4c6b3f", "#5d7d49", "#3f5c3c", "#c39a45", "#d8d5c4")[i % 5 if i % 3 else 0])
        elif k == "tree":
            c = P(o["x"], o["z"]); q = o["r"] * s * .8; col = "#b5603c" if "maple" in o["t"] else "#4c7a56"; L = Image.new("RGBA", im.size, (0, 0, 0, 0))
            ImageDraw.Draw(L).ellipse([c[0] - q, c[1] - q, c[0] + q, c[1] + q], fill=(*shade(col, 1), 170), outline=(*shade(col, .6), 255), width=lw); im.paste(L, (0, 0), L); d = ImageDraw.Draw(im)
    if not full: return im
    hero = [o for o in items if o.get("hero")][0]; hx, hz = hero["x"], hero["z"]
    cl = lambda x, z: P(max(x0, min(x1, x)), max(z0, min(z1, z))); pts = [cl(hx - 14, hz - 11), cl(hx - 9.3, hz), cl(hx - 6, hz + 8), cl(hx + 6, hz + 8), cl(hx + 9.3, hz), cl(hx + 14, hz - 11)]
    for a, b in zip(pts, pts[1:]):
        n = max(1, int(math.dist(a, b) / 22))
        for i in range(0, n, 2): t, u = i / n, min(1, (i + 1) / n); d.line([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u], fill=GOLD, width=6)
    for o in items:
        if o["k"] == "route":
            pts = [P(*p) for p in o["pts"]]; d.line(pts, fill=RED, width=9, joint="curve"); (ax, ay), (bx, by) = pts[-2:]; t = math.atan2(by - ay, bx - ax)
            d.polygon([(bx + 20 * math.cos(t + g), by + 20 * math.sin(t + g)) for g in (0, 2.3, -2.3)], fill=RED)
    for o in items:
        if o["k"] == "person":  # 真实比例：肩宽 0.6 米、身高 1.3 米
            c = P(o["x"], o["z"]); col = "#e0902f" if o.get("hero") else BLUE; w, h = .3 * s, 1.3 * s
            d.ellipse([c[0] - w, c[1] - h, c[0] + w, c[1] - h + 2 * w], fill=col, outline="white", width=2); d.polygon([(c[0] - w * .8, c[1] - h + 1.8 * w), (c[0] + w * .8, c[1] - h + 1.8 * w), (c[0] + w * 1.15, c[1]), (c[0] - w * 1.15, c[1])], fill=col, outline="white")
            lab(o["x"], o["z"] + .5, o["name"], "#b56a12" if o.get("hero") else BLUE)
        elif o["k"] == "point": c = P(o["x"], o["z"]); q = 13; d.polygon([(c[0], c[1] - q), (c[0] + q, c[1]), (c[0], c[1] + q), (c[0] - q, c[1])], fill="#58c07f", outline="white", width=2)
        elif o["k"] == "portal": c = P(o["x"], o["z"]); d.ellipse([c[0] - 19, c[1] - 19, c[0] + 19, c[1] + 19], outline=RED, width=7, fill="#fff3d6"); lab(o["x"], o["z"] + (1.1 if o["to"] != "s" else -1.1), o["label"], RED)
    f = F(24, "Bold"); placed = []
    for x, z, t, c in sorted(labels, key=lambda q: (q[3] != RED, "（" not in q[2], q[1])):
        px, py = P(x, z); w = d.textlength(t, font=f); px = max(w / 2 + 10, min(im.size[0] - w / 2 - 10, px)); py = max(20, min(im.size[1] - 20, py)); best = None
        for dy in sum(([i * 9, -i * 9] for i in range(14)), []):
            r = [px - w / 2 - 6, py + dy - 17, px + w / 2 + 6, py + dy + 17]
            if r[1] < 0 or r[3] > im.size[1]: continue
            if not any(r[0] < q[2] and r[2] > q[0] and r[1] < q[3] and r[3] > q[1] for q in placed): best = r; break
        if not best: print("标签放不下", m["id"], t); continue
        placed.append(best); d.rounded_rectangle(best, 7, fill=PAPER); d.text((px, (best[1] + best[3]) / 2), t, font=f, fill=c, anchor="mm")
    by = im.size[1] - 30; d.rectangle([12, by - 46, 34 + 5 * s, by + 18], fill=PAPER); d.line([22, by, 22 + 5 * s, by], fill=INK, width=6); d.text((22, by - 42), "5 米", font=F(25, "Bold"), fill=INK)
    return im


def wrap(d, t, f, w):
    out, cur = [], ""
    for ch in t:
        if d.textlength(cur + ch, font=f) > w and ch not in "。，、；：）": out.append(cur); cur = ""
        cur += ch
    return out + [cur]


def board(m, views, outd):
    x0, x1, z0, z1 = m["bounds"]; p = plan(m, (W - 80) / (x1 - x0)); vs = m["views"]; vw = (W - 100) // 2; vh = vw * 9 // 16
    f = F(31); tmp = ImageDraw.Draw(Image.new("RGB", (9, 9))); notes = [wrap(tmp, "· " + n, f, W - 100 if len(vs) % 2 == 0 else vw) for n in m["notes"]]; nh = sum(map(len, notes)) * 46 + 24
    rows = (len(vs) + 1) // 2; top = 160; vy = top + p.size[1] + 80; total = vy + rows * (vh + 62) + (nh if len(vs) % 2 == 0 else 0) + 20
    im = Image.new("RGB", (W, total), BG); d = ImageDraw.Draw(im)
    d.text((40, 22), m["title"], font=F(60, "Bold"), fill=INK); d.text((40, 102), m["sub"], font=F(33), fill="#5b6260"); im.paste(p, (40, top))
    y = top + p.size[1] + 38; x = 40; g = F(27)
    for kind, t in (("route", "行走路线"), ("portal", "切换地图"), ("point", "按 E 的地方"), ("view", "站在“侠客”处，屏幕大约看到的范围"), ("gray", "灰绿屋顶只当街景，蓝灰屋顶是有用的铺面")):
        if kind == "route": d.line([x, y, x + 64, y], fill=RED, width=9)
        if kind == "portal": d.ellipse([x + 30, y - 17, x + 64, y + 17], outline=RED, width=6, fill="#fff3d6")
        if kind == "point": d.polygon([(x + 48, y - 15), (x + 63, y), (x + 48, y + 15), (x + 33, y)], fill="#58c07f", outline="white")
        if kind == "view": d.line([x, y, x + 26, y], fill=GOLD, width=6); d.line([x + 40, y, x + 66, y], fill=GOLD, width=6)
        if kind == "gray": d.rectangle([x + 4, y - 15, x + 32, y + 15], fill="#84918f"); d.rectangle([x + 36, y - 15, x + 64, y + 15], fill="#5d717b")
        d.text((x + 76, y), t, font=g, fill=INK, anchor="lm"); x += 76 + d.textlength(t, font=g) + 46
    for i, v in enumerate(vs):
        X, Y = 40 + (i % 2) * (vw + 20), vy + i // 2 * (vh + 62); d.text((X, Y), "灰模画面：" + v[0], font=F(31, "Bold"), fill=INK)
        im.paste(Image.open(f"{views}/view_{m['id']}_{i}.png").convert("RGB").resize((vw, vh), Image.LANCZOS), (X, Y + 48))
    X, Y = (40, vy + rows * (vh + 62)) if len(vs) % 2 == 0 else (40 + vw + 40, vy + (rows - 1) * (vh + 62) + 60)
    for n in notes:
        for j, t in enumerate(n): d.text((X + (24 if j else 0), Y), t, font=f, fill=INK); Y += 46
    im.save(f"{outd}/2026-12-22-luoyang-layout-{MAPS.index(m) + 1}-{m['id']}.jpg", quality=88)


def overview(outd):
    by = {m["id"]: m for m in MAPS}; s = 11.5; im = Image.new("RGB", (W, 1590), BG); d = ImageDraw.Draw(im)
    d.text((40, 22), "洛阳总图：拆成五张地图", font=F(60, "Bold"), fill=INK); d.text((40, 102), "北在上。走到红线标的出入口，就切到下一张", font=F(33), fill="#5b6260")
    at = {}
    for k, x, y in (("north", 1223, 230), ("city", 1200, 640), ("west", 352, 640), ("east", 2003, 640), ("south", 1200, 1190)):
        p = plan(by[k], s, False); X, Y = x - p.size[0] // 2, y; im.paste(p, (X, Y)); d.rectangle([X, Y, X + p.size[0], Y + p.size[1]], outline=INK, width=4); at[k] = (X, Y, X + p.size[0], Y + p.size[1])
        d.text((X, Y - 30), by[k]["title"].split("：")[1].replace("（新加的小图）", ""), font=F(36, "Bold"), fill=INK, anchor="lm")
    def link(a, b):
        d.line([a, b], fill=RED, width=9); t = math.atan2(b[1] - a[1], b[0] - a[0])
        for q, g in ((b, 0), (a, math.pi)): d.polygon([(q[0] + 24 * math.cos(t + g + h), q[1] + 24 * math.sin(t + g + h)) for h in (0, 2.3, -2.3)], fill=RED)
    C = at["city"]; my = int(C[1] + 13 * s); link((1200, at["north"][3] + 14), (1200, C[1] - 14)); link((at["west"][2] + 16, my), (C[0] - 16, my)); link((C[2] + 16, my), (at["east"][0] - 16, my)); link((1200, C[3] + 14), (1200, at["south"][1] - 14))
    f = F(28)
    N, S_ = at["north"], at["south"]
    for x, y, ls in ((N[2] + 30, N[1] + 100, ["布庄、药铺、威远镖局、", "六扇门、铁匠铺。", "尽头是北邙门，以后去丐帮"]), (40, at["west"][3] + 20, ["杂货铺、当铺、民居小院。", "窄巷尽头，夜里有暗市"]), (at["east"][0], at["east"][3] + 20, ["茶楼、四个摊子、漕渠码头。", "转角是嵩阳门，以后去少林"]),
                     (S_[2] + 30, S_[1] + 100, ["新加的小图：护城河、石桥、城门楼。", "南边接黑风官道，以后也接大地图"]), (1240, C[3] + 14, ["客栈、书院、武馆、布告栏、古井"])):
        for i, t in enumerate(ls): d.text((x, y + i * 42), t, font=f, fill="#3f4745")
    im.save(f"{outd}/2026-12-22-luoyang-layout-0-overview.jpg", quality=90)


if __name__ == "__main__":
    views, outd = sys.argv[1:3]; overview(outd)
    for m in MAPS: board(m, views, outd)
