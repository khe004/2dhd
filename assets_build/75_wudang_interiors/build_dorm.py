"""武当弟子房室内：房壳、通铺、被褥、衣箱、书案、剑架、脸盆架、衣架、火盆。
blender --background --factory-startup --python build_dorm.py"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from interior_kit import *
shell("WD_Shell", 6.0, -4.2, 3.9, 4.6, [-5.8, -3.25, -.65, .65, 3.25, 5.8], [(-3.25, -.65), (.65, 3.25)], 1.3, (-1.2, 1.4, 3.7), .16)

m = Mesh(); m.box(-4.3, 4.3, 0, .50, -1.05, 1.05, "stone", .03); m.box(-4.36, 4.36, .50, .62, -1.08, 1.12, "red", .03); m.box(-4.3, 4.3, .62, .66, -1.0, 1.0, "wood"); m.done("WD_Bed")
m = Mesh(); m.box(-.66, .66, 0, .08, -.95, .95, "wall", .03); m.box(-.62, .62, .08, .20, -.35, .98, "cloth_blue", .04); m.box(-.62, .62, .10, .24, -.42, -.22, "wall", .03); m.box(-.40, .40, .08, .26, -.90, -.58, "cloth_red", .05); m.done("WD_Bedding")
m = Mesh(); m.box(-.66, .66, 0, .08, -.95, .95, "wall", .03)
for k, c in enumerate(("cloth_blue", "wall", "cloth_blue")): m.box(-.46, .46, .08 + k * .14, .21 + k * .14, -.90, -.36, c, .04)
m.box(-.36, .36, .50, .64, -.84, -.48, "cloth_red", .05); m.done("WD_Folded")
m = Mesh(); m.box(-.62, .62, .08, .66, -.36, .36, "wood", .02); m.box(-.66, .66, .66, .78, -.40, .40, "red", .03)
for x in (-.42, .42): m.box(x - .05, x + .05, .08, .80, -.41, .41, "bronze", .01)
for sx in (-1, 1): m.box(sx * .52 - .07, sx * .52 + .07, 0, .1, -.34, .34, "red")
m.box(-.09, .09, .50, .70, .37, .43, "bronze", .01); m.done("WD_Chest")
m = Mesh(); m.box(-.95, .95, .74, .84, -.42, .42, "red", .02)
for sx in (-1, 1):
    for sz in (-1, 1): m.box(sx * .84 - .05, sx * .84 + .05, 0, .74, sz * .33 - .05, sz * .33 + .05, "red")
m.box(-.30, .40, .84, .855, -.22, .26, "wall"); m.box(.52, .74, .84, .90, -.05, .22, "stone", .01); m.lathe([(.08, .84), (.09, 1.02), (.07, 1.02), (.01, .9)], 8, .66, -.22, "wall")
for x in (.63, .67, .70): m.box(x - .010, x + .010, .95, 1.24, -.23, -.21, "wood")
for i in range(4): m.box(-.80, -.46, .84 + i * .06, .895 + i * .06, -.20 + i * .01, .10, ("cloth_blue", "wall", "cloth_red", "wall")[i]); 
m.done("WD_Desk")
m = Mesh()                                          # 剑架：横摆五把
for s in (-1, 1): m.box(s * .72 - .06, s * .72 + .06, 0, 1.75, -.06, .06, "red", .02); m.box(s * .72 - .07, s * .72 + .07, 0, .10, -.32, .32, "red", .02)
for i in range(5):
    y = .50 + i * .27
    for s in (-1, 1): m.box(s * .72 - .05, s * .72 + .05, y - .05, y, .05, .22, "red")
    m.box(-.95, .60, y, y + .06, .10, .15, ("wood", "cloth_blue")[i % 2]); m.box(.60, .66, y - .06, y + .12, .07, .18, "bronze"); m.box(.66, .98, y + .005, y + .055, .105, .145, "red")
m.done("WD_SwordRack")
m = Mesh()                                          # 脸盆架
for s in (-1, 1):
    for z in (-.26, .26): m.box(s * .30 - .03, s * .30 + .03, 0, 1.5 if z < 0 else .82, z - .03, z + .03, "red")
m.box(-.34, .34, .68, .74, -.30, .30, "red"); m.box(-.36, .36, 1.44, 1.52, -.30, -.22, "red"); m.lathe([(.18, .74), (.33, .90), (.36, .92), (.30, .90), (.01, .80)], 14, 0, 0, "bronze"); m.box(-.22, .16, 1.0, 1.47, -.23, -.19, "wall"); m.done("WD_Basin")
m = Mesh()                                          # 衣架，搭着两件道袍
for s in (-1, 1): m.box(s * .85 - .04, s * .85 + .04, 0, 1.8, -.04, .04, "red"); m.box(s * .85 - .05, s * .85 + .05, 0, .08, -.28, .28, "red")
m.box(-1.0, 1.0, 1.74, 1.82, -.05, .05, "red", .01)
for x, c in ((-.42, "cloth_blue"), (.40, "wall")): m.box(x - .33, x + .33, .62, 1.80, .05, .10, c, .02); m.box(x - .33, x + .33, .95, 1.80, -.10, -.05, c, .02); m.box(x - .33, x + .33, 1.80, 1.85, -.10, .10, c, .02); m.box(x - .33, x + .33, 1.15, 1.24, .09, .12, "red")
m.done("WD_Robes")
m = Mesh(); m.lathe([(.34, .16), (.44, .30), (.48, .40), (.38, .40), (.30, .30), (.01, .28)], 14, 0, 0, "bronze")
for k in range(3): t = 2 * math.pi * k / 3; m.lathe([(.06, 0), (.05, .22)], 6, .32 * math.cos(t), .32 * math.sin(t), "bronze")
m.done("WD_Brazier")
lamp_stand("WD_LampStand"); export("wd_dorm_in")
