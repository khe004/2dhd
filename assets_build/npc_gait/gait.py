#!/usr/bin/env python3
"""路人的走和跑：十人同步的绿底视频切成一轮 12 帧，每人缩回原来的像素格，颜色锁在自己原来的色板里。
视频由 Kai 用 Google Flow 生成，提示词见 PROMPTS.md；放在 clips/<动作>.mp4，不进仓库。
用法：gait.py            出洛阳路人的精灵表和法线
      gait.py people     出第二批（门派和村民），视频在 clips/people/
      gait.py gif <动作> <输出动图>"""
import subprocess, sys, tempfile
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path[:0] = [str(HERE), str(ROOT / "assets_build/11_heifeng_bandits")]
import process_bandit_sprites as pbs
from start_frames import BATCHES, PEOPLE, TEX, SCALE as K, with_staff

N, W, H, FOOT = 12, 64, 96, 92
# 动作: (起始帧, 一轮几帧)
CLIPS = {"walk_left": (50, 28), "walk_front": (52, 26), "walk_back": (64, 27), "run_left": (39, 20), "run_front": (37, 19), "run_back": (52, 23)}
MORE = {"people": {"walk_left": (60, 31), "walk_front": (40, 26), "walk_back": (39, 28), "run_left": (37, 23), "run_front": (29, 22), "run_back": (22, 20)}}
WIDE = {"npc_wudang_qingxu": 96}  # 拂尘伸到格子外，走跑图每格放宽
NO_RUN = ["ly_elder_man", "ly_elder_woman"]  # 跑起来拐杖没了、篮子变挎包，他们只走
RECOLOR = {"civ_01": ["civ_07"], "civ_02": ["civ_04", "civ_06"]}  # civ_03 身子和 civ_02 不一样，换不了
SWORD = {"front": (0, (36, 61), (51, 80)), "left": (1, (31, 63), (54, 80)), "back": (3, (21, 68), (10, 82))}  # 宋明远的剑鞘在旧表第几行、两端


def stem(name: str) -> str:
    if name.startswith(("npc_", "enemy_")): return name.removesuffix("_walk")
    return "npc_wudang_song" if name == "song" else f"npc_{name}"


def base(name: str) -> np.ndarray:
    f = name if name.startswith("enemy_") else stem(name)
    return np.asarray(Image.open(TEX / f"{f}_sheet.png").convert("RGBA"))


def owner(a: np.ndarray) -> np.ndarray:
    """每个像素归哪一格的人，按连在一起的一整块算，伸过格子线的拂尘也跟着本人。"""
    m = a[..., 1] - np.maximum(a[..., 0], a[..., 2]) < 45; out = np.full(m.shape, -1)
    lab, _ = ndimage.label(m); h, w = m.shape
    for k, (sy, sx) in enumerate(ndimage.find_objects(lab), 1):
        b = lab[sy, sx] == k
        if b.sum() > 150: out[sy, sx][b] = int((sy.start + b.nonzero()[0].mean()) * 2 // h) * 5 + int((sx.start + b.nonzero()[1].mean()) * 5 // w)
    return out


def palette(name: str) -> np.ndarray:
    a = base(name)
    return np.unique(a[a[..., 3] > 127][:, :3], axis=0).astype(int)


def cells(clip: str, batch: str = "") -> dict[str, list[np.ndarray]]:
    start, period = MORE[batch][clip] if batch else CLIPS[clip]
    with tempfile.TemporaryDirectory() as d:
        subprocess.run(["ffmpeg", "-v", "error", "-i", str(HERE / "clips" / batch / f"{clip}.mp4"), f"{d}/%03d.png"], check=True)
        fr = [np.asarray(Image.open(f"{d}/{start + round(i * period / N):03d}.png").convert("RGB")).astype(int) for i in range(N)]
    own = [owner(f) for f in fr]; out = {}
    for p, name in enumerate(BATCHES[batch] if batch else PEOPLE):
        w = WIDE.get(name, W); x0, y0 = p % 5 * 256 - (w - W) * K // 2, p // 5 * 360; e = max(0, w - W) * K // 2
        part = [np.pad(f, ((0, 0), (e, e), (0, 0)), "edge")[y0:y0 + 360, x0 + e:x0 + e + w * K] for f in fr]
        ms = [np.pad(o == p, ((0, 0), (e, e)))[y0:y0 + 360, x0 + e:x0 + e + w * K] for o in own]
        lost = [start + round(i * period / N) for i, m in enumerate(ms) if not m.any()]; assert not lost, f"{clip} 里找不到 {name}，视频第 {lost} 帧"
        ground = int((np.max if clip[0] == "r" else np.median)([np.where(m.any(1))[0][-1] for m in ms])) + 1
        pal = palette(name); got = []
        for a, m in zip(part, ms):
            c = np.zeros((H, w, 4), np.uint8)
            for y in range(H):
                t = ground - (FOOT + 1 - y) * K
                if t < 0 or t >= 360: continue
                for x in range(w):
                    s = np.s_[t:t + K, x * K:x * K + K]; q = a[s][m[s]]
                    if len(q) * 2 >= K * K:
                        v = np.median(q, axis=0); c[y, x] = [*pal[((pal - v) ** 2).sum(1).argmin()], 255]
            got.append(c)
        out[name] = got
    return out


def scabbard(fr: list[np.ndarray], side: str) -> list[np.ndarray]:
    """宋明远的视频没画剑，把站姿图上的剑鞘贴回腰上，跟着身体起伏；手压在剑鞘上面。"""
    row, a, b = SWORD[side]; old = base("song")[row * H:row * H + H, :W]
    y, x = np.where(old[..., 3] > 0); d = np.array(b, float) - a; n = np.hypot(*d)
    t = ((x - a[0]) * d[0] + (y - a[1]) * d[1]) / n; off = np.abs((x - a[0]) * d[1] - (y - a[1]) * d[0]) / n
    keep = (t >= -.5) & (t <= n + 2) & (off <= 2.4) & ~((old[y, x, 2] > old[y, x, 0].astype(int) + 12)); y, x = y[keep], x[keep]
    old = old.copy()
    if side == "left":  # 旧图上按着剑鞘的那只手，换成剑鞘自己的颜色
        along = {(int(np.floor((y0 - a[1]) * d[1] / n + (x0 - a[0]) * d[0] / n + .5)), int(round(((x0 - a[0]) * d[1] - (y0 - a[1]) * d[0]) / n))): old[y0, x0].copy() for y0, x0 in zip(y, x)}
        for y0, x0 in zip(y, x):
            t0, o0 = int(np.floor((y0 - a[1]) * d[1] / n + (x0 - a[0]) * d[0] / n + .5)), int(round(((x0 - a[0]) * d[1] - (y0 - a[1]) * d[0]) / n))
            if 5 <= t0 <= n * .62: old[y0, x0] = along.get((int(n * .62) + 2 + t0 % 4, o0), [54, 33, 38, 255])
    top = [np.where(c[..., 3].any(1))[0][0] for c in fr]; mid = int(np.median(top)); out = []
    for c, tp in zip(fr, top):
        o = c.copy()
        for yy, xx in zip(y, x):
            q = (yy + int(tp) - mid, xx); u = c[q]
            if not (u[3] and int(u[0]) > 170): o[q] = old[yy, xx]
        out.append(o)
    return out


def sheet(rows: dict) -> np.ndarray:
    rows = {**rows, "right": [c[:, ::-1].copy() for c in rows["left"]]}
    a = np.vstack([np.hstack(rows[k]) for k in ("front", "left", "right", "back")]); a[a[..., 3] == 0] = 0
    return a


def save(name: str, kind: str, a: np.ndarray) -> None:
    w = a.shape[1] // N if kind else W; pbs.COLS = a.shape[1] // w; tail = f"_{kind}" if kind else ""
    q = a.reshape(4, H, -1, w, 4); assert not q[:, :, :, [0, -1], 3].any(), f"{name} {kind} 碰到格子边"
    Image.fromarray(a).save(TEX / f"{name}{tail}_sheet.png", optimize=True)
    Image.fromarray(pbs.generate_tangent_normal_sheet_rgba(a, w)).save(TEX / f"{name}{tail}_normal.png", optimize=True)


def recolor(a: np.ndarray, src: str, dst: str) -> np.ndarray:
    """照两张站姿图换色：每个像素找原图上颜色和高度都最近的几处，取那几处在新图上的颜色。"""
    s, d = base(src), base(dst); pal = palette(dst); o = a.copy()
    for r in range(4):
        p, q = (z[r * H:r * H + H, :W].astype(int) for z in (s, d))
        q = min((np.roll(q, (dy, dx), (0, 1)) for dy in range(-2, 3) for dx in range(-2, 3)), key=lambda z: (abs(z.sum(-1) - p.sum(-1)) * ((z[..., 3] > 0) | (p[..., 3] > 0))).sum())  # 对齐
        y, x = np.where((p[..., 3] > 127) & (q[..., 3] > 127)); near = np.column_stack([p[y, x, :3], y * 5]); to = q[y, x, :3]
        b = a[r * H:r * H + H]; yy, xx = np.where(b[..., 3] > 0); want = np.column_stack([b[yy, xx, :3].astype(int), yy * 5])
        for t in range(0, len(want), 2000):
            k = ((want[t:t + 2000, None] - near[None]) ** 2).sum(-1).argsort(1)[:, :9]; v = np.median(to[k], axis=1)
            o[r * H + yy[t:t + 2000], xx[t:t + 2000], :3] = pal[((v[:, None] - pal[None]) ** 2).sum(-1).argmin(1)]
    return o


def elder_stand() -> np.ndarray:
    """老翁站着的四格表也换成长杖。raw/elder_cane_sheet.png 是改之前的短拐杖表。"""
    old = np.asarray(Image.open(HERE / "raw/elder_cane_sheet.png").convert("RGBA"))
    cell = lambda r, c: Image.fromarray(old[r * H:r * H + H, c * W:c * W + W])
    return sheet({k: [np.asarray(with_staff(cell(r, c), k, dx)).copy() for c, dx in enumerate(off)]
                  for r, k, off in ((0, "front", (0, 2, 0, 1)), (1, "left", (0, 1, 1, 1)), (3, "back", (0, 0, 0, 0)))})


def brown_robe(fr: list[np.ndarray]) -> list[np.ndarray]:
    """外地香客跑侧面时袍子变成了暗红，按明暗换回原来的褐色。"""
    a = base("npc_civ_03")[:, :, :3][base("npc_civ_03")[..., 3] > 127].astype(int); a = np.unique(a, axis=0)
    robe = a[(a[:, 0] - a[:, 1] < 22) & (a[:, 0] >= a[:, 2]) & (a.sum(1) < 330)]; out = []
    for c in fr:
        o = c.copy(); v = c[..., :3].astype(int); y = np.mgrid[:H, :W][0]
        red = (c[..., 3] > 0) & (y >= 47) & (v[..., 0] < 135) & (v[..., 0] - v[..., 1] >= 12) & (v[..., 2] >= v[..., 1] - 6)
        o[red, :3] = robe[np.abs(robe.sum(1)[None] - v[red].sum(1)[:, None]).argmin(1)]; out.append(o)
    return out


def dark_belt(fr: list[np.ndarray]) -> list[np.ndarray]:
    """清虚跑背面时腰带变白、拂尘换了手：腰带改回深色，整个人左右翻过来，拂尘就和正面同一只手。"""
    out = []
    for c in fr:
        o = c.copy(); v = c[..., :3].astype(int); y, x = np.mgrid[:H, :c.shape[1]]
        w = (c[..., 3] > 0) & (v.min(-1) > 110) & (v[..., 0] >= v[..., 2]) & (y >= 52) & (y <= 72) & (abs(x - c.shape[1] // 2) <= 13)
        o[w, :3] = np.where((v[w].sum(1) > 560)[:, None], [52, 58, 70], [36, 40, 50]); out.append(o[:, ::-1])
    return out


def batch_main(batch: str) -> None:
    got = {c: cells(c, batch) for c in MORE[batch]}
    if batch == "people":
        got["run_left"]["npc_civ_03"] = brown_robe(got["run_left"]["npc_civ_03"])
        got["run_back"]["npc_wudang_qingxu"] = dark_belt(got["run_back"]["npc_wudang_qingxu"])
    for n in BATCHES[batch]:
        for kind, tail in (("walk", "gait"), ("run", "run")):
            save(stem(n), tail, sheet({v: got[f"{kind}_{v}"][n] for v in ("front", "left", "back")}))


def main() -> None:
    got = {c: cells(c) for c in CLIPS}
    for n in PEOPLE:
        for kind, tail in (("walk", "gait"), ("run", "run")):
            if kind == "run" and n in NO_RUN: continue
            rows = {v: got[f"{kind}_{v}"][n] for v in ("front", "left", "back")}
            if n == "song":
                rows = {v: f if (kind, v) == ("run", "front") else scabbard(f, v) for v, f in rows.items()}  # 正面跑那条自己画了剑
            a = sheet(rows); save(stem(n), tail, a)
            for d in RECOLOR.get(n, []): save(stem(d), tail, recolor(a, n, d))
            if n == "ly_elder_man" and kind == "walk": save(stem(n), "", elder_stand())


if __name__ == "__main__":
    if sys.argv[1:2] == ["gif"]:
        clip, batch = sys.argv[2], (sys.argv[4:] or [""])[0]; g = cells(clip, batch); fr = []; Z = 3; CW = max(c[0].shape[1] for c in g.values())
        for i in range(N):
            im = Image.new("RGBA", (5 * CW * Z, 2 * H * Z), (104, 120, 108, 255))
            for p, n in enumerate(g):
                if clip[0] == "r" and n in NO_RUN: continue
                im.alpha_composite(Image.fromarray(g[n][i]).resize((g[n][i].shape[1] * Z, H * Z), 0), ((p % 5 * CW + (CW - g[n][i].shape[1]) // 2) * Z, p // 5 * H * Z))
            fr.append(im.convert("RGB"))
        fr[0].save(sys.argv[3], save_all=True, append_images=fr[1:], duration=90 if clip[0] == "w" else 60, loop=0)
    elif sys.argv[1:]:
        batch_main(sys.argv[1])
    else:
        main()
