#!/usr/bin/env python3
"""周铁拳的出招表（看板 #152）。原稿由 agy 照他的走路精灵画，提示词见 prompt.txt，三张里挑了第一张。
按站姿对齐到走路表的身高，颜色吸附到他自己的色板。用法：python3 make_sprites.py [预览图路径]"""
import importlib.util, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
_spec = importlib.util.spec_from_file_location("npc_arts", HERE.parent / "99_npc_arts/make_sprites.py")
arts = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(arts)
hero, mq, wd, pns, H = arts.hero, arts.mq, arts.wd, arts.pns, arts.H


def main():
    ref = np.asarray(Image.open(hero.TEX / "npc_zhou_sheet.png").convert("RGBA"))
    fr = hero.frames("zhou_combat", 4, HERE / "raw/zhou_1.jpg")
    s = mq.trim(ref[:H, :64]).shape[0] / fr[0][0].shape[0] * STANCE
    a, metas = hero.place([[pns.downsample_area_crisp(x, s) for x in row] for row in fr], 128, (1, 2))
    pal = np.unique(ref[ref[..., 3] > 0][:, :3], axis=0)
    a = pns.quantize_sheet(wd.scrub_residual_magenta_gentle(pns.quantize_sheet(a, pal)), pal)
    a[a[..., 3] == 0, :3] = 0
    mq.export("npc_zhou_combat", a, 128, metas)
    if len(sys.argv) > 1:
        b = Image.new("RGBA", (512, 480), (110, 130, 120, 255))
        b.alpha_composite(Image.fromarray(a)); b.alpha_composite(Image.fromarray(ref[:H]), (0, 384))
        b.convert("RGB").resize((1536, 1440), 0).save(sys.argv[1])


STANCE = 0.985  # 第一列两脚分开站，比走路图矮一点点

if __name__ == "__main__": main()
