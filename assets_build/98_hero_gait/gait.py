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
CLIPS = {"walk_left": (60, 29, 73)}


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


def cycle(name: str, cell_w: int) -> list[np.ndarray]:
    f = load(name); start, period, tall = CLIPS[name]
    idx = [start + int(round(i * period / N)) for i in range(N)]
    ms = [key(f[i]) for i in idx]
    ys = [np.where(m.any(1))[0] for m in ms]
    ground = int(np.median([y[-1] for y in ys])) + 1; k = (ground - min(y[0] for y in ys)) / tall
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


def scabbard(fr: list[np.ndarray]) -> list[np.ndarray]:
    """视频里没画剑，把旧走路图上的剑鞘贴回腰后，跟着身体起伏。"""
    old = np.asarray(Image.open(ROOT / "assets_build/98_hero_gait/raw/old_walk_sheet.png").convert("RGBA"))[H:2 * H, 128:192]
    y, x = np.where(old[..., 3] > 0); keep = (x >= 43) & (np.abs((y - 65) - (x - 44) * 1.08) <= 3.6); y, x = y[keep], x[keep]
    top = [np.where(c[..., 3].any(1))[0][0] for c in fr]; out = []
    for c, t in zip(fr, top):
        o = c.copy(); dy = int(t - min(top)); dx = (c.shape[1] - 64) // 2 - 2
        for back in (0, 4, 8):  # 往里多接两截，手臂摆开时剑鞘不会悬空
            for yy, xx in zip(y, x):
                q = (yy + dy - back, xx + dx - back)
                if o[q][3] == 0 and (back == 0 or xx < 52): o[q] = old[yy, xx]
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


if __name__ == "__main__":
    name = sys.argv[1]
    if len(sys.argv) < 3: loop(load(name)); sys.exit()
    fr = scabbard([snap(c, palette()) for c in cycle(name, 64)])
    print([(int(np.where(c[..., 3].any(1))[0][0]), int(np.where(c[..., 3].any(1))[0][-1])) for c in fr])
    im = Image.fromarray(np.hstack(fr)); bg = Image.new("RGBA", im.size, (110, 130, 120, 255)); bg.alpha_composite(im)
    bg.crop((0, 0, 384, 96)).resize((1536, 384), 0).save(sys.argv[2] + "_a.png"); bg.crop((384, 0, 768, 96)).resize((1536, 384), 0).save(sys.argv[2] + "_b.png")
