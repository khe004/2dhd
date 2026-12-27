"""四页菜单的正式图：把 agy 的白底原稿抠底、切格子、改成规定尺寸（任务 #82）。用法：python3 menu_art.py
原稿在 raw/，由画图线程用 agy 生成；人体图另见 figures.py"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

HERE = Path(__file__).resolve().parent
RAW = HERE / "raw"
ASSETS = HERE.parents[1] / "demos/godot-cuihu/assets"
UI = ASSETS / "ui"


def load(name):
    return np.asarray(Image.open(RAW / name).convert("RGB")).astype(float)


def save(rgb, alpha, size, path):
    """先乘透明度再缩小，边缘不带白边"""
    pre = np.dstack([rgb * alpha[..., None], alpha * 255]).clip(0, 255)
    out = np.asarray(Image.fromarray(pre.round().astype("uint8")).resize(size, Image.LANCZOS)).astype(float)
    a = np.maximum(out[..., 3:] / 255, 1e-3)
    out[..., :3] = np.clip(out[..., :3] / a, 0, 255)
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(out.round().astype("uint8")).save(path, optimize=True)


def cutout(rgb, paper=244, hole=60):
    """彩色画：挨着画边的白和够大的白洞是纸，只有贴着纸的一两个像素半透明"""
    low = rgb.min(-1)
    lab, n = ndi.label(low > paper)
    edge = set(np.unique(np.concatenate([lab[0], lab[:, 0], lab[:, -1], lab[-1]]))) - {0}
    area = ndi.sum(np.ones_like(low), lab, range(1, n + 1))
    mid = ndi.median(low, lab, range(1, n + 1))
    bg = np.isin(lab, list(edge) + [i + 1 for i in range(n) if area[i] >= hole and mid[i] >= 251])
    near = ndi.binary_dilation(bg, iterations=3)
    alpha = np.where(bg, 0, np.where(near, np.clip((255 - low) / 130, 0, 1), 1.0))
    a = np.maximum(alpha, 0.05)[..., None]
    return np.clip((rgb - 255 * (1 - a)) / a, 0, 255), alpha


def ink(rgb):
    """纯墨画：越黑越不透明"""
    return np.clip((250 - rgb.mean(-1)) / 235, 0, 1)


def cells(sheet, cols, rows, names, size, folder, colored):
    rgb = load(sheet)
    h, w = rgb.shape[:2]
    for i, name in enumerate(names):
        if not name:
            continue
        x0, y0 = i % cols * w // cols, i // cols * h // rows
        cell = rgb[y0:y0 + h // rows, x0:x0 + w // cols]
        c, a = cutout(cell) if colored else (np.full_like(cell, 255), ink(cell))
        ys, xs = np.where(a > 0.3)
        box = (ys.min(), ys.max() + 1, xs.min(), xs.max() + 1)
        c, a = c[box[0]:box[1], box[2]:box[3]], a[box[0]:box[1], box[2]:box[3]]
        side = int(max(a.shape) * 1.06)
        py, px = (side - a.shape[0]) // 2, (side - a.shape[1]) // 2
        cc, aa = np.zeros((side, side, 3)), np.zeros((side, side))
        cc[py:py + a.shape[0], px:px + a.shape[1]] = c
        aa[py:py + a.shape[0], px:px + a.shape[1]] = a
        save(cc, aa, (size, size), UI / folder / f"{name}.png")


cells("sheet_items.jpg", 4, 3, ["sword", "robe", "boots", "bracer", "jade", "book", "letter", "map", "pill", "pill2", "food", ""], 144, "items", True)
cells("sheet_menu.jpg", 2, 2, ["menu_book", "menu_gate", "menu_quest", "menu_esc"], 128, "icons", False)
cells("sheet_stats.jpg", 4, 2, ["stat_sword", "stat_shield", "stat_drop", "stat_swirl", "stat_wing", "stat_boot", "stat_burst", "stat_twin"], 96, "icons", False)

rgb = load("enso.jpg")
save(np.full_like(rgb, 18), ink(rgb), (1000, 1000), UI / "ink/enso.png")

# 山：山体不透明，山脚和两侧的雾按浓淡半透明
rgb = load("sect_mountain.jpg")
soft = ink(rgb)
rock = ndi.binary_fill_holes(ndi.binary_closing(rgb.mean(-1) < 120, iterations=6))
lab, n = ndi.label(ndi.binary_opening(rock, iterations=5))
rock = lab == 1 + int(np.argmax(ndi.sum(np.ones_like(soft), lab, range(1, n + 1))))
body = np.clip(ndi.gaussian_filter(ndi.binary_erosion(rock, iterations=2).astype(float), 3), 0, 1)
alpha = np.maximum(soft, body)
a = np.maximum(alpha, 0.05)[..., None]
save(np.clip((rgb - 250 * (1 - a)) / a, 0, 255), alpha, (900, 900), UI / "ink/sect_mountain.png")

Image.open(RAW / "page_bg.jpg").convert("RGB").resize((1920, 1080), Image.LANCZOS).save(UI / "ink/page_bg.webp", quality=90)

# 半身立绘：下缘两成渐隐
for src in sorted((RAW / "busts").glob("*.jpg")):
    rgb = load(f"busts/{src.name}")
    h = rgb.shape[0]
    c, alpha = cutout(rgb, 246, 150)
    y = np.arange(h)[:, None] / h
    alpha = alpha * np.clip((0.985 - y) / 0.19, 0, 1) ** 0.8
    save(c, alpha, (768, 1024), ASSETS / "textures/portraits" / f"{src.stem}.png")

# 当前页的朱红菱形底，由墨色的那张换色
tile = np.asarray(Image.open(UI / "ink/diamond_tile.png").convert("RGBA")).astype(float)
k = np.clip(0.55 + (tile[..., :3].mean(-1) - 20) / 40.0, 0.4, 1.15)
for i, c in enumerate((178, 44, 34)):
    tile[..., i] = np.clip(c * k, 0, 255)
Image.fromarray(tile.astype("uint8")).save(UI / "ink/diamond_on.png")
