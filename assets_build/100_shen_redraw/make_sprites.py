#!/usr/bin/env python3
"""师姐沈青鸢照定稿 A 重做的精灵（任务 #100）：说话、出剑、空手、扮小贩，加像素头像。
用法：python3 make_sprites.py [预览图路径]。走和跑从视频取帧，不在这里。原稿提示词见 PROMPTS.md。"""
import importlib.util, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "assets_build/73_hero_redesign"))
import make_sprites as hero
_spec = importlib.util.spec_from_file_location("shen85", ROOT / "assets_build/85_shen_qingyuan/make_sprites.py")
old = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(old)
mq, wd, pns, pbs, H, STAND_H = hero.mq, hero.wd, hero.pns, hero.pbs, hero.H, hero.STAND_H
# 原稿: (输出文件名, 格宽)
JOBS = {"talk": ("npc_wudang_shen", 64), "combat": ("enemy_wudang_shen_combat", 128), "palm": ("enemy_wudang_shen_palm", 128), "casual": ("npc_wudang_shen_casual", 64)}


# 正面的脸缩小后眼神会散，按定稿 A 的眉眼重点一遍（左眼，从外到内；右眼镜像）
INK = dict(D=(34, 26, 32), K=(48, 36, 42), B=(112, 80, 70), W=(248, 244, 238), w=(222, 212, 206), S=(253, 206, 164), b=(92, 64, 60), m=(204, 100, 98), p=(240, 172, 148))
EYE = ("DDDD", "DWKK", "wKKw", ".BB.")
JADE = ((104, 160, 130), (158, 200, 172))
FACES = {"talk": (0, 1, 2, 3), "combat": (0, 1, 3), "palm": (0, 1, 2, 3)}  # 出剑第三帧是侧脸，不点


def touch_up(s: np.ndarray, w: int, cols, eye_y: int) -> None:
    v = s[:H, :w, :3].astype(int); m = (s[:H, :w, 3] > 0) & (v[..., 0] > 200) & (v[..., 0] - v[..., 2] > 45); m[H // 2:] = False
    tone, n = np.unique(v[m], axis=0, return_counts=True); s[(s[..., :3] == tone[n.argmax()]).all(-1) & (s[..., 3] > 0), :3] = INK["S"]  # 压色后肤色偏灰，提亮
    for r in range(4):
        for c in range(4):
            cell = s[r * H:r * H + H, c * w:c * w + w]
            top = np.where(cell[:, w // 2 - 14:w // 2 + 14, 3].any(1))[0][0]
            hd = cell[top:top + 8, w // 2 - 18:w // 2 + 18]; v = hd[..., :3].astype(int); lum = v.mean(-1)
            on = (hd[..., 3] > 0) & (lum > 95) & (v[..., 2] >= v[..., 0] + 6)  # 青玉簪压色后偏蓝
            hd[on, :3] = JADE[0]; hd[on & (lum > 160), :3] = JADE[1]
            if r != 0 or c not in cols: continue
            v = cell[..., :3].astype(int); skin = (cell[..., 3] > 0) & (v[..., 0] > 200) & (v[..., 1] > 140) & (v[..., 0] - v[..., 2] > 25)
            skin[:, :w // 2 - 12] = False; skin[:, w // 2 + 12:] = False
            lab, _ = hero.ndimage.label(skin); ys, xs = np.where(lab == 1 + np.argmax(np.bincount(lab.ravel())[1:]))
            lum = v.sum(-1)
            chin = ys.max(); cx = int(round((xs[ys > chin - 6].min() + xs[ys > chin - 6].max()) / 2 + .01)); ey = top + eye_y
            lx, rx = cx - 6, cx + 3
            for y in range(ey - 2, ey + 7):
                for x in range(lx, rx + 4):
                    if ey <= y < ey + 5 or lum[y, x] > 330 or y >= ey and lx < x < rx + 3: cell[y, x, :3] = INK["S"]
            for x0, flip in ((lx, 1), (rx, -1)):
                for j, line in enumerate(("bbb.", "....") + EYE):
                    for i, ch in enumerate(line[::flip]):
                        if ch != ".": cell[ey - 2 + j, x0 + i, :3] = INK[ch]
            cell[ey + 5:ey + 9, cx - 2:cx + 4, :3] = INK["S"]
            cell[ey + 7, cx:cx + 2, :3] = INK["m"]; cell[ey + 5, [lx, rx + 3], :3] = INK["p"]


def casual_mouth(s: np.ndarray) -> None:
    """扮小贩的嘴缩小后糊成一片：抹平重点，再叼回那根狗尾草。第四列抬手捂嘴，只点嘴。"""
    for c in range(4):
        cell = s[:H, c * 64:c * 64 + 64]; top = np.where(cell[..., 3].any(1))[0][0]
        v = cell[top + 17:top + 21, 20:44, :3].astype(int); xs = np.where((v.min(-1) > 175).sum(0) >= 3)[0] + 20
        cx = (xs.min() + xs.max()) // 2; skin = cell[top + 19, cx, :3].copy()
        cell[top + 21:top + 24, cx - (1 if c == 3 else 4):cx + 4, :3] = skin; cell[top + 22, cx:cx + 2, :3] = INK["m"]
        if c == 3: continue
        for i, (dx, dy) in enumerate(((1, 0), (2, 1), (3, 1), (4, 2), (5, 2), (6, 2), (6, 3), (7, 3), (8, 3), (8, 4))):
            cell[top + 22 + dy, cx - dx] = (*old.GRASS[i > 3 and i % 2], 255)


def head_h(f: np.ndarray) -> int:
    """头顶到下巴的高度：下巴是正面脸部肤色块的最下一行。"""
    r, g, b = (f[:, :, i].astype(int) for i in range(3))
    m = (f[:, :, 3] > 0) & (r > 200) & (g > 140) & (b > 100) & (r - b > 25); m[f.shape[0] // 2:] = False
    lab, _ = hero.ndimage.label(m)
    return int(np.where(lab == 1 + np.argmax(np.bincount(lab.ravel())[1:]))[0].max())


def main():
    sheets, metas = {}, {}
    fr = {k: hero.frames(k, 4, HERE / f"raw/{k}_raw.jpg") for k in JOBS}
    k0 = STAND_H / fr["talk"][0][0].shape[0]; h0 = head_h(fr["talk"][0][0]) * k0
    for k, f in fr.items():
        s = k0 if k == "talk" else STAND_H / f[0][0].shape[0] if k == "casual" else h0 / np.median([head_h(x) for x in f[0]])
        sheets[k], metas[k] = hero.place([[pns.downsample_area_crisp(x, s) for x in row] for row in f], JOBS[k][1], (1, 2))
        print(k, "缩放 %.3f" % s, "高", [m["h"] for m in metas[k]])
    wd.PALETTE_SIZE = 40
    keys = ["talk", "combat", "palm"]; done, pal = mq.quantize([sheets[k] for k in keys]); sheets.update(zip(keys, done))
    (sheets["casual"],), pal_c = mq.quantize([sheets["casual"]])
    for k, cols in FACES.items(): touch_up(sheets[k], JOBS[k][1], cols, 21 if k == "palm" else 20)
    casual_mouth(sheets["casual"]); pal_c = np.vstack([pal_c, np.array([INK["m"], *old.GRASS], np.uint8)])
    pal = np.vstack([pal, np.array([*INK.values(), *JADE], np.uint8)])
    for k, (stem, w) in JOBS.items(): mq.export(stem, sheets[k], w, metas[k])
    # 对话和演出都要先有同名像素头像，才会换上那张表情立绘
    for n in ("npc_wudang_shen", "dlg_wudang_shen", "npc_wudang_shen_laugh", "npc_wudang_shen_stern", "npc_wudang_shen_fierce"): old.portrait64(f"portrait_{n}.png", sheets["talk"], pal)
    old.portrait64("portrait_npc_wudang_shen_casual.png", sheets["casual"], pal_c)
    bust = wd.scrub_residual_magenta_gentle(pbs.build_diamond_portrait_256(mq.trim(sheets["talk"][:H, :64]), pal, bust_ratio=.54)); bust[bust[:, :, 3] == 0, :3] = 0
    assert wd.compute_strict_magenta_count(bust) == 0; mq.save("portrait_wudang_shen.png", bust)
    if len(sys.argv) > 1:
        b = Image.new("RGBA", (1024, 768), (110, 130, 120, 255))
        for k, at in {"talk": (0, 0), "casual": (256, 0), "combat": (512, 0), "palm": (0, 384)}.items(): b.alpha_composite(Image.fromarray(sheets[k]), at)
        b.resize((3072, 2304), 0).convert("RGB").save(sys.argv[1])


if __name__ == "__main__": main()
