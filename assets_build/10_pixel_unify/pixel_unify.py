#!/usr/bin/env python3
"""统一场景像素密度与调色（任务 #1）。

输入：Godot 实测的像素密度报告（--dump-pixel-density=xxx.json，见 scripts/pixel_density_audit.gd）。
对每张 UV 映射的场景贴图：
  1. 按实测"米/像素"把贴图重采样到角色精灵同一密度 TARGET（0.0175 m/px）：
     太细的（屏幕上颗粒比角色小）区域平均缩小；太粗的放大后重新量化出新像素。
     同名 _normal / _roughness / _emission 一起重采样，保证像素对齐。
  2. 调色：黄绿往青绿偏、整体压饱和度（国风低饱和），再按调色板量化（无抖动）。
三平面映射的地形贴图（grass/cobble/cliff）不改贴图，由 TextureLoader.pixel_uv_scale() 在代码里换算平铺。

用法（在仓库根目录）：
  godot --headless --path demos/godot-cuihu -- --dump-pixel-density=/tmp/d.json
  python3 assets_build/10_pixel_unify/pixel_unify.py /tmp/d.json
幂等：每张处理过的贴图都把输出的 sha256 记在同目录 processed.json 里。再次运行时，
文件内容和记录一致的贴图组整组跳过（不会被二次调色/二次缩放）；新加的或被重新导出覆盖的贴图
（哈希对不上）才会处理。要强制全部重做，先 git 还原原图并删掉 processed.json。
已经在 0.71x~1.41x 之内的贴图（见 KEEP_LO/KEEP_HI）只调色不重采样。
GLB 重新从 Blender 导出后，Godot 不会覆盖 assets/models/ 下已提取的 PNG；如果覆盖了，哈希对不上，重跑本脚本即可。
"""
import hashlib
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

TARGET = 0.0175
# 只按 2 的整数次幂缩放：贴图里常有按行分区的图集（木箱上下两段、木桩青苔带），
# 整数倍块平均才能保证每个新像素正好对应原图一个 b×b 方块、分区边界不漂移、平铺无接缝。
# 因此最终密度落在目标的 0.71x~1.41x 之间。
KEEP_LO, KEEP_HI = 0.71, 1.41
ROOT = Path(__file__).resolve().parents[2] / "demos" / "godot-cuihu"
# 匾额 / 招牌由 22_scene_signs/build_signs.py 直接按目标密度出图、颜色也已定好，这里不再缩放和调色
SIGNS_JSON = Path(__file__).resolve().parents[1] / "22_scene_signs" / "signs.json"
SIGN_NAMES = [n for k, g in json.loads(SIGNS_JSON.read_text()).items() if not k.startswith("_") for n in g]
SKIP_SUFFIXES = tuple(f"{n}_albedo.png" for n in SIGN_NAMES)
# 个别贴图的明度修正：木箱的暗面原来采到一像素宽的木缝，缩小后整体发浅，压回和红木栈桥协调的深木色
VALUE_SCALE = {"prop_crate_crate_wood_albedo.png": 0.72}
GRAIN_AMOUNT = 0.07
MANIFEST = Path(__file__).resolve().parent / "processed.json"


def sha256(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def visible_mask(im: Image.Image) -> np.ndarray:
    """可见像素掩膜：RGBA 只取 A>=128（透明背景不参与统计和调色板），其他全可见。"""
    if im.mode == "RGBA":
        return np.asarray(im.getchannel("A")) >= 128
    return np.ones((im.size[1], im.size[0]), bool)


def res_to_path(res: str) -> Path:
    return ROOT / res.replace("res://", "")


def siblings(p: Path) -> list[Path]:
    name = p.name
    out = [p]
    if "_albedo.png" in name:
        for suf in ("_normal.png", "_roughness.png", "_emission.png"):
            q = p.with_name(name.replace("_albedo.png", suf))
            if q.exists():
                out.append(q)
    return out


def kind_of(p: Path) -> str:
    n = p.name
    if n.endswith("_normal.png"):
        return "normal"
    if n.endswith("_roughness.png"):
        return "rough"
    if n.endswith("_emission.png"):
        return "emission"
    return "albedo"


def resize_rgba(im: Image.Image, size: tuple[int, int], up: bool) -> Image.Image:
    a = np.asarray(im.convert("RGBA")).astype(np.float32) / 255.0
    rgb = a[..., :3] * a[..., 3:4]  # 预乘 alpha，避免透明边缘的脏色渗进来
    flt = Image.NEAREST if up else Image.BOX
    chans = []
    for c in range(3):
        chans.append(np.asarray(Image.fromarray(rgb[..., c]).resize(size, flt)))
    alpha = np.asarray(Image.fromarray(a[..., 3]).resize(size, flt))
    rgb2 = np.stack(chans, -1) / np.maximum(alpha[..., None], 1e-4)
    alpha_bin = (alpha >= 0.5).astype(np.float32)  # 叶片走 alpha scissor，二值化保证像素边缘干净
    out = np.concatenate([np.clip(rgb2, 0, 1), alpha_bin[..., None]], -1)
    return Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA")


def resize_plain(im: Image.Image, size: tuple[int, int], up: bool, kind: str) -> Image.Image:
    mode = im.mode
    # 放大时用最近邻保持块面清晰，细节由 add_grain() 在新像素网格上补
    flt = Image.NEAREST if up else Image.BOX
    if kind == "normal":
        a = np.asarray(im.convert("RGB")).astype(np.float32) / 255.0 * 2 - 1
        chans = [np.asarray(Image.fromarray(a[..., c]).resize(size, flt)) for c in range(3)]
        n = np.stack(chans, -1)
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-4)
        return Image.fromarray(((n * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8), "RGB")
    return im.resize(size, flt).convert(mode)


def add_grain(im: Image.Image, amount: float = GRAIN_AMOUNT, seed: int = 7) -> Image.Image:
    """放大后的贴图在新的 1×1 像素网格上加一层确定性的颗粒明暗，让颗粒和角色像素一样细。"""
    a = np.asarray(im).astype(np.float32)
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    n = np.sin(xx * 12.9898 + yy * 78.233 + seed) * 43758.5453
    n = n - np.floor(n)
    a[..., :3] *= (1.0 + amount * (n[..., None] - 0.5))
    return Image.fromarray(np.clip(a + 0.5, 0, 255).astype(np.uint8), im.mode)


def restore_contrast(src: Image.Image, dst: Image.Image) -> Image.Image:
    """缩小会把木纹/石缝的暗线平均掉，按原图亮度标准差把对比拉回来（最多 1.8 倍）。"""
    def visible_rgb(im):
        a = np.asarray(im.convert("RGB")).astype(np.float32)
        m = visible_mask(im)
        return a[m] if m.any() else a.reshape(-1, 3)

    def lum_std(im):
        return (visible_rgb(im) @ np.array([0.299, 0.587, 0.114], np.float32)).std()

    s0, s1 = lum_std(src), lum_std(dst)
    if s1 < 1e-3:
        return dst
    k = float(np.clip(s0 / s1, 1.0, 1.8))
    a = np.asarray(dst).astype(np.float32)
    rgb = a[..., :3]
    mean = visible_rgb(dst).mean(0)  # 只用可见像素算均值，透明背景不拉偏
    rgb = np.clip(mean + (rgb - mean) * k, 0, 255)
    a[..., :3] = rgb
    return Image.fromarray((a + 0.5).astype(np.uint8), dst.mode)


def grade(im: Image.Image) -> Image.Image:
    """国风低饱和调色：黄绿 → 青绿，压饱和，暖木/朱红保留但收一点。"""
    has_a = im.mode == "RGBA"
    alpha = im.getchannel("A") if has_a else None
    hsv = np.asarray(im.convert("RGB").convert("HSV")).astype(np.float32)
    h = hsv[..., 0] * (360.0 / 255.0)
    s = hsv[..., 1] / 255.0
    v = hsv[..., 2] / 255.0
    green = (h > 50) & (h < 165)
    # 黄绿（60~110°）往青绿推 10~14°，越黄推得越多
    push = np.where(green, np.clip((115 - h) / 55.0, 0, 1) * 12.0 + 2.0, 0.0)
    h = h + push
    s = np.where(green, s * 0.78, s * 0.88)
    v = np.where(green, v * 0.94, v)
    s = np.minimum(s, 0.62)
    hsv2 = np.stack([(h % 360) * (255.0 / 360.0), s * 255, v * 255], -1)
    out = Image.fromarray(np.clip(hsv2 + 0.5, 0, 255).astype(np.uint8), "HSV").convert("RGB")
    if has_a:
        out.putalpha(alpha)
    return out


def quantize(im: Image.Image) -> Image.Image:
    """无抖动调色板量化。调色板只用可见像素拟合，透明背景色不占调色板槽位。"""
    w, h = im.size
    n = 12 if w * h <= 32 * 32 else (20 if w * h <= 96 * 96 else 28)
    rgb = im.convert("RGB")
    m = visible_mask(im)
    vis = np.asarray(rgb)[m]
    if len(vis) == 0:
        return im
    strip = Image.fromarray(vis.reshape(1, -1, 3), "RGB")
    pal = strip.quantize(min(n, len(vis)), method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    q = rgb.quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB")
    if im.mode == "RGBA":
        q.putalpha(im.getchannel("A"))
    return q


def scale_value(im: Image.Image, k: float) -> Image.Image:
    a = np.asarray(im).astype(np.float32)
    a[..., :3] *= k
    return Image.fromarray(np.clip(a + 0.5, 0, 255).astype(np.uint8), im.mode)


def main() -> None:
    report = json.loads(Path(sys.argv[1]).read_text())
    manifest: dict[str, str] = json.loads(MANIFEST.read_text()) if MANIFEST.exists() else {}
    done = set()
    rows = []
    skipped = 0
    for key, e in sorted(report.items()):
        tri = e["triplanar"] or "@tri" in key
        p = res_to_path(e["tex"])
        if not p.exists() or p.name in done or p.name.endswith(SKIP_SUFFIXES):
            continue
        group = siblings(p)
        if all(manifest.get(q.name) == sha256(q) for q in group):
            # 这组贴图上次已经处理过且没被改动：跳过，保证重复运行不会二次褪色/二次缩放
            done.update(q.name for q in group)
            skipped += 1
            continue
        ratio = e["m_per_px"] / TARGET
        w, h = Image.open(p).size
        # 三平面贴图只调色，密度由代码里的 uv1_scale 统一
        resample = not tri and not (KEEP_LO <= ratio <= KEEP_HI)
        step = 2 ** round(math.log2(ratio)) if resample else 1
        nw, nh = max(2, int(w * step)), max(2, int(h * step))
        for q in group:
            done.add(q.name)
            im = Image.open(q)
            src = im.copy()
            k = kind_of(q)
            if resample:
                if im.mode == "RGBA" or "A" in im.getbands():
                    im = resize_rgba(im, (nw, nh), ratio > 1)
                else:
                    im = resize_plain(im, (nw, nh), ratio > 1, k)
            if k == "albedo":
                if resample and ratio < 1:
                    im = restore_contrast(src, im)
                elif resample and ratio > 1:
                    im = add_grain(im)
                im = grade(im)
                if q.name in VALUE_SCALE:
                    im = scale_value(im, VALUE_SCALE[q.name])
                im = quantize(im)
            elif k == "emission":
                im = quantize(im)
            im.save(q, optimize=True)
            manifest[q.name] = sha256(q)
        rows.append((p.name, w, h, nw, nh, ratio))
    MANIFEST.write_text(json.dumps(dict(sorted(manifest.items())), indent=2) + "\n")
    for r in rows:
        print("%-52s %4dx%-4d -> %4dx%-4d (was %.2fx)" % r)
    print(f"processed {len(rows)} texture sets, skipped {skipped} already processed")


if __name__ == "__main__":
    main()
