#!/usr/bin/env python3
"""偷穿掌教大道袍的小松鹤（看板 #108）。原稿由 agy（Gemini Neon）生成：正、左、背三个站姿。
只取脖子以下的道袍，缩到同一像素密度、压到清虚道长行走图的颜色里；头用松鹤自己的行走图，脸不变。
用法：python3 make_songhe_robe.py [预览图]"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "102_cuihu_village/story"))
from make_prone import TEX, key_magenta, nearest_palette_redmean, normal_for_cell, shrink  # noqa: E402

W, H, FOOT = 64, 96, 92
VIEWS = {0: (100, 420), 1: (550, 850), 3: (925, 1245)}  # 行 -> 原稿里的 x 范围（正、左、背），右边由左边翻过来
NECK = {0: 324, 1: 318, 3: 318}  # 原稿里脖子的高度
INK = (38, 42, 54)
HEAD_END = 53  # 松鹤行走图里，头和下巴到这一行为止


def opaque(cell: np.ndarray, y0: int, y1: int) -> np.ndarray:
    return np.where(cell[y0:y1, :, 3].any(0))[0]


def build() -> Image.Image:
    rgb = np.asarray(Image.open(HERE / "raw/songhe_robe_raw.jpg").convert("RGB"))
    on = key_magenta(rgb)
    own = np.asarray(Image.open(TEX / "npc_wudang_songhe_sheet.png").convert("RGBA"))
    ref = np.asarray(Image.open(TEX / "npc_wudang_qingxu_sheet.png").convert("RGBA"))
    pal = np.unique(np.concatenate([ref[ref[..., 3] > 127][:, :3], own[own[..., 3] > 127][:, :3]]), axis=0)
    robes = {}
    for r, (a, b) in VIEWS.items():
        m = on[NECK[r]:, a:b]
        ys, xs = np.where(m)
        box = np.s_[NECK[r]:NECK[r] + ys.max() + 1, a + xs.min():a + xs.max() + 1]
        k = (ys.max() + 1) / (FOOT - HEAD_END + 3)
        body = shrink(rgb[box], on[box], round((xs.max() - xs.min() + 1) / k))
        f = body[..., 3] > 0
        body[f, :3] = nearest_palette_redmean(body[f, :3].astype(np.float32), pal)
        pad = np.pad(f, 1)
        inner = pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
        body[f & ~inner, :3] = INK  # 别的人都有一圈深色描边
        robes[r] = body
    robes[2] = robes[1][:, ::-1]
    sheet = np.zeros((H * 4, W * 4, 4), np.uint8)
    norm = np.zeros((H * 4, W * 4, 3), np.uint8)
    for r in range(4):
        body = robes[r]
        for c in range(4):
            src = own[r * H:(r + 1) * H, c * W:(c + 1) * W]
            cell = np.zeros((H, W, 4), np.uint8)
            neck = np.where(body[:3, :, 3].any(0))[0]
            chin = opaque(src, HEAD_END - 9, HEAD_END - 3)
            x = round((chin.min() + chin.max()) / 2 - (neck.min() + neck.max()) / 2)
            y = FOOT - body.shape[0]
            cell[y:FOOT, x:x + body.shape[1]] = body
            head = src[:HEAD_END].copy()
            head[HEAD_END - 1:, :] = 0  # 领口以下是围裙
            hm = head[..., 3] > 0
            cell[:HEAD_END][hm] = head[hm]
            sheet[r * H:(r + 1) * H, c * W:(c + 1) * W] = cell
            norm[r * H:(r + 1) * H, c * W:(c + 1) * W] = normal_for_cell(cell, 4.4, 1.5, 1.05)
    Image.fromarray(sheet).save(TEX / "npc_songhe_robe_sheet.png")
    Image.fromarray(norm).save(TEX / "npc_songhe_robe_normal.png")
    return Image.fromarray(sheet)


if __name__ == "__main__":
    im = build()
    if len(sys.argv) > 1:
        bg = Image.new("RGBA", (W * 16, H * 16), (110, 128, 92, 255))
        bg.alpha_composite(im.resize(bg.size, 0))
        bg.save(sys.argv[1])
