"""七张经脉人体图：白底原稿抠成透明底（任务 #82）。用法：python3 figures.py
figures/<名>.png      带人体线条，经脉页、武学页的大图用
silhouettes/<名>.png  同一轮廓的纯白剪影，菱形小图标用"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

HERE = Path(__file__).resolve().parent
UI = HERE.parents[1] / "demos/godot-cuihu/assets/ui"
SIZE = 900
PAPER = 232   # 比这亮的算纸（原稿是 JPG，白底有轻微噪点）
MIN_HOLE = 25  # 手臂和身体之间的空隙：不挨着画边，但面积够大又够白

for src in sorted((HERE / "raw/figures").glob("*.jpg")):
    lum = np.asarray(Image.open(src).convert("L")).astype(float)
    lab, n = ndi.label(lum > PAPER)
    area = ndi.sum(np.ones_like(lum), lab, range(1, n + 1))
    peak = ndi.maximum(lum, lab, range(1, n + 1))
    paper = np.isin(lab, [i + 1 for i in range(n) if area[i] >= MIN_HOLE and peak[i] > 248])
    near = ndi.binary_dilation(paper, iterations=3)
    # 只有贴着纸的那两三个像素做半透明，身体里的浅色线条不动
    alpha = np.where(paper, 0.0, np.where(near, np.clip((PAPER + 12 - lum) / 150.0, 0, 1), 1.0))
    solid, k = ndi.label(alpha > 0.5)  # 白底上的零星脏点
    sizes = ndi.sum(np.ones_like(lum), solid, range(1, k + 1))
    keep = ndi.binary_dilation(np.isin(solid, [i + 1 for i in range(k) if sizes[i] >= 150]), iterations=3)
    alpha *= keep
    ink = np.where(near, np.minimum(lum, 40), lum)  # 边缘去掉混进来的白
    ink = np.where(alpha > 0, ink, 14)
    rgba = np.dstack([ink * 0.96, ink, ink * 0.99, alpha * 255]).clip(0, 255).astype("uint8")
    out = Image.fromarray(rgba).resize((SIZE, SIZE), Image.LANCZOS)
    out.save(UI / "figures" / f"{src.stem}.png", optimize=True)
    white = np.asarray(out).copy()
    white[..., :3] = 255
    Image.fromarray(white).save(UI / "silhouettes" / f"{src.stem}.png", optimize=True)
