"""草亭茅草的占位贴图，竖向草茎，128 px 平铺。正式图由 Gemini 出，同名替换。"""
import os, numpy as np
from PIL import Image
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "textures"); N = 128; r = np.random.default_rng(4)
col = r.random(N); h = np.repeat(col[None], N, 0) * .55 + np.repeat(np.repeat(r.random((N // 16, N)), 16, 0)[None], 1, 0)[0] * .35 + r.random((N, N)) * .18
pal = np.array([(84, 72, 48), (108, 93, 62), (130, 113, 76), (150, 132, 92), (166, 149, 108)], np.uint8)
Image.fromarray(pal[np.clip((h - h.min()) / np.ptp(h) * 5, 0, 4).astype(int)]).save(D + "/wg_thatch_albedo.png")
dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .9; n = np.dstack([-dx, 0 * h, 0 * h + 1]); n /= np.linalg.norm(n, axis=2, keepdims=True)
Image.fromarray(((n * .5 + .5) * 255).astype(np.uint8)).save(D + "/wg_thatch_normal.png")
