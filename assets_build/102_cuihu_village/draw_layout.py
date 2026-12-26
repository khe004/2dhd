"""翠湖新手村扩建布局图。python3 draw_layout.py <输出 jpg>；坐标与游戏一致：x 向东、z 向南，单位米。"""
import math, os, random, sys
from PIL import Image, ImageDraw, ImageFont
F = lambda n, w="Bold": ImageFont.truetype(os.path.expanduser("~/Library/Fonts/NotoSansCJKsc-%s.otf") % w, n)
INK, RED, BG, BLUE, CARD = "#23292b", "#c0392b", "#f3efe4", "#2f5d8a", "#fffdf5"
X0, X1, Z0, Z1, S, OX, OZ = -50, 40, -27, 21, 27, 40, 150
W, H = (X1 - X0) * S, (Z1 - Z0) * S
P = lambda x, z: (OX + (x - X0) * S, OZ + (z - Z0) * S)
WALK_SPEED = 135 / 52  # 米/秒，取自后山实测


def smooth(pts, closed=True, n=8):
    out, m = [], len(pts)
    for i in range(m if closed else m - 1):
        g = lambda k: pts[k % m] if closed else pts[max(0, min(m - 1, k))]
        a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
        for j in range(n):
            t = j / n
            out.append(tuple(.5 * (2 * b[k] + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t ** 3) for k in (0, 1)))
    return out if closed else out + [pts[-1]]


def inside(p, poly):
    r = False
    for (x1, y1), (x2, y2) in zip(poly, poly[1:] + poly[:1]):
        if (y1 > p[1]) != (y2 > p[1]) and p[0] < (x2 - x1) * (p[1] - y1) / (y2 - y1) + x1: r = not r
    return r


def near(p, line): return min(math.dist(p, q) for q in line)


# 陆地：西岸、东岸（茶楼、渔家、渡口），北边在瀑布上头连着
WEST = smooth([(-58, -35), (-4.5, -35), (-4.2, -13), (-7.2, -9), (-6.6, -4), (-5.8, .6), (-5.9, 2.6), (-8, 5), (-11.5, 7.6), (-16, 7.2), (-20, 9.6), (-25, 8.6), (-28, 11.8), (-33, 11), (-36, 15.5), (-42, 14.6), (-45, 19), (-58, 24)])
EAST = smooth([(-3.6, -35), (52, -35), (52, 17), (38, 15.5), (35, 11.5), (31.5, 9.5), (30, 6), (25, 5.4), (20.5, 6.6), (16, 5), (12, 4.6), (8.4, 3), (4, 2.7), (.8, 2.6), (-.9, 1.8), (-.8, 0), (-1.8, -3), (-1, -7), (-2.8, -11), (-3, -16)])
MAIN = smooth([(26, 7.5), (24.6, 3), (18, 3), (12, 2.2), (6, 1.8), (.6, 1.5), (-3.2, 1.6), (-7.4, 2.3), (-11.5, 3.4), (-18, 2.6), (-25, 3.6), (-31, .8), (-38, 2.4), (-46, .4)], False)
LOOP = smooth([(12, 2.2), (12.6, -2.5), (11, -7.5), (8, -11), (3, -14.6), (-3.6, -16.4), (-10, -15.6), (-16.4, -13.8), (-21, -8.5), (-20, -2), (-18, 2.6)], False)
SPUR = smooth([(-8.6, 2.6), (-9.6, -.6), (-8.7, -5.2)], False)  # 桥西头上听水石
HOUSES = [(4.2, -1.4, 5.6, 4.2, "#6f5138"), (17, -1.4, 4.4, 3.2, "#77716a"), (23, -2.8, 4.6, 3.2, "#77716a"), (29.5, .6, 4, 3, "#77716a"), (-15, -3, 5, 3, "#7d6a4c"), (-24.5, -1.8, 4.2, 3, "#77716a"), (-16.4, -16.2, 2, 1.8, "#8b4a38"), (-38, -1, 2.8, 2.4, "#7d6a4c")]
CLIFF = [(-9.6, -11.6, 6, 3), (-13.5, -19.6, 7, 3.6), (1.4, -10.6, 6, 3), (5.4, -18.8, 9, 4), (-2, -22, 8, 4), (15, -15.6, 8, 3.8), (24, -18, 9, 4.6), (-27, -17.4, 8, 4.4), (-37, -14, 7, 4), (-47, -8.6, 6, 4), (-47, 8.4, 5, 3.4), (34, -10.6, 7, 4)]
length = lambda l: sum(math.dist(a, b) for a, b in zip(l, l[1:]))

if __name__ == "__main__":
    rnd = random.Random(7)
    im = Image.new("RGB", (OX * 2 + W, OZ + H + 300), BG); plan = Image.new("RGB", im.size, "#6fa3ab"); d = ImageDraw.Draw(plan, "RGBA")
    px = lambda l: [P(*q) for q in l]
    for poly in (WEST, EAST): d.line(px(poly + poly[:1]), fill="#93c0c2", width=int(1.7 * S), joint="curve")
    for poly in (WEST, EAST): d.polygon(px(poly), fill="#6f8d5f"); d.line(px(poly + poly[:1]), fill="#8d8a72", width=7)
    for z, a in ((-9, 40), (-13, 40), (-18, 40), (-23, 40)):  # 越往北越高
        d.polygon(px([(X0, Z0 - 2)] + [(x, z + 1.4 * math.sin(x * .33) + .8 * math.sin(x * .9)) for x in range(X0, X1 + 1)] + [(X1, Z0 - 2)]), fill=(60, 92, 62, a))
    d.line([P(-3.7, -28), P(-3.4, -20), P(-3.6, -11)], fill="#8fbcc2", width=int(1.7 * S), joint="curve")
    for c, w in ((LOOP, 1.5), (SPUR, 1.5), (MAIN[7:], 2.6)): d.line(px(c), fill="#c8a981", width=int(w * S), joint="curve")
    for c in ((-18, 1.9, 6.6, 3.8), (25, 2.9, 4.2, 2.3), (-8.7, -5.6, 2.1, 1.5)): d.polygon([P(c[0] + c[2] * math.cos(t) * (1 + .09 * math.sin(3 * t)), c[1] + c[3] * math.sin(t) * (1 + .1 * math.cos(4 * t))) for t in [i * math.pi / 20 for i in range(40)]], fill="#c8a981" if c[2] > 3 else "#b9b7a8")
    for x, z, w, h in CLIFF: d.polygon([P(x + w / 2 * math.cos(t) * (1 + .12 * math.sin(5 * t + x)), z + h / 2 * math.sin(t) * (1 + .1 * math.cos(4 * t))) for t in [i * math.pi / 9 for i in range(18)]], fill="#87847a", outline="#55524a", width=3)
    # 树：离路、房子远的地方种密，靠镜头的南岸只种矮的
    road = MAIN + LOOP + SPUR; trees = []
    for _ in range(9000):
        x, z = rnd.uniform(X0 - 1, X1 + 1), rnd.uniform(Z0 - 1, Z1 + 1)
        if not (inside((x, z), WEST) or inside((x, z), EAST)) or near((x, z), road) < 1.7: continue
        if any(abs(x - a) < w / 2 + .8 and abs(z - b) < h / 2 + .9 for a, b, w, h, _c in HOUSES) or any(((x - a) / (w / 2 + .5)) ** 2 + ((z - b) / (h / 2 + .4)) ** 2 < 1 for a, b, w, h in CLIFF): continue
        if ((x + 18) / 7.2) ** 2 + ((z - 1.9) / 4.4) ** 2 < 1 or ((x - 25) / 5) ** 2 + ((z - 2.9) / 3) ** 2 < 1 or ((x + 8.7) / 2.7) ** 2 + ((z + 5.6) / 2.1) ** 2 < 1 or abs(x + 3.5) < 1.6 and z < -11 or -36 < x < -28.5 and 4.6 < z < 9.4: continue
        big = near((x, z), road) > 3 and (z < -4.5 or x < -40 or x > 33) and rnd.random() < .5; r = 1.35 if big else .42
        if any(math.dist((x, z), t[:2]) < (r + t[2]) * .74 for t in trees): continue
        trees.append((x, z, r))
    for x, z, r in sorted(trees, key=lambda t: t[2]):
        c = P(x, z); q = r * S; bam = -34 < x < -21 and z < -3 or x < -38
        col = ((112, 146, 74) if bam else (52, 92, 72)) if r > 1 else (90, 134, 74)
        d.ellipse([c[0] - q, c[1] - q, c[0] + q, c[1] + q], fill=(*col, 200), outline=(30, 50, 38, 210), width=2)
    for x, z in ((.4, -6.8), (20.2, -.4), (32.6, 5.4), (-27.5, -4)):  # 柳
        c = P(x, z); q = 1.3 * S; d.ellipse([c[0] - q, c[1] - q, c[0] + q, c[1] + q], fill=(146, 176, 84, 225), outline=(66, 90, 40, 255), width=3)
    for cx, cz, n in ((-14, 11.5, 26), (-3, 7.5, 20), (11, 8, 26), (33.5, 14, 16), (-25, 14, 26), (3, 13.5, 20), (18, 12.5, 14)):  # 芦苇、荷叶
        for _ in range(n):
            x, z = cx + rnd.gauss(0, 2.3), cz + rnd.gauss(0, 1)
            if inside((x, z), WEST) or inside((x, z), EAST) or 23 < x < 30 and z < 13: continue
            c = P(x, z); q = 11; d.ellipse([c[0] - q, c[1] - q * .7, c[0] + q, c[1] + q * .7], fill=rnd.choice(["#7fa069", "#8aa870", "#d8a0a4"]), outline="#4d6b44", width=2)
    for x, z, w, h in ((7, 17.6, 7, 2.2), (-15, 17, 5, 1.8), (26, 18.4, 6, 1.9)):  # 湖心小洲
        a = [P(x + w / 2 * math.cos(t) * (1 + .12 * math.sin(3 * t)), z + h / 2 * math.sin(t)) for t in [i * math.pi / 12 for i in range(24)]]; d.polygon(a, fill="#6f8d5f", outline="#8d8a72", width=5)
        for i in range(5): c = P(x + (i - 2) * w / 6.5, z); d.ellipse([c[0] - 14, c[1] - 14, c[0] + 14, c[1] + 14], fill="#5a8648", outline="#1e3226", width=2)
    d.rectangle([*P(-3.65 - .9, -13.2), *P(-3.65 + .9, -9.4)], fill="#dcebee", outline="#7fa6ae", width=3)  # 瀑布
    for x, z, w, h in ((-32.2, 7, 6, 4),): # 菜地
        for i in range(5): a = P(x - w / 2, z - h / 2 + i * h / 5); d.rectangle([a[0], a[1], a[0] + w * S, a[1] + h * S / 7], fill="#8a6b45")
    d.rectangle([*P(1.3, .7), *P(8.6, 2.5)], fill="#a5794c", outline=INK, width=3)
    for a, b in (((4.7, 2.4), (6.2, 5.4)), ((24.9, 5), (27.1, 12)), ((22.6, 10), (29.4, 11.8))): d.rectangle([*P(*a), *P(*b)], fill="#a5794c", outline=INK, width=3)
    for a, b, c in (((-5.8, .7), (-.6, 2.5), "#c9cabf"), ((-5.4, -17.1), (-1.8, -15.8), "#8a5f3c")): d.rectangle([*P(*a), *P(*b)], fill=c, outline=INK, width=4)
    for x, z, w, h, c in HOUSES: a, b = P(x - w / 2, z - h / 2), P(x + w / 2, z + h / 2); d.rectangle([*a, *b], fill=c, outline=INK, width=4); y = (a[1] + b[1]) / 2; d.line([a[0], y, b[0], y], fill=INK, width=3)
    for x, z, k in ((31.2, 10.8, 1.25), (21.4, 13.2, .7), (3.4, 4.4, .7), (13.6, 6.4, .7)): c = P(x, z); w, h = 2.4 * k * S, .75 * k * S; d.polygon([(c[0] - w, c[1]), (c[0] - w * .6, c[1] - h), (c[0] + w * .6, c[1] - h), (c[0] + w, c[1]), (c[0] + w * .6, c[1] + h), (c[0] - w * .6, c[1] + h)], fill="#7c5a3c", outline=INK, width=3)
    a, b = P(-20.8, 1.2), P(-18.6, 2.5); d.rectangle([*a, *b], fill="#b98d52", outline=INK, width=3)  # 镖车
    c = P(-44.2, .7); d.rectangle([c[0] - 9, c[1] - 62, c[0] + 9, c[1] + 62], fill="#8b4a38", outline=INK, width=3)  # 村口牌坊

    def dash(a, b, c, w=6, on=20, off=13):
        L = math.dist(a, b); t = 0
        while t < L: u = min(L, t + on); d.line([a[0] + (b[0] - a[0]) * t / L, a[1] + (b[1] - a[1]) * t / L, a[0] + (b[0] - a[0]) * u / L, a[1] + (b[1] - a[1]) * u / L], fill=c, width=w); t = u + off
    q = px(MAIN); d.line(q, fill=RED, width=8, joint="curve")
    for i in range(6, len(q) - 2, 13):
        t = math.atan2(q[i + 1][1] - q[i][1], q[i + 1][0] - q[i][0]); c = q[i]; d.polygon([(c[0] + 22 * math.cos(t), c[1] + 22 * math.sin(t))] + [(c[0] + 19 * math.cos(t + g), c[1] + 19 * math.sin(t + g)) for g in (2.3, -2.3)], fill=RED)
    for q in (px(LOOP), px(SPUR)):
        for i in range(0, len(q) - 2, 2): d.line([q[i], q[i + 1]], fill=RED, width=6)
    c = [P(-12.3, -6.2), P(11.2, -6.2), P(11.2, 6), P(-12.3, 6)]
    for i in range(4): dash(c[i], c[(i + 1) % 4], "#fff6d8", 6)

    def lab(x, z, t, c=INK, n=27):
        f = F(n); p = P(x, z); w = d.textlength(t, font=f) / 2 + 10; h = n * .74; u = max(OX + w + 6, min(OX + W - w - 6, p[0])); d.rounded_rectangle([u - w, p[1] - h, u + w, p[1] + h], 8, fill=CARD); d.text((u, p[1]), t, font=f, fill=c, anchor="mm")
    for a in ((26, 14, "渡口", INK, 38), (4.2, -4.6, "茶楼「翠湖小筑」", INK, 34), (-18, 6.7, "车马场", INK, 38), (17.4, -3.9, "渔家", INK, 34), (-11.9, -7.4, "听水石", INK, 34), (-41, 4.4, "西村口", INK, 38), (-16.4, -18.2, "土地庙"), (-3.2, 3.6, "石拱桥"), (-3.4, -18.2, "独木桥"), (-.6, -9.4, "瀑布"), (-29, -8.4, "竹林"), (-15, -5.4, "马棚"), (-32.2, 9.9, "菜地"), (-37.8, -3.2, "歇脚亭"), (5.4, 6.3, "小栈桥"), (-24.6, -4.2, "周家老屋"),
              (33.4, 12.9, "客船"), (0, 11, "翠湖，芦苇和荷叶收边"), (-42.6, -2.6, "去黑风官道", RED), (6.6, -7.2, "现在的范围", "#7a6a2c", 24), (36, -14, "山坡林子", INK, 25), (12, -22, "北面靠山，越往北越高", INK, 25)): lab(*a)
    for n, x, z in ((1, 26, 8.4), (2, -15.4, 1.2), (3, -21.6, 3.8), (4, -8.7, -4.6), (5, 1.4, -.4), (6, -9, 4.2), (7, 22, 3.4)):
        c = P(x, z); d.ellipse([c[0] - 27, c[1] - 27, c[0] + 27, c[1] + 27], fill=BLUE, outline="#fff", width=5); d.text(c, str(n), font=F(34), fill="#fff", anchor="mm")
    b = P(X0, Z1); d.rectangle([b[0] + 14, b[1] - 74, b[0] + 48 + 10 * S, b[1] - 14], fill=CARD); d.line([b[0] + 30, b[1] - 28, b[0] + 30 + 10 * S, b[1] - 28], fill=INK, width=7); d.text((b[0] + 30, b[1] - 70), "10 米", font=F(26), fill=INK)
    im.paste(plan.crop((OX, OZ, OX + W, OZ + H)), (OX, OZ)); d = ImageDraw.Draw(im)
    d.text((40, 20), "翠湖新手村扩建布局", font=F(58), fill=INK); m, l = length(MAIN), length(LOOP)
    d.text((40, 100), "上北下南。渡口在东，村口在西，主路一条走到底，北坡一圈随便逛", font=F(31, "Medium"), fill="#5b6260")
    y = OZ + H + 40; x = 40
    for k, t in (("m", "主路"), ("l", "北坡小路"), ("c", "现在的范围"), ("n", "剧情场次，1 到 7")):
        if k == "m": d.line([x, y, x + 70, y], fill=RED, width=8)
        elif k == "l": dash((x, y), (x + 70, y), RED, 6, 14, 12)
        elif k == "c": d.rectangle([x - 4, y - 16, x + 74, y + 16], fill="#6f8d5f"); dash((x, y), (x + 70, y), "#fff6d8", 6)
        else: d.ellipse([x + 20, y - 21, x + 62, y + 21], fill=BLUE); d.text((x + 41, y), "1", font=F(26), fill="#fff", anchor="mm")
        d.text((x + 88, y), t, font=F(30, "Medium"), fill=INK, anchor="lm"); x += 150 + d.textlength(t, font=F(30, "Medium"))
    for i, t in enumerate(("1 渡口靠岸   2 搬药箱到车马场   3 黑衣人收钱   4 听水石学吐纳   5 茶楼学剑、打木桩   6 桥头拦路   7 回渡口，去哪由你",
                           "全图约 %d×%d 米，主路约 %d 米，照武当后山的步速走约 %d 秒；北坡小路约 %d 米。" % (X1 - X0, Z1 - Z0, round(m), round(m / WALK_SPEED), round(l)),
                           "茶楼、石拱桥、木桩、小栈桥留在原位，瀑布略往后移，其余往四周接出去。")): d.text((40, y + 50 + i * 56), t, font=F(32, "Medium"), fill=INK)
    im.save(sys.argv[1], quality=90); print(im.size, "主路", round(m, 1), "小路", round(l, 1), "树", len(trees))
