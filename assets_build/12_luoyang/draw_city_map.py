"""洛阳城平面规划图（docs/LUOYANG_MAP.md 配图）。

坐标和 Godot 引擎一致：x 向东、z 向南，单位米；第一版中央广场的原点就是地图原点。
运行：python3 assets_build/12_luoyang/draw_city_map.py → docs/images/luoyang_map.png
"""
import os
from PIL import Image, ImageDraw, ImageFont

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(REPO, "docs", "images", "luoyang_map.png")
FONT = "/System/Library/Fonts/Hiragino Sans GB.ttc"

S = 9            # 像素 / 米
X0, X1 = -62, 62
Z0, Z1 = -60, 40
W, H = (X1 - X0) * S, (Z1 - Z0) * S + 120


def P(x, z):
    return ((x - X0) * S, (z - Z0) * S)


def R(x0, z0, x1, z1):
    return [P(x0, z0), P(x1, z1)]


def font(sz):
    return ImageFont.truetype(FONT, sz)


img = Image.new("RGB", (W, H), (236, 228, 208))
d = ImageDraw.Draw(img)

# 城外：夯土地
d.rectangle(R(X0, Z0, X1, Z1), fill=(214, 198, 168))
# 10 m 网格（只画在城外地面上，街区底色会盖住）
for gx in range(-60, 61, 10):
    d.line([P(gx, Z0), P(gx, Z1)], fill=(200, 184, 154), width=1)
for gz in range(-60, 41, 10):
    d.line([P(X0, gz), P(X1, gz)], fill=(200, 184, 154), width=1)
# 城内街区底色
DIST = [
    ("西坊 · 民居巷", (-50, -48, -15, 30), (205, 214, 196)),
    ("东市", (15, -48, 50, 30), (226, 210, 186)),
    ("北街", (-15, -48, 15, -9), (222, 206, 196)),
]
for name, (a, b, c, e), col in DIST:
    d.rectangle(R(a, b, c, e), fill=col)
# 城墙
d.rectangle(R(-52, -50, 52, 32), outline=(110, 96, 80), width=14)
# 主街（石板）
ROAD = (198, 190, 176)
d.rectangle(R(-2.2, 7, 2.2, 32), fill=ROAD)          # 南大街（第一版）
d.rectangle(R(2, -50, 6, -9), fill=ROAD)             # 北街（牌坊北）
d.rectangle(R(15, -2, 50, 2), fill=ROAD)             # 东大街
d.rectangle(R(-50, -2, -15, 2), fill=ROAD)           # 西大街
d.rectangle(R(-40, -30, -37, 0), fill=ROAD)          # 西坊偏巷（暗市）
# 中央广场（第一版，已完成）
d.rectangle(R(-15, -9, 15, 7), fill=(204, 196, 178), outline=(60, 50, 40), width=3)

DONE = (150, 64, 52)
PLAN = (70, 88, 92)


def bld(label, x0, z0, x1, z1, done=False, interior=0, size=15):
    col = DONE if done else PLAN
    box = R(x0, z0, x1, z1)
    if done:
        d.rectangle(box, fill=(232, 214, 200), outline=col, width=3)
    else:
        d.rectangle(box, fill=(232, 232, 226), outline=col, width=2)
        # 虚线效果：在边框上打白点
        (ax, ay), (bx, by) = box
        for t in range(int(ax), int(bx), 10):
            d.line([(t, ay), (t + 4, ay)], fill=(232, 232, 226), width=2)
            d.line([(t, by), (t + 4, by)], fill=(232, 232, 226), width=2)
    cx, cy = (box[0][0] + box[1][0]) / 2, (box[0][1] + box[1][1]) / 2
    txt = label + ("★" * interior)
    d.text((cx, cy), txt, fill=(40, 34, 30), font=font(size), anchor="mm")


# 第一版已建
bld("客栈", -13.5, -8.2, -7.5, -3.5, done=True, interior=1, size=14)
bld("书院", -6.5, -8.0, 0.5, -2.8, done=True, interior=1, size=14)
bld("", 1, -5.6, 7, -4.4, done=True, size=13)
d.text(P(4, -3.6), "牌坊", fill=(40, 34, 30), font=font(12), anchor="mt")
bld("武馆", 7, -10.5, 16, -3.3, done=True, interior=1, size=14)
bld("", -8, -1.6, -5.8, -0.8, done=True, size=12)
d.text(P(-6.9, -0.4), "布告栏", fill=(40, 34, 30), font=font(12), anchor="mt")
d.ellipse([P(-1, 0), P(0.8, 1.8)], fill=(150, 150, 150))
d.text(P(1.6, 0.9), "古井", fill=(40, 34, 30), font=font(12), anchor="lm")

# 规划：北街
bld("威远镖局", -12, -30, 0, -20, interior=2)
bld("六扇门", 9, -30, 21, -20, interior=2)
bld("药铺", -10, -44, -1, -37)
bld("铁匠铺", 9, -44, 18, -37)
bld("布庄", -10, -17, -1, -11, size=13)
# 东市
bld("茶楼", 24, -12, 36, -4, interior=3)
bld("摊贩街", 22, 6, 46, 12, size=14)
# 西坊
bld("民居", -48, -40, -42, -32, size=12)
bld("民居", -34, -40, -28, -32, size=12)
bld("民居", -48, 8, -40, 16, size=12)
bld("暗市", -47, -24, -38, -12, interior=2, size=13)
d.text(P(-42.5, -11), "（夜间开）", fill=(40, 34, 30), font=font(12), anchor="mt")

# 城门与出口
def gate(label, x, z, note):
    d.rectangle([P(x - 3, z - 2), P(x + 3, z + 2)], fill=(120, 60, 48))
    d.text(P(x, z), label, fill=(250, 240, 220), font=font(13), anchor="mm")
    d.text((P(x, z)[0], P(x, z)[1] + 30), note, fill=(60, 40, 30), font=font(13), anchor="mm")


gate("南门", 0, 32, "→ 黑风官道 W01（#22）")
gate("北门", 4, -50, "")
d.text((P(4, -50)[0], P(4, -50)[1] - 28), "→ 丐帮聚义坪（Phase 4，暂锁）", fill=(60, 40, 30), font=font(13), anchor="mm")
gate("东门", 52, 0, "")
d.text((P(52, 0)[0] - 10, P(52, 0)[1] + 30), "→ 嵩山少林（3B，暂锁）", fill=(60, 40, 30), font=font(13), anchor="rm")

# 区名
for name, (a, b, c, e), _ in DIST:
    d.text(P(a + 1.5, b + 1.5), name, fill=(80, 70, 60), font=font(18), anchor="lt")
d.text(P(-14, 6), "中央广场（第一版）", fill=(150, 64, 52), font=font(16), anchor="lb")
d.text(P(2.8, 20), "南大街", fill=(80, 70, 60), font=font(14), anchor="lm")
d.text(P(-60, -59), "洛阳城平面规划（北 ↑，1 格 = 10 m）", fill=(40, 34, 30), font=font(22), anchor="lt")

# 图例
ly = (Z1 - Z0) * S + 20
d.rectangle([20, ly, 50, ly + 22], fill=(232, 214, 200), outline=DONE, width=3)
d.text((60, ly + 11), "第一版已建（PR #9）", fill=(40, 34, 30), font=font(16), anchor="lm")
d.rectangle([300, ly, 330, ly + 22], fill=(232, 232, 226), outline=PLAN, width=2)
d.text((340, ly + 11), "规划中", fill=(40, 34, 30), font=font(16), anchor="lm")
d.text((460, ly + 11), "★ 第一批内景（#19）  ★★ 第二批  ★★★ 以后", fill=(40, 34, 30), font=font(16), anchor="lm")
d.text((20, ly + 56), "坐标与 Godot 一致：x 向东、z 向南，中央广场原点 = 地图原点。数值都是首版规划，按实机试玩调整。",
       fill=(80, 70, 60), font=font(15), anchor="lm")

os.makedirs(os.path.dirname(OUT), exist_ok=True)
img.save(OUT, optimize=True)
print("saved", OUT, img.size)
