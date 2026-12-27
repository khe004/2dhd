#!/usr/bin/env python3
"""罗伯半身立绘：品红底原稿抠底、对齐眼线、下缘渐隐，出 768×1024 透明图；再裁一张 64×64 头像。
用法：python3 make_bust.py [预览图]
原稿由 agy 生图，提示词：老船家，六十来岁，斗笠推到脑后，灰白短须，褪色靛蓝短褂打补丁，一肩蓑衣一肩缆绳，工笔水墨，纯品红底。"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

HERE = Path(__file__).resolve().parent
TEX = HERE.parents[2] / "demos/godot-cuihu/assets/textures"
W, H, K = 768, 1024, 0.85
EYE_RAW, EYE_Y, CENTER_RAW = 371, 287, 500

rgb = np.asarray(Image.open(HERE / "raw/bust_npc_luobo.jpg").convert("RGB")).astype(float)
bg = np.median(np.concatenate([rgb[:12].reshape(-1, 3), rgb[:300, :12].reshape(-1, 3)]), 0)
# 品红占多少：红蓝都比绿高出来的那部分
mag = np.clip((np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1]) / (min(bg[0], bg[2]) - bg[1]), 0, 1)
near = ndi.binary_dilation(mag > 0.6, iterations=4)
alpha = np.where(near, 1 - np.clip((mag - 0.04) / 0.9, 0, 1), 1.0)
lab, n = ndi.label(alpha > 0.3)
size = ndi.sum(np.ones(lab.shape), lab, range(1, n + 1))
alpha[~np.isin(lab, np.where(size > 400)[0] + 1)] = 0
a = np.maximum(alpha, 0.05)[..., None]
c = np.clip((rgb - bg * (1 - a)) / a, 0, 255)
spill = np.clip(np.minimum(c[..., 0], c[..., 2]) - c[..., 1], 0, None)
c[..., 0] -= spill
c[..., 2] -= spill
pre = Image.fromarray(np.dstack([c * alpha[..., None], alpha * 255]).round().astype("uint8")).resize((round(1024 * K),) * 2, Image.LANCZOS)
canvas = Image.new("RGBA", (W, H))
canvas.paste(pre, (round(W / 2 - CENTER_RAW * K), round(EYE_Y - EYE_RAW * K)))
out = np.asarray(canvas).astype(float)
al = out[..., 3:] / 255
out[..., :3] = np.where(al > 0, np.clip(out[..., :3] / np.maximum(al, 1e-3), 0, 255), 0)
end = EYE_Y + (1024 - EYE_RAW) * K - 6
out[..., 3] *= np.clip((end - np.arange(H)[:, None]) / 170, 0, 1) ** 0.8
out[out[..., 3] < 1] = 0
bust = Image.fromarray(out.round().astype("uint8"))
bust.save(TEX / "portraits/bust_npc_luobo.png", optimize=True)
face = bust.crop((230, 60, 630, 460)).resize((64, 64), Image.LANCZOS).quantize(28, method=Image.Quantize.FASTOCTREE).convert("RGBA")
f = np.asarray(face).copy()
f[..., 3] = np.where(f[..., 3] > 127, 255, 0)
f[f[..., 3] == 0] = 0
Image.fromarray(f).save(TEX / "portrait_npc_luobo.png")
board = Image.new("RGB", (W * 2, H))
for j, col in enumerate(("#14181C", "#EFE5CF")):
    b = Image.new("RGB", (W, H), col)
    b.paste(bust, (0, 0), bust)
    board.paste(b, (j * W, 0))
if len(sys.argv) > 1:
    board.save(sys.argv[1])
