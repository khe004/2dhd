#!/usr/bin/env python3
"""沈青鸢像素精灵：说话、走路、出剑、扮小贩四张表，加像素头像和登记。
已经被 `100_shen_redraw` 取代，直接跑会盖掉新图，所以只留给它借用函数。
原稿由 agy 照 Kai 的立绘画（见 PROMPTS.md）。站立高统一 74 像素，前三张共用一套颜色。"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "assets_build/59_qingxu_combat"))
import make_qingxu as mq

wd, pns, pbs = mq.wd, mq.pns, mq.pbs
H, FOOT, STAND_H = 96, 92, 74
CATALOG = ROOT / "demos/godot-cuihu/data/npc_sprite_catalog.json"


def frames(name: str) -> list[list[np.ndarray]]:
    rgb = np.asarray(Image.open(HERE / f"raw/{name}_raw.jpg").convert("RGB")); fg = pbs.extract_fg_mask_crimson_safe(rgb)
    return [[mq.trim(pbs.clean_cell_edges_crimson_safe(rgb[a:b, c:d], fg[a:b, c:d])) for a, b, c, d in row] for row in pbs.segment_4x4_valley(fg)]


def shrink(fr, scale: float):
    return [[pns.downsample_area_crisp(f, scale) for f in row] for row in fr]


def breathe(s: np.ndarray, metas: list[dict]):
    """第二列用第一列压低 1 像素做呼吸，脚不动。"""
    for r in range(4):
        s[r * H:r * H + H, 64:128] = pns.make_breath_idle_from_col0(s[r * H:r * H + H, :64])
        m = dict(metas[r * 4]); m.update(col=1, y_min=m["y_min"] + 1, h=m["h"] - 1); metas[r * 4 + 1] = m


# 缩到 74 像素高以后眉眼糊成一团、像个男孩，正面的脸按下面这张小图重画，其余只清掉脸上的白斑
INK = dict(S=(236, 198, 166), h=(200, 140, 112), p=(228, 170, 146), D=(34, 26, 32), e=(84, 72, 92), W=(232, 226, 218), b=(112, 78, 74), m=(186, 98, 90), n=(212, 144, 122))
FACE = """.SSSSSSSSSSSS.
.SSSSSSSSSSSS.
.SbbbSSSSbbbS.
.SSSSSSSSSSSS.
.DDDDSSSSDDDD.
.DWDeSSSSeDWD.
.SWDeSSSSeDWS.
.SWeDSSSSDeWS.
.SSnSSSSSSnSS.
.pppSSSSSSppp.
.SppSSSSSSppS.
.SSSSnmmnSSSS.
.hSSSSSSSSSSh.
..hSSSSSSSSh..""".split("\n")
JADE, GRASS = ((104, 160, 130), (158, 200, 172)), ((116, 146, 84), (158, 178, 112))


def skin_box(cell: np.ndarray):
    r, g, b = (cell[:, :, i].astype(int) for i in range(3))
    m = (cell[:, :, 3] > 0) & (r > 190) & (g > 125) & (b > 95) & (r >= b); m[50:] = False
    lab, n = ndimage.label(m)
    ys, xs = np.where(lab == 1 + int(np.argmax(np.bincount(lab.ravel())[1:])))
    return ys.min(), ys.max(), xs.min(), xs.max()


def touch_up(s: np.ndarray, w: int, front_cols, grass=False):
    for r in range(4):
        for c in range(4):
            cell = s[r * H:r * H + H, c * w:c * w + w]
            if not grass:  # 青玉簪压色后偏蓝，改回玉色；只看头顶一带，别染到举起的剑
                mid = cell[:, w // 2 - 18:w // 2 + 18]; top = np.where(mid[:, :, 3].any(1))[0][0]
                hd = mid[top:top + 9]; lum = hd[:, :, :3].astype(int).mean(-1); on = (hd[:, :, 3] > 0) & (hd[:, :, 2] >= hd[:, :, 0])
                hd[on & (lum > 125), :3] = JADE[0]; hd[on & (lum > 162), :3] = JADE[1]
            if r == 3: continue
            y0, y1, x0, x1 = skin_box(cell)
            box = cell[y0:y1 + 1, x0:x1 + 1]; v = box[:, :, :3].astype(int)
            white = (v.min(-1) > 180) & (v.max(-1) - v.min(-1) < 34); dark = v.max(-1) < 75
            by_eye = np.zeros_like(dark); by_eye[:, 1:] |= dark[:, :-1]; by_eye[:, :-1] |= dark[:, 1:]
            box[white & ~by_eye, :3] = INK["S"]
            if r == 0 and c in front_cols:
                fx, fy = (x0 + x1 + 1) // 2 - 7, y1 - 13
                for j, line in enumerate(FACE):
                    for i, ch in enumerate(line):
                        if ch != "." and not (grass and c == 3 and i < 4): cell[fy + j, fx + i] = (*INK[ch], 255)
            if grass and c < 3:  # 狗尾草
                a = (((x0 + x1 + 1) // 2 - 3, y1 - 2, -1), (x0, y1 - 1, -1), (x1, y1 - 1, 1))[r]
                for i, (dx, dy) in enumerate(((0, 0), (1, 1), (2, 1), (3, 2), (4, 2), (4, 3), (5, 3), (5, 2))):
                    cell[a[1] + dy, a[0] + a[2] * dx] = (*GRASS[i > 2 and i % 2], 255)



def portrait64(name: str, s: np.ndarray, pal):
    p = wd.scrub_residual_magenta_gentle(pns.build_portrait_64(mq.trim(s[:H, :64]), pal))
    assert wd.compute_strict_magenta_count(p) == 0, name
    mq.save(name, p)


def main():
    talk, walk, fight, casual = (frames(n) for n in ("talk", "walk", "combat", "casual"))
    k = STAND_H / talk[0][0].shape[0]
    (ts, tm), (ws, wm), (cs, cm) = (mq.sheet(shrink(f, k), 64) for f in (talk, walk, casual))
    fs, fm = mq.sheet(shrink(fight, STAND_H / fight[0][0].shape[0]), 128)
    breathe(ts, tm); breathe(cs, cm)
    wd.PALETTE_SIZE = 36  # 给脸和玉簪留颜色，合计不超过 48
    (ts, ws, fs), pal = mq.quantize([ts, ws, fs])
    (cs,), pal_c = mq.quantize([cs])
    touch_up(ts, 64, (0, 1, 2, 3)); touch_up(ws, 64, (0, 1, 2, 3)); touch_up(fs, 128, (0, 1, 3)); touch_up(cs, 64, (0, 1, 2, 3), grass=True)
    extra = np.array([*INK.values(), *JADE, *GRASS], np.uint8); pal, pal_c = np.vstack([pal, extra]), np.vstack([pal_c, extra])
    mq.export("npc_wudang_shen", ts, 64, tm); mq.export("npc_wudang_shen_casual", cs, 64, cm)
    mq.export("enemy_wudang_shen_walk", ws, 64, wm); mq.export("enemy_wudang_shen_combat", fs, 128, fm)
    portrait64("portrait_npc_wudang_shen.png", ts, pal); portrait64("portrait_npc_wudang_shen_casual.png", cs, pal_c)
    # 对话和演出都要先有同名像素头像，才会换上那张表情立绘
    for n in ("dlg_wudang_shen", "npc_wudang_shen_laugh", "npc_wudang_shen_stern", "npc_wudang_shen_fierce"): portrait64(f"portrait_{n}.png", ts, pal)
    bust = wd.scrub_residual_magenta_gentle(pbs.build_diamond_portrait_256(mq.trim(ts[:H, :64]), pal, bust_ratio=.54)); bust[bust[:, :, 3] == 0, :3] = 0
    assert wd.compute_strict_magenta_count(bust) == 0; mq.save("portrait_wudang_shen.png", bust)

    d = json.loads(wd.MANIFEST_JSON.read_text(encoding="utf-8")); key = "wudang_shen"
    e = dict(sprite=key, name="沈青鸢", title="武当二师姐", faction="wudang", usage="接师姐三招、大典挡毒（encounter_tables.json sprite 字段）",
             portrait_region=wd.compute_recommended_portrait_region(ws[:H, 64:128]), walk_height_px=mq.trim(ws[:H, :64]).shape[0], foot_y=FOOT, pixel_size_m=.0175)
    for t in ("walk", "combat"): e[t + "_sheet"] = f"enemy_{key}_{t}_sheet.png"; e[t + "_normal"] = f"enemy_{key}_{t}_normal.png"
    e["battle_portrait"] = f"portrait_{key}.png"; e["dialogue_portrait"] = f"portrait_dlg_{key}.png"
    d["enemies"] = [x for x in d["enemies"] if x["sprite"] != key] + [e]
    wd.MANIFEST_JSON.write_text(json.dumps(d, ensure_ascii=False, indent=2), encoding="utf-8")

    c = json.loads(CATALOG.read_text(encoding="utf-8")); base = next(x for x in c["npcs"] if x["id"] == "npc_wudang_song")
    for i, title, s in (("npc_wudang_shen", "武当二师姐", ts), ("npc_wudang_shen_casual", "摆摊的姑娘", cs)):
        n = dict(base, id=i, dialogue_npc_id=i, name="沈青鸢", title=title, replaces_placeholder=False, sheet=i + "_sheet.png", normal=i + "_normal.png",
                 portrait=f"portrait_{i}.png", height_px=mq.trim(s[:H, :64]).shape[0])
        c["npcs"] = [x for x in c["npcs"] if x["id"] != i] + [n]
    CATALOG.write_text(json.dumps(c, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__": sys.exit("师姐的图改用 assets_build/100_shen_redraw/make_sprites.py 和 gait.py")
