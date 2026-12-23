"""后山布局图：左边平面图，右边灰模画面和说明。python3 draw_wild.py <灰模目录> <输出 jpg>"""
import json, math, os, sys
from PIL import Image, ImageDraw, ImageFont
H = os.path.dirname(os.path.abspath(__file__)); VIEWS, OUT = sys.argv[1], sys.argv[2]
F = lambda n, w="Medium": ImageFont.truetype(os.path.expanduser("~/Library/Fonts/NotoSansCJKsc-%s.otf") % w, n)
INK, RED, BG, BLUE, CARD = "#23292b", "#c0392b", "#f3efe4", "#2f5d8a", "#fffdf5"
m = json.load(open(H + "/layout_wild.json"))[0]; items = m["items"]
x0, x1, z0, z1 = m["bounds"]; s = 19.4; OX, OZ = 40, 150
W, HH = int((x1 - x0) * s), int((z1 - z0) * s)
P = lambda x, z: (OX + (x - x0) * s, OZ + (z - z0) * s)
im = Image.new("RGB", (OX + W + 40 + 1100 + 40, OZ + HH + 330), BG)
plan = Image.new("RGB", im.size, "#66805a"); d = ImageDraw.Draw(plan, "RGBA")
kind = lambda *k: [o for o in items if o["k"] in k]
for o in kind("ground"):  # 坡越高颜色越浅
    for j, row in enumerate(o["grid"]):
        for i, y in enumerate(row):
            k = max(-1, min(1, y / 6)); c = tuple(int(v + 26 * k) for v in (96, 121, 84)); a = P(-47 + i * 2, -49 + j * 2); d.rectangle([*a, a[0] + 2 * s, a[1] + 2 * s], fill=c)
for o in kind("stream"): d.line([P(*p) for p in o["pts"]], fill="#8fbcc2", width=int(o["w"] * s), joint="curve")
for o in kind("poly"): d.polygon([P(*p) for p in o["pts"]], fill="#6fa3ab" if o["y"] == -1.15 else {"#7f9455": "#a9b873", "#8f8f80": "#b9b7a8", "#6f8f6a": "#9dbb95", "#9a8a58": "#c2b27a"}[o["c"]], outline="#4d5b44", width=3)
for o in kind("trail"):
    pts = [P(*p) for p in o["pts"]]; d.line(pts, fill="#c8a981", width=int(o["w"] * s), joint="curve")
for o in kind("cliff"):
    c = P(o["x"], o["z"]); w, h = o["w"] * s / 2, o["d"] * s / 2
    d.polygon([(c[0] + w * math.cos(t) * (1 + .12 * math.sin(5 * t + o["x"])), c[1] + h * math.sin(t) * (1 + .1 * math.cos(4 * t))) for t in [i * math.pi / 9 for i in range(18)]], fill="#87847a", outline="#55524a", width=3)
for o in kind("tree"):
    c = P(o["x"], o["z"]); r = (1.5 if o["big"] else .5) * s; col = (176, 96, 62) if "maple" in o["t"] else (52, 92, 72) if o["big"] else (86, 128, 72)
    d.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=(*col, 185), outline=(30, 50, 38, 210), width=2)
for o in kind("fall"): a, b = P(o["x"] - o["w"] / 2, o["z"] - 1.5), P(o["x"] + o["w"] / 2, o["z"] + 1.6); d.rectangle([*a, *b], fill="#dcebee", outline="#7fa6ae", width=3)
for o in kind("bridge"):
    a, b = P(o["x"] - o["l"] / 2, o["z"] - o["w"] / 2), P(o["x"] + o["l"] / 2, o["z"] + o["w"] / 2); d.rectangle([*a, *b], fill="#8a5f3c" if o["log"] else "#c9cabf", outline=INK, width=3)
for o in kind("hut"): a, b = P(o["x"] - 2, o["z"] - 1.6), P(o["x"] + 2, o["z"] + 1.6); d.rectangle([*a, *b], fill="#a58a55", outline=INK, width=3); my = (a[1] + b[1]) / 2; d.line([a[0], my, b[0], my], fill=INK, width=3)
for o in kind("gate2"): a, b = P(o["x"] - 6, o["z"]), P(o["x"] + 6, o["z"]); d.line([a, b], fill="#7c5a3c", width=7); c = P(o["x"], o["z"]); d.rectangle([c[0] - 34, c[1] - 13, c[0] + 34, c[1] + 13], fill="#a58a55", outline=INK, width=3)
for o in kind("post"): c = P(o["x"], o["z"]); d.rectangle([c[0] - 6, c[1] - 14, c[0] + 6, c[1] + 14], fill="#8a5f3c", outline=INK, width=2)
HC = {"lotus": "#ffffff", "snake": "#f0c040", "wood": "#e07a50"}


def dash(a, b, c, w=6, on=20, off=12):
    L = math.dist(a, b); t = 0
    while t < L: u = min(L, t + on); d.line([a[0] + (b[0] - a[0]) * t / L, a[1] + (b[1] - a[1]) * t / L, a[0] + (b[0] - a[0]) * u / L, a[1] + (b[1] - a[1]) * u / L], fill=c, width=w); t = u + off


def head(q, a, b, c):
    t = math.atan2(b[1] - a[1], b[0] - a[0]); d.polygon([(q[0] + 20 * math.cos(t), q[1] + 20 * math.sin(t))] + [(q[0] + 18 * math.cos(t + g), q[1] + 18 * math.sin(t + g)) for g in (2.3, -2.3)], fill=c)


T = [t["pts"] for t in kind("trail")]
ring = [T[0], T[1] + [(-22, -6.5)] + T[2] + [(-19, -23)] + T[3] + [(1.5, -16)] + T[5] + [(27, -7)] + T[6][::-1]]
for r in ring:
    q = [P(*p) for p in r]; d.line(q, fill=RED, width=8, joint="curve")
    for i in range(0, len(q) - 1, 2 if r is ring[1] else 1):
        if math.dist(q[i], q[i + 1]) > 60: head(((q[i][0] + q[i + 1][0]) / 2, (q[i][1] + q[i + 1][1]) / 2), q[i], q[i + 1], RED)
for a, b in zip(T[4], T[4][1:]): dash(P(*a), P(*b), RED, 7)
for a, b in zip(T[7], T[7][1:]): dash(P(*a), P(*b), "#6d6a60", 7)
for o in kind("herb"):
    c = P(o["x"], o["z"]); d.ellipse([c[0] - 13, c[1] - 13, c[0] + 13, c[1] + 13], fill=HC[o["kind"]], outline=INK, width=4)
FIGHT = [(-22, -6.5, "白额虎"), (1.5, -16, "赤练巨蟒"), (28, -8, "山狼")]
for x, z, n in FIGHT:  # 战斗棋盘 15×11 格，每格 1.1 米
    a, b, c, e = P(x - 8.25, z - 6.05), P(x + 8.25, z - 6.05), P(x + 8.25, z + 6.05), P(x - 8.25, z + 6.05)
    for u, v in ((a, b), (b, c), (c, e), (e, a)): dash(u, v, "#fff6d8", 4, 14, 10)
for x, z in ((0, 14.4), (33, 14.4)):
    c = P(x, z); g = RED if x == 0 else "#6d6a60"; d.ellipse([c[0] - 18, c[1] - 18, c[0] + 18, c[1] + 18], outline=g, width=7, fill="#fff3d6")
f = F(25, "Bold")


def lab(x, z, t, c=INK, big=False):
    ft = F(38, "Bold") if big else f; p = P(x, z); w = d.textlength(t, font=ft) / 2 + 9; h = 27 if big else 19; px = max(OX + w + 4, min(OX + W - w - 4, p[0]))
    d.rounded_rectangle([px - w, p[1] - h, px + w, p[1] + h], 8, fill=CARD); d.text((px, p[1]), t, font=ft, fill=c, anchor="mm")


for x, z, t in ((-29.5, 0.6, "险林"), (13.6, -28.6, "寒潭"), (28.6, -15.4, "松岭")): lab(x, z, t, INK, True)
for x, z, n in FIGHT: lab(x, z + (1.9 if x < 20 else 1.8), "打斗空地 · " + n, BLUE)
for a in ((0, 11, "柴门"), (-6.4, 14.4, "回后院（丹房旁）", RED), (28.4, 14.4, "下山去药村（以后开）", "#6d6a60"), (5.3, .4, "三岔路口、路牌"), (-19, -21.2, "采参崖坡，高 3.6 米"), (-31.6, -14.6, "石阶"), (-20, -28.2, "雪莲参"), (-9.2, -18.8, "蛇胆草"), (12.8, -14, "蛇胆草"),
          (2, -28.2, "瀑布"), (1.5, -24.6, "深潭，不能下水"), (17.6, -20.4, "独木桥"), (16.2, 5.2, "石板桥"), (33.4, -9.2, "猎户棚"), (21.4, -2.6, "松茸、药材"), (18.4, 11.5, "溪水")): lab(*a)
b = P(x0, z1); d.rectangle([b[0] + 12, b[1] - 66, b[0] + 40 + 5 * s, b[1] - 12], fill=CARD); d.line([b[0] + 26, b[1] - 24, b[0] + 26 + 5 * s, b[1] - 24], fill=INK, width=6); d.text((b[0] + 26, b[1] - 62), "5 米", font=F(24, "Bold"), fill=INK)
im.paste(plan.crop((OX, OZ, OX + W, OZ + HH)), (OX, OZ)); d = ImageDraw.Draw(im)
d.text((40, 24), "武当后山 · 险林、寒潭、松岭", font=F(54, "Bold"), fill=INK); d.text((40, 98), "从丹房旁的柴门进山，三处连成一圈，走完回到路口，不用原路折返", font=F(30), fill="#5b6260")
ly = OZ + HH + 36
x = 40
for t, g in (("一圈的走法", "r"), ("直接去寒潭", "d"), ("以后再开", "g"), ("战斗棋盘大小", "w"), ("采药点", "h")):
    if g == "h":
        for i, c in enumerate(HC.values()): d.ellipse([x + i * 34, ly - 13, x + 26 + i * 34, ly + 13], fill=c, outline=INK, width=4)
        x += 112
    elif g == "r": d.line([x, ly, x + 66, ly], fill=RED, width=8); x += 80
    else:
        if g == "w": d.rectangle([x - 4, ly - 14, x + 74, ly + 14], fill="#66805a")
        dash((x, ly), (x + 70, ly), {"d": RED, "g": "#6d6a60", "w": "#fff6d8"}[g], 7, 18, 10); x += 86
    d.text((x, ly), t, font=F(26), fill=INK, anchor="lm"); x += d.textlength(t, font=F(26)) + 40
# 左下：柴门开在后院哪里
src = Image.open(H + "/../../../files/2026-12-22-wudang-layout-merged.jpg").convert("RGB"); k = src.width / 2720
q = (int(700 * k), int(150 * k), int(1536 * k), int(760 * k)); ins = src.crop(q); iw = 330; ins = ins.resize((iw, int(iw * ins.height / ins.width)), Image.LANCZOS); iy = ly + 30
im.paste(ins, (40, iy)); d.rectangle([40, iy, 40 + iw, iy + ins.height], outline=INK, width=3)
r = iw / 836; gx, gy = 40 + (1000 - 700) * r, iy + (300 - 150) * r
d.line([gx, gy + 34, gx, iy + 8], fill=RED, width=7); d.polygon([(gx, iy + 2), (gx - 13, iy + 22), (gx + 13, iy + 22)], fill=RED); d.rounded_rectangle([gx + 16, iy + 6, gx + 82, iy + 38], 6, fill=CARD); d.text((gx + 49, iy + 22), "柴门", font=F(24, "Bold"), fill=RED, anchor="mm")
for i, t in enumerate(("柴门开在后院丹房西边的空地，松鹤采药走这条路正合适。", "建议单独一张图：推门进去黑一下，约 1 秒（估计），门两边看到的是同一条路。", "接进现在的大图也行，但每次上武当都要多等，丹房前两边一起画也会变慢（估计）。", "一圈约 135 米，走路不到 1 分钟，跑半分钟。")):
    d.text((40 + iw + 26, iy + 12 + i * 54), "• " + t, font=F(27), fill=INK)
rx, ry = OX + W + 40, 30
for i, v in enumerate(m["views"]):
    g = Image.open(f"{VIEWS}/view_wild_{i}.png").convert("RGB").resize((540, 304), Image.LANCZOS); x = rx + (i % 2) * 560
    d.text((x, ry), v[0], font=F(28, "Bold"), fill=INK); im.paste(g, (x, ry + 42)); ry += 362 * (i % 2)
ry += 6
for n in ("右边是灰模，按游戏里的镜头截的，只看位置和大小，不是最后的画面。", "险林：老杉树、红叶、乱石。先到空地遇虎，再爬石阶到崖坡采雪莲参。", "寒潭：地势最低，瀑布、水雾、芦苇和柳树。水边采蛇胆草，巨蟒守着滩。", "松岭：老松树、满地松针，猎户棚前是清山狼、救猎户的地方。", "全山没有石板和栏杆，只有土路、碎石阶和木桥；植被照现在武当的密度，光线也是晴天。", "靠镜头这边只种矮的，挡住人的树会自动变淡。"):
    line = "• "
    for ch in n:
        if d.textlength(line + ch, font=F(29)) > 1090: d.text((rx, ry), line, font=F(29), fill=INK); ry += 42; line = "   "
        line += ch
    d.text((rx, ry), line, font=F(29), fill=INK); ry += 54
print("右栏到", ry, "全高", im.height); im.save(OUT, quality=90)
