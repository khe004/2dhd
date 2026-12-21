#!/usr/bin/env python3
"""黑风寨劫匪小队精灵表（任务 #3，首版占位）。

做法：以主角已定稿的走路表 / 出招表为体型底稿（同一套 64x96 / 128x96 格子、foot_y=92、同一像素密度），
按 STORY_OUTLINE.md 4.1 的配色草案逐色重映射衣料、护臂、兵刃，再在发髻下沿画一道头巾，
得到三名敌人的独立配色。轮廓不变，所以直接复用主角的法线贴图（swordsman_normal / swordsman_combat_normal）。

这是「先跑通玩法」的占位美术：等有了 AI 品红底原稿，按 08_char_actions_v5 管线替换即可，
文件名和格子尺寸保持不变，Godot 侧不用改。

用法：python3 assets_build/11_heifeng_bandits/make_bandit_sheets.py
"""
from __future__ import annotations

import colorsys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
TEX = ROOT / "demos/godot-cuihu/assets/textures"
SHEETS = {"walk": ("swordsman_sheet.png", 64), "combat": ("swordsman_combat_sheet.png", 128)}


def hx(s: str) -> np.ndarray:
    s = s.lstrip("#")
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


# 每个敌人：衣料暗→亮三色、裤装（主角浅蓝裤）、皮革/腰带强调色、兵刃色、头巾色
VARIANTS = {
    "leibiao": {  # 铁臂煞·雷彪：铁青短褂 + 暗绛腰带 + 旧铜护臂 + 黑铁厚刀
        "cloth": ["#22292D", "#3A464C", "#5E6B70"],
        "pants": ["#5A2E2C", "#7D3B38"],
        "leather": None,
        "blade": ["#3D4248", "#6B7178", "#9AA0A6"],
        "band": "#7D3B38",
        "skin_dark": 0.90,
    },
    "blade": {  # 黑风刀客：灰蓝短打 + 褐头巾 + 暗铁腰刀
        "cloth": ["#343C40", "#526068", "#76838A"],
        "pants": ["#3F3B36", "#625A50"],
        "leather": None,
        "blade": ["#4A5056", "#7A8188", "#A7ADB2"],
        "band": "#6B5442",
        "skin_dark": 0.96,
    },
    "spear": {  # 黑风长枪哨：深灰青背心 + 暗红枪缨 + 竹铁长枪
        "cloth": ["#2C3330", "#46524C", "#6A7570"],
        "pants": ["#45413A", "#6B6356"],
        "leather": None,
        "blade": ["#5A5048", "#8A7E70", "#B4AA9A"],
        "band": "#8E3632",
        "skin_dark": 0.94,
    },
}


def ramp(cols: list[str], t: np.ndarray) -> np.ndarray:
    pts = np.stack([hx(c) for c in cols])
    t = np.clip(t, 0.0, 1.0) * (len(cols) - 1)
    i0 = np.clip(np.floor(t).astype(int), 0, len(cols) - 2)
    f = (t - i0)[..., None]
    return pts[i0] * (1 - f) + pts[i0 + 1] * f


def classify(rgb: np.ndarray) -> tuple[np.ndarray, ...]:
    flat = rgb.reshape(-1, 3) / 255.0
    hsv = np.array([colorsys.rgb_to_hsv(*p) for p in flat]).reshape(rgb.shape)
    h, s, v = hsv[..., 0] * 360, hsv[..., 1], hsv[..., 2]
    cloth = (h >= 30) & (h <= 45) & (((s <= 0.20) & (v >= 0.40)) | ((s <= 0.23) & (v >= 0.85)))
    pants = (h >= 195) & (h <= 225) & (s >= 0.17) & (v <= 0.80)
    blade = ((h >= 185) & (h <= 225) & (v >= 0.80)) | (s <= 0.02) & (v >= 0.95) | ((h >= 215) & (s <= 0.10))
    skin = (h >= 24) & (h <= 38) & (s >= 0.21) & (v >= 0.66)
    leather_mid = (h >= 19) & (h <= 26) & (s >= 0.33) & (v >= 0.48) & (v <= 0.60)
    hair = (v <= 0.30)
    return h, s, v, cloth, pants, blade, skin, leather_mid, hair


def recolor(sheet: Image.Image, cell_w: int, var: dict) -> Image.Image:
    a = np.array(sheet.convert("RGBA"))
    rgb = a[..., :3].astype(np.float32)
    alpha = a[..., 3] > 0
    h, s, v, cloth, pants, blade, skin, leather_mid, hair = classify(rgb)
    out = rgb.copy()
    # 每格的头部区域（最上方不透明行往下 30 行）和腿部区域（格内 y >= 72）
    rows, cols = a.shape[0] // 96, a.shape[1] // cell_w
    head = np.zeros(alpha.shape, bool)
    legs = np.zeros(alpha.shape, bool)
    for r in range(rows):
        for c in range(cols):
            y0, x0 = r * 96, c * cell_w
            ys = np.where(alpha[y0:y0 + 96, x0:x0 + cell_w].any(axis=1))[0]
            if ys.size:
                head[y0 + ys[0]:y0 + ys[0] + 30, x0:x0 + cell_w] = True
            legs[y0 + 72:y0 + 96, x0:x0 + cell_w] = True
    # 脸上的浅色阴影和衣料同色，头部区域里挨着皮肤的浅色不动
    face_keep = head & ndimage.binary_dilation(skin, iterations=2)
    m = alpha & cloth & ~face_keep & ~legs
    out[m] = ramp(var["cloth"], (v[m] - 0.40) / 0.55)
    m = alpha & cloth & ~face_keep & legs
    out[m] = ramp(var["pants"], (v[m] - 0.40) / 0.55)
    m = alpha & pants
    out[m] = ramp(var["pants"], (v[m] - 0.55) / 0.25)
    m = alpha & blade & ~cloth & ~face_keep
    out[m] = ramp(var["blade"], (v[m] - 0.45) / 0.55)
    m = alpha & skin
    out[m] = out[m] * var["skin_dark"]
    if var["leather"] is not None:
        m = alpha & leather_mid
        out[m] = hx(var["leather"]) * (0.8 + 0.4 * v[m][..., None])
    # 头巾：每格最上方不透明行往下 6~8 行，只覆盖头发像素
    band = hx(var["band"])
    for r in range(rows):
        for c in range(cols):
            y0, x0 = r * 96, c * cell_w
            cell_alpha = alpha[y0:y0 + 96, x0:x0 + cell_w]
            ys = np.where(cell_alpha.any(axis=1))[0]
            if ys.size == 0:
                continue
            top = y0 + ys[0]
            for dy, k in ((6, 1.0), (7, 1.0), (8, 0.72)):
                yy = top + dy
                row_m = alpha[yy, x0:x0 + cell_w] & ~skin[yy, x0:x0 + cell_w] & (v[yy, x0:x0 + cell_w] <= 0.45)
                out[yy, x0:x0 + cell_w][row_m] = band * k
    out = np.clip(np.round(out), 0, 255).astype(np.uint8)
    res = np.dstack([out, a[..., 3]])
    res[~alpha] = 0  # alpha=0 处 RGB=0
    return Image.fromarray(res, "RGBA")


def main() -> None:
    for vid, var in VARIANTS.items():
        for kind, (src, cw) in SHEETS.items():
            img = recolor(Image.open(TEX / src), cw, var)
            dst = TEX / f"enemy_heifeng_{vid}_{kind}_sheet.png"
            img.save(dst)
            print("wrote", dst.relative_to(ROOT))


if __name__ == "__main__":
    main()


# ---------------------------------------------------------------- 敌方信息卡头像
def make_portrait(vid: str) -> None:
    """沿用木桩头像的菱形铜框，框内换成暗底 + 劫匪正面半身像（像素 ×3 最近邻放大）。"""
    frame = np.array(Image.open(TEX / "portrait_dummy.png").convert("RGBA")).astype(np.float32)
    h, w = frame.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    cx, cy = (w - 1) / 2.0, (h - 1) / 2.0
    d = (np.abs(xx - cx) + np.abs(yy - cy)) / (w / 2.0)
    inner = d < 0.80  # 菱形内框以内
    bg = np.zeros_like(frame)
    shade = np.clip(1.0 - d / 0.8, 0, 1)[..., None]
    bg[..., :3] = np.array([22, 24, 26], np.float32) * (1 - shade) + np.array([48, 44, 40], np.float32) * shade
    bg[..., 3] = 255
    out = frame.copy()
    out[inner] = bg[inner]
    img = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")
    walk = Image.open(TEX / f"enemy_heifeng_{vid}_walk_sheet.png").convert("RGBA")
    bust = walk.crop((8, 16, 56, 66))  # 正面第 0 帧：头到腰
    bust = bust.resize((bust.width * 3, bust.height * 3), Image.NEAREST)
    canvas = Image.new("RGBA", img.size, (0, 0, 0, 0))
    canvas.alpha_composite(bust, ((w - bust.width) // 2, 40))
    # 只保留菱形内框以内的部分
    cm = np.array(canvas)
    cm[~inner] = 0
    img.alpha_composite(Image.fromarray(cm, "RGBA"))
    dst = TEX / f"portrait_heifeng_{vid}.png"
    img.save(dst)
    print("wrote", dst.relative_to(ROOT))


if __name__ == "__main__":
    for _vid in VARIANTS:
        make_portrait(_vid)
