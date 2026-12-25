#!/usr/bin/env python3
"""主角半身立绘（Kai 给的五张图）、左上角头像、战斗菱形头像。用法：python3 make_busts.py [预览图路径]
抠图和对齐用沈青鸢那一套，两组原图的尺寸和眼线一样。"""
import hashlib, json, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "assets_build/85_shen_qingyuan"))
import make_busts as mb

TEX = ROOT / "demos/godot-cuihu/assets/textures"
CATALOG = ROOT / "demos/godot-cuihu/data/character_portraits_catalog.json"
mb.HERE, mb.FACE = HERE, (335, 290, 500, 420)
HUD_BG = (61, 84, 91)
SHOTS = {"": "平时，微笑", "_laugh": "开怀笑", "_stern": "凌厉认真", "_shock": "吃惊", "_hurt": "咬牙硬撑"}


def build(name: str) -> Image.Image:
    """发丝边上有零星偏紫的像素，压回灰色。"""
    a = np.asarray(mb.build(name)).copy(); v = a[:, :, :3].astype(int)
    m = (a[:, :, 3] > 0) & (v[:, :, 0] - v[:, :, 1] > 20) & (v[:, :, 2] - v[:, :, 1] > 20)
    a[m, :3] = a[m, 1:2]
    return Image.fromarray(a)


def over(bg: np.ndarray, im: Image.Image, box: tuple, size: int) -> np.ndarray:
    """把立绘的一块方形裁出来，叠在底图上。"""
    a = np.asarray(im.crop(box).resize((size, size), Image.LANCZOS)).astype(float); k = a[..., 3:] / 255
    return bg * (1 - k) + a[..., :3] * k


def faces(im: Image.Image):
    """左上角头像（界面自己裁成菱形）和战斗菱形头像。底色、金框从旧图里取。"""
    p = ROOT / "demos/godot-cuihu/assets/ui/portraits/hero_face.png"
    Image.fromarray(np.dstack([over(np.full((256, 256, 3), HUD_BG), im, (192, 78, 552, 438), 256), np.full((256, 256), 255.)]).round().astype("uint8")).save(p, optimize=True)
    p = TEX / "portrait_swordsman.png"; frame = np.asarray(Image.open(p).convert("RGBA")).astype(float)
    y, x = np.mgrid[:256, :256]; d = np.abs(x - 127.5) + np.abs(y - 127.5); inner = d < 109
    t = np.clip(d / 109, 0, 1)[..., None]; bg = np.array([34, 66, 84]) * (1 - t) + np.array([13, 20, 32]) * t
    frame[inner, :3] = over(bg, im, (122, 20, 652, 550), 256)[inner]
    Image.fromarray(frame.round().astype("uint8")).save(p, optimize=True)


def register(im: Image.Image):
    d = json.loads(CATALOG.read_text(encoding="utf-8")); e = next(x for x in d["portraits"] if x["id"] == "hero_swordsman")
    raw = (TEX / "portraits/bust_hero_swordsman.png").read_bytes(); a = np.asarray(im)[:, :, 3]; top = int(np.where(a.max(1) > 40)[0][0])
    e.update(name="石小满", facing="three_quarter_left", file_bytes=len(raw), sha256=hashlib.sha256(raw).hexdigest(), head_top_px=top, head_top_y=round(top / 1024, 4))
    e["qa"].update(semi_transparent_aa_px=int(((a > 0) & (a < 255)).sum()), opaque_ratio=round(float((a >= 128).mean()), 4), file_kb=round(len(raw) / 1024, 1))
    CATALOG.write_text(json.dumps(d, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    ims = []
    for s in SHOTS:
        im = build("bust_hero_swordsman" + s); im.save(TEX / f"portraits/bust_hero_swordsman{s}.png", optimize=True); ims.append(im)
        a = np.asarray(im); print(s or "_", "头顶", np.where(a[:, :, 3].max(1) > 40)[0][0], "最底两行", a[-2:, :, 3].max())
    faces(ims[0]); register(ims[0])
    if len(sys.argv) > 1:
        b = Image.new("RGB", (768 * 5, 2048), "#14181C"); b.paste("#EFE5CF", (0, 1024, 3840, 2048))
        for i, im in enumerate(ims): b.paste(im, (i * 768, 0), im); b.paste(im, (i * 768, 1024), im)
        b.resize((1920, 1024)).save(sys.argv[1])
