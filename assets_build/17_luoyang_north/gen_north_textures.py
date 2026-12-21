#!/usr/bin/env python3
"""洛阳北街（任务 #18）新增像素贴图生成。

严格遵守 0.0175 m/px（≈57.14 px/m）基准与中原低饱和秋日色板：
- 基础材质复用 assets_build/12_luoyang/textures/，本脚本仅生成北街专属新增贴图。
- 全部无抖动量化（6~14 色），sRGB 与 Non-Color 贴图严格分离。
- 匾额 / 旗帜按实物尺寸 × 57.14 px/m 出图，UV 1:1 映射保证像素密度 1.00x。

用法：python3 assets_build/17_luoyang_north/gen_north_textures.py
"""
from __future__ import annotations

import os
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parent / "textures"
PX_PER_M = 1.0 / 0.0175
RNG = np.random.default_rng(18)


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


def save_set(
    prefix: str,
    albedo: np.ndarray,
    hgt: np.ndarray | None = None,
    rough: float = 0.84,
    colors: int = 12,
    emission: np.ndarray | None = None,
) -> None:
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
def north_bluestone() -> None:
    """北街青石板路：32x16 px 错缝大青石板（0.56x0.28 m），冷青灰略带磨白边角，与广场暖砖区分层次。"""
    h = w = 64
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    row = y // 16
    xs = (x + (row % 2) * 16) % 32
    seam = (y % 16 == 0) | (xs == 0)
    bid = row * 13 + (x + (row % 2) * 16) // 32
    tint = (np.sin(bid * 15.73 + 1.9) * 43758.5453) % 1.0
    base = hx("#6B7074")
    col = base[None, None, :] * (0.87 + 0.17 * tint[..., None]) + (noise(h, w, 0.06) - 0.03)[..., None]
    # 少量微暖泥尘变化
    warm = ((bid % 5) == 0).astype(np.float32)[..., None]
    col = col * (1.0 - warm * 0.18) + hx("#7A7366")[None, None, :] * (warm * 0.18)
    col[seam] = hx("#444748")
    hgt = 0.72 - 0.56 * seam + noise(h, w, 0.12)
    save_set("ly_north_bluestone", col, hgt, rough=0.84, colors=12)


def escort_door_black() -> None:
    """威远镖局/六扇门黑漆铜钉大门：深墨漆板门 + 竖缝 + 整齐旧铜门钉（64 px = 1.12 m）。"""
    h = w = 64
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    grain = np.sin(x * 1.4 + noise(h, w, 1.8)) * 0.5 + 0.5
    col = hx("#272423")[None, None, :] * (0.86 + 0.24 * grain[..., None])
    plank = (x % 16 == 0)
    col[plank] = hx("#171515")
    stud = ((x % 12) - 6) ** 2 + ((y % 12) - 6) ** 2 <= 2
    col[stud] = hx("#B89146")
    hgt = 0.40 + 0.50 * stud - 0.30 * plank + 0.08 * grain
    save_set("ly_escort_door", col, hgt, rough=0.48, colors=10)


def cloth_dye(prefix: str, hex_main: str, hex_border: str) -> None:
    """织锦布庄绸缎匹料：低饱和国风染布，细腻斜纹织感与暗纹横带。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    weave = (((x + y) % 2) * 0.06 - 0.03)[..., None]
    stripe = (y % 8 == 0) | (y % 8 == 1)
    col = np.zeros((h, w, 3), np.float32) + hx(hex_main)
    col[stripe] = hx(hex_border)
    col += weave + (noise(h, w, 0.04) - 0.02)[..., None]
    hgt = 0.50 + 0.14 * np.sin(x / 6.0 * np.pi) + weave[..., 0] * 1.5
    save_set(prefix, col, hgt, rough=0.86, colors=8)


def herb_cabinet() -> None:
    """回春药铺百子柜格面：深胡桃木屉格（8x8 px 小抽屉），米黄药签与小铜环。"""
    h = w = 64
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    seam = (x % 8 == 0) | (y % 8 == 0)
    lx = x % 8
    ly = y % 8
    col = np.zeros((h, w, 3), np.float32) + hx("#5E4330")
    col += (noise(h, w, 0.08) - 0.04)[..., None]
    col[seam] = hx("#2C1E15")
    label = (lx >= 2) & (lx <= 5) & (ly >= 2) & (ly <= 3)
    knob = (lx == 4) & (ly == 5)
    col[label] = hx("#CDBF9A")
    col[knob] = hx("#B8964A")
    hgt = 0.60 - 0.45 * seam + 0.18 * knob - 0.08 * label
    save_set("ly_herb_cabinet", col, hgt, rough=0.72, colors=10)


def ember_forge() -> None:
    """百炼铁匠铺炭炉炭火：无缝平铺暗煤块与炽热橘红裂隙余烬（材质名含 ember_emissive，GlbLoader 保留点采样发光）。"""
    h = w = 32
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    rng = np.random.default_rng(1802)
    # 无缝周期性煤块距离场（环面取最近距离，平铺零接缝零重复球心）
    centers = [(rng.uniform(0, w), rng.uniform(0, h), rng.uniform(2.6, 4.2)) for _ in range(26)]
    min_d = np.full((h, w), 99.0, np.float32)
    for cx, cy, r in centers:
        dx = np.abs(xx - cx)
        dx = np.minimum(dx, w - dx)
        dy = np.abs(yy - cy)
        dy = np.minimum(dy, h - dy)
        min_d = np.minimum(min_d, np.sqrt(dx * dx + dy * dy) / r)
    # 缝隙越亮（炭块中心暗焦、块缝透出橘金炉火）
    crack = np.clip((min_d - 0.56) * 2.15, 0.0, 1.0)
    hot = np.clip((min_d - 0.80) * 3.1, 0.0, 1.0)
    flick = rng.random((h, w)).astype(np.float32) * 0.16
    coal = hx("#251B18")[None, None, :] + (flick * 0.18)[..., None]
    red = hx("#A83414")[None, None, :]
    orange = hx("#EC6E1C")[None, None, :]
    gold = hx("#FFC952")[None, None, :]
    alb = coal * (1.0 - crack[..., None]) + red * crack[..., None]
    alb = alb * (1.0 - np.clip(crack * 1.25 - 0.18, 0.0, 1.0)[..., None]) + orange * np.clip(crack * 1.25 - 0.18, 0.0, 1.0)[..., None]
    alb = alb * (1.0 - hot[..., None]) + gold * hot[..., None]
    emis = red * crack[..., None] * 0.8 + orange * np.clip(crack * 1.2 - 0.15, 0.0, 1.0)[..., None] * 1.05 + gold * hot[..., None] * 1.35
    save_set("ly_ember_emissive", alb, None, colors=10, emission=emis)


def forged_iron() -> None:
    """锻铁：铁砧、兵器架刀刃、炉罩烟囱的哑光锤纹乌铁。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    x = np.arange(w)[None, :].repeat(h, 0)
    hammer = np.sin(x * 0.9) * np.cos(y * 0.9) * 0.10 + noise(h, w, 0.10) - 0.05
    col = hx("#3E4147")[None, None, :] + hammer[..., None] * 0.45
    hgt = 0.5 + hammer
    save_set("ly_forged_iron", col, hgt, rough=0.46, colors=8)


def raw_timber() -> None:
    """粗原木：铁匠铺半敞口打铁棚立柱与桁架，比官府深栗木略暖粗犷。"""
    h = w = 32
    y = np.arange(h)[:, None].repeat(w, 1)
    grain = np.sin(y * 1.15 + noise(h, w, 2.2)) * 0.5 + 0.5
    col = hx("#6E543B")[None, None, :] * (0.85 + 0.22 * grain[..., None])
    hgt = grain * 0.45 + noise(h, w, 0.1)
    save_set("ly_raw_timber", col, hgt, rough=0.84, colors=10)


def dark_stone_lion() -> None:
    """浅青石雕：石狮、石鼓、拴马桩，略亮于条石基座以便读出雕刻剪影。"""
    h = w = 32
    n = noise(h, w, 0.12) - 0.06
    col = hx("#A29F95")[None, None, :] + n[..., None]
    hgt = 0.55 + n * 2.5
    save_set("ly_carved_stone", col, hgt, rough=0.82, colors=8)


# ---------------------------------------------------------------- 文字 / 匾额 / 旗帜
def _font(size: int) -> ImageFont.FreeTypeFont:
    for path, idx in [
        ("/System/Library/Fonts/STHeiti Medium.ttc", 0),
        ("/System/Library/Fonts/Hiragino Sans GB.ttc", 0),
        ("/System/Library/Fonts/Supplemental/Songti.ttc", 6),
        ("/System/Library/Fonts/Supplemental/Songti.ttc", 2),
    ]:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size=size, index=idx)
            except Exception:
                continue
    return ImageFont.load_default()


def plaque(
    prefix: str,
    text: str,
    w_m: float,
    h_m: float,
    vertical: bool = False,
    bg: str = "#1C1A19",
    fg: str = "#DFB85A",
    border: str = "#A07F3E",
    emission_mul: float = 0.0,
) -> None:
    w, h = max(8, round(w_m * PX_PER_M)), max(8, round(h_m * PX_PER_M))
    img = Image.new("RGB", (w, h), tuple(int(c * 255) for c in hx(bg)))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, w - 1, h - 1], outline=tuple(int(c * 255) for c in hx(border)), width=2)
    n = len(text)
    if vertical:
        size = int(min(w * 0.76, (h - 8) / n * 0.88))
    else:
        size = int(min(h * 0.74, (w - 10) / n * 0.90))
    f = _font(size)
    mask = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mask)
    for i, ch in enumerate(text):
        if vertical:
            cx, cy = w / 2, 4 + (h - 8) * (i + 0.5) / n
        else:
            cx, cy = 5 + (w - 10) * (i + 0.5) / n, h / 2
        md.text((cx, cy), ch, font=f, fill=255, anchor="mm")
    m = np.array(mask) > 100
    a = np.array(img).astype(np.float32) / 255.0
    a[m] = hx(fg)
    emis = None
    if emission_mul > 0.0:
        emis = np.zeros_like(a)
        emis[m] = hx(fg) * emission_mul
    save_set(prefix, a, None, colors=8, emission=emis)


def main() -> None:
    north_bluestone()
    escort_door_black()
    cloth_dye("ly_cloth_indigo", "#3C5368", "#8B98A4")
    cloth_dye("ly_cloth_madder", "#8E423B", "#C69A7E")
    cloth_dye("ly_cloth_saffron", "#B68E4D", "#7A5232")
    herb_cabinet()
    ember_forge()
    forged_iron()
    raw_timber()
    dark_stone_lion()

    # 匾额与竖挂旗幌（严格按实物尺寸 × 57.14 px/m 出图，UV 1:1 映射）
    plaque("ly_plaque_cloth", "织锦布庄", 2.10, 0.56, bg="#253442", fg="#E6CC80", border="#9B7E42")
    plaque("ly_sign_cloth", "布", 0.56, 1.05, vertical=True, bg="#7E3B32", fg="#E8DEC2", border="#C9B278")

    plaque("ly_plaque_escort", "威远镖局", 2.50, 0.62, bg="#191716", fg="#E4BD5A", border="#A8823A")
    plaque("ly_flag_escort", "威远", 0.72, 1.48, vertical=True, bg="#7E2B26", fg="#E3BD5E", border="#B08A3C")

    plaque("ly_plaque_liushanmen", "六扇门", 2.40, 0.62, bg="#1C232C", fg="#E4C05C", border="#A6823C")
    plaque("ly_flag_yamen", "捕", 0.60, 1.15, vertical=True, bg="#20252C", fg="#DFB354", border="#8C3A32")

    plaque("ly_plaque_apothecary", "回春药铺", 2.10, 0.56, bg="#21352A", fg="#E4C874", border="#9A8142")
    plaque("ly_sign_gourd", "药", 0.56, 1.02, vertical=True, bg="#CFC3A2", fg="#294832", border="#635238")

    plaque("ly_plaque_blacksmith", "百炼铁匠", 2.10, 0.56, bg="#2B211C", fg="#E8B866", border="#8F5E34")
    plaque("ly_sign_smith", "铁", 0.56, 1.02, vertical=True, bg="#2D3035", fg="#E5A252", border="#7C5634")


if __name__ == "__main__":
    main()
