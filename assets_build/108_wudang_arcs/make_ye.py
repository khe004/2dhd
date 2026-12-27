#!/usr/bin/env python3
"""叶从安（看板 #108）：站立说话表、右手剑出招表、像素头像和半身立绘。原稿由 agy（Gemini Neon）画，提示词见 PROMPTS.md。
用法：python3 make_ye.py [预览图]"""
import importlib.util, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def _load(name: str, path: str):
    spec = importlib.util.spec_from_file_location(name, ROOT / "assets_build" / path)
    m = importlib.util.module_from_spec(spec); sys.modules[name] = m; spec.loader.exec_module(m)
    return m


shen = _load("shen", "85_shen_qingyuan/make_sprites.py")
hero = _load("hero", "73_hero_redesign/make_sprites.py")
port = _load("port", "46_character_portraits/process_portraits.py")
mq = shen.mq
STAND_H = 73
LOOK = "b"  # 甲乙丙三张形象稿用哪张
BUST = dict(scale=1.16, eye=(490, 255))  # 原稿里眼睛的位置，对齐到别的立绘的眼线
W, H, EYE_Y = 768, 1024, 287


def bust() -> Image.Image:
    rgb, a = port.remove_magenta_background(np.asarray(Image.open(HERE / f"raw/ye_congan_{LOOK}_raw.jpg").convert("RGB")))
    k = BUST["scale"]
    im = Image.fromarray(np.dstack([rgb, a]))
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    canvas = Image.new("RGBA", (W, H))
    canvas.paste(im, (W // 2 - round(BUST["eye"][0] * k) + 60, EYE_Y - round(BUST["eye"][1] * k)))
    out = np.asarray(canvas).astype(float)
    out[..., 3] *= np.clip((0.985 - np.arange(H)[:, None] / H) / 0.19, 0, 1) ** 0.8
    out[out[..., 3] < 1] = 0
    return Image.fromarray(out.round().astype("uint8"))


def main():
    talk = hero.frames("talk", 4, HERE / "raw/ye_congan_talk_raw.jpg")
    fight = hero.frames("combat", 4, HERE / "raw/ye_congan_combat_raw.jpg")
    talk[0][2] = talk[0][3].copy()  # 原稿这一格抬了左手，左手是废的
    ts, tm = mq.sheet(shen.shrink(talk, STAND_H / talk[0][0].shape[0]), 64)
    fs, fm = hero.place(shen.shrink(fight, STAND_H / fight[0][0].shape[0]), 128, (1, 2))
    shen.breathe(ts, tm)
    (ts, fs), pal = mq.quantize([ts, fs])
    mq.export("npc_ye_congan", ts, 64, tm)
    mq.export("npc_ye_congan_combat", fs, 128, fm)
    shen.portrait64("portrait_npc_ye_congan.png", ts, pal)
    b = bust()
    b.save(hero.TEX / "portraits/bust_npc_ye_congan.png", optimize=True)
    if len(sys.argv) > 1:
        out = Image.new("RGBA", (256 * 3 + 512 * 2, 1152), (110, 130, 120, 255))
        out.alpha_composite(Image.fromarray(ts).resize((768, 1152), 0), (0, 0))
        out.alpha_composite(Image.fromarray(fs).resize((1024, 768), 0), (768, 0))
        out.alpha_composite(b.resize((288, 384)), (900, 768))
        out.save(sys.argv[1])


if __name__ == "__main__":
    main()
