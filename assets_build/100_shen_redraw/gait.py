#!/usr/bin/env python3
"""师姐的走和跑（任务 #100）：粉底视频切成一轮 12 帧，缩到像素大小。视频由 Kai 用 Google Flow 生成，提示词见 PROMPTS.md。
用法：python3 gait.py [预览图路径]。先跑 make_sprites.py，色板取自说话和出剑两张表。"""
import importlib.util, sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
_spec = importlib.util.spec_from_file_location("gait98", ROOT / "assets_build/98_hero_gait/gait.py")
g98 = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(g98); g98.HERE = HERE
_m = importlib.util.spec_from_file_location("shen100", HERE / "make_sprites.py"); shen = importlib.util.module_from_spec(_m); _m.loader.exec_module(shen)
H, FOOT, N, TEX = g98.H, g98.FOOT, g98.N, g98.TEX
# 动作: (起始帧, 一轮多少帧)
CLIPS = {"walk_left": (58, 32), "walk_front": (30, 36), "walk_back": (63, 27), "run_left": (30, 27), "run_front": (40, 17), "run_back": (41, 18)}


def key(rgb: np.ndarray) -> np.ndarray:
    """去粉底：粉边也去掉，留下最大的一块，发带断开的小块也留。"""
    a = rgb.astype(int); m = np.minimum(a[..., 0], a[..., 2]) - a[..., 1] < 50
    lab, _ = ndimage.label(m); n = np.bincount(lab.ravel()); n[0] = 0
    return (n > 150)[lab]


def cycle(name: str, w: int, idx: list[int] | None = None) -> list[np.ndarray]:
    f = g98.load(name); start, period = CLIPS[name]
    idx = idx or [start + int(round(i * period / N)) for i in range(N)]
    ms = [key(f[i]) for i in idx]; ys = [np.where(m.any(1))[0] for m in ms]
    y0 = np.where(key(f[0]).any(1))[0]; k = (y0[-1] - y0[0] + 1) / shen.STAND_H  # 六条视频首帧都是同样大小的站姿，按它定比例
    ground = int(np.max([y[-1] for y in ys]) if name.startswith("run") else np.median([y[-1] for y in ys])) + 1
    cx = np.mean([np.where(m[y[0]:y[0] + int(26 * k)])[1].mean() for m, y in zip(ms, ys)])
    out = []
    for i, m in zip(idx, ms):
        c = np.zeros((H, w, 4), np.uint8)
        for y in range(FOOT + 1):
            for x in range(w):
                t, l = ground - (FOOT + 1 - y) * k, cx + (x - w / 2) * k
                s = np.s_[max(0, round(t)):max(0, round(t + k)), round(l):round(l + k)]; p = f[i][s][m[s]]
                if len(p) * 2 >= k * k: c[y, x] = [*np.median(p, axis=0).astype(np.uint8), 255]
        out.append(c)
    return out


def palette() -> np.ndarray:
    p = [np.asarray(Image.open(TEX / f"{n}_sheet.png").convert("RGBA")) for n in ("npc_wudang_shen", "enemy_wudang_shen_combat")]
    return np.unique(np.vstack([a[a[..., 3] > 0][:, :3] for a in p]), axis=0)


def snapped(name: str, w: int, pal: np.ndarray, idx: list[int] | None = None) -> list[np.ndarray]:
    return [g98.snap(c, pal) for c in cycle(name, w, idx)]


def stack(rows: dict) -> np.ndarray:
    """四行：正面、朝左、朝右（镜像）、背面。"""
    rows["right"] = [c[:, ::-1].copy() for c in rows["left"]]
    a = np.vstack([np.hstack(rows[k]) for k in ("front", "left", "right", "back")]); a[a[..., 3] == 0] = 0
    return a


def foot(c: np.ndarray) -> np.ndarray:
    """四帧表要求每帧脚底都落在 foot_y。"""
    return np.roll(c, FOOT - np.where(c[..., 3].any(1))[0][-1], 0)


def main() -> None:
    pal = palette(); sides = ("front", "left", "back")
    walk = {s: snapped(f"walk_{s}", 64, pal) for s in sides}
    # 老的四帧表还给战斗里站着用：站姿、迈步、并步、换脚
    four = {s: [foot(c) for c in snapped(f"walk_{s}", 64, pal, [0]) + walk[s][0:7:3]] for s in sides}
    out = {"enemy_wudang_shen_walk": (stack(four), 64), "enemy_wudang_shen_gait": (stack(walk), 64),
           "enemy_wudang_shen_run": (stack({s: snapped(f"run_{s}", 96, pal) for s in sides}), 96)}
    for stem, (a, w) in out.items():
        n = shen.pbs.COLS = a.shape[1] // w; cells = a.reshape(4, H, n, w, 4)
        assert not cells[:, :, :, [0, -1], 3].any(), stem + " 碰到格子边"
        Image.fromarray(a).save(TEX / f"{stem}_sheet.png", optimize=True)
        Image.fromarray(shen.pbs.generate_tangent_normal_sheet_rgba(a, w)).save(TEX / f"{stem}_normal.png", optimize=True)
        print(stem, a.shape)
    if len(sys.argv) > 1:
        v = np.vstack([np.pad(a, ((0, 0), (0, 1152 - a.shape[1]), (0, 0))) for a, _ in out.values()])
        b = Image.new("RGBA", v.shape[1::-1], (110, 130, 120, 255)); b.alpha_composite(Image.fromarray(v)); b.convert("RGB").save(sys.argv[1])


if __name__ == "__main__": main()
