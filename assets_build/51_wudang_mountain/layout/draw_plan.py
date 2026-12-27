"""布局图：左边平面图，右边是默认镜头下的灰模画面和说明。python3 draw_plan.py <灰模目录> <输出目录> [布局 json]"""
import json, math, os, sys
from PIL import Image, ImageDraw, ImageFont
H = os.path.dirname(os.path.abspath(__file__))
FD = os.path.expanduser("~/Library/Fonts/NotoSansCJKsc-%s.otf")
F = lambda n, w="Medium": ImageFont.truetype(FD % w, n)
INK, RED, BG = "#23292b", "#c0392b", "#f3efe4"
views, outd = sys.argv[1], sys.argv[2]
TOP = 150


def shade(c, k):
    c = c.lstrip("#"); return tuple(max(0, min(255, int(int(c[i:i + 2], 16) * k))) for i in (0, 2, 4))


def board(m):
    PW, PH = m.get("size", (1240, 1290)); cols = m.get("cols", 1)
    x0, x1, z0, z1 = m["bounds"]
    s = min((PW - 60) / (x1 - x0), (PH - 60) / (z1 - z0))
    ox, oz = 40 + ((PW - 60) - s * (x1 - x0)) / 2, TOP + ((PH - 60) - s * (z1 - z0)) / 2
    P = lambda x, z: (ox + (x - x0) * s, oz + (z - z0) * s)
    im = Image.new("RGB", (2200 if cols == 1 else PW + 1160, TOP + PH + 20), BG); d = ImageDraw.Draw(im)
    d.text((40, 26), m["title"], font=F(54, "Bold"), fill=INK); d.text((40, 98), m["sub"], font=F(30), fill="#5b6260")
    labels = []
    lab = lambda x, z, t, c=INK, dy=0: labels.append((x, z, t, c, dy))
    B = lambda a, b, c, e: [*P(max(x0, min(a, b)), max(z0, min(c, e))), *P(min(x1, max(a, b)), min(z1, max(c, e)))]
    items = m["items"]
    for o in items:
        k = o["k"]
        if k == "box":
            hi = o["y1"] - o["y0"] > 0.5
            d.rectangle(B(o["x0"], o["x1"], o["z0"], o["z1"]), fill=o["c"], outline=shade(o["c"], .7) if hi else None, width=3)
            if o["label"]: lab((o["x0"] + o["x1"]) / 2, (o["z0"] + o["z1"]) / 2, o["label"])
        elif k == "path":
            w = int(o["w"] * s); pts = [P(*p) for p in o["pts"]]
            d.line(pts, fill=o["c"], width=w, joint="curve")
        elif k == "stairs":
            b = B(o["x0"], o["x1"], o["zt"], o["zb"]); d.rectangle(b, fill="#c9cabf", outline=INK, width=2)
            n = max(3, int(abs(o["zb"] - o["zt"]) / 0.42))
            for i in range(1, n): y = b[1] + (b[3] - b[1]) * i / n; d.line([b[0], y, b[2], y], fill="#8b8d84", width=2)
            if o["label"]: lab((o["x0"] + o["x1"]) / 2, o["zt"] + (o["zb"] - o["zt"]) * .3, o["label"])
        elif k == "disc":
            c, r = P(o["x"], o["z"]), o["r"] * s; bb = lambda a, b, q: [a - q, b - q, a + q, b + q]
            d.ellipse(bb(*c, r), fill="#f4f4ec", outline=INK, width=4); d.pieslice(bb(*c, r), 0, 180, fill="#3c4346")
            d.ellipse(bb(c[0] + r / 2, c[1], r / 2), fill="#3c4346"); d.ellipse(bb(c[0] - r / 2, c[1], r / 2), fill="#f4f4ec")
            d.ellipse(bb(c[0] + r / 2, c[1], r / 8), fill="#f4f4ec"); d.ellipse(bb(c[0] - r / 2, c[1], r / 8), fill="#3c4346")
            lab(o["x"], o["z"] + o["r"] + .6, o["label"])
        elif k == "house":
            ov = o["over"]; b = B(o["x0"] - ov, o["x1"] + ov, o["z0"] - ov, o["z1"] + ov)
            d.rectangle(b, fill="#5d717b", outline=INK, width=3); my = (b[1] + b[3]) / 2; q = (b[3] - b[1]) * .3
            for a, e in (((b[0], b[1]), (b[0] + q, my)), ((b[0], b[3]), (b[0] + q, my)), ((b[2], b[1]), (b[2] - q, my)), ((b[2], b[3]), (b[2] - q, my)), ((b[0] + q, my), (b[2] - q, my))): d.line([a, e], fill="#2f3d44", width=4)
            cx = (b[0] + b[2]) / 2; d.rectangle([cx - s * .9, b[3] - 7, cx + s * .9, b[3] + 5], fill="#a5573f")
            lab((o["x0"] + o["x1"]) / 2, o["z0"] + (o["z1"] - o["z0"]) * .3, o["label"])
        elif k == "pavilion":
            h = o["w"] / 2 + .6; b = B(o["x"] - h, o["x"] + h, o["z"] - h, o["z"] + h)
            d.rectangle(b, fill="#5d717b", outline=INK, width=3); d.line([b[0], b[1], b[2], b[3]], fill="#2f3d44", width=4); d.line([b[0], b[3], b[2], b[1]], fill="#2f3d44", width=4)
            lab(o["x"], o["z"] - 1.4, o["label"])
        elif k == "gate":
            for q in (-.5, -.27, .27, .5): c = P(o["x"] + o["w"] * q, o["z"]); d.rectangle([c[0] - 12, c[1] - 14, c[0] + 12, c[1] + 14], fill="#f4f4ec", outline=INK, width=3)
            a, b = P(o["x"] - o["w"] / 2, o["z"]), P(o["x"] + o["w"] / 2, o["z"]); d.line([a, b], fill="#8b5a3c", width=7)
            lab(o["x"], o["z"] + 1.7, o["label"])
        elif k == "rail":
            a, b = P(o["x0"], o["z0"]), P(o["x1"], o["z1"]); d.line([a, b], fill="#ffffff", width=8); d.line([a, b], fill="#7b7d74", width=2)
        elif k == "rock":
            c = P(o["x"], o["z"]); w, h = o["w"] * s / 2, o["d"] * s / 2
            d.polygon([(c[0] + w * math.cos(t) * (1 + .12 * math.sin(5 * t + o["x"])), c[1] + h * math.sin(t) * (1 + .1 * math.cos(4 * t))) for t in [i * math.pi / 9 for i in range(18)]], fill="#87847a", outline="#55524a", width=3)
        elif k == "cloud":
            d.rectangle(B(o["x0"], o["x1"], o["z0"], o["z1"]), fill="#e6ece9")
            if o["label"]: lab((o["x0"] + o["x1"]) / 2, (o["z0"] + o["z1"]) / 2, o["label"])
        elif k == "fall":
            d.rectangle(B(o["x"] - o["w"] / 2, o["x"] + o["w"] / 2, o["z"] - 1, o["z"] + 5), fill="#9cc3cd"); lab(o["x"], o["z"] + 2, o["label"])
        elif k == "prop":
            d.rectangle(B(o["x"] - o["w"] / 2, o["x"] + o["w"] / 2, o["z"] - o["d"] / 2, o["z"] + o["d"] / 2), fill=o["c"], outline=INK, width=2); lab(o["x"], o["z"] + o["d"] / 2 + .6, o["label"])
        elif k == "tree":
            c = P(o["x"], o["z"]); r = o["r"] * s * .8; col = "#b5603c" if "maple" in o["t"] else "#3f6350"
            L = Image.new("RGBA", im.size, (0, 0, 0, 0)); ImageDraw.Draw(L).ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=(*shade(col, 1), 165), outline=(*shade(col, .6), 255), width=3)
            im.paste(L, (0, 0), L); d = ImageDraw.Draw(im)
    # 镜头可视宽度（侠客处约 18.7 米）
    hero = [o for o in items if o.get("hero")][0]
    a, b, c, e = P(hero["x"] - 9.3, hero["z"]), P(hero["x"] + 9.3, hero["z"]), P(hero["x"] - 6.0, hero["z"] + 8), P(hero["x"] + 6.0, hero["z"] + 8)
    far = 11; u, v = P(hero["x"] - 14, hero["z"] - far), P(hero["x"] + 14, hero["z"] - far)
    clampx = lambda p: (max(P(x0, 0)[0], min(P(x1, 0)[0], p[0])), max(P(0, z0)[1], min(P(0, z1)[1], p[1])))
    pts = [clampx(t) for t in (u, a, c, e, b, v)]
    for q in range(5):
        A, Bp = pts[q], pts[q + 1]; L = math.dist(A, Bp); n = max(1, int(L / 22))
        for i in range(0, n, 2): t, t2 = i / n, min(1, (i + 1) / n); d.line([A[0] + (Bp[0] - A[0]) * t, A[1] + (Bp[1] - A[1]) * t, A[0] + (Bp[0] - A[0]) * t2, A[1] + (Bp[1] - A[1]) * t2], fill="#e8b84a", width=5)
    for o in items:
        if o["k"] == "route":
            pts = [P(*p) for p in o["pts"]]; d.line(pts, fill=RED, width=9, joint="curve")
            (ax, ay), (bx, by) = pts[-2], pts[-1]; t = math.atan2(by - ay, bx - ax)
            d.polygon([(bx + 22 * math.cos(t), by + 22 * math.sin(t))] + [(bx + 20 * math.cos(t + g), by + 20 * math.sin(t + g)) for g in (2.3, -2.3)], fill=RED)
    for o in items:
        if o["k"] == "person":  # 真实比例：肩宽 0.6 m、身高 1.3 m
            c = P(o["x"], o["z"]); col = "#e0902f" if o.get("hero") else "#2f5d8a"; w = .3 * s; h = 1.3 * s
            d.ellipse([c[0] - w, c[1] - h, c[0] + w, c[1] - h + 2 * w], fill=col, outline="white", width=2); d.polygon([(c[0] - w * .8, c[1] - h + 1.8 * w), (c[0] + w * .8, c[1] - h + 1.8 * w), (c[0] + w * 1.15, c[1]), (c[0] - w * 1.15, c[1])], fill=col, outline="white")
            if o["name"]: lab(o["x"], o["z"] + .55, o["name"], col)
        elif o["k"] == "portal":
            c = P(o["x"], o["z"]); d.ellipse([c[0] - 20, c[1] - 20, c[0] + 20, c[1] + 20], outline=RED, width=7, fill="#fff3d6"); lab(o["x"], o["z"] + (1.15 if o["to"] != "s" else -1.1), o["label"], RED)
    f = F(23, "Bold"); placed = []
    for x, z, t, c, _ in labels:
        if not t: continue
        px, py = P(x, z); w = d.textlength(t, font=f); px = max(P(x0, 0)[0] + w / 2 + 8, min(P(x1, 0)[0] - w / 2 - 8, px)); py = min(P(0, z1)[1] - 18, py)
        for _i in range(12):
            r = [px - w / 2 - 6, py - 16, px + w / 2 + 6, py + 16]
            hit = [q for q in placed if r[0] < q[2] and r[2] > q[0] and r[1] < q[3] and r[3] > q[1]]
            if not hit: break
            py = hit[0][3] + 17
        placed.append(r); d.rounded_rectangle(r, 7, fill="#fffdf5"); d.text((px, py), t, font=f, fill=c, anchor="mm")
    # 比例尺
    bx, by = P(x0, z1); bx += 22; by -= 34
    d.rectangle([bx - 12, by - 40, bx + 5 * s + 14, by + 16], fill="#fffdf5"); d.line([bx, by, bx + 5 * s, by], fill=INK, width=6); d.text((bx, by - 38), "5 米", font=F(24, "Bold"), fill=INK)
    # 图例
    ly = im.size[1] - 62; d.line([40, ly, 110, ly], fill=RED, width=9); d.text((124, ly), "行走路线", font=F(26), fill=INK, anchor="lm")
    d.ellipse([262, ly - 17, 296, ly + 17], outline=RED, width=6, fill="#fff3d6"); d.text((308, ly), "切换地图", font=F(26), fill=INK, anchor="lm")
    d.line([446, ly, 474, ly], fill="#e8b84a", width=6); d.line([488, ly, 516, ly], fill="#e8b84a", width=6); d.text((530, ly), "侠客站在图中位置时，屏幕大约能看到的范围", font=F(26), fill=INK, anchor="lm")
    # 右栏
    rx, ry = PW + 30, 30; vs = m["views"]; vw = 900 if len(vs) < 3 else 530; vh = vw * 9 // 16
    for i, v in enumerate(vs):
        if cols > 1:  # 多列：画面按文件名取，说明另排
            g = Image.open(f"{views}/{v[1]}.png").convert("RGB").resize((vw, vh), Image.LANCZOS); x = rx + (i % 2) * (vw + 20)
            d.text((x, ry), v[0], font=F(28, "Bold"), fill=INK); im.paste(g, (x, ry + 42)); ry += (vh + 58) * (i % 2); continue
        g = Image.open(f"{views}/view_{m['id']}_{i}.png").convert("RGB").resize((vw, vh), Image.LANCZOS)
        d.text((rx, ry), "灰模画面：" + v[0], font=F(28, "Bold"), fill=INK); im.paste(g, (rx, ry + 42)); ry += vh + 58
    d = ImageDraw.Draw(im)
    for n in m["notes"]:
        if cols > 1:
            line = "• "
            for ch in n:
                if d.textlength(line + ch, font=F(29)) > 1070: d.text((rx, ry), line, font=F(29), fill=INK); ry += 42; line = "   "
                line += ch
            d.text((rx, ry), line, font=F(29), fill=INK); ry += 56; continue
        cont = m["notes"].index(n) and not m["notes"][m["notes"].index(n) - 1].endswith("。")
        d.text((rx + (0 if not cont else 0), ry), ("• " if not cont else "   ") + n, font=F(27), fill=INK); ry += 37
    print(m["id"], "right column bottom", ry, "of", im.size[1])
    ry = min(ry, im.size[1])
    im.save(f"{outd}/2026-12-22-wudang-layout-{m['id']}.png")


for m in json.load(open(os.path.join(H, sys.argv[3] if len(sys.argv) > 3 else "layout.json"))): board(m)
