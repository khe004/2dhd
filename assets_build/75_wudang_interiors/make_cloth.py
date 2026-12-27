"""素布贴图：朱红、靛青两色，竖向褶子，64×64，和其他场景贴图同密度。"""
import os, numpy as np
from PIL import Image
H = os.path.dirname(os.path.abspath(__file__)); rng = np.random.default_rng(7)
x = np.arange(64); fold = .5 + .32 * np.sin(x * 2 * np.pi / 16) + .18 * np.sin(x * 2 * np.pi / 32 + 1)
for name, pal in {"wi_cloth_red": ["#4A1C1A", "#6B2620", "#863228", "#9C4234"], "wi_cloth_blue": ["#26343E", "#34474F", "#465C62", "#5E757A"]}.items():
    p = np.array([[int(c[i:i + 2], 16) for i in (1, 3, 5)] for c in pal], np.uint8)
    v = np.clip((fold[None, :] + rng.uniform(-.13, .13, (64, 64))) * 4, 0, 3.99).astype(int)
    Image.fromarray(p[v]).save(f"{H}/textures/{name}_albedo.png")
    nx = -np.gradient(fold) * 2.2; n = np.stack([np.tile(nx, (64, 1)), np.zeros((64, 64)), np.ones((64, 64))], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    Image.fromarray(((n * .5 + .5) * 255).astype(np.uint8)).save(f"{H}/textures/{name}_normal.png")
