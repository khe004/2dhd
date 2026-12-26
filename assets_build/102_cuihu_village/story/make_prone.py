#!/usr/bin/env python3
"""倒地的人（看板 #102）：趴着，脸朝下。原稿由 agy（Gemini Neon）生成，在 raw/prone_*_raw.jpg。
抠品红 -> 按站着的身高缩到同一像素密度 -> 只用这个人行走图里的颜色 -> 法线。
每张两格：上面头朝右，下面头朝左（法线分别算，不能直接翻）。
用法：python3 make_prone.py [预览图]"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/hd2d/sprite"))
from sprite_tool import key_magenta, nearest_palette_redmean, normal_for_cell  # noqa: E402

RAW = Path(__file__).resolve().parent / "raw"
TEX = ROOT / "demos/godot-cuihu/assets/textures"
CW, CH, FOOT = 96, 48, 44
# 原稿名: (行走图, 输出名, 从头到脚多长)
WHO = {
    "hero": ("swordsman_sheet.png", "swordsman_prone", 78),
    "scout": ("enemy_heifeng_blade_walk_sheet.png", "enemy_heifeng_blade_prone", 74),
    "luobo": ("npc_luobo_sheet.png", "npc_luobo_prone", 78),
}


def shrink(rgb: np.ndarray, on: np.ndarray, width: int) -> np.ndarray:
    """每个目标像素取覆盖范围里前景的中位色，边缘不混进品红。"""
    k = rgb.shape[1] / width
    height = round(rgb.shape[0] / k)
    out = np.zeros((height, width, 4), np.uint8)
    for y in range(height):
        for x in range(width):
            s = np.s_[int(y * k):max(int((y + 1) * k), int(y * k) + 1), int(x * k):int((x + 1) * k)]
            m = on[s]
            if m.size and m.mean() >= 0.5:
                out[y, x, :3] = np.median(rgb[s][m], axis=0)
                out[y, x, 3] = 255
    return out


def build(name: str) -> Image.Image:
    ref_file, out_name, length = WHO[name]
    rgb = np.asarray(Image.open(RAW / f"prone_{name}_raw.jpg").convert("RGB"))
    on = key_magenta(rgb)
    ys, xs = np.where(on)
    box = np.s_[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    body = shrink(rgb[box], on[box], length)
    raw = body[..., :3].copy()
    ref = np.asarray(Image.open(TEX / ref_file).convert("RGBA"))
    pal = np.unique(ref[ref[..., 3] > 127][:, :3], axis=0)
    if name == "hero":  # 腰带和剑穗的红，别拿来画坎肩
        pal = pal[pal[:, 0].astype(int) - pal[:, 1] <= 42]
    m = body[..., 3] > 0
    straw = m & (body[..., 0].astype(int) - body[..., 2] > 60) & (np.arange(body.shape[1]) > body.shape[1] * 0.62) & (name == "luobo")
    straw[-9:, :int(body.shape[1] * 0.88)] = False  # 帽檐底下是手
    body[m, :3] = nearest_palette_redmean(body[m, :3].astype(np.float32), pal)
    if straw.any():  # 斗笠：站着那张最常见的几个草色，按明暗排开，不然会混进肤色和木色
        hat = ref[96 + 18:96 + 33, 8:56]  # 行走图一格高 96
        cols, n = np.unique(hat[hat[..., 3] > 127][:, :3], axis=0, return_counts=True)
        cols = cols[(cols[:, 0].astype(int) - cols[:, 2] > 30) & (n >= 12)]
        body[straw, :3] = nearest_palette_redmean(raw[straw].astype(np.float32) * 0.94, cols)
    h, w = body.shape[:2]
    assert h <= FOOT, (name, h)
    sheet = np.zeros((CH * 2, CW, 4), np.uint8)
    norm = np.zeros((CH * 2, CW, 4), np.uint8)
    for r, b in enumerate((body, body[:, ::-1])):
        cell = np.zeros((CH, CW, 4), np.uint8)
        x = (CW - w) // 2
        cell[FOOT - h:FOOT, x:x + w] = b
        sheet[r * CH:(r + 1) * CH] = cell
        norm[r * CH:(r + 1) * CH, :, :3] = normal_for_cell(cell, 4.4, 1.5, 1.05)
        norm[r * CH:(r + 1) * CH, :, 3] = 255
    Image.fromarray(sheet).save(TEX / f"{out_name}_sheet.png")
    Image.fromarray(norm[..., :3]).save(TEX / f"{out_name}_normal.png")
    print(out_name, w, h)
    return Image.fromarray(sheet)


if __name__ == "__main__":
    made = [build(n) for n in WHO]
    if len(sys.argv) > 1:
        out = Image.new("RGBA", (3 * CW * 5, CH * 2 * 5), (110, 128, 92, 255))
        for i, im in enumerate(made):
            out.alpha_composite(im.resize((CW * 5, CH * 10), 0), (i * CW * 5, 0))
        out.save(sys.argv[1])
