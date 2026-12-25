#!/usr/bin/env python3
"""武当众人的空手和持剑出招表（任务 #98、#99）。原稿由 agy 照各自的 NPC 精灵画，提示词见 PROMPTS.md。
按站姿对齐到现有走路表的身高，颜色吸附到各自已有的色板。用法：python3 make_sprites.py [预览图路径]"""
import importlib.util, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "assets_build/73_hero_redesign"))
import make_sprites as hero
_spec = importlib.util.spec_from_file_location("shen", ROOT / "assets_build/85_shen_qingyuan/make_sprites.py")
shen = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(shen)
mq, wd, pns, H = hero.mq, hero.wd, hero.pns, hero.H
# 原稿: (输出文件名, 身高和颜色对照哪些表)
JOBS = {"shen_palm": ("enemy_wudang_shen_palm", ["enemy_wudang_shen_walk", "enemy_wudang_shen_combat"]),
        "qingxu_palm": ("enemy_wudang_qingxu_palm", ["enemy_wudang_qingxu_walk", "enemy_wudang_qingxu_combat"]),
        "song_palm": ("npc_wudang_song_palm", ["npc_wudang_song"]), "song_combat": ("npc_wudang_song_combat", ["npc_wudang_song"]),
        "songhe_palm": ("npc_wudang_songhe_palm", ["npc_wudang_songhe"]),
        "disciple_palm": ("npc_wudang_disciple_palm", ["npc_wudang_disciple"]), "disciple_combat": ("npc_wudang_disciple_combat", ["npc_wudang_disciple"])}
STEEL = np.array([(236, 242, 246), (196, 208, 218), (140, 152, 166), (88, 98, 114)], np.uint8)


def main():
    done = []
    for raw, (stem, refs) in JOBS.items():
        ref = [np.asarray(Image.open(hero.TEX / f"{r}_sheet.png").convert("RGBA")) for r in refs]
        fr = hero.frames(raw, 4, HERE / f"raw/{raw}_raw.jpg")
        if raw == "song_combat": fr[0][2] = fr[0][3].copy()  # 正面第三帧原稿漏画了剑
        s = mq.trim(ref[0][:H, :64]).shape[0] / fr[0][0].shape[0]
        a, metas = hero.place([[pns.downsample_area_crisp(x, s) for x in row] for row in fr], 128, (1, 2))
        pal = np.unique(np.vstack([r[r[..., 3] > 0][:, :3] for r in ref] + ([STEEL] if "combat" in raw else [])), axis=0)
        a = pns.quantize_sheet(wd.scrub_residual_magenta_gentle(pns.quantize_sheet(a, pal)), pal); a[a[..., 3] == 0, :3] = 0
        if raw == "shen_palm": shen.touch_up(a, 128, (0, 1, 2, 3))
        mq.export(stem, a, 128, metas); done.append(a)
    if len(sys.argv) > 1:
        b = Image.new("RGBA", (1536, 1152), (110, 130, 120, 255))
        for i, a in enumerate(done): b.alpha_composite(Image.fromarray(a), (i % 3 * 512, i // 3 * 384))
        b.convert("RGB").save(sys.argv[1])


if __name__ == "__main__": main()
