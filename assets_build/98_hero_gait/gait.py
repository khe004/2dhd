#!/usr/bin/env python3
"""把绿底走跑视频切成一轮循环，缩到我们的像素大小。视频由 Kai 用 Google Flow 生成，首帧在 raw/，提示词见 PROMPTS.md。"""
import subprocess, sys, tempfile
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
TEX = ROOT / "demos/godot-cuihu/assets/textures"
H, FOOT, N = 96, 92, 12
# 动作: (起始帧, 一轮多少帧, 人最高时缩到多少像素)
CLIPS = {"walk_left": (60, 29, 73), "walk_front": (41, 36, 74), "walk_back": (57, 30, 74),
         "run_left": (73, 22, 73), "run_front": (55, 20, 74), "run_back": (71, 19, 74)}


def load(name: str) -> np.ndarray:
    with tempfile.TemporaryDirectory() as d:
        subprocess.run(["ffmpeg", "-v", "error", "-i", str(HERE / f"clips/{name}.mp4"), f"{d}/%03d.png"], check=True)
        return np.stack([np.asarray(Image.open(p).convert("RGB")) for p in sorted(Path(d).glob("*.png"))])


def key(rgb: np.ndarray) -> np.ndarray:
    """去绿底：纯绿和绿边都去掉，留下最大的一块。"""
    a = rgb.astype(int); m = a[..., 1] - np.maximum(a[..., 0], a[..., 2]) < 40
    lab, n = ndimage.label(m)
    return lab == 1 + np.argmax(np.bincount(lab.ravel())[1:])


def loop(f: np.ndarray) -> None:
    """列出首尾最接近的几段，挑循环用。"""
    s = f[:, ::4, 380:900:4].astype(int)
    r = sorted((np.abs(s[i] - s[i + d]).mean(), i, d) for d in range(12, 46) for i in range(len(f) - d))
    print([(round(float(e), 2), i, d) for e, i, d in r[:20]])


def cycle(name: str, cell_w: int, idx: list[int] | None = None) -> list[np.ndarray]:
    f = load(name); start, period, tall = CLIPS[name]
    idx = idx or [start + int(round(i * period / N)) for i in range(N)]
    ms = [key(f[i]) for i in idx]
    ys = [np.where(m.any(1))[0] for m in ms]
    # 走路总有一只脚着地；跑步会腾空，按整轮最低点当地面
    ground = int(np.max([y[-1] for y in ys]) if name.startswith("run") else np.median([y[-1] for y in ys])) + 1; k = (ground - min(y[0] for y in ys)) / tall
    # 横向按头部中心取平均，整轮用同一个位置，免得逐帧抖
    cx = np.mean([np.where(m[y[0]:y[0] + int(26 * k)])[1].mean() for m, y in zip(ms, ys)])
    out = []
    for i, m in zip(idx, ms):
        c = np.zeros((H, cell_w, 4), np.uint8)
        for y in range(FOOT + 1):
            for x in range(cell_w):
                y0, x0 = ground - (FOOT + 1 - y) * k, cx + (x - cell_w / 2) * k
                s = np.s_[max(0, round(y0)):max(0, round(y0 + k)), round(x0):round(x0 + k)]
                p = f[i][s][m[s]]
                if len(p) * 2 >= k * k: c[y, x] = [*np.median(p, axis=0).astype(np.uint8), 255]
        out.append(c)
    return out


# 旧走路图里剑鞘的位置: 朝向 -> (第几行, 第几列, 鞘口, 鞘尾)
OLD_SWORD = {"left": (1, 2, (44, 65), (57, 79)), "front": (0, 1, (41, 67), (53, 81)), "back": (3, 0, (29, 64), (12, 80))}


def scabbard(fr: list[np.ndarray], side: str) -> list[np.ndarray]:
    """视频里没画剑，把旧走路图上的剑鞘贴回腰后，跟着身体起伏。"""
    row, col, a, b = OLD_SWORD[side]
    old = np.asarray(Image.open(HERE / "raw/old_walk_sheet.png").convert("RGBA"))[row * H:row * H + H, col * 64:col * 64 + 64]
    y, x = np.where(old[..., 3] > 0); d = np.array(b, float) - a; n = np.hypot(*d); t = ((x - a[0]) * d[0] + (y - a[1]) * d[1]) / n
    off = np.abs((x - a[0]) * d[1] - (y - a[1]) * d[0]) / n; keep = (t >= -.5) & (t <= n + 2) & (off <= 2.4); y, x = y[keep], x[keep]
    top = [np.where(c[..., 3].any(1))[0][0] for c in fr]; w = fr[0].shape[1]; out = []
    for c, tp in zip(fr, top):
        o = c.copy(); dy = int(tp - min(top)); dx = (w - 64) // 2 - (2 if side == "left" else 0)
        for back in ((0, 4, 8) if side == "left" else (0,)):  # 侧面往里多接两截，手臂摆开时剑鞘不会悬空
            for yy, xx in zip(y, x):
                q = (yy + dy - back, xx + dx - back); under = o[q]
                hand = under[3] and int(under[0]) > 170  # 手和袖子压在剑鞘上面
                if (under[3] == 0 or side != "left" and not hand) and (back == 0 or xx < 52): o[q] = old[yy, xx]
        out.append(o)
    return out


def palette() -> np.ndarray:
    a = np.asarray(Image.open(TEX / "swordsman_combat_sheet.png").convert("RGBA")); b = a[a[..., 3] > 0][:, :3]
    return np.unique(b, axis=0)


def snap(c: np.ndarray, pal: np.ndarray) -> np.ndarray:
    m = c[..., 3] > 0; v = c[m][:, :3].astype(int); p = pal.astype(int); d = v[:, None] - p[None]; r = (v[:, None, 0] + p[None, :, 0]) / 2
    e = (2 + r / 256) * d[..., 0] ** 2 + 4 * d[..., 1] ** 2 + (2 + (255 - r) / 256) * d[..., 2] ** 2
    o = c.copy(); o[m, :3] = pal[e.argmin(1)]
    return o


STAND = {"front": "walk_front", "left": "run_left", "back": "walk_back"}


def sheet(kind: str, cell_w: int) -> np.ndarray:
    """四行：正面、朝左、朝右（镜像）、背面；每行 12 帧。走路表最前面多一列站姿，取视频开头站着的那一帧。"""
    pal = palette(); rows = {}
    for side in ("front", "left", "back"):
        fr = cycle(f"{kind}_{side}", cell_w)
        if kind == "walk": fr = cycle(STAND[side], cell_w, [0]) + fr
        rows[side] = scabbard([snap(c, pal) for c in fr], side)
    rows["right"] = [c[:, ::-1].copy() for c in rows["left"]]
    return np.vstack([np.hstack(rows[k]) for k in ("front", "left", "right", "back")])


def main():
    sys.path.insert(0, str(ROOT / "assets_build/11_heifeng_bandits")); import process_bandit_sprites as pbs
    for kind, stem, w in (("walk", "swordsman", 64), ("run", "swordsman_run", 96)):
        a = sheet(kind, w); a[a[..., 3] == 0] = 0; n = a.shape[1] // w; pbs.COLS = n
        edge = [c for c in range(n * 4) if (lambda q: q[:, 0, 3].any() or q[:, -1, 3].any())(a[c // n * H:c // n * H + H, c % n * w:c % n * w + w])]
        Image.fromarray(a).save(TEX / f"{stem}_sheet.png", optimize=True)
        Image.fromarray(pbs.generate_tangent_normal_sheet_rgba(a, w)).save(TEX / f"{stem}_normal.png", optimize=True)
        print(stem, a.shape, "碰到格子边的帧", edge)


if __name__ == "__main__":
    if len(sys.argv) > 1: loop(load(sys.argv[1]))
    else: main()
