"""把粗模截图拼成一张带标题的图：python3 sheet.py <截图目录> <输出 jpg>"""
import json, sys
from PIL import Image, ImageDraw
from draw_layout import F, INK, BG
V = json.load(open(sys.argv[1] + "/village.json"))["views"]
im = Image.new("RGB", (40 * 3 + 960 * 2, 130 + 610 * 5), BG); d = ImageDraw.Draw(im)
d.text((40, 24), "翠湖新手村粗模", font=F(52), fill=INK); d.text((460, 46), "按游戏里的镜头截的，只看位置和大小，水、房子和地面还没细做", font=F(28, "Medium"), fill="#5b6260")
for i, v in enumerate(V):
    x, y = 40 + i % 2 * 1000, 120 + i // 2 * 610
    d.text((x, y), v[0], font=F(30), fill=INK); im.paste(Image.open(f"{sys.argv[1]}/village_{i}.png").convert("RGB").resize((960, 540), Image.LANCZOS), (x, y + 46))
im.save(sys.argv[2], quality=88)
