"""沈青鸢的占位精灵：把布庄姑娘的衣裳换个颜色。正式精灵画好后同名覆盖，这个目录就可以删了。

python3 assets_build/shen_placeholder/make.py
"""
import colorsys, os, shutil
from PIL import Image

T = os.path.join(os.path.dirname(__file__), "../../demos/godot-cuihu/assets/textures/")
SRC = "npc_ly_vendor_silk"


def recolor(hue_top, sat, lift):
    im = Image.open(T + SRC + "_sheet.png").convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0 or y % 96 < 47:  # 头和脖子不动
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if v < 0.22 or s < 0.25 or (0.02 < h < 0.12 and v > 0.80):  # 描边、白领、手
                continue
            r, g, b = colorsys.hsv_to_rgb(hue_top, sat, min(1.0, v * lift))
            px[x, y] = (round(r * 255), round(g * 255), round(b * 255), a)
    return im


for name, args in {"npc_wudang_shen": (0.53, 0.22, 1.28), "npc_wudang_shen_casual": (0.55, 0.20, 0.92)}.items():
    recolor(*args).save(T + name + "_sheet.png")
    shutil.copy(T + SRC + "_normal.png", T + name + "_normal.png")
    # 头像也从精灵上裁（和演出里没头像的人取同一块）；半身立绘 bust_<同名>.png 画好后对白会自动换成立绘
    Image.open(T + name + "_sheet.png").crop((8, 12, 56, 60)).resize((96, 96), 0).save(T + "portrait_" + name + ".png")
