#!/usr/bin/env python3
"""沈青鸢半身立绘：Kai 给的米白底原图抠底、对齐眼线、下缘渐隐，出 768×1024 透明图。
用法：python3 make_busts.py [预览图路径]     加表情：把 bust_*.jpg 放进 raw/，在 SHOTS 里加一行。"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[1] / "demos/godot-cuihu/assets/textures/portraits"
W, H = 768, 1024
EYE_Y = 287  # 和其他立绘的眼线对齐
EYE_RAW = 318  # 原图里眼睛的高度，五张一样
FACE = (370, 290, 480, 430)  # 脸，里面的白是牙齿和眼白，不能抠
SHOTS = {"": "默认，微笑", "_laugh": "开怀大笑", "_stern": "板着脸嘴硬", "_fierce": "凌厉认真", "_casual": "扮小贩"}


def matte(rgb: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """底色米白、衣服也是白的。先认从上、左、右画边连进来的底色；发丝、袖子围住的小块，
    平均颜色和底色几乎一样才算底色（白衣服普遍偏灰，差得出来）；最后往发丝边的浅色里收几个像素。"""
    h = rgb.shape[0]
    bg = np.median(np.concatenate([rgb[:12].reshape(-1, 3), rgb[: h // 2, :12].reshape(-1, 3), rgb[: h // 2, -12:].reshape(-1, 3)]), 0)
    dist = np.abs(rgb - bg).max(-1)
    lab, _ = ndi.label(dist < 9)
    paper = np.isin(lab, list(set(np.unique(np.concatenate([lab[0], lab[:, 0], lab[:, -1]]))) - {0}))
    lab, n = ndi.label(rgb.min(-1) > 205)
    ids = np.arange(1, n + 1)
    area = ndi.sum(np.ones(dist.shape), lab, ids)
    diff = np.stack([ndi.mean(rgb[..., c], lab, ids) for c in range(3)], 1) - bg
    mid = np.array(ndi.center_of_mass(np.ones(dist.shape), lab, ids))
    face = (mid[:, 1] > FACE[0]) & (mid[:, 1] < FACE[2]) & (mid[:, 0] > FACE[1]) & (mid[:, 0] < FACE[3])
    paper |= np.isin(lab, ids[(area >= 40) & (diff.min(1) > -4.5) & (diff.max(1) < 8) & ~face])
    paper = ndi.binary_dilation(paper, iterations=14, mask=dist < 24) | paper
    edge = ndi.binary_dilation(paper, iterations=3) & ~paper
    alpha = np.where(paper, 0.0, np.where(edge, np.clip((bg - rgb).max(-1) / 120, 0, 1), 1.0))
    a = np.maximum(alpha, 0.05)[..., None]
    return np.clip((rgb - bg * (1 - a)) / a, 0, 255), alpha


def build(name: str) -> Image.Image:
    rgb = np.asarray(Image.open(HERE / f"raw/{name}.jpg").convert("RGB")).astype(float)
    c, alpha = matte(rgb)
    k = W / rgb.shape[1]
    pre = Image.fromarray(np.dstack([c * alpha[..., None], alpha * 255]).round().astype("uint8")).resize((W, round(rgb.shape[0] * k)), Image.LANCZOS)
    canvas = Image.new("RGBA", (W, H)); canvas.paste(pre, (0, EYE_Y - round(EYE_RAW * k)))
    out = np.asarray(canvas).astype(float)
    a = out[..., 3:] / 255
    out[..., :3] = np.where(a > 0, np.clip(out[..., :3] / np.maximum(a, 1e-3), 0, 255), 0)
    y = np.arange(H)[:, None] / H
    out[..., 3] *= np.clip((0.985 - y) / 0.19, 0, 1) ** 0.8
    out[out[..., 3] < 1] = 0
    return Image.fromarray(out.round().astype("uint8"))


if __name__ == "__main__":
    shots = []
    for suffix in SHOTS:
        name = "bust_npc_wudang_shen" + suffix
        im = build(name)
        im.save(OUT / f"{name}.png", optimize=True); shots.append(im)
        print(name, (OUT / f"{name}.png").stat().st_size // 1024, "KB", "最底两行透明度", np.asarray(im)[-2:, :, 3].max())
    if len(sys.argv) > 1:
        board = Image.new("RGB", (W * 2 * len(shots), H))
        for i, im in enumerate(shots):
            for j, bg in enumerate(("#14181C", "#EFE5CF")):
                b = Image.new("RGB", (W, H), bg); b.paste(im, (0, 0), im); board.paste(b, ((i * 2 + j) * W, 0))
        board.save(sys.argv[1])
