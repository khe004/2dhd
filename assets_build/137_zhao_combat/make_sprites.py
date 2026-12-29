#!/usr/bin/env python3
"""赵镖头的出招表（看板 #137）。原稿由 agy 照他的走路精灵画，提示词见 PROMPTS.md。
按站姿对齐到走路表的身高，颜色吸附到他自己的色板加几档钢色。用法：python3 make_sprites.py [预览图路径]"""
import importlib.util, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
_spec = importlib.util.spec_from_file_location("npc_arts", HERE.parent / "99_npc_arts/make_sprites.py")
arts = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(arts)
hero, mq, wd, pns, H = arts.hero, arts.mq, arts.wd, arts.pns, arts.H


def flip_scabbard(c: np.ndarray) -> None:
    """刀鞘斜背在背上，正面看鞘尾该从画面右边的胯后露出来；原稿正面中间两格画反了，翻过去"""
    tail = np.zeros_like(c)
    for y in range(66, 80):
        edge = max(49, round(53 - (y - 67) * .5))
        tail[y, :edge] = c[y, :edge]; c[y, :edge] = 0
        if c[y, edge, 3]: c[y, edge] = (26, 20, 24, 255)
    tail = np.roll(tail[:, ::-1], -3, axis=1)
    put = (c[..., 3] == 0) & (tail[..., 3] > 0)
    c[put] = tail[put]


def soften_mouth(c: np.ndarray, left: bool) -> None:
    """走路图上没有胡子；原稿侧面嘴边画深了，淡回走路图嘴的颜色"""
    ys, xs = np.nonzero(c[:40, :, 3]); top = ys.min()
    for y in range(top + 23, top + 31):
        skin = [x for x in range(48, 80) if c[y, x, 3] and c[y, x, 0] > 180]
        if len(skin) < 2: continue
        lo, hi = (min(skin), min(skin) + 8) if left else (max(skin) - 8, max(skin))
        for x in range(lo, hi + 1):
            if c[y, x, 3] and c[y, x, 0] < 160 and int(c[y, x, 0]) >= int(c[y, x, 2]): c[y, x, :3] = (190, 137, 104)


def main():
    ref = np.asarray(Image.open(hero.TEX / "npc_zhao_sheet.png").convert("RGBA"))
    fr = hero.frames("zhao_combat", 4, HERE / "raw/zhao_combat_raw.jpg")
    s = mq.trim(ref[:H, :64]).shape[0] / fr[0][1].shape[0] * STANCE
    a, metas = hero.place([[pns.downsample_area_crisp(x, s) for x in row] for row in fr], 128, (1, 2))
    pal = np.unique(np.vstack([ref[ref[..., 3] > 0][:, :3], arts.STEEL]), axis=0)
    a = pns.quantize_sheet(wd.scrub_residual_magenta_gentle(pns.quantize_sheet(a, pal)), pal)
    a[a[..., 3] == 0, :3] = 0
    for col in (1, 2): flip_scabbard(a[:H, col * 128:(col + 1) * 128])
    for row in (1, 2):
        for col in range(4): soften_mouth(a[row * H:(row + 1) * H, col * 128:(col + 1) * 128], row == 1)
    mq.export("npc_zhao_combat", a, 128, metas)
    if len(sys.argv) > 1:
        b = Image.new("RGBA", (512, 384), (110, 130, 120, 255))
        b.alpha_composite(Image.fromarray(a)); b.convert("RGB").resize((1536, 1152), 0).save(sys.argv[1])


STANCE = 0.98  # 第二列是矮架子，原稿里只比站直矮一点点

if __name__ == "__main__": main()
