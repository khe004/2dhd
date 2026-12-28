#!/usr/bin/env python3
"""路人行走视频的首帧：一张 1280x720 放 10 个人，两排五列，直接用游戏里的站姿放大 4 倍，长相不会走样。
civ_04/06 是 civ_02 换色，civ_07 是 civ_01 换色，取帧后跟着换色，不占位置。
用法：start_frames.py [people|foes] [left front back]，不写批次就是洛阳路人"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
TEX = ROOT / "demos/godot-cuihu/assets/textures"
OUT = Path(__file__).resolve().parent / "raw"
PEOPLE = ["civ_01", "civ_02", "civ_05", "ly_townswoman", "ly_scholar_walker",
          "ly_traveling_merchant", "ly_elder_man", "ly_elder_woman", "ly_constable", "song"]
# 后两批直接写图名：剧情和战斗里会走动、还没有 12 帧走跑的人
BATCHES = {
    "people": ["npc_wudang_disciple", "npc_wudang_qingxu", "npc_wudang_songhe", "npc_ye_congan", "npc_civ_03",
               "npc_zhou", "npc_zhao", "npc_luobo", "npc_envoy", "npc_ly_xu"],
    "foes": ["enemy_heifeng_blade_walk", "enemy_heifeng_spear_walk", "enemy_heifeng_leibiao_walk", "enemy_wudang_enforcer_walk", "enemy_wudang_ironarm_walk",
             "enemy_wudang_twinblade_walk", "enemy_wudang_blackrobe_walk", "npc_ly_fan", "npc_ly_gu", "npc_ly_pei"],
}
ROWS = {"front": 0, "left": 1, "back": 3}
SCALE, CELL, FEET = 4, (256, 360), 330


def with_staff(im: Image.Image, view: str, dx: int = 0) -> Image.Image:
    """侧面视频把老翁的短拐杖画成了弯头长杖，站姿也统一用长杖（staff.png 取自侧面视频）。dx 是这一格的手比站姿那格偏多少。"""
    a = np.asarray(im).copy(); s = np.roll(np.asarray(Image.open(OUT / "staff.png")), dx, 1); s = s.copy(); s[91:] = 0  # 杖头略高于脚底
    r, g = a[..., 0].astype(int), a[..., 1].astype(int); y, x = np.mgrid[:96, :64]
    side = x < 22 if view != "back" else x > 42
    a[(y >= 70) & side & ((r > g * 1.45 + 12) | (r > 100) & (r > g + 25))] = 0  # 拐杖是红木色，袍子和鞋都不是
    if view == "back":
        s = np.roll(s[:, ::-1], 1, 1)
        return Image.fromarray(np.where(a[..., 3:] > 0, a, s))
    hand = a[62:71, 9:23].copy()
    a = np.where(s[..., 3:] > 0, s, a); h = a[62:71, 9:23]; h[hand[..., 3] > 0] = hand[hand[..., 3] > 0]
    return Image.fromarray(a)


def figure(name: str, view: str) -> Image.Image:
    if name == "song":  # 宋明远用不带剑的首帧，剑鞘取帧后再贴
        a = np.asarray(Image.open(ROOT / f"assets_build/song_gait/raw/start_{view}.png").convert("RGB")).astype(int)
        m = a[..., 1] - np.maximum(a[..., 0], a[..., 2]) < 40
        y, x = np.where(m)
        im = Image.fromarray(np.dstack([a.astype(np.uint8), m.astype(np.uint8) * 255])[y.min():y.max() + 1, x.min():x.max() + 1])
        return im.resize((round(im.width * 74 * SCALE / im.height), 74 * SCALE), Image.NEAREST)
    im = Image.open(TEX / f"{name if name.startswith(('npc_', 'enemy_')) else 'npc_' + name}_sheet.png").convert("RGBA").crop((0, 96 * ROWS[view], 64, 96 * ROWS[view] + 96))
    im.putalpha(im.getchannel("A").point(lambda v: 255 if v > 127 else 0))
    if name == "ly_elder_man" and view != "left":  # 侧面首帧出视频时还是短拐杖
        im = with_staff(im, view)
    im = im.crop(im.getbbox())
    return im.resize((im.width * SCALE, im.height * SCALE), Image.NEAREST)


if __name__ == "__main__":
    args = sys.argv[1:]; batch = args.pop(0) if args and args[0] in BATCHES else ""; feet = 350 if batch == "foes" else FEET  # 雷彪太高
    for view in args or list(ROWS):
        c = Image.new("RGBA", (1280, 720), (0, 255, 0, 255))
        for i, n in enumerate(BATCHES.get(batch, PEOPLE)):
            f = figure(n, view); assert f.width <= CELL[0] and f.height <= feet, (n, f.size)
            c.alpha_composite(f, (i % 5 * CELL[0] + (CELL[0] - f.width) // 2, i // 5 * CELL[1] + feet - f.height))
            print(n, f.size)
        c.convert("RGB").save(OUT / f"{batch + '_' if batch else ''}start_{view}.png", optimize=True)
