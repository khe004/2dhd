"""玉虚宫大殿室内：房壳、神坛、神龛幔帐、供桌、大柱、烛架、钟、鼓、经柜、长幡。
blender --background --factory-startup --python build_hall.py"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from interior_kit import *
shell("WH_Shell", 11.0, -7.6, 5.6, 8.2, [-10.8, -7.2, -3.9, 3.9, 7.2, 10.8], [(-7.2, -4.6), (4.6, 7.2)], 2.0, (-4.2, -.6, 3.0, 5.4), .26)

m = Mesh()                                          # 神坛：须弥座三层
for a, z1, y0, y1 in ((4.3, 1.75, -.1, .28), (3.9, 1.45, .28, .92), (4.1, 1.60, .92, 1.16)): m.box(-a, a, y0, y1, -1.6, z1, "stone", .04)
for k in range(7): x = -3.3 + k * 1.1; m.box(x - .38, x + .38, .40, .80, 1.43, 1.50, "stone", .03)
m.done("WH_Altar")

m = Mesh()                                          # 神龛：两柱一额，两边挂幔帐
for s in (-1, 1):
    m.box(s * 3.4 - .16, s * 3.4 + .16, 0, 5.9, -.16, .16, "red", .03); m.lathe([(.26, 0), (.28, .16), (.2, .26)], 10, s * 3.4, 0, "stone")
    n = 9; x0, x1 = s * 3.2, s * 1.9
    for k in range(n):
        a, b = x0 + (x1 - x0) * k / n, x0 + (x1 - x0) * (k + 1) / n; t = k / n; low = .5 + 3.0 * t * t; z = .10 + .10 * (k % 2); a, b = min(a, b), max(a, b); m.box(a, b, low, 5.3, z - .05, z + .05, "cloth_red")
    m.box(s * 3.05 - .32, s * 3.05 + .32, 2.2, 2.36, .02, .34, "bronze", .03)
m.box(-3.7, 3.7, 5.3, 5.8, -.18, .18, "paint", .03); m.box(-3.8, 3.8, 5.8, 6.0, -.26, .26, "red", .03); brackets(m, -3.4, 3.4, .1, 6.0, 7)
for k in range(16): x = -3.2 + k * .4; m.box(x, x + .4, 4.85 + .10 * (k % 2), 5.3, .20, .26, "cloth_red")
m.done("WH_Shrine")

m = Mesh(); m.box(-1.9, 1.9, 1.02, 1.14, -.48, .48, "red", .03)  # 供桌
for s in (-1, 1):
    m.box(s * 1.72 - .09, s * 1.72 + .09, 0, 1.02, -.40, .40, "red", .03); m.box(s * 1.9 - .10, s * 1.9 + .10, 1.10, 1.30, -.48, .48, "red", .04)
m.box(-1.7, 1.7, .30, 1.02, .42, .47, "cloth_red"); m.lathe([(.12, 1.14), (.26, 1.24), (.30, 1.42), (.24, 1.44), (.22, 1.36), (.01, 1.34)], 12, 0, .05, "bronze")
for x in (-.05, 0, .05): m.box(x - .010, x + .010, 1.34, 1.80, .04, .06, "red")
for s in (-1, 1):
    m.lathe([(.13, 1.14), (.05, 1.20), (.05, 1.44), (.12, 1.48), (.05, 1.50), (.05, 1.84), (.01, 1.85)], 8, s * .62, .05, "bronze"); m.lathe([(.12, 1.14), (.24, 1.24), (.24, 1.27), (.01, 1.27)], 10, s * 1.2, .05, "wall")
    for q in range(4): t = q * math.pi / 2; blob(m, s * 1.2 + (.10 * math.cos(t) if q else 0), 1.34 + (.0 if q else .12), .05 + (.10 * math.sin(t) if q else 0), .09, .085, .09, ("red", "wood")[q % 2], 8, 6)
m.done("WH_Table")

m = Mesh(); m.lathe([(.55, 0), (.58, .14), (.44, .30), (.36, .40)], 12, 0, 0, "stone"); m.lathe([(.34, .36), (.34, 4.0), (.31, 8.2)], 14, 0, 0, "red"); m.lathe([(.36, 6.4), (.36, 6.9)], 14, 0, 0, "paint"); m.done("WH_Pillar")
m = Mesh(); m.box(-.42, .42, 4.9, 5.0, -.05, .05, "red"); m.box(-.36, .36, 2.0, 4.9, -.02, .02, "cloth_blue"); m.box(-.44, -.36, 2.0, 4.9, -.03, .03, "cloth_red"); m.box(.36, .44, 2.0, 4.9, -.03, .03, "cloth_red"); m.done("WH_Banner")

m = Mesh()                                          # 三层烛架
m.lathe([(.34, 0), (.30, .08), (.06, .16), (.05, 2.2), (.01, 2.3)], 10, 0, 0, "bronze")
for r, y, n in ((.72, 1.0, 8), (.50, 1.55, 6), (.28, 2.05, 4)):
    m.lathe([(r - .06, y), (r + .04, y), (r + .04, y + .05), (r - .06, y + .05)], 16, 0, 0, "bronze")
    for k in range(n): t = 2 * math.pi * k / n; x, z = r * math.cos(t), r * math.sin(t); m.box(x - .035, x + .035, y + .05, y + .24, z - .035, z + .035, "wall")
    for k in range(4): t = math.pi * k / 2; m.box(*sorted((0, r * math.cos(t) or .02)), y, y + .04, *sorted((0, r * math.sin(t) or .02)), "bronze")
m.done("WH_Candles")

def frame(m, w, h, d):
    for s in (-1, 1): m.box(s * w - .08, s * w + .08, 0, h, -.08, .08, "red", .02); m.box(s * w - .10, s * w + .10, 0, .16, -d, d, "red", .03)
    m.box(-w - .3, w + .3, h, h + .16, -.10, .10, "red", .03)
m = Mesh(); frame(m, .95, 2.5, .6); m.lathe([(.70, .75), (.62, .85), (.56, 1.5), (.46, 2.0), (.20, 2.2), (.06, 2.24), (.08, 2.5)], 16, 0, 0, "bronze"); m.lathe([(.64, 1.05), (.66, 1.12), (.62, 1.18)], 16, 0, 0, "bronze"); m.done("WH_Bell")
m = Mesh(); frame(m, 1.05, 1.0, .6); N = 20
for z0, z1, r, t in ((-.42, .42, .84, "red"), (.40, .47, .76, "wall"), (-.47, -.40, .76, "wall"), (-.30, -.22, .88, "bronze"), (.22, .30, .88, "bronze")): m.poly([(r * math.cos(2 * math.pi * k / N), 1.72 + r * math.sin(2 * math.pi * k / N)) for k in range(N)], z0, z1, t)
m.done("WH_Drum")

m = Mesh(); rng = random.Random(3)                  # 经柜：格子里摆经卷
m.box(-1.5, 1.5, 0, .25, 0, .6, "red", .02); m.box(-1.5, 1.5, .25, 3.0, 0, .06, "wood"); m.box(-1.6, 1.6, 3.0, 3.16, -.02, .66, "red", .02)
for k in range(5): x = -1.47 + k * .735; m.box(x - .04, x + .04, .25, 3.0, 0, .6, "red")
for j in range(5):
    y = .25 + j * .55; m.box(-1.5, 1.5, y, y + .05, 0, .58, "wood")
    for k in range(4):
        for q in range(3): x = -1.30 + k * .735 + q * .19; m.box(x - .07, x + .07, y + .05, y + .05 + rng.uniform(.22, .4), .14, .5, rng.choice(["wall", "cloth_blue", "cloth_red", "wood"]))
m.done("WH_Scriptures")
export("wd_hall_in")
