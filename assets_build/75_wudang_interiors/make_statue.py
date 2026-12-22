"""真武坐像：agy 出的品红底原稿 → 抠图 → 缩到 0.0175 米/像素 → 压色 → 法线。原稿在 src/zhenwu_raw.jpg。"""
import os, numpy as np
from PIL import Image
from scipy import ndimage as nd
H = os.path.dirname(os.path.abspath(__file__)); OUT = H + "/../../demos/godot-cuihu/assets/textures/wi_zhenwu"; HP = 272
a = np.asarray(Image.open(H + "/src/zhenwu_raw.jpg").convert("RGB")).astype(float)
key = (np.minimum(a[..., 0], a[..., 2]) - a[..., 1]) > 40; fg = nd.binary_erosion(~key, iterations=2)
lab, n = nd.label(fg); fg = lab == 1 + np.argmax(nd.sum(fg, lab, range(1, n + 1)))
ys, xs = np.where(fg); s = slice(ys.min(), ys.max() + 1), slice(xs.min(), xs.max() + 1); a, fg = a[s], fg[s]
w = round(HP * a.shape[1] / a.shape[0]); w += w % 2
pm = np.dstack([a * fg[..., None], fg * 255.]).astype(np.uint8); chan = [np.asarray(Image.fromarray(pm[..., i]).resize((w, HP), Image.BOX)).astype(float) for i in range(4)]
al = chan[3] > 127; rgb = np.stack(chan[:3], -1) / np.maximum(chan[3][..., None] / 255, .01); rgb = np.clip(rgb, 0, 255) * al[..., None]
pal = Image.fromarray(rgb.astype(np.uint8)).quantize(40, dither=Image.Dither.NONE).convert("RGB")
Image.fromarray(np.dstack([np.asarray(pal) * al[..., None], al * 255]).astype(np.uint8)).save(OUT + "_albedo.png")
lum = nd.gaussian_filter(rgb.mean(-1) / 255, .7); dome = np.minimum(nd.distance_transform_edt(al), 14) / 14; h = lum * 2.6 + dome * 3.0
gy, gx = np.gradient(h); n = np.dstack([-gx * 1.6, gy * 1.6, np.ones_like(h)]); n /= np.linalg.norm(n, axis=-1, keepdims=True)
Image.fromarray(np.dstack([(n * .5 + .5) * 255, al * 255]).astype(np.uint8)).save(OUT + "_normal.png"); print(w, HP)
