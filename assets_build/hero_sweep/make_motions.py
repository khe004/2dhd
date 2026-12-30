#!/usr/bin/env python3
"""主角的“扫”和“运剑”两张六帧表，切法同直刺（assets_build/hero_thrust/make_thrust.py），这里只写各自要修的地方。
用法：python3 make_motions.py [预览图目录]。原稿由 agy 画，raw/<朝向>_rough.png 是缩到游戏像素的草稿。"""
import sys
from pathlib import Path
import numpy as np
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "hero_thrust"))
import make_thrust as mt

NAT = [0, 1, 2, 3, 4, 5]
MOTIONS = {"sweep": ("hero_sweep", {"side": NAT, "front": NAT, "back": NAT}),
           "form": ("hero_channel_sword", {"side": [0, 3, 1, 2, 4, 5], "front": [0, 3, 4, 1, 5, 2], "back": [0, 3, 4, 1, 5, 2]})}
SHIFT = {"form": {"side": {0: 9, 1: 3}}}  # 并着脚站时按后脚跟对齐会偏后，往前挪几格
G = np.array(mt.GREEN)


def line(a: np.ndarray, x: float, y: float, deg: float, length: int):
    """画一把两格宽的剑，上亮下暗，剑尖一格。"""
    dx, dy = np.cos(np.radians(deg)), -np.sin(np.radians(deg))
    for k in range(length):
        u, v = int(round(x + k * dx)), int(round(y + k * dy))
        a[v, u] = mt.STEEL[0]
        if k < length - 2: a[v + 1, u] = mt.STEEL[1 if k % 7 else 2]


def fix(name: str, view: str, a: np.ndarray) -> np.ndarray:
    a = a.copy()
    if name == "sweep" and view == "front":  # 打中那帧剑朝右上，压到朝右下，扫过膝前
        part = a[186:201, 84:119]; part[(part.min(2) > 95) | ((part[..., 2] > part[..., 0] + 8) & (part[..., 0] > 60))] = G
        line(a, 83, 200, -24, 34)
    if name == "form" and view == "front":  # 捧剑那帧剑挡住脸：换上第 6 个姿势的头，手和剑挪到头旁边
        hand = a[65:72, 62:69].copy(); src = a.copy()
        a[30:64, 50:88] = src[148:182, 288:326]
        a[64:72, 60:69] = src[182:190, 298:307]
        a[72:77, 65:67] = (62, 40, 36)
        a[63:70, 52:59] = hand
        for y in range(34, 63): a[y, 55] = mt.STEEL[0]; a[y, 56] = mt.STEEL[1] if y > 35 else G
    # 腰带上染到的紫：和袖子不连着的小块，换回皮带色
    r, g, b = (a[..., i].astype(int) for i in range(3))
    dyed = ((b > g + 40) & (r > g + 25)) | ((b > r + 80) & (g > r + 30))
    lab, n = ndimage.label(dyed, np.ones((3, 3)))
    for i in range(1, n + 1):
        m = lab == i
        if m.sum() < 24: a[m] = np.where((a[m].astype(int).sum(1) > 255)[:, None], (84, 52, 44), (52, 32, 30))
    return a


def main():
    for name, (folder, order) in MOTIONS.items():
        mt.HERE, mt.ORDER, mt.SPECKS, mt.BELT, mt.SHIFT = ROOT / folder, order, {}, {}, SHIFT.get(name, {})
        mt.aim = lambda view, a, name=name: fix(name, view, a)
        mt.build(name, f"{sys.argv[1]}/{name}.png" if len(sys.argv) > 1 else "")


if __name__ == "__main__": main()
