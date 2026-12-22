#!/usr/bin/env python3
"""为洛阳东市 TownAmbient 生成 7 名无名市井平民精灵表与 OpenGL 法线图。

严格遵循项目像素角色规范：
  - 256x384 RGBA（4x4，每格 64x96），rows = [front, left, right, back]
  - foot_y = 92，二值 alpha {0, 255}，透明像素 RGB=(0,0,0)
  - 独立低饱和国风市井配色（HSV S <= 0.50，不与场景固定具名 NPC 撞脸/撞色）
  - 精确对齐眉额的差异化头饰与外轮廓改造（斗笠、宽檐草笠、布头巾、方巾、圆布帽、素髻）
  - 复用 tools/hd2d/sprite/sprite_tool.py 派生 OpenGL 切线空间法线 (+X right, +Y up, +Z out)
"""
from __future__ import annotations

from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
TEX_DIR = ROOT / "demos/godot-cuihu/assets/textures"
OUT_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "tools/hd2d/sprite"))
from sprite_tool import normal_for_cell  # noqa: E402

CELL_W, CELL_H = 64, 96
COLS, ROWS = 4, 4
FOOT_Y = 92
OUTLINE = (36, 26, 28)


def rgb_to_hsv_arr(rgb_u8: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    f = rgb_u8.astype(np.float32) / 255.0
    r, g, b = f[..., 0], f[..., 1], f[..., 2]
    cmax = np.maximum(np.maximum(r, g), b)
    cmin = np.minimum(np.minimum(r, g), b)
    d = cmax - cmin
    h = np.zeros_like(cmax)
    m = d > 1e-6
    rm = m & (cmax == r)
    gm = m & (cmax == g)
    bm = m & (cmax == b)
    h[rm] = ((g[rm] - b[rm]) / d[rm]) % 6.0
    h[gm] = ((b[gm] - r[gm]) / d[gm]) + 2.0
    h[bm] = ((r[bm] - g[bm]) / d[bm]) + 4.0
    h = h / 6.0
    s = np.where(cmax > 1e-6, d / np.maximum(cmax, 1e-6), 0.0)
    return h, s, cmax


def hsv_to_rgb_u8(h: np.ndarray, s: np.ndarray, v: np.ndarray) -> np.ndarray:
    h = h % 1.0
    s = np.clip(s, 0.0, 0.50)
    v = np.clip(v, 0.0, 0.90)
    i = np.floor(h * 6.0).astype(np.int32)
    f = h * 6.0 - i
    p = v * (1.0 - s)
    q = v * (1.0 - f * s)
    t = v * (1.0 - (1.0 - f) * s)
    r = np.zeros_like(v)
    g = np.zeros_like(v)
    b = np.zeros_like(v)
    for k, (rk, gk, bk) in enumerate([(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)]):
        mk = (i % 6) == k
        r[mk], g[mk], b[mk] = rk[mk], gk[mk], bk[mk]
    return np.clip(np.stack([r, g, b], axis=-1) * 255.0 + 0.5, 0, 255).astype(np.uint8)


def recolor_clothes(
    cell: np.ndarray,
    robe_hue: float,
    robe_sat: float,
    robe_val_mul: float,
    accent_hue: float | None = None,
    accent_sat: float = 0.34,
    accent_y_range: tuple[int, int] | None = None,
    pants_hue: float | None = None,
    pants_sat: float = 0.18,
    pants_val_mul: float = 0.72,
    pants_y_start: int = 72,
    neck_y: int = 47,
) -> np.ndarray:
    out = cell.copy()
    fg = out[..., 3] > 0
    if not fg.any():
        return out
    ys, xs = np.mgrid[0:CELL_H, 0:CELL_W]
    rgb = out[..., :3]
    h, s, v = rgb_to_hsv_arr(rgb)
    # 严格保留暗轮廓线与头部发色、面部肤色（仅保护脖子以上）以及两侧露出的手腕小块肤色
    is_outline = v < 0.24
    is_head = ys < neck_y
    is_hand_skin = (ys >= 56) & (ys <= 74) & ((xs <= 23) | (xs >= 40)) & (h >= 0.03) & (h <= 0.12) & (s >= 0.14) & (s <= 0.45) & (v >= 0.58)
    clothes = fg & ~is_outline & ~is_head & ~is_hand_skin

    nh, ns, nv = h.copy(), s.copy(), v.copy()
    nh[clothes] = robe_hue
    ns[clothes] = np.clip(robe_sat + (s[clothes] - 0.15) * 0.22, 0.08, 0.46)
    nv[clothes] = np.clip(v[clothes] * robe_val_mul, 0.24, 0.80)

    if accent_hue is not None and accent_y_range is not None:
        ay0, ay1 = accent_y_range
        belt = clothes & (ys >= ay0) & (ys <= ay1)
        nh[belt] = accent_hue
        ns[belt] = np.clip(accent_sat, 0.16, 0.46)
        nv[belt] = np.clip(v[belt] * 0.78, 0.28, 0.70)

    if pants_hue is not None:
        pants = clothes & (ys >= pants_y_start)
        nh[pants] = pants_hue
        ns[pants] = np.clip(pants_sat, 0.08, 0.36)
        nv[pants] = np.clip(v[pants] * pants_val_mul, 0.22, 0.58)

    out_rgb = hsv_to_rgb_u8(nh, ns, nv)
    out[clothes, :3] = out_rgb[clothes]
    out[~fg] = 0
    return out


def head_center_x(cell: np.ndarray, y_probe_start: int, y_probe_end: int) -> int:
    band = cell[y_probe_start:y_probe_end, :, 3] > 0
    if not band.any():
        return CELL_W // 2
    _, bx = np.where(band)
    return int(round(float(bx.mean())))


def paint_px(cell: np.ndarray, x: int, y: int, col: tuple[int, int, int]) -> None:
    if 0 <= x < CELL_W and 0 <= y < CELL_H:
        cell[y, x, :3] = col
        cell[y, x, 3] = 255


def add_douli_hat(cell: np.ndarray, brim_y: int, half_w: int, hat_h: int, tint: str = "straw") -> np.ndarray:
    """绘制稳稳扣在额头上的编织竹斗笠（完全遮住发髻，显著改变剪影）。"""
    out = cell.copy()
    cx = head_center_x(out, brim_y, brim_y + 8)
    if tint == "straw":
        hi, mid, lo = (200, 178, 130), (166, 142, 98), (124, 100, 66)
    elif tint == "dark":
        hi, mid, lo = (156, 134, 108), (126, 106, 82), (94, 76, 58)
    else:
        hi, mid, lo = (176, 162, 134), (144, 130, 106), (108, 96, 76)
    # 清除帽檐以上原发髻/道冠
    out[0:brim_y, :, :] = 0
    for dy in range(hat_h + 1):
        y = brim_y - hat_h + dy
        t = dy / max(hat_h, 1)
        hw = int(round(1.5 + t * (half_w - 1.5)))
        for x in range(cx - hw, cx + hw + 1):
            if abs(x - cx) == hw or dy == 0:
                paint_px(out, x, y, OUTLINE)
            elif dy == hat_h:
                paint_px(out, x, y, lo)
            elif (x - cx + dy) % 3 == 0:
                paint_px(out, x, y, hi)
            elif x < cx - hw // 4:
                paint_px(out, x, y, hi)
            else:
                paint_px(out, x, y, mid)
    for x in range(cx - half_w + 1, cx + half_w):
        paint_px(out, x, brim_y + 1, OUTLINE)
    return out


def add_headscarf(cell: np.ndarray, brim_y: int, top_y: int, mid: tuple[int, int, int], hi: tuple[int, int, int], lo: tuple[int, int, int]) -> np.ndarray:
    """绘制紧贴头顶至额头的民间包头布巾（市井妇人/少年/工匠）。"""
    out = cell.copy()
    cx = head_center_x(out, brim_y, brim_y + 8)
    out[0:top_y, :, :] = 0
    # 清除头顶两侧尖角
    out[top_y:brim_y, :, :] = 0
    h = brim_y - top_y
    for dy in range(h + 1):
        y = top_y + dy
        t = dy / max(h, 1)
        hw = 5 if dy == 0 else (8 if dy == 1 else (10 if t < 0.72 else 11))
        for x in range(cx - hw, cx + hw + 1):
            if abs(x - cx) == hw or dy == 0:
                paint_px(out, x, y, OUTLINE)
            elif dy >= h - 1:
                paint_px(out, x, y, lo)
            elif dy <= 2 or (x < cx - 2 and dy < h - 2):
                paint_px(out, x, y, hi)
            else:
                paint_px(out, x, y, mid)
    # 额头压边
    for x in range(cx - 10, cx + 11):
        paint_px(out, x, brim_y + 1, OUTLINE)
    return out


def add_round_cap(cell: np.ndarray, brim_y: int, top_y: int, mid: tuple[int, int, int], hi: tuple[int, int, int], lo: tuple[int, int, int]) -> np.ndarray:
    """绘制宋明市井小圆布帽（瓜皮帽），替换高道冠。"""
    out = cell.copy()
    cx = head_center_x(out, brim_y, brim_y + 8)
    out[0:brim_y, :, :] = 0
    h = brim_y - top_y
    for dy in range(h + 1):
        y = top_y + dy
        if dy == 0:
            hw = 4
        elif dy == 1:
            hw = 7
        elif dy == 2:
            hw = 9
        elif dy < h:
            hw = 10
        else:
            hw = 11
        for x in range(cx - hw, cx + hw + 1):
            if abs(x - cx) == hw or dy == 0:
                paint_px(out, x, y, OUTLINE)
            elif dy == h or dy == h - 1:
                paint_px(out, x, y, lo)
            elif dy <= 2 and x <= cx + 2:
                paint_px(out, x, y, hi)
            else:
                paint_px(out, x, y, mid)
    # 帽顶小布钮
    paint_px(out, cx, top_y - 1, OUTLINE)
    paint_px(out, cx - 1, top_y, hi)
    paint_px(out, cx, top_y, hi)
    return out


def add_plain_hair_bun(cell: np.ndarray, brim_y: int, top_y: int) -> np.ndarray:
    """将宽方帽替换为素净圆发髻（素衣茶客）。"""
    out = cell.copy()
    cx = head_center_x(out, brim_y, brim_y + 8)
    out[0:brim_y, :, :] = 0
    dark = (48, 38, 34)
    mid = (66, 52, 46)
    hi = (88, 70, 60)
    h = brim_y - top_y
    for dy in range(h + 1):
        y = top_y + dy
        if dy <= 2:
            hw = 4 if dy == 0 else (5 if dy == 1 else 4)
        elif dy == 3:
            hw = 7
        elif dy == 4:
            hw = 9
        elif dy < h - 1:
            hw = 10
        else:
            hw = 11
        for x in range(cx - hw, cx + hw + 1):
            if abs(x - cx) == hw or dy == 0:
                paint_px(out, x, y, OUTLINE)
            elif dy <= 3 and x <= cx + 1:
                paint_px(out, x, y, hi)
            elif dy <= h - 3:
                paint_px(out, x, y, mid)
            else:
                paint_px(out, x, y, dark)
    return out


def enforce_invariants(sheet: np.ndarray) -> np.ndarray:
    out = sheet.copy()
    a = out[..., 3] >= 128
    out[..., 3] = np.where(a, 255, 0).astype(np.uint8)
    out[~a, :3] = 0
    for r in range(ROWS):
        for c in range(COLS):
            y0, x0 = r * CELL_H, c * CELL_W
            cell = out[y0:y0 + CELL_H, x0:x0 + CELL_W]
            fg = cell[..., 3] > 0
            if not fg.any():
                continue
            ys, _ = np.where(fg)
            dy = FOOT_Y - int(ys.max())
            if dy != 0:
                shifted = np.zeros_like(cell)
                for yy in range(CELL_H):
                    ny = yy + dy
                    if 0 <= ny < CELL_H:
                        shifted[ny] = cell[yy]
                out[y0:y0 + CELL_H, x0:x0 + CELL_W] = shifted
    return out


def build_normal_sheet(sheet: np.ndarray) -> np.ndarray:
    norm = np.zeros((ROWS * CELL_H, COLS * CELL_W, 3), dtype=np.uint8)
    norm[:] = (128, 128, 255)
    for r in range(ROWS):
        for c in range(COLS):
            y0, x0 = r * CELL_H, c * CELL_W
            cell = sheet[y0:y0 + CELL_H, x0:x0 + CELL_W]
            norm[y0:y0 + CELL_H, x0:x0 + CELL_W] = normal_for_cell(cell, dome=2.1, relief=0.55, tilt=1.15)
    return norm


def write_import_file(png_path: Path, is_normal: bool) -> None:
    imp_path = png_path.with_suffix(png_path.suffix + ".import")
    if imp_path.exists():
        txt = imp_path.read_text(encoding="utf-8")
        if "compress/mode=0" in txt and "mipmaps/generate=false" in txt and "detect_3d/compress_to=0" in txt:
            return
    normal_val = 1 if is_normal else 0
    fix_alpha = "false" if is_normal else "true"
    content = f"""[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/textures/{png_path.name}"

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map={normal_val}
compress/channel_pack=0
mipmaps/generate=false
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border={fix_alpha}
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""
    imp_path.write_text(content, encoding="utf-8")


# 3 组干净无胡须无围裙的底图（npc_envoy, npc_wudang_disciple, npc_wudang_songhe）
# 精确头额 Y 锚点：envoy brim=33 / disciple brim=33 / songhe brim=38
SPECS = [
    {
        "id": "npc_civ_01",
        "label": "灰麻脚夫",
        "base": "npc_envoy_sheet.png",
        "recolor": dict(robe_hue=0.11, robe_sat=0.16, robe_val_mul=0.86, accent_hue=0.08, accent_sat=0.34, accent_y_range=(55, 62), pants_hue=0.09, pants_sat=0.22, pants_val_mul=0.68, pants_y_start=72, neck_y=47),
        "head": lambda c: add_douli_hat(c, brim_y=32, half_w=17, hat_h=9, tint="straw"),
    },
    {
        "id": "npc_civ_02",
        "label": "靛衣商贩",
        "base": "npc_wudang_disciple_sheet.png",
        "recolor": dict(robe_hue=0.60, robe_sat=0.32, robe_val_mul=0.86, accent_hue=0.10, accent_sat=0.40, accent_y_range=(54, 62), pants_hue=0.61, pants_sat=0.24, pants_val_mul=0.72, pants_y_start=73, neck_y=47),
        "head": lambda c: add_round_cap(c, brim_y=33, top_y=23, mid=(68, 78, 98), hi=(96, 108, 130), lo=(44, 52, 66)),
    },
    {
        "id": "npc_civ_03",
        "label": "赭衣妇人",
        "base": "npc_envoy_sheet.png",
        "recolor": dict(robe_hue=0.96, robe_sat=0.28, robe_val_mul=0.88, accent_hue=0.09, accent_sat=0.30, accent_y_range=(54, 61), pants_hue=0.08, pants_sat=0.18, pants_val_mul=0.78, pants_y_start=66, neck_y=47),
        "head": lambda c: add_headscarf(c, brim_y=32, top_y=22, mid=(148, 108, 112), hi=(178, 136, 138), lo=(108, 78, 82)),
    },
    {
        "id": "npc_civ_04",
        "label": "豆青茶客",
        "base": "npc_wudang_disciple_sheet.png",
        "recolor": dict(robe_hue=0.28, robe_sat=0.22, robe_val_mul=0.90, accent_hue=0.09, accent_sat=0.28, accent_y_range=(54, 61), pants_hue=0.24, pants_sat=0.14, pants_val_mul=0.68, pants_y_start=73, neck_y=47),
        "head": lambda c: add_plain_hair_bun(c, brim_y=33, top_y=20),
    },
    {
        "id": "npc_civ_05",
        "label": "土黄少年",
        "base": "npc_wudang_songhe_sheet.png",
        "recolor": dict(robe_hue=0.10, robe_sat=0.34, robe_val_mul=0.86, accent_hue=0.58, accent_sat=0.32, accent_y_range=(58, 65), pants_hue=0.59, pants_sat=0.26, pants_val_mul=0.68, pants_y_start=71, neck_y=51),
        "head": lambda c: add_headscarf(c, brim_y=38, top_y=29, mid=(92, 106, 120), hi=(120, 134, 148), lo=(66, 76, 88)),
    },
    {
        "id": "npc_civ_06",
        "label": "烟青工匠",
        "base": "npc_wudang_disciple_sheet.png",
        "recolor": dict(robe_hue=0.55, robe_sat=0.22, robe_val_mul=0.82, accent_hue=0.08, accent_sat=0.34, accent_y_range=(54, 62), pants_hue=0.08, pants_sat=0.16, pants_val_mul=0.60, pants_y_start=72, neck_y=47),
        "head": lambda c: add_headscarf(c, brim_y=33, top_y=23, mid=(102, 114, 120), hi=(132, 144, 150), lo=(72, 82, 88)),
    },
    {
        "id": "npc_civ_07",
        "label": "褐衣老翁",
        "base": "npc_envoy_sheet.png",
        "recolor": dict(robe_hue=0.07, robe_sat=0.24, robe_val_mul=0.76, accent_hue=0.10, accent_sat=0.20, accent_y_range=(55, 62), pants_hue=0.06, pants_sat=0.16, pants_val_mul=0.64, pants_y_start=72, neck_y=47),
        "head": lambda c: add_douli_hat(c, brim_y=32, half_w=19, hat_h=10, tint="dark"),
    },
]


def main() -> None:
    board = Image.new("RGB", (len(SPECS) * 144 + 24, 340), (36, 38, 44))
    draw = ImageDraw.Draw(board)
    for idx, spec in enumerate(SPECS):
        base = np.asarray(Image.open(TEX_DIR / spec["base"]).convert("RGBA"))
        sheet = np.zeros_like(base)
        for r in range(ROWS):
            for c in range(COLS):
                y0, x0 = r * CELL_H, c * CELL_W
                cell = base[y0:y0 + CELL_H, x0:x0 + CELL_W]
                cell = recolor_clothes(cell, **spec["recolor"])
                cell = spec["head"](cell)
                sheet[y0:y0 + CELL_H, x0:x0 + CELL_W] = cell
        sheet = enforce_invariants(sheet)
        norm = build_normal_sheet(sheet)

        sp = TEX_DIR / f"{spec['id']}_sheet.png"
        np_ = TEX_DIR / f"{spec['id']}_normal.png"
        Image.fromarray(sheet, "RGBA").save(sp)
        Image.fromarray(norm, "RGB").save(np_)
        write_import_file(sp, False)
        write_import_file(np_, True)

        fg = sheet[..., 3] > 0
        _, s, _ = rgb_to_hsv_arr(sheet[..., :3])
        sat_max = float(s[fg].max()) if fg.any() else 0.0
        bad_alpha = int(((sheet[..., 3] > 0) & (sheet[..., 3] < 255)).sum())
        feet = {int(np.where(sheet[r * CELL_H:(r + 1) * CELL_H, c * CELL_W:(c + 1) * CELL_W, 3] > 0)[0].max())
                for r in range(ROWS) for c in range(COLS)}
        print(f"[civ] {spec['id']} ({spec['label']}): sat_max={sat_max:.3f} bad_alpha={bad_alpha} feet={feet}")

        ox = 12 + idx * 144
        front = Image.fromarray(sheet[0:CELL_H, 0:CELL_W], "RGBA").resize((CELL_W * 2, CELL_H * 2), Image.NEAREST)
        f_norm = Image.fromarray(norm[0:CELL_H, 0:CELL_W], "RGB").resize((CELL_W, CELL_H), Image.NEAREST)
        draw.rectangle([ox, 20, ox + 128, 20 + 192], fill=(64, 68, 76))
        board.paste(front, (ox, 20), front)
        board.paste(f_norm, (ox + 32, 224))
        draw.text((ox + 8, 4), spec["id"], fill=(230, 224, 206))

    board_path = OUT_DIR / "civilians_board.png"
    board.save(board_path)
    print(f"[civ] saved preview board -> {board_path}")


if __name__ == "__main__":
    main()
