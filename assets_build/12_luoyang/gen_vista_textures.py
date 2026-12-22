#!/usr/bin/env python3
"""洛阳远景细化（任务 #17）新增像素贴图生成。

严格遵守 0.0175 m/px（≈57.14 px/m）基准与中原低饱和秋日色板：
夯土褐 #8C7458 · 古瓦灰 #4A4F54 · 朱门 #964135 · 苍松 #4F6652 · 青砖 #5D6468 · 靛青布棚 #3A4D5C。
全部无抖动量化（6~14 色），sRGB 与 Non-Color 贴图严格分离。

用法：python3 assets_build/12_luoyang/gen_vista_textures.py
"""
from __future__ import annotations

import sys
import os
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "22_scene_signs"))
from build_signs import write_sources  # noqa: E402  匾额 / 招牌统一在 22_scene_signs/signs.json 里定义

OUT = Path(__file__).resolve().parent / "textures"
PX_PER_M = 1.0 / 0.0175
RNG = np.random.default_rng(17)


def hx(s: str) -> np.ndarray:
    s = s.lstrip("#")
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255.0


def noise(h: int, w: int, scale: float = 1.0) -> np.ndarray:
    return RNG.random((h, w)).astype(np.float32) * scale


def quantize(rgb: np.ndarray, colors: int) -> np.ndarray:
    img = Image.fromarray(np.clip(rgb * 255, 0, 255).astype(np.uint8), "RGB")
    q = img.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    return np.array(q.convert("RGB")).astype(np.float32) / 255.0


def height_to_normal(hgt: np.ndarray, strength: float = 2.0) -> np.ndarray:
    gy, gx = np.gradient(hgt)
    n = np.dstack([-gx * strength, gy * strength, np.ones_like(hgt)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def save_set(prefix: str, albedo: np.ndarray, hgt: np.ndarray | None = None, rough: float = 0.84,
             colors: int = 12, emission: np.ndarray | None = None) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    alb = quantize(np.clip(albedo, 0, 1), colors)
    Image.fromarray((alb * 255).astype(np.uint8), "RGB").save(OUT / f"{prefix}_albedo.png")
    if hgt is not None:
        nrm = height_to_normal(hgt)
        Image.fromarray((nrm * 255).astype(np.uint8), "RGB").save(OUT / f"{prefix}_normal.png")
        r = np.clip(rough + (hgt - hgt.mean()) * -0.14, 0.08, 0.98)
        Image.fromarray((r * 255).astype(np.uint8), "L").save(OUT / f"{prefix}_roughness.png")
    if emission is not None:
        Image.fromarray((np.clip(emission, 0, 1) * 255).astype(np.uint8), "RGB").save(OUT / f"{prefix}_emission.png")
    print("wrote", prefix)


# ---------------------------------------------------------------- 平铺材质
def grey_brick() -> None:
    """青砖墙：16x8 px（0.28x0.14 m）错缝青灰砖，适合硬山民居、城门拱券、角楼墩台。"""
    h = w = 64
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    row = y // 8
    xs = (x + (row % 2) * 8) % 16
    seam = (y % 8 == 0) | (xs == 0)
    bid = row * 11 + (x + (row % 2) * 8) // 16
    tint = (np.sin(bid * 17.31 + 3.1) * 43758.5453) % 1.0
    base = hx("#63696C")
    col = base[None, None, :] * (0.86 + 0.16 * tint[..., None]) + (noise(h, w, 0.06) - 0.03)[..., None]
    # 偶发微暖老砖变化
    warm = ((bid % 7) == 0).astype(np.float32)[..., None]
    col = col * (1.0 - warm * 0.15) + hx("#766B60")[None, None, :] * (warm * 0.15)
    col[seam] = hx("#45484A")
    hgt = 0.72 - 0.52 * seam + noise(h, w, 0.14)
    save_set("ly_grey_brick", col, hgt, rough=0.88, colors=12)


def shop_awning() -> None:
    """靛青条纹粗布遮阳棚：低饱和藏青与米灰相间，竖纹 8 px 周期，带轻微织纹。"""
    h = w = 64
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    stripe = (x // 8) % 2
    col_a = hx("#3E505E")
    col_b = hx("#B8AD96")
    col = np.where(stripe[..., None] == 0, col_a[None, None, :], col_b[None, None, :])
    weave = (((x + y) % 2) * 0.04 - 0.02)[..., None]
    col += weave + (noise(h, w, 0.04) - 0.02)[..., None]
    # 底部一圈暗红镶边
    hem = y >= 58
    col[hem] = hx("#7F3B32")
    hgt = 0.5 + 0.12 * np.sin(x / 8.0 * np.pi) + weave[..., 0] * 2.0
    save_set("ly_shop_awning", col, hgt, rough=0.92, colors=10)


def shop_awning_warm() -> None:
    """赭褐布棚变体：低饱和赭茶 + 暖米条纹，让南大街商铺色相有节奏。"""
    h = w = 64
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    stripe = (x // 8) % 2
    col_a = hx("#7A563E")
    col_b = hx("#C6B89D")
    col = np.where(stripe[..., None] == 0, col_a[None, None, :], col_b[None, None, :])
    weave = (((x + y) % 2) * 0.04 - 0.02)[..., None]
    col += weave + (noise(h, w, 0.04) - 0.02)[..., None]
    col[y >= 58] = hx("#4A3A2E")
    hgt = 0.5 + 0.12 * np.sin(x / 8.0 * np.pi) + weave[..., 0] * 2.0
    save_set("ly_shop_awning_warm", col, hgt, rough=0.92, colors=10)


def gold_trim() -> None:
    """古铜暗金彩绘檐饰：用于城楼/角楼额枋与斗拱细节点缀，低饱和不刺眼。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    # 简化回纹几何带
    border = (y < 4) | (y >= 28)
    band = (y >= 10) & (y < 22)
    motif = band & (((x % 8 == 0) & (y % 4 == 0)) | (y == 10) | (y == 21) | ((x % 8 == 4) & (y >= 13) & (y <= 18)))
    col = np.zeros((h, w, 3), np.float32) + hx("#2E4042")  # 黛青底
    col[border] = hx("#8C6D3D")
    col[motif] = hx("#B39252")
    col += (noise(h, w, 0.05) - 0.025)[..., None]
    hgt = 0.4 + 0.35 * border.astype(np.float32) + 0.25 * motif.astype(np.float32)
    save_set("ly_gold_trim", col, hgt, rough=0.68, colors=10)


def main() -> None:
    grey_brick()
    shop_awning()
    shop_awning_warm()
    gold_trim()
    write_sources("12_luoyang", OUT)  # 幌子、旌旗、城门匾额


if __name__ == "__main__":
    main()
