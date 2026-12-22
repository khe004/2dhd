#!/usr/bin/env python3
"""任务 #59 清虚道长战斗精灵，兼 #70 武当弟子练剑精灵（函数共用）。
原稿由 agy 照现有 NPC 精灵表画，像素格和成品基本 1:1，按格取样，不再放大重采样。
用法：python3 make_qingxu.py            # 清虚道长走路、出招、头像，并更新 wudang_enemy_sprites.json
"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "assets_build/16_wudang_enemies"))
import process_wudang_enemy_sprites as wd

pns, pbs, TEX = wd.pns, wd.pbs, wd.TEX_DIR
H, FOOT = 96, 92


def frames(raw: Path, pitch: float) -> list[list[np.ndarray]]:
    """抠品红、按 4x4 切开、按像素格取样，得到 16 张 1:1 小图。"""
    rgb = np.asarray(Image.open(raw).convert("RGB")); fg = pbs.extract_fg_mask_crimson_safe(rgb)
    out = []
    for row in pbs.segment_4x4_valley(fg):
        line = []
        for y0, y1, x0, x1 in row:
            c = pbs.clean_cell_edges_crimson_safe(rgb[y0:y1, x0:x1], fg[y0:y1, x0:x1])
            px, py = pns.find_optimal_grid_phase(rgb[y0:y1, x0:x1], c[:, :, 3] > 0, pitch)
            line.append(trim(pns.sample_phase_locked_native(c, px, py, pitch)))
        out.append(line)
    return out


def trim(a: np.ndarray) -> np.ndarray:
    ys, xs = np.where(a[:, :, 3] > 127)
    return a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def swap_top(top: np.ndarray, feet: np.ndarray, n: int) -> np.ndarray:
    """上身取 top，最下面 n 行（鞋）取 feet，按下摆中心对齐。"""
    cx = lambda a: np.where(a[-n - 6:-n, :, 3] > 0)[1].mean()
    out = top.copy(); out[-n:] = 0; dx = int(round(cx(top) - cx(feet)))
    for x in range(feet.shape[1]):
        if 0 <= x + dx < out.shape[1]: out[-n:, x + dx] = feet[-n:, x]
    return out


def sheet(fr: list[list[np.ndarray]], cell_w: int) -> tuple[np.ndarray, list[dict]]:
    S, metas = np.zeros((4 * H, 4 * cell_w, 4), np.uint8), []
    for r in range(4):
        for c in range(4):
            cell, m = pbs.place_in_cell_bandit(fr[r][c], cell_w, r in (1, 2)); m.update(row=r, col=c, row_label=wd.ROW_LABELS[r])
            S[r * H:r * H + H, c * cell_w:(c + 1) * cell_w] = cell; metas.append(m)
    return S, metas


def quantize(sheets: list[np.ndarray]) -> tuple[list[np.ndarray], np.ndarray]:
    for _ in range(2):
        pal = pbs.build_combined_palette(sheets[0], sheets[-1], max_colors=wd.PALETTE_SIZE)
        sheets = [wd.scrub_residual_magenta_gentle(pns.quantize_sheet(s, pal)) for s in sheets]
    sheets = [pns.quantize_sheet(s, pal) for s in sheets]
    for s in sheets: s[s[:, :, 3] == 0, :3] = 0
    return sheets, pal


def save(name: str, a: np.ndarray, normal=False):
    Image.fromarray(a).save(TEX / name, optimize=True); wd.write_import_file(name, normal); print("wrote", name, a.shape[1], a.shape[0])


def export(stem: str, a: np.ndarray, cell_w: int, metas: list[dict]) -> dict:
    n = pbs.generate_tangent_normal_sheet_rgba(a, cell_w=cell_w); qa = pbs.verify_sheet_invariants(stem, a, n, cell_w, metas)
    assert wd.compute_strict_magenta_count(a) == 0, stem
    assert all(m["y_max"] == FOOT for m in metas), stem
    save(stem + "_sheet.png", a); save(stem + "_normal.png", n, True)
    print("  高", qa["height_range"], "宽", qa["width_range"], "左右上余量", qa["min_margins_lrt"], "饱和度", qa["sat"]["max"])
    return qa


def main():
    w = frames(HERE / "raw/enemy_wudang_qingxu_walk_raw.jpg", 3.25)
    # 背面前两帧拂尘画到了右手：上身换成后两帧的，脚保持原来迈的那只
    w[3][0] = swap_top(w[3][2], w[3][0], 6); w[3][1] = w[3][3].copy()
    k = frames(HERE / "raw/enemy_wudang_qingxu_combat_raw.jpg", COMBAT_PITCH)
    (ws, wm), (ks, km) = sheet(w, 64), sheet(k, 128)
    (ws, ks), pal = quantize([ws, ks])
    export("enemy_wudang_qingxu_walk", ws, 64, wm); export("enemy_wudang_qingxu_combat", ks, 128, km)
    front = trim(ws[:H, 64:128])
    bust = pbs.build_diamond_portrait_256(front, pal, bust_ratio=.54); bust = wd.scrub_residual_magenta_gentle(bust); bust[bust[:, :, 3] == 0, :3] = 0
    small = wd.scrub_residual_magenta_gentle(pns.build_portrait_64(front, pal))
    assert wd.compute_strict_magenta_count(bust) == 0 and wd.compute_strict_magenta_count(small) == 0, "头像有品红残留"
    save("portrait_wudang_qingxu.png", bust); save("portrait_dlg_wudang_qingxu.png", small)
    d = json.loads(wd.MANIFEST_JSON.read_text()); key = "wudang_qingxu"
    e = dict(sprite=key, name="清虚道长", title="武当掌门", faction="wudang", usage="出师大考（#55 encounter_tables.json sprite 字段）",
             portrait_region=wd.compute_recommended_portrait_region(ws[:H, :64]), walk_height_px=trim(ws[:H, :64]).shape[0], foot_y=FOOT, pixel_size_m=.0175)
    for t in ("walk", "combat"): e[t + "_sheet"] = f"enemy_{key}_{t}_sheet.png"; e[t + "_normal"] = f"enemy_{key}_{t}_normal.png"
    e["battle_portrait"] = f"portrait_{key}.png"; e["dialogue_portrait"] = f"portrait_dlg_{key}.png"
    d["enemies"] = [x for x in d["enemies"] if x["sprite"] != key] + [e]
    wd.MANIFEST_JSON.write_text(json.dumps(d, ensure_ascii=False, indent=2))


COMBAT_PITCH = 2.68

if __name__ == "__main__": main()
