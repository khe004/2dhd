"""布局图：全城平面图一张，默认镜头灰模拼图一张。python3 draw_plan.py <灰模目录> <输出目录>"""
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


def plan(m, s):
    """按每米 s 像素画平面图，只画形体，字由总图另标。"""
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
    return im


def overview(outd):
    """全城一张：城里大图在上，定鼎门外小图在下。只标玩家认得的地方。"""
    south, city = MAPS; s = (W - 80) / (city["bounds"][1] - city["bounds"][0]); p, q = plan(city, s), plan(south, s)
    top = 170; H2 = top + p.size[1] + 90 + q.size[1] + 40; im = Image.new("RGB", (W, H2), BG); d = ImageDraw.Draw(im)
    d.text((40, 22), "洛阳：城里一整张图，走到哪都不切", font=F(60, "Bold"), fill=INK); d.text((40, 104), "北在上。红圈是切图的地方，只有城门、三扇进屋的门和以后的新内景", font=F(33), fill="#5b6260")
    im.paste(p, (40, top)); x0, _, z0, _ = city["bounds"]; P = lambda x, z: (40 + (x - x0) * s, top + (z - z0) * s)
    sx0, _, sz0, _ = south["bounds"]; ox, oy = int(P(0, 0)[0] - q.size[0] / 2), top + p.size[1] + 90; im.paste(q, (ox, oy)); d.rectangle([ox, oy, ox + q.size[0], oy + q.size[1]], outline=INK, width=4)
    ring = lambda c, t="": (d.ellipse([c[0] - 15, c[1] - 15, c[0] + 15, c[1] + 15], outline=RED, width=6, fill="#fff3d6"), d.text((c[0] + 24, c[1]), t, font=F(26, "Bold"), fill=RED, anchor="lm"))
    a = P(0, 22.6); b = (ox + (0 - sx0) * s, oy + (-7.2 - sz0) * s); d.line([a, b], fill=RED, width=8); ring(a); ring(b); ring((ox + (3.4 - sx0) * s, oy + (17.2 - sz0) * s), "去黑风官道")
    def tag(x, z, t, big=False, c=INK):
        f = F(40 if big else 25, "Bold"); w = d.textlength(t, font=f); h = 27 if big else 18; X, Y = P(x, z); X = max(46 + w / 2 + 8, min(W - 50 - w / 2, X)); d.rounded_rectangle([X - w / 2 - 8, Y - h, X + w / 2 + 8, Y + h], 7, fill="#23292b" if big else PAPER); d.text((X, Y), t, font=f, fill="#fffdf5" if big else c, anchor="mm")
    for x, z, t in ((0, 7.4, "中央广场"), (-24, -24.4, "北街"), (76, .2, "东市"), (-68, .2, "西坊"), (0, 14.6, "南大街"), (70, 10.6, "漕渠")): tag(x, z, t, True)
    for x, z, t in ((-20, -9.4, "洛水客栈"), (-9, -10.6, "书院"), (13.2, -9.8, "武馆"), (-30.9, -34, "布庄"), (-21.6, -34, "药铺"), (-10.1, -34.6, "威远镖局"), (11, -35.8, "六扇门"), (24.4, -34, "铁匠铺"), (0, -40.6, "北邙门"), (49.3, -10, "清茗茶楼"), (35.6, -4.9, "果蔬、点心摊"), (67.4, -4.9, "古玩、绸布摊"), (81, -10.6, "嵩阳门"),
                    (-35.5, -9.6, "当铺"), (-46.4, -9.6, "杂货铺"), (-67, -8.6, "民居小院"), (-56, -23.6, "暗市（夜里开）"), (0, -13.3, "长坡，一共升 4 米"), (8.6, -4.0, "布告栏")): tag(x, z, t)
    for x, z in ((-20, -5.9), (-9, -6.6), (13.2, -6.0)): ring(P(x, z))
    d.text((ox - 30, oy + 40), "定鼎门外（单独一小张）", font=F(34, "Bold"), fill=INK, anchor="rm"); d.text((ox - 30, oy + 90), "护城河、石桥、城门楼。头一次进洛阳先看见大城", font=F(27), fill="#3f4745", anchor="rm")
    X, Y = 60, oy + q.size[1] - 40; d.line([X, Y, X + 10 * s, Y], fill=INK, width=6); d.text((X, Y - 40), "10 米", font=F(26, "Bold"), fill=INK)
    im.save(f"{outd}/2026-12-27-luoyang-1-plan.jpg", quality=90)


def shots(views, outd):
    """灰模画面拼成一张。"""
    pick = [("south", 2), ("all", 0), ("all", 1), ("all", 2), ("all", 3), ("all", 4), ("all", 6), ("all", 7), ("all", 8), ("all", 9)]; vw = (W - 100) // 2; vh = vw * 9 // 16; by = {m["id"]: m for m in MAPS}
    im = Image.new("RGB", (W, 130 + (len(pick) + 1) // 2 * (vh + 66)), BG); d = ImageDraw.Draw(im); d.text((40, 24), "灰模：用游戏里的镜头看，只看位置、大小和疏密", font=F(52, "Bold"), fill=INK)
    for i, (k, n) in enumerate(pick):
        X, Y = 40 + i % 2 * (vw + 20), 120 + i // 2 * (vh + 66); d.text((X, Y), by[k]["views"][n][0], font=F(32, "Bold"), fill=INK); im.paste(Image.open(f"{views}/view_{k}_{n}.png").convert("RGB").resize((vw, vh), Image.LANCZOS), (X, Y + 48))
    im.save(f"{outd}/2026-12-27-luoyang-2-graybox.jpg", quality=86)


if __name__ == "__main__":
    overview(sys.argv[2]); shots(*sys.argv[1:3])
