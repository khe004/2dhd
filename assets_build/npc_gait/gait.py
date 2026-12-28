#!/usr/bin/env python3
"""路人行走：一条十人同步的绿底视频切成一轮 12 帧，每人缩回原来的像素格，颜色锁在自己原来的色板里。
用法：gait.py <walk_left|run_left> <视频拆帧目录> <输出动图>。帧文件名 001.png 起。"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from start_frames import PEOPLE, TEX, SCALE as K, FEET

N, W, H, FOOT = 12, 64, 96, 92
CLIPS = {"walk_left": (50, 28), "run_left": (39, 20)}  # 起始帧，一轮几帧；老翁跑起来没了拐杖，不用跑的


def key(a: np.ndarray) -> np.ndarray:
    m = a[..., 1] - np.maximum(a[..., 0], a[..., 2]) < 45
    lab, _ = ndimage.label(m); n = np.bincount(lab.ravel()); n[0] = 0
    return (n > 150)[lab]


def palette(name: str) -> np.ndarray:
    a = np.asarray(Image.open(TEX / f"npc_{'wudang_song' if name == 'song' else name}_sheet.png").convert("RGBA"))
    return np.unique(a[a[..., 3] > 127][:, :3], axis=0).astype(int)


def cells(folder: Path, clip: str) -> dict[str, list[np.ndarray]]:
    start, period = CLIPS[clip]
    fr = [np.asarray(Image.open(folder / f"{start + round(i * period / N):03d}.png").convert("RGB")).astype(int) for i in range(N)]
    out = {}
    for p, name in enumerate(PEOPLE):
        x0, y0 = p % 5 * 256, p // 5 * 360
        part = [f[y0:y0 + 360, x0:x0 + 256] for f in fr]; ms = [key(a) for a in part]
        ground = int((np.max if clip[0] == "r" else np.median)([np.where(m.any(1))[0][-1] for m in ms])) + 1
        pal = palette(name); got = []
        for a, m in zip(part, ms):
            c = np.zeros((H, W, 4), np.uint8)
            for y in range(H):
                t = ground - (FOOT + 1 - y) * K
                if t < 0 or t >= 360: continue
                for x in range(W):
                    s = np.s_[t:t + K, x * K:x * K + K]; q = a[s][m[s]]
                    if len(q) * 2 >= K * K:
                        v = np.median(q, axis=0); c[y, x] = [*pal[((pal - v) ** 2).sum(1).argmin()], 255]
            got.append(c)
        out[name] = got
    return out


if __name__ == "__main__":
    clip = sys.argv[1]; g = cells(Path(sys.argv[2]), clip); fr = []
    Z = 3
    for i in range(N):
        im = Image.new("RGBA", (5 * W * Z, 2 * H * Z), (104, 120, 108, 255))
        for p, n in enumerate(PEOPLE):
            if clip[0] == "r" and n == "ly_elder_man": continue
            c = Image.fromarray(g[n][i]).resize((W * Z, H * Z), 0); im.alpha_composite(c, (p % 5 * W * Z, p // 5 * H * Z))
        fr.append(im.convert("RGB"))
    fr[0].save(sys.argv[3], save_all=True, append_images=fr[1:], duration=90 if clip[0] == "w" else 60, loop=0)
