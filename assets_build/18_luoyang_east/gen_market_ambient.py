#!/usr/bin/env python3
"""洛阳东市市井环境声原创 CC0 物理建模合成脚本（看板 #20）。

输出：demos/godot-cuihu/assets/audio/ambient/ambient_luoyang_market.ogg
规格：44100 Hz 立体声、< 400 KB、无缝循环（loop_edge_delta < 0.02）。
构成：
  1. 温暖柔和的市井人声嗡鸣（多层周期带通粉红噪声 + 慢速对话共振峰包络 260–1150 Hz）
  2. 轻柔秋日街巷微风底衬（低频丝绒噪声）
  3. 稀疏竹梆轻敲（模态双音共振 920 Hz / 1380 Hz，周期卷绕无缝）
  4. 远处茶碗轻碰声（瓷器高频短模态泛音 2450 Hz / 3680 Hz / 5120 Hz，极柔和）
"""
from __future__ import annotations

import json
import os
import subprocess
import tempfile
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

REPO = Path(__file__).resolve().parents[2]
AUDIO_DIR = REPO / "demos" / "godot-cuihu" / "assets" / "audio"
OUT_OGG = AUDIO_DIR / "ambient" / "ambient_luoyang_market.ogg"
MANIFEST_PATH = AUDIO_DIR / "audio_manifest.json"

SR = 44100
DUR = 14.0
N = int(SR * DUR)
RNG = np.random.default_rng(20261221)


def periodic_pink_noise(n: int, rng: np.random.Generator) -> np.ndarray:
    """在频域直接生成严格首尾周期的粉红噪声。"""
    spec = np.zeros(n // 2 + 1, dtype=np.complex128)
    freqs = np.arange(1, n // 2 + 1)
    amp = 1.0 / np.sqrt(freqs)
    phase = rng.uniform(0.0, 2.0 * np.pi, size=len(freqs))
    spec[1:] = amp * (np.cos(phase) + 1j * np.sin(phase))
    x = np.fft.irfft(spec, n=n)
    x /= max(np.std(x), 1e-8)
    return x.astype(np.float64)


def bandpass_circular(x: np.ndarray, lo_hz: float, hi_hz: float, order: int = 3) -> np.ndarray:
    """双向圆周带通滤波（通过拼接首尾再裁剪消除边界瞬态）。"""
    sos = signal.butter(order, [lo_hz / (SR * 0.5), hi_hz / (SR * 0.5)], btype="bandpass", output="sos")
    pad = min(len(x), SR * 2)
    ext = np.concatenate([x[-pad:], x, x[:pad]])
    y = signal.sosfiltfilt(sos, ext)
    return y[pad:pad + len(x)]


def lowpass_circular(x: np.ndarray, hi_hz: float, order: int = 3) -> np.ndarray:
    sos = signal.butter(order, hi_hz / (SR * 0.5), btype="lowpass", output="sos")
    pad = min(len(x), SR * 2)
    ext = np.concatenate([x[-pad:], x, x[:pad]])
    y = signal.sosfiltfilt(sos, ext)
    return y[pad:pad + len(x)]


def add_wrapped(buf: np.ndarray, start_idx: int, grain: np.ndarray, pan: float) -> None:
    """把事件粒按圆周卷绕叠加到立体声缓冲中，确保无缝循环。"""
    g_len = len(grain)
    l_gain = np.cos((pan * 0.5 + 0.5) * np.pi * 0.5)
    r_gain = np.sin((pan * 0.5 + 0.5) * np.pi * 0.5)
    idx = (start_idx + np.arange(g_len)) % len(buf)
    buf[idx, 0] += grain * l_gain
    buf[idx, 1] += grain * r_gain


def synth_bamboo_clapper(f0: float, dur_s: float = 0.22) -> np.ndarray:
    t = np.arange(int(SR * dur_s)) / SR
    # 实木竹梆：基频 + 略不协和泛音 + 极短敲击木屑噪声
    sig = (
        0.65 * np.sin(2.0 * np.pi * f0 * t) * np.exp(-t * 28.0)
        + 0.35 * np.sin(2.0 * np.pi * (f0 * 1.52) * t) * np.exp(-t * 42.0)
        + 0.18 * np.sin(2.0 * np.pi * (f0 * 2.38) * t) * np.exp(-t * 68.0)
    )
    attack = np.minimum(1.0, t / 0.002)
    noise_hit = RNG.standard_normal(len(t)) * np.exp(-t * 140.0) * 0.22
    return (sig * attack + noise_hit) * 0.45


def synth_teacup_clink(base_f: float, dur_s: float = 0.36) -> np.ndarray:
    t = np.arange(int(SR * dur_s)) / SR
    sig = (
        0.55 * np.sin(2.0 * np.pi * base_f * t) * np.exp(-t * 14.0)
        + 0.32 * np.sin(2.0 * np.pi * (base_f * 1.49) * t) * np.exp(-t * 21.0)
        + 0.18 * np.sin(2.0 * np.pi * (base_f * 2.08) * t) * np.exp(-t * 32.0)
    )
    attack = np.minimum(1.0, t / 0.0015)
    return sig * attack * 0.22


def build_market_ambient() -> np.ndarray:
    t = np.arange(N) / SR
    stereo = np.zeros((N, 2), dtype=np.float64)

    # 1. 柔和秋风底衬（< 420 Hz）
    for ch in range(2):
        wind = lowpass_circular(periodic_pink_noise(N, RNG), 380.0, order=2)
        swell = 0.72 + 0.28 * np.sin(2.0 * np.pi * (1.0 / DUR) * t + ch * 1.4)
        stereo[:, ch] += wind * swell * 0.16

    # 2. 多层温暖市井人声嗡鸣（模拟远处交谈声波共振峰：280-520Hz, 500-900Hz, 850-1350Hz）
    bands = [
        (260.0, 510.0, 0.20, 2, 0.3),
        (480.0, 880.0, 0.14, 3, 1.8),
        (820.0, 1320.0, 0.08, 4, 3.1),
    ]
    for lo, hi, gain, cyc_k, ph in bands:
        for ch in range(2):
            src = bandpass_circular(periodic_pink_noise(N, RNG), lo, hi, order=3)
            # 慢速起伏的市井人潮语流包络（严格整数周期确保无缝衔接）
            env = (
                0.56
                + 0.24 * np.sin(2.0 * np.pi * cyc_k * t / DUR + ph + ch * 0.9)
                + 0.15 * np.sin(2.0 * np.pi * (cyc_k * 2 + 1) * t / DUR + ph * 1.7 - ch * 0.6)
                + 0.08 * np.sin(2.0 * np.pi * (cyc_k * 5 + 2) * t / DUR + ch * 1.3)
            )
            env = np.clip(env, 0.15, 1.15)
            stereo[:, ch] += src * env * gain

    # 3. 几组极其轻柔的远距脚步/叫卖语调模糊起伏（低通包裹避免刺耳）
    for _ in range(18):
        ev_t = float(RNG.uniform(0.0, DUR))
        ev_dur = float(RNG.uniform(0.28, 0.72))
        en = int(ev_dur * SR)
        et = np.arange(en) / SR
        noise_seg = RNG.standard_normal(en)
        f_lo = float(RNG.uniform(290.0, 520.0))
        f_hi = f_lo + float(RNG.uniform(220.0, 420.0))
        sos = signal.butter(3, [f_lo / (SR * 0.5), f_hi / (SR * 0.5)], btype="bandpass", output="sos")
        murmur = signal.sosfiltfilt(sos, noise_seg)
        win = np.hanning(en)
        grain = murmur * win * float(RNG.uniform(0.06, 0.11))
        add_wrapped(stereo, int(ev_t * SR), grain, float(RNG.uniform(-0.78, 0.78)))

    # 4. 稀疏竹梆（卖点心/小贩轻敲两下或单下）
    for beat_t, f0, pan in [(2.15, 920.0, 0.35), (2.42, 1080.0, 0.35), (8.60, 880.0, -0.42), (11.45, 960.0, 0.55)]:
        grain = synth_bamboo_clapper(f0) * 0.42
        add_wrapped(stereo, int(beat_t * SR), grain, pan)

    # 5. 远处清茗茶楼瓷碗轻碰
    for cup_t, f0, pan in [(1.10, 2480.0, -0.25), (4.85, 2720.0, 0.48), (6.30, 2320.0, -0.52), (10.15, 2610.0, 0.22), (12.80, 2860.0, -0.30)]:
        grain = synth_teacup_clink(f0) * 0.46
        add_wrapped(stereo, int(cup_t * SR), grain, pan)

    # 所有底噪、滤波、包络与事件均严格周期卷绕，仅对最后 64 点做极微弱平滑消除量化/Vorbis 接缝尖峰
    k = 64
    w = np.linspace(0.0, 1.0, k)[:, None]
    mid = 0.5 * (stereo[0:1] + stereo[-1:])
    stereo[:k] = mid * (1.0 - w) + stereo[:k] * w
    stereo[-k:] = stereo[-k:] * (1.0 - w) + mid * w

    # 归一化：柔和温暖的市井环境底噪（RMS 约 -22.5 dBFS，peak <= -6.0 dBFS）
    rms = float(np.sqrt(np.mean(stereo ** 2)))
    target_rms = 10.0 ** (-22.5 / 20.0)
    stereo *= target_rms / max(rms, 1e-8)
    peak = float(np.max(np.abs(stereo)))
    max_peak = 10.0 ** (-6.0 / 20.0)
    if peak > max_peak:
        stereo *= max_peak / peak
    return np.clip(stereo, -0.99, 0.99)


def main() -> None:
    OUT_OGG.parent.mkdir(parents=True, exist_ok=True)
    audio = build_market_ambient()
    sf.write(str(OUT_OGG), audio, SR, format="OGG", subtype="VORBIS")

    # 读回 OGG 验证各项指标
    ogg_data, ogg_sr = sf.read(OUT_OGG, always_2d=True)
    edge_delta = float(np.max(np.abs(audio[0] - audio[-1])))
    ogg_edge_delta = float(np.max(np.abs(ogg_data[0] - ogg_data[-1])))
    rms_db = 20.0 * np.log10(max(float(np.sqrt(np.mean(audio ** 2))), 1e-9))
    peak_db = 20.0 * np.log10(max(float(np.max(np.abs(audio))), 1e-9))
    nbytes = OUT_OGG.stat().st_size
    dur_actual = round(len(ogg_data) / ogg_sr, 2)
    print(f"[market_audio] path={OUT_OGG} sr={ogg_sr} ch={ogg_data.shape[1]} dur={dur_actual}s bytes={nbytes} ({nbytes/1024:.1f}KB) rms={rms_db:.2f}dB peak={peak_db:.2f}dB edge_delta={edge_delta:.5f} ogg_edge_delta={ogg_edge_delta:.5f}")
    assert ogg_sr == 44100 and ogg_data.shape[1] == 2
    assert nbytes < 400 * 1024, f"too large: {nbytes}"
    assert max(edge_delta, ogg_edge_delta) < 0.02, f"seam too large: pcm={edge_delta} ogg={ogg_edge_delta}"

    # 同步登记至 audio_manifest.json（幂等替换/追加）
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    assets = [a for a in manifest["assets"] if a.get("id") != "amb_luoyang_market"]
    assets.append({
        "id": "amb_luoyang_market",
        "category": "ambient",
        "res_path": "res://assets/audio/ambient/ambient_luoyang_market.ogg",
        "filename": "ambient/ambient_luoyang_market.ogg",
        "format": "OGG",
        "loop": True,
        "sample_rate": 44100,
        "channels": 2,
        "duration_sec": dur_actual,
        "bytes": nbytes,
        "peak_dbfs": round(peak_db, 2),
        "rms_dbfs": round(rms_db, 2),
        "loop_edge_delta": round(edge_delta, 5),
        "algorithm": "周期带通粉红噪声多层语流共振峰 + 柔风底衬 + 稀疏模态竹梆与茶碗轻碰",
        "description": "洛阳东市市井环境声（14.0s）",
        "license": "CC0-1.0 (Project Original Physical-Modeling Synthesis)",
    })
    manifest["assets"] = assets
    manifest["asset_count"] = len(assets)
    manifest["total_bytes"] = sum(int(a["bytes"]) for a in assets)
    MANIFEST_PATH.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"[market_audio] updated manifest asset_count={manifest['asset_count']} total_bytes={manifest['total_bytes']}")


if __name__ == "__main__":
    main()
