#!/usr/bin/env python3
"""书法匾额 / 招牌 / 幌子 / 路牌贴图工具。

按实物尺寸 × 像素密度出图，毛笔字体随仓库提供（fonts/，SIL OFL），不读系统字体：
换一台机器出图完全一样，也不会悄悄退回打印字体。缺字直接报错。

    python3 tools/hd2d/pixel/plaque_tool.py "洛邑书院" --size 2.10x0.56 --out sign_albedo.png
    python3 tools/hd2d/pixel/plaque_tool.py "武当山" --size 0.56x1.60 --vertical --out sign_albedo.png

脚本里用：
    from plaque_tool import render_plaque
    albedo, emission = render_plaque("洛邑书院", 2.10, 0.56)      # PIL.Image RGB
"""
import argparse
import gzip
import io
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

M_PER_PX = 0.0175
BRUSH_FONT = Path(__file__).resolve().parent / "fonts" / "MaShanZheng-Regular.ttf.gz"
SS = 8  # 先放大画再按像素块求覆盖率，字心和笔画粗细才准
# 覆盖率分三档：底色 / 半色飞白 / 实笔。只留一档中间色，毛笔的尖和弯看得出来，又不会糊成渐变
HALF_AT, FULL_AT = 0.24, 0.50
HALF_MIX = 0.52


@lru_cache(maxsize=4)
def _font_bytes(path: str) -> bytes:
    raw = Path(path).read_bytes()
    return gzip.decompress(raw) if path.endswith(".gz") else raw


@lru_cache(maxsize=256)
def _font(path: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(io.BytesIO(_font_bytes(path)), size)


def missing_chars(text: str, font_path: Path = BRUSH_FONT) -> list[str]:
    f = _font(str(font_path), 40)

    def glyph(c: str) -> tuple:
        m = f.getmask(c)
        return m.size, bytes(m)

    notdef = glyph("\uffff")
    return [c for c in dict.fromkeys(text) if not c.isspace() and glyph(c) == notdef]


def _hex(s: str) -> np.ndarray:
    s = s.lstrip("#")
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


def _text_coverage(text: str, w: int, h: int, vertical: bool, pad: int, font_path: Path) -> np.ndarray:
    n = len(text)
    inner_w, inner_h = w - 2 * pad, h - 2 * pad
    cell_w, cell_h = (inner_w, inner_h / n) if vertical else (inner_w / n, inner_h)
    # 全匾一个字号：取每个字的墨迹都放得进格子的最大值，字间至少留 1 px
    probe = _font(str(font_path), 200)
    boxes = [probe.getbbox(c) for c in text]
    gap_w, gap_h = (0, 1) if vertical else (1, 0)
    k = min(min((cell_w - gap_w) / (b[2] - b[0]), (cell_h - gap_h) / (b[3] - b[1])) for b in boxes)
    f = _font(str(font_path), max(8, int(200 * k * SS)))
    mask = Image.new("L", (w * SS, h * SS), 0)
    d = ImageDraw.Draw(mask)
    pitch = min(cell_h, 200 * k * 1.25) if vertical else min(cell_w, 200 * k * 1.45)  # 两三个字时不要散开
    for i, c in enumerate(text):
        off = (i - (n - 1) / 2) * pitch
        cx, cy = (w / 2, h / 2 + off) if vertical else (w / 2 + off, h / 2)
        b = f.getbbox(c)
        d.text((cx * SS - (b[0] + b[2]) / 2, cy * SS - (b[1] + b[3]) / 2), c, font=f, fill=255)
    a = np.asarray(mask, np.float32) / 255.0
    return a.reshape(h, SS, w, SS).mean((1, 3))


def render_plaque(text: str, w_m: float, h_m: float, vertical: bool = False,
                  bg: str = "#23303A", fg: str = "#D2AE5C", border: str = "#9C7A3E",
                  emission: float = 0.3, font_path: Path = BRUSH_FONT,
                  m_per_px: float = M_PER_PX) -> tuple[Image.Image, Image.Image]:
    """返回 (albedo, emission)，尺寸 = 实物米数 / 像素密度。贴图要整张贴满牌面（UV 0~1）。"""
    lack = missing_chars(text, font_path)
    if lack:
        raise ValueError(f"字体 {Path(font_path).name} 缺字：{''.join(lack)}（匾文：{text}）")
    w, h = max(12, round(w_m / m_per_px)), max(12, round(h_m / m_per_px))
    pad = 3 if min(w, h) >= 26 else 2
    frame = 2 if min(w, h) >= 26 else 1
    img = Image.new("RGB", (w, h), bg)
    ImageDraw.Draw(img).rectangle([0, 0, w - 1, h - 1], outline=border, width=frame)
    a = np.asarray(img, np.float32).copy()
    cov = _text_coverage(text, w, h, vertical, pad, Path(font_path))
    full, half = cov >= FULL_AT, (cov >= HALF_AT) & (cov < FULL_AT)
    ink = _hex(fg)
    a[full] = ink
    a[half] = _hex(bg) * (1 - HALF_MIX) + ink * HALF_MIX
    em = np.zeros_like(a)
    em[full] = ink * emission
    em[half] = ink * emission * HALF_MIX * 0.6
    return Image.fromarray(np.round(a).astype(np.uint8), "RGB"), Image.fromarray(np.round(em).astype(np.uint8), "RGB")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("text")
    ap.add_argument("--size", required=True, help="牌面实物尺寸，米，例如 2.10x0.56")
    ap.add_argument("--vertical", action="store_true")
    ap.add_argument("--bg", default="#23303A")
    ap.add_argument("--fg", default="#D2AE5C")
    ap.add_argument("--border", default="#9C7A3E")
    ap.add_argument("--emission", type=float, default=0.3)
    ap.add_argument("--font", type=Path, default=BRUSH_FONT)
    ap.add_argument("--m-per-px", type=float, default=M_PER_PX)
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--out-emission", type=Path)
    o = ap.parse_args()
    w_m, h_m = (float(v) for v in o.size.lower().split("x"))
    alb, em = render_plaque(o.text, w_m, h_m, o.vertical, o.bg, o.fg, o.border, o.emission, o.font, o.m_per_px)
    alb.save(o.out)
    if o.out_emission:
        em.save(o.out_emission)
    print(f"{o.out} {alb.size[0]}x{alb.size[1]}")


if __name__ == "__main__":
    main()
