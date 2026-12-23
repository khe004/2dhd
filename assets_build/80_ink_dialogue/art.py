"""对话框的三张水墨底（任务 #80）。用法：python3 art.py
band  画面底部的淡墨带；blot  立绘胸口后面的墨团；edge  立绘下沿的枯笔噪声（三个通道三种粗细，给 ui_bust.gdshader 用）"""
from pathlib import Path
import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "demos/godot-cuihu/assets/ui/ink"


def fbm(w, h, sx, sy, seed, octaves=5):
    rng = np.random.default_rng(seed)
    out, amp, tot = np.zeros((h, w)), 1.0, 0.0
    for _ in range(octaves):
        a = rng.random((max(2, int(h / sy) + 2), max(2, int(w / sx) + 2)))
        out += amp * np.asarray(Image.fromarray((a * 255).astype("uint8")).resize((w, h), Image.BICUBIC)) / 255.0
        tot += amp
        amp *= 0.55
        sx, sy = max(1.5, sx / 2.1), max(1.5, sy / 2.1)
    return out / tot


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def band():
    w, h = 1920, 400
    y, x = np.arange(h)[:, None] / h, np.arange(w)[None] / w
    n, f = fbm(w, h, 420, 150, 3), fbm(w, h, 90, 14, 5)
    edge = 0.27 + 0.60 * (n - 0.5) + 0.05 * (f - 0.5)
    a = ss(edge - 0.24, edge + 0.27, y * np.ones((1, w)))
    side = 0.62 + 0.38 * ss(0, 0.10, x) * ss(1, 0.86, x)
    al = a * side * (0.86 + 0.24 * (n - 0.5)) * ss(0, 0.10, y)
    g = fbm(w, h, 260, 120, 9)
    rgb = np.dstack([c + 16 * ss(0.45, 0.75, g) for c in (14, 19, 21)])
    for base, amp, seed, s, t in ((0.70, 0.75, 21, 330, 0.07), (0.86, 0.62, 33, 260, 0.11)):  # 右侧淡墨远山
        d = y - (base - amp * (fbm(w, 2, s, 2, seed, 4)[0] - 0.35))[None]
        m = ss(-0.015, 0.07, d) * np.exp(-np.clip(d, 0, 1) * 6) * ss(0.60, 0.76, x) * ss(1.0, 0.9, x)
        m = (m * (0.65 + 0.7 * fbm(w, h, 60, 60, seed + 1)) * t * 3)[..., None]
        rgb = rgb * (1 - m) + np.array([150, 166, 166]) * m
    save("speech_band", np.dstack([rgb, np.clip(al, 0, 1) * 255]))


def blot():
    w, h = 760, 330
    yy, xx = np.mgrid[0:h, 0:w]
    r = np.hypot((xx - w / 2) / (w * 0.40), (yy - h * 0.55) / (h * 0.36))
    b = ss(1.12, 0.62, r + 0.55 * (fbm(w, h, 150, 60, 12) - 0.5) + 0.25 * (fbm(w, h, 60, 7, 13) - 0.5))
    save("speech_blot", np.dstack([np.full((h, w), c) for c in (12, 16, 17)] + [b * 235]))


def edge():
    w, h = 384, 512
    save("speech_edge", np.dstack([fbm(w, h, 55, 80, 41), fbm(w, h, 8, 30, 42, 3), fbm(w, h, 55, 20, 43)]) * 255)


def save(name, arr):
    Image.fromarray(np.clip(arr, 0, 255).astype("uint8")).save(OUT / f"{name}.png", optimize=True)


band()
blot()
edge()
