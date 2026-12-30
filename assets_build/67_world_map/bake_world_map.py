#!/usr/bin/env python3
"""江湖大地图：把 data/world_map.json 的布局烘成地形数据和 M 键全图（看板 #67）。

    python3 assets_build/67_world_map/bake_world_map.py

出四样东西：
  data/world_map_land.bin      每米一个格点，7 字节：高度 s16（/500 米）、离路 u8（分米）、离水 u8（(米+5)*10）、
                               露石 u8、离能走的地方 u8（分米，0 是能走）、林子疏密 u8。zlib 压缩
  data/world_map_roads.json    平滑过的道路折线，一米一个点，画路、行人和自动赶路都用它
  assets/ui/ink/world_map.png  全图水墨底图，1 米 4 像素
  assets/ui/icons/menu_map.png 图标栏上的地图图标
同一份布局每次烘出来都一样。
"""
import json
import pathlib
import zlib

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

ROOT = pathlib.Path(__file__).resolve().parents[2] / "demos/godot-cuihu"
MAP_PX = 4


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def vnoise(x, y):
    i, j = np.floor(x), np.floor(y)
    f, g = x - i, y - j
    u, v = f * f * (3 - 2 * f), g * g * (3 - 2 * g)

    def h(a, b):
        n = np.sin(a * 127.1 + b * 311.7) * 43758.5453
        return n - np.floor(n)

    return (h(i, j) * (1 - u) + h(i + 1, j) * u) * (1 - v) + (h(i, j + 1) * (1 - u) + h(i + 1, j + 1) * u) * v


def fbm(x, y):
    return vnoise(x, y) * 0.5 + vnoise(x * 2.1 + 7, y * 2.1 + 3) * 0.27 + vnoise(x * 4.3 + 1, y * 4.3 + 9) * 0.15 + vnoise(x * 8.7, y * 8.7) * 0.08


def line_dist(pts, x, z):
    best = np.full(x.shape, 1e9)
    for (ax, az), (bx, bz) in zip(pts, pts[1:]):
        dx, dz = bx - ax, bz - az
        t = np.clip(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1)
        best = np.minimum(best, np.hypot(x - ax - dx * t, z - az - dz * t))
    return best


def spline(pts):
    """过每个控制点的平滑曲线，再按一米一个点重采样，两头不动，中间带一点自然的弯"""
    p = np.array([pts[0]] + pts + [pts[-1]], float)
    out = []
    for i in range(1, len(p) - 2):
        for t in np.linspace(0, 1, 24, endpoint=False):
            out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    out.append(p[-2])
    out = np.array(out)
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(out, axis=0).T))])
    n = max(2, int(round(s[-1])) + 1)
    at = np.linspace(0, s[-1], n)
    q = np.stack([np.interp(at, s, out[:, 0]), np.interp(at, s, out[:, 1])], 1)
    d = np.gradient(q, axis=0)
    d /= np.maximum(np.hypot(d[:, 0], d[:, 1]), 1e-6)[:, None]
    ends = smooth(0, 5, np.minimum(at, s[-1] - at))
    bend = (vnoise(at * 0.16 + pts[0][0], np.full(n, pts[0][1] * 0.7)) - 0.5) * 1.5 * ends
    return (q + np.stack([-d[:, 1], d[:, 0]], 1) * bend[:, None]).round(2).tolist()


def terrain(cfg, roads, step=1.0):
    w, d = cfg["size"]
    x, z = np.meshgrid(np.arange(0, w + step * 0.5, step), np.arange(0, d + step * 0.5, step))
    rd = np.minimum.reduce([line_dist(r, x, z) for r in roads.values()])
    wa = (fbm(x * .13, z * .13) - .5) * 3.2 + (fbm(x * .045 + 60, z * .045) - .5) * 9
    wb = (fbm(x * .13 + 40, z * .13 + 9) - .5) * 3.2 + (fbm(x * .045, z * .045 + 70) - .5) * 9
    wt = np.minimum.reduce([line_dist(r["pts"], x + wa, z + wb) - r["w"] for r in cfg["rivers"]])
    lx, lz, lw, ld = cfg["lake"]
    wt = np.minimum(wt, (np.hypot((x + wa - lx) / lw, (z + wb - lz) / ld) - 1) * 7)
    wt = np.minimum(wt, 348 - x + wa * 2.5 + np.where(z > 150, (z - 150) * .15, 0))
    # 山：把折线抻弯，再叠一层山脊纹
    mx = x + (fbm(x * .055 + 20, z * .055) - .5) * 22
    mz = z + (fbm(x * .055, z * .055 + 33) - .5) * 18
    vary = .5 + fbm(x * .09 + 9, z * .09 + 2)
    m = np.zeros_like(x)
    for r in cfg["ridges"]:
        rw = r["w"] * 1.15
        m = np.maximum(m, (1 - smooth(0, rw, line_dist(r["pts"], mx, mz))) * r["h"] * vary)
    m *= .4 + (1 - np.abs(fbm(x * .16 + 3, z * .16) * 2 - 1)) * .9
    keep = smooth(1.6, 7.5, rd)
    hill = np.zeros_like(x)
    pad = np.full(x.shape, 1e9)
    for p in cfg["places"]:
        dist = np.hypot(x - p["pos"][0], z - p["pos"][1])
        if p["kind"] != "pass":
            keep = np.minimum(keep, smooth(p["r"] * .85, p["r"] * 1.6, dist))
            pad = np.minimum(pad, dist - p["r"])
        hill = np.maximum(hill, p.get("hill", 0) * (1 - smooth(p["r"] * .55, p["r"] * 1.35, dist)))
    for cx, cz, cr in cfg["clearings"]:
        keep = np.minimum(keep, smooth(cr, cr + 6, np.hypot(x - cx, z - cz)))
    m *= keep
    h = .5 + fbm(x * .07, z * .07) * 1.1 * np.maximum(keep, .3) + m * smooth(0, 5, wt)
    h = np.maximum(h, .6 + hill)
    h = h * smooth(-1.2, 1.6, wt) - 1.1 * (1 - smooth(-1.6, 1.2, wt))
    # 离路近的地方压平一点，人走着不颠
    flat = ndimage.gaussian_filter(h, 2.2 / step)
    k = 1 - smooth(1.5, 5.0, rd)
    h = np.where(wt > 1.0, h * (1 - k) + flat * k, h)
    gy, gx = np.gradient(h, step)
    slope = np.hypot(gx, gy)
    rock = np.clip(smooth(.55, 1.15, slope + (fbm(x * .5, z * .5) - .5) * .5) + smooth(3.4, 6.0, m + fbm(x * .4, z * .4) * 2) * .7, 0, 1)
    # 能走的地方：开放的路两边各几米，加上几块空地；水里、陡坡、城墙里不行
    od = np.minimum.reduce([line_dist(roads[r["id"]], x, z) for r in cfg["roads"] if r["open"]])
    walk = od < 2.6 + 4.2 * smooth(.38, .68, fbm(x * .12 + 31, z * .12 + 5))
    for cx, cz, cr in cfg["clearings"]:
        walk |= np.hypot(x - cx, z - cz) < cr
    walk &= (wt > 1.2) & (slope < .62)
    for x0, z0, x1, z1 in cfg["cuts"]:  # 眼下不让走的地方：没开的路口、镇子里面
        walk &= ~((x > x0) & (x < x1) & (z > z0) & (z < z1))
    for x0, z0, x1, z1, half in cfg["narrows"]:  # 两边是山石的窄道
        walk &= ~((x > x0) & (x < x1) & (z > z0) & (z < z1) & (rd > half))
    city = next(p for p in cfg["places"] if p["id"] == "luoyang")["pos"]
    walk &= ~((np.abs(x - city[0]) < 8.4) & (z > city[1] - 7.4) & (z < city[1] + 6.4))
    walk |= (np.abs(x - city[0]) < 1.2) & (z >= city[1] + 6.4) & (z < city[1] + 12)
    label, _ = ndimage.label(walk)
    seeds = [(city[0], city[1] + 10)] + [p["door"] for p in cfg["places"] if p["id"] == "xiangyang"]  # 江北、江南各一片
    walk = np.isin(label, [label[int(round(sz / step)), int(round(sx / step))] for sx, sz in seeds])
    off = ndimage.distance_transform_edt(~walk) * step
    n = fbm(x * .11 + 5, z * .11)
    forest = np.clip(smooth(.44, .60, n) * .85 + smooth(.5, 2.6, m) * .75 + smooth(2, 7, off) * .25, 0, 1)
    forest *= smooth(1.0, 2.2, rd) * smooth(.9, 1.6, wt) * smooth(.4, 1.6, pad) * (1 - smooth(5.0, 7.0, m) * .7)
    return dict(x=x, z=z, h=h, rd=rd, wt=wt, m=m, rock=rock, off=off, forest=forest, slope=slope)


def pack(t):
    rows, cols = t["h"].shape
    rec = np.zeros((rows, cols), dtype=[("h", "<i2"), ("rd", "u1"), ("wt", "u1"), ("rock", "u1"), ("off", "u1"), ("forest", "u1")])
    rec["h"] = np.round(np.clip(t["h"], -60, 60) * 500)
    u8 = lambda a: np.round(np.clip(a, 0, 255)).astype("u1")
    rec["rd"], rec["wt"], rec["rock"] = u8(t["rd"] * 10), u8((t["wt"] + 5) * 10), u8(t["rock"] * 255)
    rec["off"], rec["forest"] = u8(t["off"] * 10), u8(t["forest"] * 255)
    return rec.tobytes()


def ink_map(cfg, roads):
    """水墨底图：宣纸底、淡墨山、青灰水、赭色路。从正上方看，和游戏里的地形是同一份数据"""
    t = terrain(cfg, roads, 1.0 / MAP_PX)
    x, z, h, m = t["x"][:-1, :-1], t["z"][:-1, :-1], t["h"][:-1, :-1], t["m"][:-1, :-1]
    wt, rd = t["wt"][:-1, :-1], t["rd"][:-1, :-1]
    grain = fbm(x * 1.7, z * 1.7)
    rgb = np.stack([np.full_like(x, c) for c in (226, 214, 184)], -1) * (0.93 + grain * .13)[..., None]

    def lay(color, a):
        nonlocal rgb
        rgb = rgb * (1 - a[..., None]) + np.array(color, float) * a[..., None]

    lay((150, 158, 118), smooth(.3, .75, t["forest"][:-1, :-1]) * .42 * (.6 + grain * .8))
    gy, gx = np.gradient(ndimage.gaussian_filter(h, 1.2), 1.0 / MAP_PX)
    lit = (-gx * .75 - gy * .65)  # 西北来光
    body = smooth(.25, 2.4, m)
    lay((112, 124, 112), body * .38)
    lay((52, 60, 60), body * smooth(-.05, -1.1, lit) * .62)
    lay((238, 230, 206), body * smooth(.15, 1.2, lit) * .45)
    crest = ndimage.gaussian_filter(m, 1.0) - ndimage.gaussian_filter(m, 5.0)
    lay((40, 46, 46), body * smooth(.25, .7, crest) * .5)
    lay((128, 152, 150), smooth(.6, -.4, wt) * .85)
    lay((168, 186, 178), smooth(-.8, -2.6, wt) * .5)
    lay((58, 74, 78), smooth(.55, .1, np.abs(wt)) * .55)
    lay((142, 92, 52), smooth(.72, .38, rd) * .85 * (wt > .2))
    img = Image.fromarray(np.clip(rgb, 0, 255).astype("u1"))
    # 收到 40 色左右，和界面其他水墨图一样是像素的
    return img.filter(ImageFilter.UnsharpMask(1.2, 60, 2)).quantize(48, dither=Image.Dither.NONE)


def menu_icon():
    """折成三折的地图，一条路走到打叉的地方；和其他菜单图标一样是白色剪影"""
    big = Image.new("L", (512, 512), 0)
    d = ImageDraw.Draw(big)
    d.polygon([(56, 120), (190, 72), (322, 120), (456, 72), (456, 392), (322, 440), (190, 392), (56, 440)], fill=255)
    d.line([(190, 72), (190, 392)], fill=0, width=16)
    d.line([(322, 120), (322, 440)], fill=0, width=16)
    for x, y in ((96, 350), (136, 318), (228, 300), (262, 262), (292, 222)):
        d.ellipse((x - 13, y - 13, x + 13, y + 13), fill=0)
    for s in (-1, 1):
        d.line([(354, 190 - 34 * s), (422, 190 + 34 * s)], fill=0, width=22)
    out = Image.new("RGBA", (128, 128), (255, 255, 255, 0))
    out.putalpha(big.resize((128, 128), Image.LANCZOS))
    return out


def main():
    cfg = json.loads((ROOT / "data/world_map.json").read_text())
    roads = {r["id"]: spline(r["pts"]) for r in cfg["roads"]}
    t = terrain(cfg, roads)
    raw = pack(t)
    blob = zlib.compress(raw, 9)
    (ROOT / "data/world_map_land.bin").write_bytes(blob)
    (ROOT / "data/world_map_roads.json").write_text(json.dumps(roads, separators=(",", ":")) + "\n")
    out = ROOT / "assets/ui/ink/world_map.png"
    ink_map(cfg, roads).save(out, optimize=True)
    menu_icon().save(ROOT / "assets/ui/icons/menu_map.png", optimize=True)
    b = cfg["built"]
    inside = (t["x"] >= b[0]) & (t["x"] <= b[2]) & (t["z"] >= b[1]) & (t["z"] <= b[3])
    print(f"land {len(raw)} -> {len(blob)} bytes, roads {len(roads)}, map {out.stat().st_size} bytes, walkable {int((t['off'] == 0).sum())} m², 高度 {t['h'][inside].min():.1f}..{t['h'][inside].max():.1f}")


if __name__ == "__main__":
    main()
