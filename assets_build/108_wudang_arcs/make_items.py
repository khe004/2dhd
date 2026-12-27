#!/usr/bin/env python3
"""演出里的小道具和幼虎（看板 #108）。原稿由 agy（Gemini Neon）画，提示词见 PROMPTS.md。
用法：python3 make_items.py [预览图]
小道具出 cut_<名字>.png（单张）；幼虎出 npc_tiger_cub 表：4 行朝向同一张侧脸，左右镜像，列是 站、走、叫、叫后喘。"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
TEX = HERE.parents[1] / "demos/godot-cuihu/assets/textures"
sys.path.insert(0, str(HERE.parents[1] / "assets_build/46_character_portraits"))
from process_portraits import remove_magenta_background

# 名字、在场景里的宽（像素，1 像素 = 0.0175 米）
ITEMS = [("foodbox", 23), ("teapot", 18), ("melon", 20), ("slice", 14), ("rinds", 20), ("kite", 30), ("tassel", 13), ("noodles", 17), ("bottle", 9), ("robe", 38), ("paper", 17), ("straw", 18)]
CELL, FOOT = (64, 96), 92
CUB_W = 40


def shrink(rgb: np.ndarray, a: np.ndarray, w: int) -> Image.Image:
    """按面积缩小，透明边按一半算；颜色只取不透明的部分"""
    k = w / a.shape[1]
    size = (w, max(1, round(a.shape[0] * k)))
    al = np.asarray(Image.fromarray(a.astype("float32")).resize(size, Image.BOX))
    ch = [np.asarray(Image.fromarray((rgb[..., i] * a).astype("float32")).resize(size, Image.BOX)) for i in range(3)]
    out = np.zeros((size[1], size[0], 4), "uint8")
    on = al > 0.5
    for i in range(3):
        out[..., i][on] = np.clip(ch[i][on] / al[on] * 0.92, 0, 255)  # 压一点亮度，和场景里的道具靠拢
    out[..., 3] = on * 255
    return Image.fromarray(out)


def pieces(name: str, cols: int, rows: int):
    rgb, a = remove_magenta_background(np.asarray(Image.open(HERE / "raw" / name).convert("RGB")))
    m = np.asarray(a).astype(float)
    m = m / 255 if m.max() > 1 else m
    h, w = m.shape
    lab, n = ndimage.label(ndimage.binary_dilation(m > 0.5, iterations=4))
    out = {}
    for r in range(rows):
        for c in range(cols):
            keep = np.zeros_like(m)
            for i in range(1, n + 1):
                ys, xs = np.nonzero(lab == i) if (r, c) == (0, 0) else out["idx"][i]
                if (r, c) == (0, 0):
                    out.setdefault("idx", {})[i] = (ys, xs)
                if int(ys.mean() * rows / h) == r and int(xs.mean() * cols / w) == c:
                    keep[ys, xs] = 1
            k = m * keep
            ys, xs = np.nonzero(k > 0.5)
            box = slice(ys.min(), ys.max() + 1), slice(xs.min(), xs.max() + 1)
            yield np.asarray(rgb)[box].astype(float), k[box]


def limit(im: Image.Image, colors: int) -> Image.Image:
    a = np.asarray(im)
    q = im.convert("RGB").quantize(colors, method=Image.MEDIANCUT, dither=Image.NONE).convert("RGB")
    out = np.dstack([np.asarray(q), a[..., 3]])
    out[a[..., 3] == 0] = 0
    return Image.fromarray(out)


def drape(im: Image.Image) -> Image.Image:
    """袍子披在人身上：平摊的两只袖子顺着肩垂下来，颜色换成宋明远身上的藏青"""
    a = np.asarray(im)
    h, w = a.shape[:2]
    out = np.zeros((h + 6, w, 4), "uint8")
    mid = (w - 1) / 2
    for x in range(w):
        d = abs(x - mid)
        down = 0 if d < 6 else min(6, round((d - 6) * 0.8))
        nx = round(mid + (x - mid) * (1.0 if d < 8 else (8 + (d - 8) * 0.35) / d))
        col = a[:, x]
        on = col[:, 3] > 0
        out[down:down + h, nx][on] = col[on]
    lum = out[..., :3].mean(axis=2)
    lo, hi = np.percentile(lum[out[..., 3] > 0], [2, 98])
    k = np.clip((lum - lo) / (hi - lo), 0, 1)[..., None]
    out[..., :3] = np.where(out[..., 3:] > 0, np.array([26, 30, 48]) * (1 - k) + np.array([84, 98, 138]) * k, 0).astype("uint8")
    return Image.fromarray(out)


def normal(sheet: Image.Image) -> Image.Image:
    """轮廓鼓起来的法线（OpenGL，绿朝上）"""
    a = np.asarray(sheet)[..., 3] > 0
    d = np.minimum(ndimage.distance_transform_edt(a), 6.0)
    hgt = ndimage.gaussian_filter(np.sqrt(d / 6.0) * 4.0, 1.0)
    gy, gx = np.gradient(hgt)
    n = np.dstack([-gx, gy, np.ones_like(hgt)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    out = ((n * 0.5 + 0.5) * 255).round().astype("uint8")
    out[~a] = (128, 128, 255)
    return Image.fromarray(np.dstack([out, a * 255]).astype("uint8"))


def beard() -> Image.Image:
    """画在松鹤脸上的胡子：手点的几笔墨"""
    im = Image.new("RGBA", (9, 7))
    for x, y in [(0, 1), (1, 0), (2, 0), (3, 1), (5, 1), (6, 0), (7, 0), (8, 1), (3, 4), (4, 4), (5, 4), (4, 5), (4, 6), (3, 5)]:
        im.putpixel((x, y), (38, 34, 36, 255))
    return im


def main():
    beard().save(TEX / "cut_beard.png")
    made = []
    for (name, w), (rgb, a) in zip(ITEMS, pieces("items_raw.jpg", 4, 3)):
        im = limit(shrink(rgb, a, w), 20)
        if name == "robe":
            im = drape(im)
        im.save(TEX / f"cut_{name}.png")
        made.append(im)
    cubs = list(pieces("tiger_cub_raw.jpg", 4, 1))
    k = CUB_W / cubs[0][1].shape[1]
    f = [shrink(rgb, a, round(a.shape[1] * k)) for rgb, a in cubs]  # 站、叫、走一、走二
    sheet = Image.new("RGBA", (CELL[0] * 4, CELL[1] * 4))
    for r in range(4):
        for c, im in enumerate([f[0], f[2], f[1], f[0]]):
            if r == 1:
                im = im.transpose(Image.FLIP_LEFT_RIGHT)
            sheet.alpha_composite(im, (c * CELL[0] + (CELL[0] - im.width) // 2, r * CELL[1] + FOOT - im.height))
    sheet = limit(sheet, 32)
    sheet.save(TEX / "npc_tiger_cub_sheet.png")
    normal(sheet).save(TEX / "npc_tiger_cub_normal.png")
    if len(sys.argv) > 1:
        out = Image.new("RGBA", (1200, 560), (96, 112, 100, 255))
        x = 10
        for im in made:
            big = im.resize((im.width * 4, im.height * 4), 0)
            out.alpha_composite(big, (x, 10)); x += big.width + 14
        cub = sheet.crop((0, 96, 256, 288)).resize((1024, 768), 0)
        out.alpha_composite(cub.crop((0, 200, 1024, 390)), (10, 180)); out.alpha_composite(cub.crop((0, 584, 1024, 768)), (10, 370))
        out.save(sys.argv[1])


if __name__ == "__main__":
    main()
