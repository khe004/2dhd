#!/usr/bin/env python3
"""把 Kai 用 Lyria 4 生成的原稿处理成游戏里的循环配乐。

  python3 build_bgm.py find <原稿>              列出候选循环点
  python3 build_bgm.py build <原稿目录> [id]    按 tracks.json 出 OGG，并更新 audio_manifest.json

只依赖 numpy 和 ffmpeg。原稿不进仓库。
"""
import json
import re
import subprocess
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
AUDIO = HERE.parents[1] / "demos/godot-cuihu/assets/audio"
SR = 48000
PEAK_DBTP = -1.5
SOURCE_NOTE = "Kai 用 Google Lyria 4 生成（AI 生成，不属于本项目的 CC0 合成素材）"


def decode(path: Path, channels: int = 2, sr: int = SR) -> np.ndarray:
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(path), "-map", "0:a:0", "-f", "f32le", "-ac", str(channels), "-ar", str(sr), "-"],
        capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, channels).astype(np.float64)


def loudness(x: np.ndarray) -> tuple[float, float]:
    """整体响度（LUFS）和真峰值（dBTP）。"""
    out = subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostats", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
         "-af", "ebur128=peak=true", "-f", "null", "-"],
        input=x.astype(np.float32).tobytes(), capture_output=True, check=True).stderr.decode()
    tail = out[out.rindex("Summary:"):]
    return (float(re.search(r"I:\s+(-?[\d.]+)", tail)[1]), float(re.search(r"Peak:\s+(-?[\d.]+)", tail)[1]))


def limit(x: np.ndarray, ceiling: float) -> np.ndarray:
    """前视限幅：只压住个别鼓点的峰值，前后各 5 毫秒平滑，不改整体动态。"""
    need = np.minimum(1.0, ceiling / np.maximum(np.abs(x).max(1), 1e-9))
    reach = round(0.005 * SR)
    low = np.pad(need, reach, mode="edge")
    span = 1
    while span < 2 * reach + 1:  # 滑动最小值，窗口逐次加倍
        step = min(span, 2 * reach + 1 - span)
        low = np.minimum(low[:-step], low[step:])
        span += step
    kernel = np.hanning(2 * reach + 3)[1:-1]
    smooth = np.convolve(np.pad(low, reach, mode="edge"), kernel / kernel.sum(), "valid")
    return x * np.minimum(smooth, need)[:, None]


def features(mono: np.ndarray, sr: int, hop: int, n: int = 4096) -> np.ndarray:
    count = (len(mono) - n) // hop
    win = np.hanning(n)
    freq = np.fft.rfftfreq(n, 1 / sr)
    use = (freq > 80) & (freq < 5000)
    note = np.round(69 + 12 * np.log2(freq[use] / 440)).astype(int)
    note -= note.min()
    rows = np.array([np.bincount(note, np.abs(np.fft.rfft(mono[i * hop:i * hop + n] * win))[use]) for i in range(count)])
    rows = np.log1p(rows * 2)
    onset = np.maximum(np.diff(rows, axis=0, prepend=rows[:1]), 0).sum(1)
    onset = (onset - onset.mean()) / onset.std()
    f = np.hstack([rows - rows.mean(1, keepdims=True), onset[:, None] * 3])
    return f / (np.linalg.norm(f, axis=1, keepdims=True) + 1e-9)


def find(path: Path) -> None:
    sr, hop = 22050, 441
    mono = decode(path, 1, sr)[:, 0]
    level = np.sqrt(np.convolve(mono ** 2, np.ones(sr) / sr, "same"))
    loud = np.flatnonzero(level > np.median(level) * 0.35)
    first, last = loud[0] / sr, loud[-1] / sr
    f = features(mono, sr, hop)
    half, found = 100, []
    for lag in range(int((last - first) * 0.45 * sr / hop), len(f) - 2 * half):
        same = np.convolve((f[:-lag] * f[lag:]).sum(1), np.ones(2 * half) / (2 * half), "valid")
        for i in np.argsort(-same)[:5]:
            a = (i + half) * hop / sr
            b = a + lag * hop / sr
            if a > first + 2 and b < last - 2:
                found.append((same[i], a, b))
    found.sort(reverse=True)
    kept: list[tuple[float, float, float]] = []
    for item in found:
        if all(abs(item[1] - k[1]) > 1.5 or abs(item[2] - k[2]) > 1.5 for k in kept):
            kept.append(item)
        if len(kept) == 12:
            break
    print("有声部分 %.2f 到 %.2f 秒" % (first, last))
    for score, a, b in kept:
        print("相似度 %.3f  loop_a=%.2f  loop_b=%.2f  循环 %.1f 秒" % (score, a, b, b - a))


def build(source_dir: Path, only: str) -> None:
    manifest_path = AUDIO / "audio_manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    tracks = [t for t in json.loads((HERE / "tracks.json").read_text(encoding="utf-8"))["tracks"] if only in ("", t["id"])]
    if not tracks:
        sys.exit("tracks.json 里没有 %s" % only)
    for t in tracks:
        src = decode(source_dir / t["source"])
        s, a, b, n = (round(t[k] * SR) for k in ("start", "loop_a", "loop_b", "fade"))
        if not (0 <= s <= a < b <= len(src) and 0 <= n <= min(a, b - a)):
            sys.exit("%s：循环点不合理，要满足 0 <= start <= loop_a < loop_b <= 原稿长度，fade 在 0 到 min(loop_a, loop_b - loop_a) 之间" % t["id"])
        # 结尾最后 fade 秒换成循环起点之前的那一段，跳回去时就接着原来的演奏往下走
        out = src[s:b].copy()
        if n > 0:
            mix = 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, n))[:, None]
            out[-n:] = src[b - n:b] * (1 - mix) + src[a - n:a] * mix
        head = round(0.01 * SR)
        if a - s >= head:  # 从头循环的曲子开头不能淡入，不然每圈都会陷一下
            out[:head] *= np.linspace(0, 1, head)[:, None]
        lufs, peak = loudness(out)
        gain = t["lufs"] - lufs
        if t.get("limit"):
            out = limit(out * 10 ** (gain / 20), 10 ** ((PEAK_DBTP - 0.3) / 20))
        else:
            gain = min(gain, PEAK_DBTP - peak)
            out *= 10 ** (gain / 20)
        lufs, peak = loudness(out)
        ogg = AUDIO / "bgm" / (t["id"] + ".ogg")
        subprocess.run(
            ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-",
             "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "5", str(ogg)],
            input=out.astype(np.float32).tobytes(), check=True)
        loop_offset = round((a - s) / SR, 4)
        imp = ogg.with_name(ogg.name + ".import")
        if imp.exists():
            text = re.sub(r"(?m)^loop=.*$", "loop=true", imp.read_text(encoding="utf-8"))
            imp.write_text(re.sub(r"(?m)^loop_offset=.*$", "loop_offset=%s" % loop_offset, text), encoding="utf-8")
            print("  循环起点写进了 .import，记得再跑一次 godot --headless --import")
        else:
            print("  新曲子：先跑一次 godot --headless --import 生成 .import，再重跑本脚本写入循环起点")
        entry = {
            "id": t["id"], "category": "bgm",
            "res_path": "res://assets/audio/bgm/%s.ogg" % t["id"], "filename": "bgm/%s.ogg" % t["id"],
            "format": "OGG", "loop": True, "loop_offset_sec": loop_offset,
            "sample_rate": SR, "channels": 2, "duration_sec": round(len(out) / SR, 3), "bytes": ogg.stat().st_size,
            "peak_dbfs": round(20 * np.log10(np.abs(out).max()), 2),
            "rms_dbfs": round(20 * np.log10(np.sqrt((out ** 2).mean())), 2),
            "algorithm": "assets_build/141_scene_bgm/build_bgm.py：剪头尾、对齐循环点、统一响度",
            "description": t["description"], "license": SOURCE_NOTE,
        }
        assets = [x for x in manifest["assets"] if x["id"] != t["id"]]
        at = max(i for i, x in enumerate(assets) if x["category"] == "bgm") + 1
        manifest["assets"] = assets[:at] + [entry] + assets[at:]
        print("%s  %.1f 秒，循环起点 %.4f 秒，%.1f LUFS，真峰值 %.1f dBTP，%d KB" % (
            t["id"], len(out) / SR, entry["loop_offset_sec"], lufs, peak, entry["bytes"] // 1024))
    manifest["license"] = "逐条见 assets[].license：程序合成的是 CC0-1.0，配乐里 Lyria 4 生成的单独注明"
    manifest["asset_count"] = len(manifest["assets"])
    manifest["total_bytes"] = sum(x["bytes"] for x in manifest["assets"])
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    if len(sys.argv) >= 3 and sys.argv[1] == "find":
        find(Path(sys.argv[2]))
    elif len(sys.argv) >= 3 and sys.argv[1] == "build":
        build(Path(sys.argv[2]), sys.argv[3] if len(sys.argv) > 3 else "")
    else:
        sys.exit(__doc__)
