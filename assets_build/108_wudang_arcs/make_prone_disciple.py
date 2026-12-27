#!/usr/bin/env python3
"""趴在地上的武当弟子（中毒）和师姐（雪地滑倒），看板 #108。原稿由 agy（Gemini Neon）生成，做法沿用 102_cuihu_village/story/make_prone.py。
用法：python3 make_prone_disciple.py [预览图]"""
import sys
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "102_cuihu_village/story"))
import make_prone as mp  # noqa: E402

mp.RAW = HERE / "raw"
mp.WHO = {"disciple": ("npc_wudang_disciple_sheet.png", "npc_wudang_disciple_prone", 78),
          "shen": ("npc_wudang_shen_sheet.png", "npc_wudang_shen_prone", 78)}

if __name__ == "__main__":
    im = [mp.build(n) for n in mp.WHO][-1]
    if len(sys.argv) > 1:
        bg = Image.new("RGBA", (mp.CW * 6, mp.CH * 12), (110, 128, 92, 255))
        bg.alpha_composite(im.resize(bg.size, 0))
        bg.save(sys.argv[1])
