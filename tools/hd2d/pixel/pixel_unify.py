#!/usr/bin/env python3
"""HD-2D 场景贴图像素密度统一 + 国风低饱和调色（通用版）。

来源：2dhd 项目任务 #1（assets_build/10_pixel_unify/pixel_unify.py），去掉了项目路径和贴图名硬编码。

输入是引擎实测的密度报告 JSON（Godot 里用 tools/hd2d/godot/pixel_density_audit.gd 导出）：
  {"<key>": {"tex": "res://.../foo_albedo.png", "m_per_px": 0.004, "triplanar": false, ...}, ...}

对每张 UV 贴图：
  1. 按实测"米/像素"以 2 的整数次幂重采样到 --target（默认 0.0175 m/px，= 角色精灵 PIXEL_SIZE）。
     缩小 = 整块平均 + 拉回对比；放大 = 最近邻 + 1px 颗粒。同名 _normal/_roughness/_emission 一起缩放保证对齐。
  2. albedo 调色：黄绿推青绿、压饱和（<=0.62）、绿色 x0.78，再按 12/20/28 色无抖动量化。
三平面贴图只调色，密度交给引擎里的 uv1_scale（见 playbook 01 篇）。

幂等：处理结果的 sha256 记在 --manifest 里，重复运行跳过已处理的贴图组。

用法：
  godot --headless --path <proj> -- --dump-pixel-density=/tmp/d.json
  python3 tools/hd2d/pixel/pixel_unify.py /tmp/d.json --root <proj> \
      --manifest assets_build/pixel_unify_processed.json --skip shop_sign_albedo.png
  加 --dry-run 只打印计划不写文件。
"""
import argparse
import hashlib
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image

def sha256(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def visible_mask(im: Image.Image) -> np.ndarray:
    """可见像素掩膜：RGBA 只取 A>=128（透明背景不参与统计和调色板），其他全可见。"""
    if im.mode == "RGBA":
        return np.asarray(im.getchannel("A")) >= 128
    return np.ones((im.size[1], im.size[0]), bool)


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


def add_grain(im: Image.Image, amount: float = 0.07, seed: int = 7) -> Image.Image:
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
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("report", help="引擎导出的像素密度报告 JSON")
    ap.add_argument("--root", required=True, help="Godot 工程根目录（res:// 指向这里）")
    ap.add_argument("--target", type=float, default=0.0175, help="目标 米/贴图像素（默认 0.0175）")
    ap.add_argument("--keep-lo", type=float, default=0.71, help="比值在 [keep-lo, keep-hi] 内只调色不缩放")
    ap.add_argument("--keep-hi", type=float, default=1.41)
    ap.add_argument("--grain", type=float, default=0.07, help="放大后补的 1px 颗粒强度")
    ap.add_argument("--skip", nargs="*", default=[], help="豁免的贴图文件名（如招牌文字）")
    ap.add_argument("--value-scale", nargs="*", default=[], metavar="FILE=K", help="个别贴图明度修正，按完整文件名匹配，如 prop_crate_albedo.png=0.72")
    ap.add_argument("--no-grade", action="store_true", help="只统一密度，不调色不量化")
    ap.add_argument("--manifest", default=None, help="处理记录（默认放在报告旁边 processed.json）")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    root = Path(args.root).resolve()
    manifest_path = Path(args.manifest) if args.manifest else Path(args.report).with_name("processed.json")
    value_scale = {k: float(v) for k, v in (s.split("=", 1) for s in args.value_scale)}
    skip = set(args.skip)

    report = json.loads(Path(args.report).read_text())
    manifest: dict[str, str] = json.loads(manifest_path.read_text()) if manifest_path.exists() else {}
    done: set[str] = set()
    rows = []
    skipped = 0
    for key, e in sorted(report.items()):
        tri = e.get("triplanar", False) or "@tri" in key
        p = root / e["tex"].replace("res://", "")
        if not p.exists() or p.name in done or p.name in skip:
            continue
        group = siblings(p)
        if all(manifest.get(q.name) == sha256(q) for q in group):
            done.update(q.name for q in group)
            skipped += 1
            continue
        ratio = e["m_per_px"] / args.target
        w, h = Image.open(p).size
        resample = not tri and not (args.keep_lo <= ratio <= args.keep_hi)
        step = 2 ** round(math.log2(ratio)) if resample else 1
        nw, nh = max(2, int(w * step)), max(2, int(h * step))
        rows.append((p.name, w, h, nw, nh, ratio))
        if args.dry_run:
            done.update(q.name for q in group)
            continue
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
                    im = add_grain(im, args.grain)
                if not args.no_grade:
                    im = grade(im)
                if q.name in value_scale:
                    im = scale_value(im, value_scale[q.name])
                if not args.no_grade:
                    im = quantize(im)
            elif k == "emission" and not args.no_grade:
                im = quantize(im)
            im.save(q, optimize=True)
            manifest[q.name] = sha256(q)
    if not args.dry_run:
        manifest_path.parent.mkdir(parents=True, exist_ok=True)
        manifest_path.write_text(json.dumps(dict(sorted(manifest.items())), indent=2) + "\n")
    for r in rows:
        print("%-52s %4dx%-4d -> %4dx%-4d (was %.2fx)" % r)
    verb = "would process" if args.dry_run else "processed"
    print(f"{verb} {len(rows)} texture sets, skipped {skipped} already processed")


if __name__ == "__main__":
    main()
