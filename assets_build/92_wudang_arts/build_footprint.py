"""松岭石壁上的脚印：22x38 像素，按 0.0175 米一像素投到石壁上。上沿是阴影，下沿一线亮边，看着是凹进去的。"""
import os
import random

from PIL import Image

random.seed(7)
W, H = 22, 38
OUT = os.path.join(os.path.dirname(__file__), "../../demos/godot-cuihu/assets/textures/fx_footprint.png")


def foot(x, y):
    ball = ((x - 11) / 8.4) ** 2 + ((y - 12) / 10.0) ** 2 < 1
    arch = abs(x - 11.6) < 4.6 and 12 < y < 29
    heel = ((x - 11.4) / 6.2) ** 2 + ((y - 29) / 7.0) ** 2 < 1
    return ball or arch or heel


im = Image.new("RGBA", (W, H))
for y in range(H):
    for x in range(W):
        if not foot(x, y):
            continue
        if not foot(x, y + 2):
            col = (176, 176, 158, 255)
        elif not foot(x, y - 3) or not foot(x - 2, y):
            col = (10, 13, 14, 255)
        else:
            col = (28, 32, 32, 255)
        if random.random() < 0.12:
            col = tuple(min(255, v + 12) for v in col[:3]) + (255,)
        im.putpixel((x, y), col)
im.save(OUT)
