#!/usr/bin/env python3
"""洛阳四个主要人物（看板 #120）：raw/ 原稿 -> 半身立绘、站姿和走路精灵、像素头像，并登记到 npc_sprite_catalog.json。
用法：python3 make_cast.py [预览图路径]。长相是 Kai 2026-12-28 选定的，原稿由 gen_raw.py 出图。"""
import importlib.util, json, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def load(name: str, path: str):
    sp = importlib.util.spec_from_file_location(name, ROOT / path); m = importlib.util.module_from_spec(sp); sp.loader.exec_module(m); return m


sys.path.insert(0, str(ROOT / "assets_build/73_hero_redesign"))
import make_sprites as hero
old = load("shen85", "assets_build/85_shen_qingyuan/make_sprites.py")
busts = load("busts85", "assets_build/85_shen_qingyuan/make_busts.py")
mq, wd, pns, pbs, H = hero.mq, hero.wd, hero.pns, hero.pbs, hero.H
# 代号: (id, 名字, 身份, 站立高度, 立绘后缀, 立绘原图里的眼睛高度, 立绘原图里的脸：里面的白是眼白和牙，不抠)
CAST = {
    "xu": ("npc_ly_xu", "许照雪", "六扇门捕快", 73, ("", "_cake", "_soft"), 283, (290, 210, 420, 380)),
    "fan": ("npc_ly_fan", "樊三娘", "当铺掌眼", 73, ("", "_stern", "_soft"), 268, (330, 190, 460, 340)),
    "gu": ("npc_ly_gu", "顾砚舟", "书院校书郎", 77, ("", "_tell", "_scared"), 300, (330, 220, 470, 380)),
    "pei": ("npc_ly_pei", "裴先生", "修桥刻书的商人", 76, ("", "_rue"), 290, (400, 200, 620, 420)),
}
FOLK = {"constable": ("npc_ly_constable", "捕快", "六扇门当差", 75), "guard": ("npc_ly_guard", "守城兵丁", "北邙门", 75), "smith": ("npc_ly_smith", "老铁匠", "百炼铁匠铺", 74)}


def frames_purple(name: str) -> list[list[np.ndarray]]:
    """樊三娘的紫衣会被通用抠图当成染了品红的边，灯笼和灯杆之间也断开。这里只按离底色远近抠，
    边上一圈去掉品红，衣服压到门禁允许的暗紫。"""
    a = np.asarray(Image.open(HERE / f"raw/{name}_raw.jpg").convert("RGB")).astype(float); ex = np.minimum(a[..., 0], a[..., 2]) - a[..., 1]
    fg = hero.ndimage.binary_opening(ex < 70, iterations=1); rim = fg & ~hero.ndimage.binary_erosion(fg, iterations=3)
    cap = np.where(rim, 6., 17.); a[..., 2] = np.minimum(a[..., 2], a[..., 1] + cap); a[..., 0] = np.where(ex > cap, np.minimum(a[..., 0], a[..., 1] + cap + 16), a[..., 0])
    lab, n = hero.ndimage.label(hero.ndimage.binary_dilation(fg, iterations=9)); size = np.bincount(lab[fg], minlength=n + 1); ids = list(np.argsort(-size)[:16]); box = hero.ndimage.find_objects(lab)
    ids.sort(key=lambda i: box[i - 1][0].stop); out = []
    for r in range(4): out.append([mq.trim(np.dstack([a[box[i - 1]], ((fg & (lab == i))[box[i - 1]]) * 255.]).round().astype(np.uint8)) for i in sorted(ids[r * 4:r * 4 + 4], key=lambda i: box[i - 1][1].start)])
    return out


def scaled(name: str, height: float):
    fr = frames_purple(name) if name.endswith("_fan") else hero.frames(name, 4, HERE / f"raw/{name}_raw.jpg"); k = height / np.median([f.shape[0] for f in fr[0][:2]])
    return hero.place([[pns.downsample_area_crisp(x, k) for x in row] for row in fr], 64, (1, 2))


def register(i: str, name: str, title: str, s: np.ndarray, cat: dict, walk: bool):
    base = next(x for x in cat["npcs"] if x["id"] == "npc_wudang_song")
    n = dict(base, id=i, dialogue_npc_id=i, name=name, title=title, faction="luoyang", faction_label="洛阳", region_hint="luoyang", replaces_placeholder=False,
             sheet=i + "_sheet.png", normal=i + "_normal.png", portrait=f"portrait_{i}.png", height_px=int(mq.trim(s[:H, :64]).shape[0]))
    if walk: n.update(walk_sheet=i + "_walk_sheet.png", walk_normal=i + "_walk_normal.png")
    cat["npcs"] = [x for x in cat["npcs"] if x["id"] != i] + [n]


def main():
    cat = json.loads(old.CATALOG.read_text(encoding="utf-8")); shots, board = [], []
    for k, (i, name, title, h, tails, eye, face) in CAST.items():
        busts.HERE, busts.EYE_RAW, busts.FACE = HERE, eye, face
        for t in tails:
            im = busts.build(f"bust_{i}{t}"); im.save(busts.OUT / f"bust_{i}{t}.png", optimize=True); shots.append(im)
        (ts, tm), (ws, wm) = scaled("talk_" + k, h), scaled("walk_" + k, h)
        old.breathe(ts, tm); wd.PALETTE_SIZE = 46; (ts, ws), pal = mq.quantize([ts, ws])
        mq.export(i, ts, 64, tm); mq.export(i + "_walk", ws, 64, wm)
        for t in tails: old.portrait64(f"portrait_{i}{t}.png", ts, pal)   # 每张表情立绘都要有同名像素头像，对话框才会换图
        register(i, name, title, ts, cat, True); board += [ts, ws]
    for k, (i, name, title, h) in FOLK.items():
        if not (HERE / f"raw/talk_{k}_raw.jpg").exists(): continue
        ts, tm = scaled("talk_" + k, h); old.breathe(ts, tm); (ts,), pal = mq.quantize([ts]); mq.export(i, ts, 64, tm); old.portrait64(f"portrait_{i}.png", ts, pal); register(i, name, title, ts, cat, False); board.append(ts)
    old.CATALOG.write_text(json.dumps(cat, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if len(sys.argv) > 1:
        b = Image.new("RGBA", (256 * 4, 384 * (-(-len(board) // 4))), (110, 130, 120, 255))
        for n, s in enumerate(board): b.alpha_composite(Image.fromarray(s), (n % 4 * 256, n // 4 * 384))
        b.resize((b.width * 2, b.height * 2), 0).convert("RGB").save(sys.argv[1])
        b = Image.new("RGB", (384 * len(shots), 1024), "#EFE5CF")
        for n, im in enumerate(shots):
            im = im.resize((384, 512)); b.paste(im, (n * 384, 0), im); b.paste("#14181C", (n * 384, 512, n * 384 + 384, 1024)); b.paste(im, (n * 384, 512), im)
        b.save(sys.argv[1].replace(".", "_busts."))


if __name__ == "__main__": main()
