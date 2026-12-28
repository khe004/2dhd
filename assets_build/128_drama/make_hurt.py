#!/usr/bin/env python3
"""被气浪震倒的武当弟子（看板 #128）：拄剑单膝跪、跌坐捂胸、抬臂挡风、跪地咳嗽。原稿由 agy（Gemini Neon）生成。
抠品红 -> 按站着的身高缩到同一像素密度 -> 只用行走图里的颜色 -> 法线。上面一行朝右，下面一行朝左。
用法：python3 make_hurt.py"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tools/hd2d/sprite"), str(ROOT / "assets_build/102_cuihu_village/story")]
from make_prone import shrink  # noqa: E402
from sprite_tool import key_magenta, nearest_palette_redmean, normal_for_cell  # noqa: E402

TEX = ROOT / "demos/godot-cuihu/assets/textures"
CELL, FOOT, STAND = 96, 92, 74  # STAND：挡风那个人（站着）缩到多高

rgb = np.asarray(Image.open(Path(__file__).parent / "raw_agy/disciple_hurt.jpg").convert("RGB"))
on = key_magenta(rgb)
lab, n = ndimage.label(ndimage.binary_dilation(on, iterations=8))
boxes = sorted((b for i, b in enumerate(ndimage.find_objects(lab)) if (lab[b] == i + 1).sum() > 4000), key=lambda b: b[1].start)
assert len(boxes) == 4, len(boxes)
tight = []
for b in boxes:
    ys, xs = np.where(on[b])
    tight.append(np.s_[b[0].start + ys.min():b[0].start + ys.max() + 1, b[1].start + xs.min():b[1].start + xs.max() + 1])
k = STAND / (tight[2][0].stop - tight[2][0].start)
ref = [np.asarray(Image.open(TEX / f"npc_wudang_disciple{s}_sheet.png").convert("RGBA")) for s in ("", "_combat")]
pal = np.unique(np.concatenate([r[r[..., 3] > 127][:, :3] for r in ref]), axis=0)
sheet = np.zeros((CELL * 2, CELL * 4, 4), np.uint8)
norm = np.zeros((CELL * 2, CELL * 4, 3), np.uint8)
for c, b in enumerate(tight):
    body = shrink(rgb[b], on[b], round((b[1].stop - b[1].start) * k))
    m = body[..., 3] > 0
    body[m, :3] = nearest_palette_redmean(body[m, :3].astype(np.float32), pal)
    h, w = body.shape[:2]
    for r, im in enumerate((body, body[:, ::-1])):
        cell = np.zeros((CELL, CELL, 4), np.uint8)
        x = (CELL - w) // 2
        cell[FOOT - h:FOOT, x:x + w] = im
        s = np.s_[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL]
        sheet[s] = cell
        norm[s] = normal_for_cell(cell, 4.4, 1.5, 1.05)
    print(c, w, h)
Image.fromarray(sheet).save(TEX / "npc_wudang_disciple_hurt_sheet.png")
Image.fromarray(norm).save(TEX / "npc_wudang_disciple_hurt_normal.png")
