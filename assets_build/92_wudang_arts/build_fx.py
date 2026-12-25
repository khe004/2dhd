"""真武荡魔剑的龟蛇巨影和巨剑、掌法的掌影和铁掌：agy 出的品红底原稿抠图，缩到场景像素密度（0.0175 米/像素）。
用法：python3 build_fx.py"""
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).parent
OUT = HERE.parents[1] / "demos/godot-cuihu/assets/textures"
for raw, name, h in [("xuanwu", "fx_xuanwu", 286), ("zhenwu_sword", "fx_zhenwu_sword", 309), ("palm", "fx_palm", 50), ("iron_hand", "fx_iron_hand", 180)]:  # 高 5 米、5.4 米、0.9 米、3.15 米
    a = np.asarray(Image.open(HERE / f"raw/{raw}.jpg").convert("RGB")).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    solid = ~((np.minimum(r, b) - g > 50) & (np.abs(r - b) < 90))  # 品红和它染过的边都去掉
    ys, xs = np.where(solid)
    box = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
    rgb = Image.fromarray((a * solid[..., None]).astype("uint8")).crop(box)
    mask = Image.fromarray((solid * 255).astype("uint8")).crop(box)
    size = (round(h * rgb.width / rgb.height), h)
    m = np.asarray(mask.resize(size, Image.BOX)).astype(float) / 255
    c = np.asarray(rgb.resize(size, Image.BOX)).astype(float) / np.maximum(m, 0.01)[..., None]
    out = np.dstack([np.clip(c, 0, 255) * (m >= 0.5)[..., None], (m >= 0.5) * 255.0]).astype("uint8")
    Image.fromarray(out, "RGBA").save(OUT / f"{name}.png")
    print(name, size)
