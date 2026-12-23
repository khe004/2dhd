#!/usr/bin/env python3
"""武当弟子舞剑精灵：2240x192，每格 160x96，十四列是一套连贯剑式，第 0 行朝右、第 1 行朝左（镜像）。
三张原稿（八个定式、两张过渡式）都是两排四式，按连通域切开，按像素格取样；八式用同一缩放，脚底中心对齐，换式时人不滑步。"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "59_qingxu_combat"))
import make_qingxu as mq

CW, H, FOOT = 160, 96, 92
RAW = {"k": "npc_wudang_sword_raw.jpg", "a": "npc_wudang_sword_mid_a_raw.jpg", "b": "npc_wudang_sword_mid_b_raw.jpg"}
# k 是定式，a、b 是中间的过渡式：起势 引剑 收肘 平刺 带起 上撩 回身斩 提膝 独立架剑 落步 仆步下扫 起身 收势 垂剑
ORDER = ["k0", "k1", "a1", "k2", "a2", "k3", "k6", "a4", "k4", "b5", "k5", "a6", "k7", "a7"]
N = len(ORDER)
STAND = 70                        # 起势的身高（像素），和站岗弟子一致


def poses(raw):
    rgb = np.asarray(Image.open(raw).convert("RGB")); fg = mq.pbs.extract_fg_mask_crimson_safe(rgb)
    lab, n = nd.label(nd.binary_dilation(fg, iterations=5))
    ids = 1 + np.argsort(-nd.sum(fg, lab, range(1, n + 1)))[:8]
    box = {i: nd.find_objects((lab == i).astype(int))[0] for i in ids}
    ids = sorted(ids, key=lambda i: (box[i][0].start > rgb.shape[0] * .5, box[i][1].start))
    return rgb, [(fg & (lab == i), box[i]) for i in ids]


if __name__ == "__main__":
    src = {k: poses(HERE / "raw" / v) for k, v in RAW.items()}
    ys = np.where(src["k"][1][0][0].any(1))[0]; pitch = (ys.max() - ys.min() + 1) / STAND; print("pitch %.2f" % pitch)
    S = np.zeros((2 * H, N * CW, 4), np.uint8)
    for c, k in enumerate(ORDER):
        rgb, ps = src[k[0]]; m, (sy, sx) = ps[int(k[1])]
        cell = mq.pbs.clean_cell_edges_crimson_safe(rgb[sy, sx], m[sy, sx])
        px, py = mq.pns.find_optimal_grid_phase(rgb[sy, sx], cell[:, :, 3] > 0, pitch)
        a = mq.trim(mq.pns.sample_phase_locked_native(cell, px, py, pitch))
        feet = np.where(a[-5:, :, 3] > 127)[1]; cx = round((feet.min() + feet.max()) / 2)
        x0, y0 = CW // 2 - cx, FOOT + 1 - a.shape[0]
        print(c, k, a.shape, "x", x0, x0 + a.shape[1], "y", y0); assert x0 >= 1 and x0 + a.shape[1] <= CW - 1 and y0 >= 1
        S[y0:FOOT + 1, c * CW + x0:c * CW + x0 + a.shape[1]] = a
    (S,), _ = mq.quantize([S])
    for c in range(N): S[H:, c * CW:(c + 1) * CW] = S[:H, c * CW:(c + 1) * CW][:, ::-1]
    mq.pbs.ROWS, mq.pbs.COLS = 2, N  # 法线函数默认只算 4x4 格
    nrm = mq.pbs.generate_tangent_normal_sheet_rgba(S, cell_w=CW)
    assert mq.wd.compute_strict_magenta_count(S) == 0
    mq.save("npc_wudang_sword_sheet.png", S); mq.save("npc_wudang_sword_normal.png", nrm, True)
