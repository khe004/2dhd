"""演出用的表情气泡：一行 6 格、每格 22×22 像素，按 0.0175 m/px 摆进场景。
顺序：alert ！ / ask ？ / dots … / anger 怒 / sweat 汗 / laugh 笑。运行后直接覆盖工程里的 emote_bubbles.png。"""
from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "demos/godot-cuihu/assets/textures/emote_bubbles.png"
N = 22
INK, PAPER, SHADE = (34, 33, 32, 255), (240, 232, 212, 255), (205, 190, 160, 255)
RED, BLUE, GOLD = (176, 52, 36, 255), (66, 112, 138, 255), (190, 134, 48, 255)

GLYPHS = {
    "alert": (RED, ["###", "###", "###", "###", ".#.", ".#.", "...", "###", "###"]),
    "ask": (BLUE, [".####.", "##..##", "....##", "...##.", "..##..", "..##..", "......", "..##..", "..##.."]),
    "dots": (INK, ["##.##.##", "##.##.##"]),
    "anger": (RED, ["..#..#..", "..#..#..", "###..###", "........", "........", "###..###", "..#..#..", "..#..#.."]),
    "sweat": (BLUE, ["...#...", "...#...", "..###..", "..###..", ".#####.", ".##.##.", ".#####.", "..###.."]),
    "laugh": (GOLD, [".##..##.", "#..##..#", "........", "########", "#......#", ".#....#.", "..####.."]),
}


def bubble() -> Image.Image:
    im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    px = im.load()
    w, h = 18, 16
    for y in range(h):
        for x in range(w):
            corner = min(x, w - 1 - x) + min(y, h - 1 - y)
            if corner < 2:
                continue
            edge = x in (0, w - 1) or y in (0, h - 1) or corner == 2
            px[x + 2, y + 1] = INK if edge else (SHADE if y == h - 2 else PAPER)
    for i in range(4):  # 尖角
        for x in range(9 + i // 2, 14 - (i + 1) // 2):
            side = x in (9 + i // 2, 13 - (i + 1) // 2) or i == 3
            px[x, h + i] = INK if side else PAPER
    return im


sheet = Image.new("RGBA", (N * len(GLYPHS), N), (0, 0, 0, 0))
for i, (color, rows) in enumerate(GLYPHS.values()):
    im = bubble()
    ox, oy = 11 - len(rows[0]) // 2, 9 - len(rows) // 2
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c == "#":
                im.putpixel((ox + x, oy + y), color)
    sheet.paste(im, (i * N, 0))
sheet.save(OUT)
print(OUT, sheet.size)
