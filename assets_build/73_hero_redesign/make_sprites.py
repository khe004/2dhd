#!/usr/bin/env python3
"""主角像素精灵：走路、跑、出招、运功、坐姿，加空手的拳、掌、虎爪、铁掌和两张太极拳，共十一张表。用法：python3 make_sprites.py [预览图路径]
原稿由 agy 照 Kai 的立绘画（见 PROMPTS.md）。格子、帧数、文件名和旧主角一样；各张按脸宽对齐大小，共用一套颜色。"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "assets_build/59_qingxu_combat"))
import make_qingxu as mq

wd, pns, pbs, TEX = mq.wd, mq.pns, mq.pbs, mq.TEX
H, FOOT, STAND_H = 96, 92, 74
SCARF = np.array([(78, 104, 102), (108, 138, 134), (142, 168, 162)], np.uint8)  # 围巾的青绿，自动取色会并进灰色里
# 动作: (文件名, 格宽, 行数, 正面是第几行)
SHEETS = {"walk": ("swordsman", 64, 4, 0), "run": ("swordsman_run", 80, 4, 0), "combat": ("swordsman_combat", 128, 4, 0),
          "channel": ("swordsman_channel", 80, 4, 0), "sit": ("swordsman_sit", 64, 3, 2),
          "fist": ("swordsman_fist", 128, 4, 0), "palm": ("swordsman_palm", 128, 4, 0),
          "claw": ("swordsman_claw", 128, 4, 0), "iron": ("swordsman_iron", 128, 4, 0), "taiji_a": ("swordsman_taiji_a", 128, 4, 0), "taiji_b": ("swordsman_taiji_b", 128, 4, 0)}


def frames(name: str, rows: int, raw: Path | None = None) -> list[list[np.ndarray]]:
    """抠品红后按连通块找人，再按行列排好。"""
    rgb = np.asarray(Image.open(raw or HERE / f"raw/{name}_raw.jpg").convert("RGB")); fg = pbs.extract_fg_mask_crimson_safe(rgb)
    lab, n = ndimage.label(ndimage.binary_dilation(fg, iterations=4))
    size = np.bincount(lab[fg], minlength=n + 1); ids = [i for i in np.argsort(-size)[:rows * 4]]
    assert size[ids[-1]] > size[ids[0]] * .4, f"{name} 没有切出 {rows * 4} 个人"
    box = ndimage.find_objects(lab); ids.sort(key=lambda i: box[i - 1][0].stop)
    out = []
    for r in range(rows):
        line = sorted(ids[r * 4:r * 4 + 4], key=lambda i: box[i - 1][1].start)
        out.append([mq.trim(pbs.clean_cell_edges_crimson_safe(rgb[box[i - 1]], (fg & (lab == i))[box[i - 1]])) for i in line])
    return out


def face_w(row: list[np.ndarray]) -> float:
    """正面脸的宽度，原稿像素。"""
    ws = []
    for f in row:
        r, g, b = (f[:, :, i].astype(int) for i in range(3))
        m = (f[:, :, 3] > 0) & (r > 200) & (g > 140) & (b > 100) & (r - b > 25); m[f.shape[0] // 2:] = False
        lab, _ = ndimage.label(m); xs = np.where(lab == 1 + np.argmax(np.bincount(lab.ravel())[1:]))[1]
        ws.append(xs.max() - xs.min() + 1)
    return float(np.median(ws))


def tint_scarf(a: np.ndarray) -> np.ndarray:
    """围巾缩小后偏灰：绿里带青的像素按明暗换成围巾三色（马甲是绿里带黄，剑刃偏蓝，都不会碰到）。"""
    r, g, b = (a[:, :, i].astype(int) for i in range(3)); lum = (r + g + b) / 3
    m = (a[:, :, 3] > 0) & (b >= r + 2) & (g >= b - 2) & (g >= r + 5) & (lum > 58)
    a[m, :3] = SCARF[np.digitize(lum[m], (96, 142))]
    return a


def place(fr: list[list[np.ndarray]], cell_w: int, side: tuple[int, int]) -> tuple[np.ndarray, list[dict]]:
    s, metas = np.zeros((4 * H, 4 * cell_w, 4), np.uint8), []
    for r in range(4):
        for c in range(4):
            cell, m = pbs.place_in_cell_bandit(fr[r][c], cell_w, r in side); m.update(row=r, col=c, row_label=wd.ROW_LABELS[r])
            s[r * H:r * H + H, c * cell_w:(c + 1) * cell_w] = cell; metas.append(m)
    return s, metas


def main():
    fr = {k: frames(k, v[2]) for k, v in SHEETS.items() if (HERE / f"raw/{k}_raw.jpg").exists()}
    k0 = STAND_H / fr["walk"][0][0].shape[0]; w0 = face_w(fr["walk"][0]) * k0
    sheets, metas = {}, {}
    for k, f in fr.items():
        s = k0 if k == "walk" else w0 / face_w(f[SHEETS[k][3]])
        small = [[pns.downsample_area_crisp(x, s) for x in row] for row in f]
        side = (0, 1) if k == "sit" else (1, 2)  # 哪几行是侧面，居中算法不同
        if len(small) == 3: small.append([x.copy() for x in small[2]])  # 质检只认四行，坐姿补一行，存盘时去掉
        sheets[k], metas[k] = place([[tint_scarf(x) for x in row] for row in small], SHEETS[k][1], side)
        print(k, "缩放 %.3f" % s, "高", [m["h"] for m in metas[k]][::4])
    # 走路和出招合起来定颜色，其余吸附过去
    wd.PALETTE_SIZE = 43  # 加上围巾三色，合计不超过 48
    first = [k for k in ("walk", "combat") if k in sheets]
    done, pal = mq.quantize([sheets[k] for k in first] if len(first) > 1 else [sheets["walk"], sheets["channel"]])
    pal = np.vstack([pal, SCARF])
    for k in sheets:
        a = pns.quantize_sheet(wd.scrub_residual_magenta_gentle(pns.quantize_sheet(sheets[k], pal)), pal)
        a[a[:, :, 3] == 0, :3] = 0; sheets[k] = a
    for k, a in sheets.items():
        if k in ("walk", "run"): continue  # 走和跑改由 98_hero_gait/gait.py 出（12 帧），这里只借它们定大小和颜色
        stem, w, rows, _ = SHEETS[k]
        n = pbs.generate_tangent_normal_sheet_rgba(a, cell_w=w); qa = pbs.verify_sheet_invariants(stem, a, n, w, metas[k])
        assert wd.compute_strict_magenta_count(a) == 0 and all(m["y_max"] == FOOT for m in metas[k]), k
        Image.fromarray(a[:rows * H]).save(TEX / f"{stem}_sheet.png", optimize=True)
        Image.fromarray(n[:rows * H]).save(TEX / f"{stem}_normal.png", optimize=True)
        print(k, "余量", qa["min_margins_lrt"], "饱和度", qa["sat"]["max"], "颜色", len(np.unique(a[a[:, :, 3] > 0, :3], axis=0)))
    if len(sys.argv) > 1:
        z = 3; b = Image.new("RGB", (1536 * z, 384 * z * 4), (116, 128, 112))
        for k, (x, y) in {"walk": (0, 0), "run": (256, 0), "combat": (0, 384), "channel": (0, 768), "sit": (320, 768), "fist": (512, 384), "palm": (512, 768), "claw": (1024, 0), "iron": (1024, 384), "taiji_a": (1024, 768), "taiji_b": (512, 1152)}.items():
            if k in sheets:
                im = Image.fromarray(sheets[k][:SHEETS[k][2] * H]); im = im.resize((im.width * z, im.height * z), 0); b.paste(im, (x * z, y * z), im)
        b.save(sys.argv[1])


if __name__ == "__main__": main()
