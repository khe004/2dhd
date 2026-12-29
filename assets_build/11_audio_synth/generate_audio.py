#!/usr/bin/env python3
"""
原创国风物理建模音频合成管线（100% 自产，CC0-1.0 等价无版权隐患）
================================================================
为《江湖武侠 HD-2D》（demos/godot-cuihu）生成：
  1. 3 首五声音阶无缝循环配乐（OGG Vorbis）：江南探索 / 中原探索 / 古筝琵琶战斗
  2. 7 层无缝循环环境声景（OGG Vorbis）：湖水 / 夏蝉 / 松竹微风 / 细雨打荷 / 落雪静谧 / 疾风骤雨 / 中原晨钟暮鼓
  3. 11 个清脆有层次的战斗与交互音效（WAV 16-bit PCM）：剑啸 / 轻击 / 重击绝式 / 格挡 / 运功 / 脚步 / 品茶 / UI悬停 / UI确认 / 开战 / 胜利

核心算法：
  - Karplus-Strong 分数延迟拨弦物理建模（模拟古筝、琵琶、古琴）
  - 泛音包络与呼吸噪声叠加（模拟洞箫/丝竹铺底）
  - 模态共振衰减（模拟编钟、古寺铜钟、磬与瓷杯）
  - 膜振动俯仰扫频（模拟堂鼓与轻击闷响）
  - 粉红噪声多频带动态滤波 + 随机水滴/雨滴/蝉鸣调制颗粒（模拟自然环境声）
  - 循环缓冲尾首叠合（circular wrap）确保 BGM/环境音零咔哒无缝循环

用法：
  python3 assets_build/11_audio_synth/generate_audio.py
"""

from __future__ import annotations

import json
import math
import sys
import os
import wave
from dataclasses import dataclass
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
import soundfile as sf
from scipy import signal

SR = 44100
SEED = 20261220

REPO_ROOT = Path(__file__).resolve().parents[2]
AUDIO_ROOT = REPO_ROOT / "demos" / "godot-cuihu" / "assets" / "audio"
BGM_DIR = AUDIO_ROOT / "bgm"
AMB_DIR = AUDIO_ROOT / "ambient"
SFX_DIR = AUDIO_ROOT / "sfx"
MANIFEST_PATH = AUDIO_ROOT / "audio_manifest.json"

MAX_FILE_BYTES = 5 * 1024 * 1024

# 五声音阶 MIDI 转频率工具
NOTE_OFFSETS = {
    "C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3,
    "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8,
    "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11,
}


def note_hz(name: str) -> float:
    """将音名（如 'D4', 'A3', 'F#5'）转换为频率 Hz。"""
    if len(name) >= 2 and name[1] in ("#", "b"):
        pc, octave = name[:2], int(name[2:])
    else:
        pc, octave = name[:1], int(name[1:])
    midi = (octave + 1) * 12 + NOTE_OFFSETS[pc]
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))


def ensure_stereo(x: np.ndarray) -> np.ndarray:
    """转换为 (N, 2) float64 立体声数组。"""
    if x.ndim == 1:
        return np.stack([x, x], axis=1).astype(np.float64)
    return x.astype(np.float64)


def pan_mono(x: np.ndarray, pan: float = 0.0) -> np.ndarray:
    """等功率声像定位，pan ∈ [-1, 1]。"""
    p = np.clip(pan, -1.0, 1.0)
    angle = (p + 1.0) * (math.pi * 0.25)
    return np.stack([x * math.cos(angle), x * math.sin(angle)], axis=1)


def mix_add_wrap(buf: np.ndarray, clip: np.ndarray, start_sample: int, gain: float = 1.0) -> None:
    """循环混音累加：超出尾部的衰减自动卷绕回开头，确保无缝循环。"""
    n_buf = buf.shape[0]
    n_clip = clip.shape[0]
    if n_clip == 0:
        return
    start = start_sample % n_buf
    scaled = clip * gain
    first = min(n_clip, n_buf - start)
    buf[start:start + first] += scaled[:first]
    rem = n_clip - first
    if rem > 0:
        idx = np.arange(rem) % n_buf
        np.add.at(buf, idx, scaled[first:])


def mix_add_linear(buf: np.ndarray, clip: np.ndarray, start_sample: int, gain: float = 1.0) -> None:
    """非循环 SFX 线性混音累加。"""
    if start_sample >= buf.shape[0]:
        return
    end = min(buf.shape[0], start_sample + clip.shape[0])
    if end > start_sample:
        buf[start_sample:end] += clip[:end - start_sample] * gain


def butter_filter(x: np.ndarray, kind: str, cutoff, order: int = 2) -> np.ndarray:
    nyq = SR * 0.5
    if isinstance(cutoff, (tuple, list)):
        wn = [np.clip(cutoff[0] / nyq, 1e-4, 0.99), np.clip(cutoff[1] / nyq, 1e-4, 0.99)]
    else:
        wn = float(np.clip(cutoff / nyq, 1e-4, 0.99))
    sos = signal.butter(order, wn, btype=kind, output="sos")
    if x.ndim == 1:
        return signal.sosfilt(sos, x)
    return np.stack([signal.sosfilt(sos, x[:, c]) for c in range(x.shape[1])], axis=1)


def apply_loop_reverb(x: np.ndarray, wet: float = 0.22, decay: float = 0.42) -> np.ndarray:
    """循环友好型多抽头自然空间混响（使用循环移位，零边界突变）。"""
    out = x.copy()
    taps_l = [(int(SR * 0.037), 0.52), (int(SR * 0.071), 0.38), (int(SR * 0.131), 0.26), (int(SR * 0.213), 0.17)]
    taps_r = [(int(SR * 0.043), 0.50), (int(SR * 0.089), 0.36), (int(SR * 0.157), 0.24), (int(SR * 0.241), 0.16)]
    rev = np.zeros_like(x)
    for d, g in taps_l:
        rev[:, 0] += np.roll(x[:, 1], d) * g * decay
    for d, g in taps_r:
        rev[:, 1] += np.roll(x[:, 0], d) * g * decay
    rev = butter_filter(rev, "lowpass", 4200.0, order=2)
    rev = butter_filter(rev, "highpass", 110.0, order=1)
    # 再次卷绕轻微尾韵让空间更柔和
    rev2 = np.zeros_like(x)
    for d, g in [(int(SR * 0.311), 0.25), (int(SR * 0.419), 0.18)]:
        rev2[:, 0] += np.roll(rev[:, 0], d) * g
        rev2[:, 1] += np.roll(rev[:, 1], d) * g
    rev2 = butter_filter(rev2, "lowpass", 2800.0, order=1)
    return out * (1.0 - wet * 0.35) + (rev + rev2) * wet


def apply_linear_reverb(x: np.ndarray, wet: float = 0.20) -> np.ndarray:
    """SFX 用线性尾音混响。"""
    n = x.shape[0]
    rev = np.zeros_like(x)
    taps = [(int(SR * 0.023), 0.42), (int(SR * 0.049), 0.30), (int(SR * 0.083), 0.19), (int(SR * 0.127), 0.11)]
    for d, g in taps:
        if d < n:
            rev[d:, 0] += x[:n - d, 1] * g
            rev[d:, 1] += x[:n - d, 0] * g
    rev = butter_filter(rev, "lowpass", 3800.0, order=2)
    return x + rev * wet


def remove_dc_and_normalize(x: np.ndarray, target_rms_db: float, peak_ceiling_db: float = -1.2, soft_limit: bool = True) -> np.ndarray:
    """去直流偏置、按 RMS 标准化、柔和限幅防止削波。"""
    y = x - np.mean(x, axis=0, keepdims=True)
    rms = float(np.sqrt(np.mean(y ** 2))) + 1e-12
    target_rms = 10.0 ** (target_rms_db / 20.0)
    y = y * (target_rms / rms)
    ceiling = 10.0 ** (peak_ceiling_db / 20.0)
    if soft_limit:
        # 仅在接近 ceiling 时温和软压缩
        drive = 1.0 / ceiling
        peak = float(np.max(np.abs(y)))
        if peak > ceiling:
            y = np.tanh(y * drive * 0.92) / math.tanh(0.92) * ceiling
            peak2 = float(np.max(np.abs(y)))
            if peak2 > ceiling:
                y *= ceiling / peak2
    else:
        peak = float(np.max(np.abs(y)))
        if peak > ceiling:
            y *= ceiling / peak
    return y.astype(np.float32)


def make_pink_noise(n: int, rng: np.random.Generator) -> np.ndarray:
    """FFT 1/f 粉红噪声（自带周期连续性，适合无缝环境循环）。"""
    white = rng.standard_normal(n)
    spec = np.fft.rfft(white)
    freqs = np.fft.rfftfreq(n, d=1.0 / SR)
    scale = np.ones_like(freqs)
    scale[1:] = 1.0 / np.sqrt(freqs[1:])
    scale[0] = 0.0
    pink = np.fft.irfft(spec * scale, n=n)
    pink /= (np.std(pink) + 1e-12)
    return pink


def make_brown_noise(n: int, rng: np.random.Generator) -> np.ndarray:
    """FFT 1/f^2 红/棕噪声（自带周期连续性，适合低沉水浪与远雷）。"""
    white = rng.standard_normal(n)
    spec = np.fft.rfft(white)
    freqs = np.fft.rfftfreq(n, d=1.0 / SR)
    scale = np.ones_like(freqs)
    scale[1:] = 1.0 / np.maximum(freqs[1:], 1.0)
    scale[0] = 0.0
    br = np.fft.irfft(spec * scale, n=n)
    br /= (np.std(br) + 1e-12)
    return br


def circular_bandpass(x: np.ndarray, low_hz: float, high_hz: float, roll_hz: float = 0.25) -> np.ndarray:
    """零相位周期频域带通滤波，首尾绝对平滑无缝。"""
    n = len(x)
    spec = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(n, d=1.0 / SR)
    mask = np.zeros_like(freqs)
    low_w = max(low_hz * roll_hz, 8.0)
    high_w = max(high_hz * roll_hz, 15.0)
    lo_a, lo_b = max(0.0, low_hz - low_w), low_hz
    hi_a, hi_b = high_hz, high_hz + high_w
    in_pass = (freqs >= lo_b) & (freqs <= hi_a)
    mask[in_pass] = 1.0
    in_lo = (freqs >= lo_a) & (freqs < lo_b)
    if np.any(in_lo):
        mask[in_lo] = 0.5 * (1.0 - np.cos(math.pi * (freqs[in_lo] - lo_a) / max(lo_b - lo_a, 1e-6)))
    in_hi = (freqs > hi_a) & (freqs <= hi_b)
    if np.any(in_hi):
        mask[in_hi] = 0.5 * (1.0 + np.cos(math.pi * (freqs[in_hi] - hi_a) / max(hi_b - hi_a, 1e-6)))
    return np.fft.irfft(spec * mask, n=n)


def seamless_fade_edges(x: np.ndarray, fade_ms: float = 8.0) -> np.ndarray:
    """确保 SFX 首尾平滑归零，无爆音。"""
    n = x.shape[0]
    fade = min(int(SR * fade_ms / 1000.0), n // 4)
    y = x.copy()
    if fade > 0:
        w_in = np.linspace(0.0, 1.0, fade)
        w_out = np.linspace(1.0, 0.0, fade)
        if y.ndim == 2:
            y[:fade] *= w_in[:, None]
            y[-fade:] *= w_out[:, None]
        else:
            y[:fade] *= w_in
            y[-fade:] *= w_out
    return y


# ---------------------------------------------------------------------------
# 物理建模乐器合成器
# ---------------------------------------------------------------------------

def karplus_strong(
    freq: float,
    duration: float,
    rng: np.random.Generator,
    damping: float = 0.996,
    brightness: float = 0.55,
    pick_pos: float = 0.18,
    body_hz: float = 280.0,
    attack_soft: float = 0.004,
) -> np.ndarray:
    """
    扩展 Karplus-Strong 分数延迟拨弦模型：
      - pick_pos 梳状滤波模拟拨弦位置（古筝偏温润、琵琶偏近码清脆）
      - brightness 控制低通滤波系数的明暗
      - body_hz 共鸣腔微调模拟木质音箱
    """
    n = max(1, int(SR * duration))
    delay_f = max(2.0, SR / max(freq, 30.0) - 0.5)
    delay_i = int(delay_f)
    frac = delay_f - delay_i

    # 激励信号：带限噪声 + 轻微锯齿谐波脉冲
    exc = rng.uniform(-1.0, 1.0, delay_i + 2)
    # 低通预滤波控制拨片亮度
    alpha_exc = float(np.clip(brightness, 0.12, 0.95))
    exc_filt = np.zeros_like(exc)
    for i in range(1, len(exc)):
        exc_filt[i] = exc_filt[i - 1] + alpha_exc * (exc[i] - exc_filt[i - 1])
    # 拨弦位置梳状滤波
    comb_d = max(1, int(delay_i * np.clip(pick_pos, 0.06, 0.48)))
    exc_comb = exc_filt.copy()
    exc_comb[comb_d:] -= 0.72 * exc_filt[:-comb_d]
    exc_comb -= np.mean(exc_comb)
    exc_comb /= (np.max(np.abs(exc_comb)) + 1e-9)

    buf_len = delay_i + 2
    ring = np.zeros(buf_len, dtype=np.float64)
    ring[:len(exc_comb)] = exc_comb
    out = np.zeros(n, dtype=np.float64)

    # 低通阻尼系数（高频衰减更快）
    lp_a = 0.5 * (1.0 - np.clip(brightness, 0.05, 0.95)) + 0.18
    lp_a = float(np.clip(lp_a, 0.12, 0.48))
    prev = 0.0
    pos = 0
    for i in range(n):
        idx0 = (pos - delay_i) % buf_len
        idx1 = (pos - delay_i - 1) % buf_len
        delayed = ring[idx0] * (1.0 - frac) + ring[idx1] * frac
        filtered = (1.0 - lp_a) * delayed + lp_a * prev
        prev = delayed
        val = filtered * damping
        out[i] = ring[pos]
        ring[pos] = val
        pos = (pos + 1) % buf_len

    # 极短起音淡入避免拨弦咔哒，尾部自然淡出
    a_n = min(int(SR * attack_soft), n // 6)
    if a_n > 1:
        out[:a_n] *= np.linspace(0.0, 1.0, a_n)
    f_n = min(int(SR * 0.045), n // 4)
    if f_n > 1:
        out[-f_n:] *= np.linspace(1.0, 0.0, f_n)

    # 轻微木箱体共鸣叠加
    if body_hz > 60.0:
        body = butter_filter(out, "bandpass", (body_hz * 0.65, body_hz * 1.45), order=2)
        out = out * 0.86 + body * 0.28

    return out / (np.max(np.abs(out)) + 1e-9)


def guqin_note(freq: float, duration: float, rng: np.random.Generator, harmonic: bool = False, slide_from: float | None = None) -> np.ndarray:
    """古琴合成：泛音（清透空灵）或散音/按音（深沉吟揉滑音）。"""
    t = np.arange(int(SR * duration)) / SR
    if harmonic:
        # 泛音：纯净高次衰减，余韵悠长
        f_inst = np.full_like(t, freq)
        env = (1.0 - np.exp(-t * 180.0)) * np.exp(-t * 1.35)
        sig = (
            1.00 * np.sin(2.0 * math.pi * f_inst * t)
            + 0.22 * np.sin(2.0 * math.pi * 2.0 * f_inst * t) * np.exp(-t * 1.6)
            + 0.07 * np.sin(2.0 * math.pi * 3.0 * f_inst * t) * np.exp(-t * 2.8)
        ) * env
    else:
        # 按音：轻微滑音 + 慢速吟揉
        f_env = np.full_like(t, freq)
        if slide_from is not None:
            slide_curve = np.exp(-t * 7.5)
            f_env = freq + (slide_from - freq) * slide_curve
        # 吟揉 vibrato 在 0.25s 后浮现
        vib_amp = np.clip((t - 0.22) / 0.45, 0.0, 1.0) * 0.0045
        f_env = f_env * (1.0 + vib_amp * np.sin(2.0 * math.pi * 4.4 * t))
        phase = 2.0 * math.pi * np.cumsum(f_env) / SR
        env = (1.0 - np.exp(-t * 95.0)) * np.exp(-t * 0.92)
        tone = (
            1.00 * np.sin(phase)
            + 0.45 * np.sin(2.0 * phase) * np.exp(-t * 1.1)
            + 0.24 * np.sin(3.0 * phase) * np.exp(-t * 1.9)
            + 0.12 * np.sin(4.0 * phase) * np.exp(-t * 2.9)
            + 0.05 * np.sin(5.0 * phase) * np.exp(-t * 4.0)
        ) * env
        # 轻微蚕丝弦拨动摩擦瞬态
        pluck = butter_filter(rng.standard_normal(len(t)), "bandpass", (freq * 1.5, min(freq * 6.0, 7500.0)), order=2)
        pluck *= np.exp(-t * 38.0) * 0.18
        sig = tone + pluck
    return seamless_fade_edges(sig / (np.max(np.abs(sig)) + 1e-9), fade_ms=12.0)


def xiao_note(freq: float, duration: float, rng: np.random.Generator) -> np.ndarray:
    """洞箫/竹笛柔韵长音：温和正弦谐波 + 柔和气声。"""
    n = int(SR * duration)
    t = np.arange(n) / SR
    vib_depth = np.clip((t - 0.35) / 0.5, 0.0, 1.0) * 0.0055
    f_inst = freq * (1.0 + vib_depth * np.sin(2.0 * math.pi * 4.8 * t))
    phase = 2.0 * math.pi * np.cumsum(f_inst) / SR
    attack = 1.0 - np.exp(-t * 6.5)
    release = np.clip((duration - t) / min(0.55, duration * 0.32), 0.0, 1.0)
    env = attack * (release ** 1.4)
    tone = (
        1.00 * np.sin(phase)
        + 0.24 * np.sin(2.0 * phase)
        + 0.09 * np.sin(3.0 * phase)
        + 0.03 * np.sin(4.0 * phase)
    ) * env
    breath = butter_filter(rng.standard_normal(n), "bandpass", (max(freq * 0.85, 220.0), min(freq * 2.6, 5200.0)), order=2)
    breath *= env * 0.11
    sig = tone + breath
    return sig / (np.max(np.abs(sig)) + 1e-9)


def modal_bell(freq: float, duration: float, bright: float = 0.5, strike_hard: float = 0.5) -> np.ndarray:
    """模态共振金属钟/编钟/磬/瓷杯。"""
    n = int(SR * duration)
    t = np.arange(n) / SR
    ratios = [1.0, 2.003, 2.756, 3.91, 5.404]
    amps = [1.0, 0.48 * bright, 0.28 * bright, 0.16 * bright, 0.08 * bright]
    decays = [0.62, 1.05, 1.75, 2.8, 4.2]
    sig = np.zeros(n, dtype=np.float64)
    for r, a, d in zip(ratios, amps, decays):
        f = freq * r
        if f < SR * 0.45:
            sig += a * np.sin(2.0 * math.pi * f * t) * np.exp(-t * d * (0.75 + 0.5 / max(duration, 0.2)))
    # 锤击瞬态
    env_att = 1.0 - np.exp(-t * (120.0 + 380.0 * strike_hard))
    sig *= env_att
    return seamless_fade_edges(sig / (np.max(np.abs(sig)) + 1e-9), fade_ms=10.0)


def tanggu_hit(freq_start: float = 135.0, freq_end: float = 56.0, duration: float = 0.52, rng: np.random.Generator | None = None, stick: float = 0.25) -> np.ndarray:
    """中国堂鼓/战鼓：膜振动俯仰扫频 + 短促鼓槌瞬态。"""
    if rng is None:
        rng = np.random.default_rng(SEED)
    n = int(SR * duration)
    t = np.arange(n) / SR
    f = freq_end + (freq_start - freq_end) * np.exp(-t * 24.0)
    phase = 2.0 * math.pi * np.cumsum(f) / SR
    body = np.sin(phase) * np.exp(-t * 6.4) + 0.28 * np.sin(1.59 * phase) * np.exp(-t * 11.5)
    hit = butter_filter(rng.standard_normal(n), "bandpass", (220.0, 2100.0), order=2) * np.exp(-t * 42.0) * stick
    sig = body + hit
    return seamless_fade_edges(sig / (np.max(np.abs(sig)) + 1e-9), fade_ms=6.0)


def woodblock_hit(freq: float = 780.0, duration: float = 0.14) -> np.ndarray:
    """木鱼/梆子轻敲。"""
    n = int(SR * duration)
    t = np.arange(n) / SR
    sig = (
        np.sin(2.0 * math.pi * freq * t) * np.exp(-t * 36.0)
        + 0.42 * np.sin(2.0 * math.pi * freq * 1.48 * t) * np.exp(-t * 52.0)
    ) * (1.0 - np.exp(-t * 500.0))
    return seamless_fade_edges(sig / (np.max(np.abs(sig)) + 1e-9), fade_ms=3.0)


# ---------------------------------------------------------------------------
# 1. BGM 生成（3 首无缝循环五声乐段）
# ---------------------------------------------------------------------------

def build_bgm_jiangnan_explore() -> np.ndarray:
    """江南水乡探索 BGM：D 宫五声 (D E F# A B)，75 BPM，8 小节 25.6s 无缝循环。"""
    rng = np.random.default_rng(SEED + 101)
    bpm = 75.0
    beat = 60.0 / bpm  # 0.8s
    total_beats = 32
    total_sec = total_beats * beat  # 25.6s
    n = int(SR * total_sec)
    mix = np.zeros((n, 2), dtype=np.float64)

    # 古筝流水琶音伴奏（每小节 4 拍，8 组温润五声分解）
    chords = [
        ["D3", "A3", "D4", "E4", "F#4", "A4"],
        ["B2", "F#3", "B3", "D4", "E4", "F#4"],
        ["A2", "E3", "A3", "B3", "D4", "E4"],
        ["D3", "A3", "D4", "F#4", "A4", "B4"],
        ["E3", "B3", "E4", "F#4", "A4", "B4"],
        ["B2", "F#3", "A3", "D4", "E4", "F#4"],
        ["A2", "E3", "A3", "D4", "E4", "A4"],
        ["D3", "A3", "D4", "E4", "F#4", "A4"],
    ]
    arp_order = [0, 1, 2, 4, 3, 2, 5, 3]
    for bar_idx, chord in enumerate(chords):
        for step, ci in enumerate(arp_order):
            t_s = (bar_idx * 4.0 + step * 0.5) * beat
            if step == 0:
                # 微错开小扫弦增添古筝质感
                for sub_i in range(2):
                    hz = note_hz(chord[sub_i])
                    nd = karplus_strong(hz, 2.8, rng, damping=0.9968, brightness=0.46, pick_pos=0.22, body_hz=260.0)
                    mix_add_wrap(mix, pan_mono(nd, -0.35 + sub_i * 0.14), int((t_s + sub_i * 0.035) * SR), 0.19)
            hz = note_hz(chord[ci])
            nd = karplus_strong(hz, 2.4, rng, damping=0.9964, brightness=0.52, pick_pos=0.19, body_hz=290.0)
            pan = -0.38 + (ci / 5.0) * 0.42
            vel = 0.21 if step in (0, 4) else 0.14
            mix_add_wrap(mix, pan_mono(nd, pan), int(t_s * SR), vel)

    # 琵琶清雅主旋律（带轻柔轮指点缀）
    melody = [
        (0.0, "F#4", 1.5, False), (1.5, "A4", 0.5, False), (2.0, "B4", 1.0, True), (3.0, "A4", 1.0, False),
        (4.0, "F#4", 1.5, False), (5.5, "E4", 0.5, False), (6.0, "D4", 2.0, False),
        (8.0, "E4", 1.0, False), (9.0, "F#4", 1.0, False), (10.0, "A4", 1.5, True), (11.5, "F#4", 0.5, False),
        (12.0, "E4", 1.0, False), (13.0, "D4", 1.0, False), (14.0, "A4", 2.0, False),
        (16.0, "B4", 1.5, True), (17.5, "D5", 0.5, False), (18.0, "B4", 1.0, False), (19.0, "A4", 1.0, False),
        (20.0, "F#4", 1.0, False), (21.0, "A4", 1.0, False), (22.0, "E4", 2.0, False),
        (24.0, "F#4", 1.0, False), (25.0, "E4", 0.5, False), (25.5, "D4", 0.5, False), (26.0, "E4", 1.0, True), (27.0, "A3", 1.0, False),
        (28.0, "D4", 2.5, False), (30.5, "E4", 0.75, False), (31.25, "F#4", 0.75, False),
    ]
    for b_pos, nm, dur_b, lunzhi in melody:
        hz = note_hz(nm)
        t_s = b_pos * beat
        if lunzhi:
            # 轻巧琵琶轮指 4 颗
            for k in range(4):
                nd = karplus_strong(hz, 0.9, rng, damping=0.9935, brightness=0.70, pick_pos=0.14, body_hz=380.0, attack_soft=0.002)
                mix_add_wrap(mix, pan_mono(nd, 0.24), int((t_s + k * 0.085) * SR), 0.20 * (0.95 ** k))
        else:
            nd = karplus_strong(hz, max(1.6, dur_b * beat * 1.45), rng, damping=0.9955, brightness=0.66, pick_pos=0.15, body_hz=360.0, attack_soft=0.003)
            mix_add_wrap(mix, pan_mono(nd, 0.22), int(t_s * SR), 0.28)

    # 洞箫悠远长音铺底（柔和呼吸感）
    xiao_phrases = [
        (0.0, "A4", 3.6), (4.0, "F#4", 3.6),
        (8.0, "E4", 3.6), (12.0, "D4", 3.6),
        (16.0, "B4", 3.6), (20.0, "A4", 3.6),
        (24.0, "E4", 3.6), (28.0, "D4", 3.8),
    ]
    for b_pos, nm, dur_b in xiao_phrases:
        nd = xiao_note(note_hz(nm), dur_b * beat, rng)
        mix_add_wrap(mix, pan_mono(nd, -0.14), int(b_pos * beat * SR), 0.14)

    mix = apply_loop_reverb(mix, wet=0.28, decay=0.45)
    return remove_dc_and_normalize(mix, target_rms_db=-17.5, peak_ceiling_db=-1.5)


def build_bgm_zhongyuan_explore() -> np.ndarray:
    """中原腹地探索 BGM：C 羽/商五声 (C D F G A)，60 BPM，6 小节 24.0s 无缝循环（古琴 + 编钟 + 低鼓）。"""
    rng = np.random.default_rng(SEED + 202)
    bpm = 60.0
    beat = 60.0 / bpm  # 1.0s
    total_beats = 24
    n = int(SR * total_beats * beat)
    mix = np.zeros((n, 2), dtype=np.float64)

    # 古琴低沉主线（散音 + 按音吟揉）
    qin_notes = [
        (0.0, "C3", 4.5, False, None),
        (3.5, "G3", 3.0, False, "F3"),
        (6.0, "A3", 2.5, False, None),
        (8.0, "D3", 4.5, False, "C3"),
        (11.5, "F3", 2.8, False, None),
        (14.0, "G3", 3.2, False, "A3"),
        (16.0, "C3", 4.0, False, None),
        (19.0, "D4", 3.0, False, "C4"),
        (21.5, "G3", 3.2, False, None),
    ]
    for b_pos, nm, dur_s, harm, slide in qin_notes:
        nd = guqin_note(note_hz(nm), dur_s, rng, harmonic=harm, slide_from=note_hz(slide) if slide else None)
        mix_add_wrap(mix, pan_mono(nd, -0.08), int(b_pos * beat * SR), 0.34)

    # 古琴清透高音泛音点缀
    harmonics = [
        (1.5, "C5", 3.2), (5.0, "G4", 2.8), (9.5, "D5", 3.2),
        (13.0, "A4", 2.8), (17.5, "G5", 3.0), (20.5, "C5", 3.4), (22.8, "D5", 2.8),
    ]
    for b_pos, nm, dur_s in harmonics:
        nd = guqin_note(note_hz(nm), dur_s, rng, harmonic=True)
        mix_add_wrap(mix, pan_mono(nd, 0.25), int(b_pos * beat * SR), 0.16)

    # 远山编钟沉稳庄重应和（每 4 拍一鸣）
    bells = [(0.0, "C4"), (4.0, "G3"), (8.0, "D4"), (12.0, "F3"), (16.0, "G3"), (20.0, "C4")]
    for b_pos, nm in bells:
        nd = modal_bell(note_hz(nm), 4.6, bright=0.38, strike_hard=0.22)
        mix_add_wrap(mix, pan_mono(nd, -0.28), int(b_pos * beat * SR), 0.16)

    # 低沉大鼓轻拍（营造嵩山/洛阳厚重感）
    drums = [(0.0, 0.24), (8.0, 0.20), (12.0, 0.16), (16.0, 0.23), (22.0, 0.15)]
    for b_pos, vel in drums:
        nd = tanggu_hit(freq_start=92.0, freq_end=44.0, duration=0.85, rng=rng, stick=0.12)
        mix_add_wrap(mix, pan_mono(nd, 0.0), int(b_pos * beat * SR), vel)

    # 远山松风底垫（极轻，衬托古琴留白）
    drone = circular_bandpass(make_pink_noise(n, rng), 180.0, 620.0)
    t = np.arange(n) / SR
    drone_env = 0.72 + 0.28 * np.sin(2.0 * math.pi * t / (total_beats * beat))
    mix += pan_mono(drone * drone_env, 0.12) * 0.025

    mix = apply_loop_reverb(mix, wet=0.34, decay=0.48)
    return remove_dc_and_normalize(mix, target_rms_db=-18.0, peak_ceiling_db=-1.5)


def build_bgm_battle_guzheng_pipa() -> np.ndarray:
    """古筝琵琶战斗 BGM：A 羽五声 (A C D E G)，120 BPM，10 小节 20.0s 无缝循环（紧凑凌厉不刺耳）。"""
    rng = np.random.default_rng(SEED + 303)
    bpm = 120.0
    beat = 60.0 / bpm  # 0.5s
    total_beats = 40
    n = int(SR * total_beats * beat)  # 20.0s
    mix = np.zeros((n, 2), dtype=np.float64)

    # 1. 堂鼓 + 梆子驱动律动（40 拍紧凑推进）
    for b in range(total_beats):
        t_s = b * beat
        pos_in_bar = b % 4
        if pos_in_bar == 0:
            mix_add_wrap(mix, pan_mono(tanggu_hit(138.0, 56.0, 0.42, rng, 0.32), 0.0), int(t_s * SR), 0.36)
        elif pos_in_bar == 2:
            mix_add_wrap(mix, pan_mono(tanggu_hit(122.0, 52.0, 0.34, rng, 0.24), -0.08), int(t_s * SR), 0.25)
        if pos_in_bar in (1, 3):
            mix_add_wrap(mix, pan_mono(woodblock_hit(820.0, 0.11), 0.30), int(t_s * SR), 0.16)
        # 反拍小鼓点增加紧张感
        if pos_in_bar == 3:
            mix_add_wrap(mix, pan_mono(tanggu_hit(155.0, 68.0, 0.22, rng, 0.35), 0.15), int((t_s + 0.5 * beat) * SR), 0.19)

    # 2. 低音古筝切分扫弦（定调 A / G / F / E 五声进行感）
    roots = ["A2", "A2", "G2", "G2", "A2", "A2", "D3", "E3", "G2", "A2"]
    for bar_idx, root in enumerate(roots):
        hz_r = note_hz(root)
        hz_5 = hz_r * 1.5
        for step in (0.0, 0.75, 1.5, 2.0, 2.75, 3.5):
            hz = hz_r if step in (0.0, 2.0) else hz_5
            nd = karplus_strong(hz, 0.85, rng, damping=0.992, brightness=0.58, pick_pos=0.16, body_hz=210.0)
            mix_add_wrap(mix, pan_mono(nd, -0.32), int((bar_idx * 4.0 + step) * beat * SR), 0.23 if step in (0.0, 2.0) else 0.15)

    # 3. 琵琶快板轮指与主旋律（侠客刀剑交锋感）
    riff_notes = [
        # bars 0-1
        (0.0, "A4", 0.5), (0.5, "C5", 0.5), (1.0, "D5", 0.5), (1.5, "E5", 1.0), (2.5, "D5", 0.5), (3.0, "C5", 0.5), (3.5, "A4", 0.5),
        (4.0, "A4", 1.0), (5.0, "E4", 0.5), (5.5, "G4", 0.5), (6.0, "A4", 0.5), (6.5, "C5", 0.5), (7.0, "A4", 1.0),
        # bars 2-3
        (8.0, "G4", 0.5), (8.5, "A4", 0.5), (9.0, "C5", 0.5), (9.5, "D5", 1.0), (10.5, "C5", 0.5), (11.0, "A4", 0.5), (11.5, "G4", 0.5),
        (12.0, "G4", 0.5), (12.5, "D4", 0.5), (13.0, "E4", 0.5), (13.5, "G4", 0.5), (14.0, "A4", 2.0),
        # bars 4-5 (high energy octaves)
        (16.0, "E5", 0.5), (16.5, "E5", 0.25), (16.75, "D5", 0.25), (17.0, "C5", 0.5), (17.5, "D5", 0.5), (18.0, "E5", 1.0), (19.0, "G5", 1.0),
        (20.0, "E5", 0.5), (20.5, "D5", 0.5), (21.0, "C5", 0.5), (21.5, "A4", 0.5), (22.0, "C5", 0.5), (22.5, "D5", 0.5), (23.0, "E5", 1.0),
        # bars 6-7
        (24.0, "D5", 0.5), (24.5, "E5", 0.5), (25.0, "G5", 0.5), (25.5, "A5", 1.0), (26.5, "G5", 0.5), (27.0, "E5", 1.0),
        (28.0, "E5", 0.5), (28.5, "D5", 0.5), (29.0, "C5", 0.5), (29.5, "A4", 0.5), (30.0, "G4", 0.5), (30.5, "A4", 0.5), (31.0, "E4", 1.0),
        # bars 8-9 (turnaround)
        (32.0, "G4", 0.5), (32.5, "A4", 0.5), (33.0, "C5", 0.5), (33.5, "E5", 0.5), (34.0, "D5", 0.5), (34.5, "C5", 0.5), (35.0, "A4", 1.0),
        (36.0, "C5", 0.5), (36.5, "A4", 0.5), (37.0, "G4", 0.5), (37.5, "E4", 0.5), (38.0, "A4", 1.0), (39.0, "E4", 0.5), (39.5, "G4", 0.5),
    ]
    for b_pos, nm, dur_b in riff_notes:
        hz = note_hz(nm)
        t_s = b_pos * beat
        if dur_b >= 1.0:
            # 琵琶疾速轮指
            k_cnt = 4 if dur_b == 1.0 else 7
            for k in range(k_cnt):
                nd = karplus_strong(hz, 0.52, rng, damping=0.991, brightness=0.78, pick_pos=0.12, body_hz=410.0, attack_soft=0.002)
                mix_add_wrap(mix, pan_mono(nd, 0.25), int((t_s + k * 0.068) * SR), 0.22 * (0.94 ** k))
        else:
            nd = karplus_strong(hz, 0.65, rng, damping=0.992, brightness=0.76, pick_pos=0.12, body_hz=400.0, attack_soft=0.002)
            mix_add_wrap(mix, pan_mono(nd, 0.24), int(t_s * SR), 0.29)

    # 4. 古筝急促五声上行琶音刮奏（每 4 小节一次气势爆发）
    sweep_notes = ["A3", "C4", "D4", "E4", "G4", "A4", "C5", "D5", "E5"]
    for bar_start in (0, 16, 32):
        for i, nm in enumerate(sweep_notes):
            nd = karplus_strong(note_hz(nm), 1.15, rng, damping=0.994, brightness=0.68, pick_pos=0.16, body_hz=300.0)
            mix_add_wrap(mix, pan_mono(nd, -0.42 + i * 0.10), int((bar_start * beat + i * 0.032) * SR), 0.14)

    mix = apply_loop_reverb(mix, wet=0.20, decay=0.38)
    return remove_dc_and_normalize(mix, target_rms_db=-16.0, peak_ceiling_db=-1.2)


# ---------------------------------------------------------------------------
# 2. 环境声景层生成（7 层无缝循环）
# ---------------------------------------------------------------------------

def build_amb_lake_water() -> np.ndarray:
    """湖水轻拍岸边（10s 无缝循环）。"""
    rng = np.random.default_rng(SEED + 401)
    dur = 10.0
    n = int(SR * dur)
    t = np.arange(n) / SR
    l_base = circular_bandpass(make_pink_noise(n, rng), 110.0, 950.0)
    r_base = circular_bandpass(make_pink_noise(n, rng), 120.0, 1020.0)
    # 缓慢波动包络（整数周期保证首尾完全连续）
    lfo_l = 0.55 + 0.30 * np.sin(2.0 * math.pi * 2.0 * t / dur) + 0.15 * np.sin(2.0 * math.pi * 5.0 * t / dur + 0.8)
    lfo_r = 0.55 + 0.30 * np.sin(2.0 * math.pi * 2.0 * t / dur + 1.1) + 0.15 * np.sin(2.0 * math.pi * 4.0 * t / dur + 2.0)
    mix = np.stack([l_base * lfo_l, r_base * lfo_r], axis=1) * 0.45

    # 细碎轻盈水滴拍岸泛音
    for _ in range(38):
        pos = int(rng.integers(0, n))
        f0 = float(rng.uniform(420.0, 1180.0))
        d_n = int(SR * rng.uniform(0.055, 0.13))
        dt = np.arange(d_n) / SR
        f_ch = f0 * (1.0 + 0.45 * dt / (d_n / SR))
        drop = np.sin(2.0 * math.pi * np.cumsum(f_ch) / SR) * np.exp(-dt * 34.0) * (1.0 - np.exp(-dt * 350.0))
        mix_add_wrap(mix, pan_mono(drop, float(rng.uniform(-0.75, 0.75))), pos, float(rng.uniform(0.05, 0.14)))

    return remove_dc_and_normalize(mix, target_rms_db=-22.5, peak_ceiling_db=-3.0)


def build_amb_summer_cicada() -> np.ndarray:
    """夏日蝉鸣（10s 无缝循环，温和立体声双声道错相不刺耳）。"""
    rng = np.random.default_rng(SEED + 402)
    dur = 10.0
    n = int(SR * dur)
    t = np.arange(n) / SR
    mix = np.zeros((n, 2), dtype=np.float64)

    voices = [
        (4350.0, 29.0, 3.0, -0.58, 0.28),
        (5180.0, 34.0, 2.0, 0.55, 0.23),
        (3920.0, 23.0, 4.0, -0.18, 0.15),
    ]
    for carrier_hz, buzz_hz, swell_cycles, pan, gain in voices:
        # 使用带通窄带噪声调制避免纯正弦刺耳
        nz = circular_bandpass(make_pink_noise(n, rng), carrier_hz * 0.88, carrier_hz * 1.15)
        pulse = 0.55 + 0.45 * np.sin(2.0 * math.pi * (buzz_hz * 10.0) * t / dur)
        swell = 0.35 + 0.65 * (0.5 + 0.5 * np.sin(2.0 * math.pi * swell_cycles * t / dur + pan * 2.1)) ** 1.6
        tone = np.sin(2.0 * math.pi * round(carrier_hz * dur) * t / dur) * 0.28 + nz * 0.72
        mix += pan_mono(tone * pulse * swell, pan) * gain

    return remove_dc_and_normalize(mix, target_rms_db=-24.0, peak_ceiling_db=-4.0)


def build_amb_breeze_pine() -> np.ndarray:
    """微风 / 松竹沙沙（10s 无缝循环）。"""
    rng = np.random.default_rng(SEED + 403)
    dur = 10.0
    n = int(SR * dur)
    t = np.arange(n) / SR
    lo_l = circular_bandpass(make_pink_noise(n, rng), 180.0, 780.0)
    lo_r = circular_bandpass(make_pink_noise(n, rng), 195.0, 840.0)
    hi_l = circular_bandpass(make_pink_noise(n, rng), 1200.0, 3800.0)
    hi_r = circular_bandpass(make_pink_noise(n, rng), 1150.0, 4100.0)
    sw_l = 0.52 + 0.34 * np.sin(2.0 * math.pi * 1.0 * t / dur) + 0.14 * np.sin(2.0 * math.pi * 3.0 * t / dur + 0.5)
    sw_r = 0.52 + 0.34 * np.sin(2.0 * math.pi * 1.0 * t / dur + 1.3) + 0.14 * np.sin(2.0 * math.pi * 2.0 * t / dur + 1.9)
    mix = np.stack([lo_l * sw_l + hi_l * (sw_l ** 2) * 0.34, lo_r * sw_r + hi_r * (sw_r ** 2) * 0.34], axis=1)
    return remove_dc_and_normalize(mix, target_rms_db=-22.5, peak_ceiling_db=-3.0)


def build_amb_rain_light() -> np.ndarray:
    """细雨打荷（10s 无缝循环）。"""
    rng = np.random.default_rng(SEED + 404)
    dur = 10.0
    n = int(SR * dur)
    l_sheet = circular_bandpass(make_pink_noise(n, rng), 650.0, 6200.0)
    r_sheet = circular_bandpass(make_pink_noise(n, rng), 680.0, 6500.0)
    mix = np.stack([l_sheet, r_sheet], axis=1) * 0.32

    # 荷叶雨滴轻响颗粒
    for _ in range(170):
        pos = int(rng.integers(0, n))
        d_n = int(SR * rng.uniform(0.018, 0.055))
        dt = np.arange(d_n) / SR
        f = float(rng.uniform(320.0, 1450.0))
        drop = (
            np.sin(2.0 * math.pi * f * dt) * np.exp(-dt * 85.0) * 0.55
            + butter_filter(rng.standard_normal(d_n), "bandpass", (1400.0, 5200.0), order=1) * np.exp(-dt * 120.0) * 0.45
        )
        mix_add_wrap(mix, pan_mono(drop, float(rng.uniform(-0.85, 0.85))), pos, float(rng.uniform(0.05, 0.16)))

    return remove_dc_and_normalize(mix, target_rms_db=-22.0, peak_ceiling_db=-2.8)


def build_amb_snow_soft() -> np.ndarray:
    """落雪静谧（10s 无缝循环，极柔和低中频绒风 + 稀微寒霜泛音）。"""
    rng = np.random.default_rng(SEED + 405)
    dur = 10.0
    n = int(SR * dur)
    t = np.arange(n) / SR
    l_velvet = circular_bandpass(make_brown_noise(n, rng), 85.0, 520.0)
    r_velvet = circular_bandpass(make_brown_noise(n, rng), 90.0, 540.0)
    shimmer = circular_bandpass(make_pink_noise(n, rng), 1800.0, 3600.0) * 0.14
    sw = 0.65 + 0.35 * np.sin(2.0 * math.pi * 1.0 * t / dur)
    mix = np.stack([(l_velvet + shimmer) * sw, (r_velvet + np.roll(shimmer, 900)) * sw], axis=1)
    # 极稀疏空灵冰晶泛音点缀
    for pos_s, f in [(2.1, note_hz("A5")), (6.4, note_hz("E6"))]:
        nd = modal_bell(f, 2.2, bright=0.18, strike_hard=0.05)
        mix_add_wrap(mix, pan_mono(nd, 0.3 if pos_s < 4 else -0.3), int(pos_s * SR), 0.045)
    return remove_dc_and_normalize(mix, target_rms_db=-25.5, peak_ceiling_db=-5.0)


def build_amb_storm_heavy() -> np.ndarray:
    """疾风骤雨（10s 无缝循环，厚重雨幕 + 呼啸阵风 + 远处闷雷）。"""
    rng = np.random.default_rng(SEED + 406)
    dur = 10.0
    n = int(SR * dur)
    t = np.arange(n) / SR
    rain_l = circular_bandpass(make_pink_noise(n, rng), 420.0, 7200.0)
    rain_r = circular_bandpass(make_pink_noise(n, rng), 450.0, 7400.0)
    wind_l = circular_bandpass(make_pink_noise(n, rng), 160.0, 920.0)
    wind_r = circular_bandpass(make_pink_noise(n, rng), 180.0, 980.0)
    gust = 0.55 + 0.45 * np.sin(2.0 * math.pi * 2.0 * t / dur + 0.4) ** 2
    mix = np.stack([rain_l * 0.45 + wind_l * gust * 0.65, rain_r * 0.45 + wind_r * np.roll(gust, 4500) * 0.65], axis=1)

    # 远处低沉滚雷一次（卷绕循环）
    th_n = int(SR * 3.6)
    th_t = np.arange(th_n) / SR
    th_nz = butter_filter(make_brown_noise(th_n, rng), "lowpass", 175.0, order=3)
    th_env = (1.0 - np.exp(-th_t * 3.2)) * np.exp(-th_t * 0.95) * (0.75 + 0.25 * np.sin(2.0 * math.pi * 2.6 * th_t))
    mix_add_wrap(mix, pan_mono(th_nz * th_env, -0.22), int(3.2 * SR), 0.72)

    return remove_dc_and_normalize(mix, target_rms_db=-19.5, peak_ceiling_db=-1.8)


def build_amb_zhongyuan_bell() -> np.ndarray:
    """中原远山晨钟暮鼓余韵（12s 无缝循环）。"""
    rng = np.random.default_rng(SEED + 407)
    dur = 12.0
    n = int(SR * dur)
    mix = np.zeros((n, 2), dtype=np.float64)
    # 远山微风底衬
    wind = circular_bandpass(make_pink_noise(n, rng), 140.0, 620.0)
    mix += pan_mono(wind, 0.0) * 0.08
    # 远寺古钟两声（第 0.8s 与 6.8s）
    bell1 = modal_bell(note_hz("C3"), 5.8, bright=0.32, strike_hard=0.18)
    bell2 = modal_bell(note_hz("G2"), 6.2, bright=0.28, strike_hard=0.14)
    mix_add_wrap(mix, pan_mono(bell1, -0.35), int(0.8 * SR), 0.42)
    mix_add_wrap(mix, pan_mono(bell2, 0.35), int(6.8 * SR), 0.36)
    mix = apply_loop_reverb(mix, wet=0.35, decay=0.50)
    return remove_dc_and_normalize(mix, target_rms_db=-24.0, peak_ceiling_db=-3.5)


# ---------------------------------------------------------------------------
# 3. 战斗与交互 SFX 生成（11 个 WAV 16-bit PCM，低延迟清脆有层次）
# ---------------------------------------------------------------------------

def build_sfx_sword_slash() -> np.ndarray:
    """剑啸挥斩：高频带通破空扫频 + 清亮金属剑鸣。"""
    rng = np.random.default_rng(SEED + 501)
    dur = 0.38
    n = int(SR * dur)
    t = np.arange(n) / SR
    nz = rng.standard_normal(n)
    # 双频带模拟破风由低到高再散开
    low_sw = butter_filter(nz, "bandpass", (380.0, 1450.0), order=2) * np.exp(-((t - 0.11) / 0.065) ** 2)
    hi_sw = butter_filter(nz, "bandpass", (1900.0, 6200.0), order=2) * np.exp(-((t - 0.14) / 0.055) ** 2)
    ring = (
        np.sin(2.0 * math.pi * (1680.0 + 480.0 * np.exp(-t * 14.0)) * t) * 0.18
        + np.sin(2.0 * math.pi * 2940.0 * t) * 0.09
    ) * np.exp(-t * 14.0) * (1.0 - np.exp(-t * 90.0))
    sig = pan_mono(low_sw * 0.72 + hi_sw * 0.95 + ring, 0.0)
    sig = apply_linear_reverb(sig, wet=0.14)
    return remove_dc_and_normalize(seamless_fade_edges(sig, 5.0), target_rms_db=-14.5, peak_ceiling_db=-1.0)


def build_sfx_hit_light() -> np.ndarray:
    """轻击命中：清脆木/肉闷击 + 瞬态拍击。"""
    rng = np.random.default_rng(SEED + 502)
    dur = 0.24
    n = int(SR * dur)
    t = np.arange(n) / SR
    thud = tanggu_hit(210.0, 72.0, dur, rng, stick=0.55)
    crack = butter_filter(rng.standard_normal(n), "bandpass", (1200.0, 4400.0), order=2) * np.exp(-t * 58.0)
    sig = pan_mono(thud * 0.75 + crack * 0.55, 0.0)
    return remove_dc_and_normalize(seamless_fade_edges(sig, 4.0), target_rms_db=-14.0, peak_ceiling_db=-1.0)


def build_sfx_hit_heavy() -> np.ndarray:
    """重击 / 绝式爆发：低频重震 + 金属共鸣 + 裂空高频爆发尾音。"""
    rng = np.random.default_rng(SEED + 503)
    dur = 0.56
    n = int(SR * dur)
    t = np.arange(n) / SR
    boom = tanggu_hit(160.0, 42.0, dur, rng, stick=0.65)
    crack = butter_filter(rng.standard_normal(n), "bandpass", (900.0, 5800.0), order=2) * np.exp(-t * 24.0)
    metal = modal_bell(note_hz("A4"), dur, bright=0.85, strike_hard=0.95) * np.exp(-t * 4.5)
    sig = pan_mono(boom * 0.92 + crack * 0.62 + metal * 0.34, 0.0)
    sig = apply_linear_reverb(sig, wet=0.22)
    return remove_dc_and_normalize(seamless_fade_edges(sig, 6.0), target_rms_db=-12.5, peak_ceiling_db=-0.9)


def build_sfx_parry_block() -> np.ndarray:
    """受击格挡：清亮刀剑交击金属模态音。"""
    rng = np.random.default_rng(SEED + 504)
    dur = 0.32
    n = int(SR * dur)
    t = np.arange(n) / SR
    b1 = modal_bell(1860.0, dur, bright=0.92, strike_hard=1.0)
    b2 = modal_bell(2790.0, dur, bright=0.78, strike_hard=0.95)
    spark = butter_filter(rng.standard_normal(n), "bandpass", (3200.0, 8200.0), order=2) * np.exp(-t * 72.0)
    sig = pan_mono(b1 * 0.58 + b2 * 0.44 + spark * 0.42, 0.0)
    sig = apply_linear_reverb(sig, wet=0.18)
    return remove_dc_and_normalize(seamless_fade_edges(sig, 4.0), target_rms_db=-14.5, peak_ceiling_db=-1.0)


def build_sfx_qi_channel() -> np.ndarray:
    """运功聚气：五声上行泛音扫频 + 气浪涌动。"""
    rng = np.random.default_rng(SEED + 505)
    dur = 0.78
    n = int(SR * dur)
    t = np.arange(n) / SR
    # 气浪由低向高收敛再散开
    env = (1.0 - np.exp(-t * 7.5)) * np.exp(-((t - 0.36) / 0.25) ** 2)
    f_sweep = 160.0 + 360.0 * (t / dur) ** 1.2
    phase = 2.0 * math.pi * np.cumsum(f_sweep) / SR
    hum = (np.sin(phase) + 0.42 * np.sin(2.0 * phase) + 0.2 * np.sin(3.0 * phase)) * env
    rush = butter_filter(rng.standard_normal(n), "bandpass", (280.0, 2600.0), order=2) * env * 0.65
    # 清脆五声泛音星芒
    chimes = np.zeros(n, dtype=np.float64)
    for i, nm in enumerate(["A4", "C5", "D5", "E5"]):
        st = int((0.10 + i * 0.085) * SR)
        nd = modal_bell(note_hz(nm), max(0.25, dur - (0.10 + i * 0.085)), bright=0.65, strike_hard=0.45)
        mix_add_linear(chimes, nd, st, 0.26)
    sig = pan_mono(hum * 0.46 + rush * 0.42 + chimes * 0.65, 0.0)
    sig = apply_linear_reverb(sig, wet=0.28)
    return remove_dc_and_normalize(seamless_fade_edges(sig, 8.0), target_rms_db=-15.5, peak_ceiling_db=-1.2)


def build_sfx_footstep_stone() -> np.ndarray:
    """青石 / 木栈桥轻盈脚步。"""
    rng = np.random.default_rng(SEED + 506)
    dur = 0.14
    n = int(SR * dur)
    t = np.arange(n) / SR
    tap = butter_filter(rng.standard_normal(n), "bandpass", (240.0, 1400.0), order=2) * np.exp(-t * 58.0)
    grit = butter_filter(rng.standard_normal(n), "bandpass", (1600.0, 3800.0), order=1) * np.exp(-t * 88.0)
    sig = pan_mono(tap * 0.85 + grit * 0.30, 0.0)
    return remove_dc_and_normalize(seamless_fade_edges(sig, 3.0), target_rms_db=-19.0, peak_ceiling_db=-3.0)


def build_sfx_tea_sip() -> np.ndarray:
    """品茶：温润茶水轻拂 + 瓷杯轻落桌案双泛音。"""
    rng = np.random.default_rng(SEED + 507)
    dur = 0.58
    n = int(SR * dur)
    t = np.arange(n) / SR
    sip = butter_filter(rng.standard_normal(n), "bandpass", (420.0, 1950.0), order=2) * np.exp(-((t - 0.14) / 0.085) ** 2) * 0.45
    # 瓷杯轻放：清越短促双模态音
    cup_t = int(0.30 * SR)
    cup = modal_bell(2120.0, dur - 0.30, bright=0.65, strike_hard=0.60)
    cup2 = modal_bell(3380.0, dur - 0.30, bright=0.50, strike_hard=0.55)
    body = woodblock_hit(420.0, 0.14)
    mix = np.zeros(n, dtype=np.float64)
    mix += sip
    mix_add_linear(mix, cup * 0.45 + cup2 * 0.25, cup_t, 0.72)
    mix_add_linear(mix, body, cup_t, 0.38)
    sig = apply_linear_reverb(pan_mono(mix, 0.0), wet=0.16)
    return remove_dc_and_normalize(seamless_fade_edges(sig, 5.0), target_rms_db=-17.5, peak_ceiling_db=-2.0)


def build_sfx_ui_hover() -> np.ndarray:
    """UI 悬停：竹签/木鱼轻点微响。"""
    dur = 0.085
    sig = pan_mono(woodblock_hit(980.0, dur), 0.0)
    return remove_dc_and_normalize(seamless_fade_edges(sig, 2.0), target_rms_db=-21.0, peak_ceiling_db=-4.0)


def build_sfx_ui_confirm() -> np.ndarray:
    """UI 确认：清越古筝五度双音泛音。"""
    rng = np.random.default_rng(SEED + 509)
    dur = 0.26
    n = int(SR * dur)
    mix = np.zeros((n, 2), dtype=np.float64)
    n1 = karplus_strong(note_hz("D5"), dur, rng, damping=0.992, brightness=0.68, pick_pos=0.16, body_hz=420.0, attack_soft=0.002)
    n2 = karplus_strong(note_hz("A5"), max(0.18, dur - 0.045), rng, damping=0.993, brightness=0.72, pick_pos=0.15, body_hz=460.0, attack_soft=0.002)
    mix_add_linear(mix, pan_mono(n1, -0.10), 0, 0.65)
    mix_add_linear(mix, pan_mono(n2, 0.14), int(0.045 * SR), 0.72)
    return remove_dc_and_normalize(seamless_fade_edges(mix, 4.0), target_rms_db=-17.0, peak_ceiling_db=-2.0)


def build_sfx_battle_enter() -> np.ndarray:
    """进入演武战斗：沉浑铜锣起音 + 琵琶定调扫弦。"""
    rng = np.random.default_rng(SEED + 510)
    dur = 0.76
    n = int(SR * dur)
    mix = np.zeros((n, 2), dtype=np.float64)
    gong = modal_bell(note_hz("A2"), dur, bright=0.72, strike_hard=0.80)
    drum = tanggu_hit(130.0, 52.0, 0.50, rng, stick=0.35)
    mix_add_linear(mix, pan_mono(gong * 0.55 + np.pad(drum, (0, n - len(drum))) * 0.55, 0.0), 0, 0.85)
    for i, nm in enumerate(["A3", "E4", "A4", "C5", "E5"]):
        nd = karplus_strong(note_hz(nm), max(0.25, dur - 0.06 - i * 0.03), rng, damping=0.994, brightness=0.75, pick_pos=0.13)
        mix_add_linear(mix, pan_mono(nd, -0.3 + i * 0.15), int((0.06 + i * 0.03) * SR), 0.28)
    mix = apply_linear_reverb(mix, wet=0.25)
    return remove_dc_and_normalize(seamless_fade_edges(mix, 8.0), target_rms_db=-13.5, peak_ceiling_db=-1.0)


def build_sfx_victory() -> np.ndarray:
    """演武获胜短乐句：古筝五声上行琶音 + 轻磬收束。"""
    rng = np.random.default_rng(SEED + 511)
    dur = 1.15
    n = int(SR * dur)
    mix = np.zeros((n, 2), dtype=np.float64)
    for i, nm in enumerate(["D4", "F#4", "A4", "B4", "D5", "A5"]):
        st = int(i * 0.095 * SR)
        nd = karplus_strong(note_hz(nm), max(0.3, dur - i * 0.095), rng, damping=0.996, brightness=0.68, pick_pos=0.17)
        mix_add_linear(mix, pan_mono(nd, -0.35 + i * 0.14), st, 0.34 if i < 5 else 0.45)
    chime = modal_bell(note_hz("D6"), dur - 0.48, bright=0.55, strike_hard=0.45)
    mix_add_linear(mix, pan_mono(chime, 0.18), int(0.48 * SR), 0.28)
    mix = apply_linear_reverb(mix, wet=0.30)
    return remove_dc_and_normalize(seamless_fade_edges(mix, 10.0), target_rms_db=-15.5, peak_ceiling_db=-1.2)


# ---------------------------------------------------------------------------
# 导出与校验
# ---------------------------------------------------------------------------

@dataclass
class AssetSpec:
    asset_id: str
    category: str
    filename: str
    loop: bool
    algorithm: str
    description: str
    builder: callable


# 兵器声（看板 #132）：剑清亮带颤音，刀沉、带铁片刮擦，拳只有风声和皮肉闷响
def _whoosh(n, rng, low, high, at, width):
    t = np.arange(n) / SR
    return butter_filter(rng.standard_normal(n), "bandpass", (low, high), order=2) * np.exp(-((t - at) / width) ** 2)


def _partials(t, freqs, gains, decays):
    return sum(g * np.sin(2.0 * math.pi * f * t) * np.exp(-t * d) for f, g, d in zip(freqs, gains, decays))


def _late(x, sec):
    """往后推 sec 秒"""
    k = int(SR * sec)
    return np.concatenate([np.zeros(k), x])[: x.shape[0]]


def _finish_sfx(mono, rms_db, wet):
    x = apply_linear_reverb(pan_mono(mono, 0.0), wet=wet)
    return remove_dc_and_normalize(seamless_fade_edges(x, 4.0), target_rms_db=rms_db, peak_ceiling_db=-1.0)


def build_sfx_sword_swing() -> np.ndarray:
    rng = np.random.default_rng(SEED + 601)
    n = int(SR * 0.42)
    t = np.arange(n) / SR
    air = _whoosh(n, rng, 2600.0, 9000.0, 0.09, 0.040)
    ring = _partials(t, (3120.0, 3148.0, 5230.0), (0.10, 0.09, 0.04), (9.0, 9.0, 14.0)) * (1.0 - np.exp(-t * 60.0))
    return _finish_sfx(air + ring, -18.0, 0.16)


def build_sfx_sword_hit() -> np.ndarray:
    rng = np.random.default_rng(SEED + 602)
    n = int(SR * 0.62)
    t = np.arange(n) / SR
    slice_ = butter_filter(rng.standard_normal(n), "bandpass", (3200.0, 10500.0), order=2) * np.exp(-t * 46.0)
    ring = _partials(t, (2217.0, 2236.0, 3951.0, 6020.0), (0.30, 0.26, 0.17, 0.09), (7.0, 7.5, 10.0, 16.0))
    body = tanggu_hit(190.0, 90.0, 0.62, rng, stick=0.2)
    return _finish_sfx(slice_ * 0.9 + ring + body * 0.32, -16.5, 0.18)


def build_sfx_blade_swing() -> np.ndarray:
    rng = np.random.default_rng(SEED + 603)
    n = int(SR * 0.44)
    air = _whoosh(n, rng, 260.0, 1500.0, 0.13, 0.062) * 1.5 + _whoosh(n, rng, 1500.0, 4200.0, 0.15, 0.045) * 0.5
    return _finish_sfx(air, -17.0, 0.10)


def build_sfx_blade_hit() -> np.ndarray:
    rng = np.random.default_rng(SEED + 604)
    n = int(SR * 0.50)
    t = np.arange(n) / SR
    chop = butter_filter(rng.standard_normal(n), "bandpass", (700.0, 3600.0), order=2) * np.exp(-t * 34.0)
    scrape = _late(butter_filter(rng.standard_normal(n), "bandpass", (1800.0, 5200.0), order=2) * np.exp(-t * 26.0), 0.045)
    clank = _partials(t, (612.0, 987.0, 1433.0, 2090.0), (0.34, 0.26, 0.18, 0.10), (17.0, 20.0, 24.0, 30.0))
    body = tanggu_hit(150.0, 58.0, 0.50, rng, stick=0.5)
    return _finish_sfx(chop * 0.85 + scrape * 0.35 + clank + body * 0.75, -14.5, 0.10)


def build_sfx_fist_swing() -> np.ndarray:
    rng = np.random.default_rng(SEED + 605)
    n = int(SR * 0.26)
    return _finish_sfx(_whoosh(n, rng, 140.0, 720.0, 0.075, 0.036), -19.0, 0.04)


def build_sfx_fist_hit() -> np.ndarray:
    rng = np.random.default_rng(SEED + 606)
    n = int(SR * 0.30)
    t = np.arange(n) / SR
    slap = butter_filter(rng.standard_normal(n), "bandpass", (500.0, 1900.0), order=2) * np.exp(-t * 85.0)
    body = tanggu_hit(135.0, 48.0, 0.30, rng, stick=0.15)
    return _finish_sfx(body + slap * 0.7, -13.5, 0.04)


def write_wav_pcm16(path: Path, audio: np.ndarray) -> None:
    clipped = np.clip(audio, -1.0, 1.0)
    pcm = (clipped * 32767.0).astype(np.int16)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(pcm.shape[1])
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def main() -> None:
    for d in (BGM_DIR, AMB_DIR, SFX_DIR):
        d.mkdir(parents=True, exist_ok=True)

    specs: List[AssetSpec] = [
        # BGM
        AssetSpec("bgm_jiangnan_explore", "bgm", "bgm/bgm_jiangnan_explore.ogg", True, "Karplus-Strong 古筝琶音/琵琶轮指 + 洞箫泛音长音 + 循环空间混响", "江南水乡探索配乐（D 宫五声，75 BPM，25.6s）", build_bgm_jiangnan_explore),
        AssetSpec("bgm_zhongyuan_explore", "bgm", "bgm/bgm_zhongyuan_explore.ogg", True, "古琴吟揉泛音 + 模态编钟 + 低沉堂鼓 + 循环混响", "中原腹地探索配乐（C 羽/商五声，60 BPM，24.0s）", build_bgm_zhongyuan_explore),
        AssetSpec("bgm_battle_guzheng_pipa", "bgm", "bgm/bgm_battle_guzheng_pipa.ogg", True, "琵琶快板轮指 + 古筝五声扫弦 + 堂鼓梆子律动", "古筝琵琶战斗配乐（A 羽五声，120 BPM，20.0s）", build_bgm_battle_guzheng_pipa),
        # Ambient
        AssetSpec("amb_lake_water", "ambient", "ambient/amb_lake_water.ogg", True, "周期带通粉红噪声波浪 LFO + 稀疏水滴上滑泛音", "湖水轻拍岸边（10.0s）", build_amb_lake_water),
        AssetSpec("amb_summer_cicada", "ambient", "ambient/amb_summer_cicada.ogg", True, "双侧错相窄带调幅谐波簇（3.9–5.2 kHz）", "夏日林间蝉鸣（10.0s）", build_amb_summer_cicada),
        AssetSpec("amb_breeze_pine", "ambient", "ambient/amb_breeze_pine.ogg", True, "双频段周期带通粉红噪声 + 错相慢速阵风包络", "微风与松竹沙沙（10.0s）", build_amb_breeze_pine),
        AssetSpec("amb_rain_light", "ambient", "ambient/amb_rain_light.ogg", True, "高频柔化雨幕 + 170 颗荷叶雨滴瞬态颗粒", "细雨打荷（10.0s）", build_amb_rain_light),
        AssetSpec("amb_snow_soft", "ambient", "ambient/amb_snow_soft.ogg", True, "低中频丝绒棕噪声 + 稀疏寒霜泛音点缀", "落雪静谧（10.0s）", build_amb_snow_soft),
        AssetSpec("amb_storm_heavy", "ambient", "ambient/amb_storm_heavy.ogg", True, "厚重雨幕 + 阵风呼啸 + 循环卷绕远处滚雷", "疾风骤雨（10.0s）", build_amb_storm_heavy),
        AssetSpec("amb_zhongyuan_bell", "ambient", "ambient/amb_zhongyuan_bell.ogg", True, "远山模态铜钟（C3/G2）+ 柔和山风底衬", "中原远山晨钟暮鼓（12.0s）", build_amb_zhongyuan_bell),
        # SFX
        AssetSpec("sfx_sword_slash", "sfx", "sfx/sfx_sword_slash.wav", False, "双频段带通破风扫频 + 金属刃鸣谐波", "剑啸挥斩（0.38s）", build_sfx_sword_slash),
        AssetSpec("sfx_hit_light", "sfx", "sfx/sfx_hit_light.wav", False, "膜振动闷击 + 中高频瞬态拍击", "轻击命中（0.24s）", build_sfx_hit_light),
        AssetSpec("sfx_hit_heavy", "sfx", "sfx/sfx_hit_heavy.wav", False, "低频重震 + 模态金属震荡 + 裂空爆发尾音", "重击/绝式爆发（0.56s）", build_sfx_hit_heavy),
        AssetSpec("sfx_parry_block", "sfx", "sfx/sfx_parry_block.wav", False, "双模态钢刃交击高频衰减 + 火花瞬态", "受击格挡（0.32s）", build_sfx_parry_block),
        AssetSpec("sfx_qi_channel", "sfx", "sfx/sfx_qi_channel.wav", False, "扫频谐波气浪 + 五声泛音星芒上行", "运功聚气（0.78s）", build_sfx_qi_channel),
        AssetSpec("sfx_footstep_stone", "sfx", "sfx/sfx_footstep_stone.wav", False, "短促带通石面敲击 + 砂砾高频瞬态", "青石/木栈桥脚步（0.14s）", build_sfx_footstep_stone),
        AssetSpec("sfx_tea_sip", "sfx", "sfx/sfx_tea_sip.wav", False, "带通轻抿气声 + 双模态瓷杯轻落桌面", "品茶（0.58s）", build_sfx_tea_sip),
        AssetSpec("sfx_ui_hover", "sfx", "sfx/sfx_ui_hover.wav", False, "高音竹木轻点瞬态", "UI 悬停（0.085s）", build_sfx_ui_hover),
        AssetSpec("sfx_ui_confirm", "sfx", "sfx/sfx_ui_confirm.wav", False, "Karplus-Strong 古筝 D5-A5 五度双音", "UI 确认（0.26s）", build_sfx_ui_confirm),
        AssetSpec("sfx_battle_enter", "sfx", "sfx/sfx_battle_enter.wav", False, "模态铜锣 + 堂鼓 + 琵琶 A 羽五声扫弦", "演武/开战转场（0.76s）", build_sfx_battle_enter),
        AssetSpec("sfx_victory", "sfx", "sfx/sfx_victory.wav", False, "古筝五声上行琶音 + 高音轻磬收束", "演武获胜短乐句（1.15s）", build_sfx_victory),
        AssetSpec("sfx_sword_swing", "sfx", "sfx/sfx_sword_swing.wav", False, "高频破风 + 双频拍音剑鸣", "剑：出剑（0.42s）", build_sfx_sword_swing),
        AssetSpec("sfx_sword_hit", "sfx", "sfx/sfx_sword_hit.wav", False, "高频切割噪声 + 长衰减剑鸣", "剑：刺中（0.62s）", build_sfx_sword_hit),
        AssetSpec("sfx_blade_swing", "sfx", "sfx/sfx_blade_swing.wav", False, "低频宽厚破风", "刀：抡刀（0.44s）", build_sfx_blade_swing),
        AssetSpec("sfx_blade_hit", "sfx", "sfx/sfx_blade_hit.wav", False, "中频劈砍噪声 + 短促铁片模态 + 鼓体闷响", "刀：砍中（0.50s）", build_sfx_blade_hit),
        AssetSpec("sfx_fist_swing", "sfx", "sfx/sfx_fist_swing.wav", False, "低频袖风", "拳掌：出拳（0.26s）", build_sfx_fist_swing),
        AssetSpec("sfx_fist_hit", "sfx", "sfx/sfx_fist_hit.wav", False, "鼓体闷响 + 皮肉拍击", "拳掌：打中（0.30s）", build_sfx_fist_hit),
    ]
    only = sys.argv[1:]  # 写了名字就只生成这几个，其余照抄旧清单
    old = {}
    if only:
        old = {a["id"]: a for a in json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))["assets"]}

    entries = []
    total_bytes = 0
    print(f"Generating {len(specs)} original CC0-1.0 audio assets -> {AUDIO_ROOT}")
    for sp in specs:
        if only and sp.asset_id not in only:
            entries.append(old[sp.asset_id])
            total_bytes += old[sp.asset_id]["bytes"]
            continue
        audio = sp.builder()
        assert audio.ndim == 2 and audio.shape[1] == 2, f"{sp.asset_id}: expected stereo (N,2)"
        assert np.all(np.isfinite(audio)), f"{sp.asset_id}: non-finite sample detected"

        out_path = AUDIO_ROOT / sp.filename
        if out_path.suffix == ".ogg":
            sf.write(str(out_path), audio, SR, format="OGG", subtype="VORBIS")
        else:
            write_wav_pcm16(out_path, audio)

        size_bytes = out_path.stat().st_size
        assert size_bytes < MAX_FILE_BYTES, f"{sp.asset_id}: exceeds 5MB limit ({size_bytes})"
        total_bytes += size_bytes

        peak = float(np.max(np.abs(audio)))
        rms = float(np.sqrt(np.mean(audio ** 2))) + 1e-12
        peak_db = round(20.0 * math.log10(peak + 1e-12), 2)
        rms_db = round(20.0 * math.log10(rms), 2)
        dur = round(audio.shape[0] / SR, 3)
        loop_jump = round(float(np.max(np.abs(audio[0] - audio[-1]))), 5)

        entries.append({
            "id": sp.asset_id,
            "category": sp.category,
            "res_path": f"res://assets/audio/{sp.filename}",
            "filename": sp.filename,
            "format": out_path.suffix.lstrip(".").upper(),
            "loop": sp.loop,
            "sample_rate": SR,
            "channels": 2,
            "duration_sec": dur,
            "bytes": size_bytes,
            "peak_dbfs": peak_db,
            "rms_dbfs": rms_db,
            "loop_edge_delta": loop_jump,
            "algorithm": sp.algorithm,
            "description": sp.description,
            "license": "CC0-1.0 (Project Original Physical-Modeling Synthesis)",
        })
        print(f"  [OK] {sp.filename:36s} {dur:5.2f}s  {size_bytes/1024:6.1f} KB  peak={peak_db:6.2f} dB  rms={rms_db:6.2f} dB  edge={loop_jump:.4f}")

    made = {e["id"] for e in entries}
    for e in old.values():  # 洛阳市声是另一条脚本做的，留着
        if e["id"] not in made:
            entries.append(e)
            total_bytes += e["bytes"]
    manifest = {
        "schema_version": 1,
        "generator": "assets_build/11_audio_synth/generate_audio.py",
        "license": "CC0-1.0 (100% original procedural synthesis; zero third-party copyrighted audio)",
        "seed": SEED,
        "sample_rate": SR,
        "asset_count": len(entries),
        "total_bytes": total_bytes,
        "assets": entries,
    }
    MANIFEST_PATH.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Done! Total {len(entries)} files, {total_bytes/1024/1024:.2f} MB. Manifest -> {MANIFEST_PATH}")


if __name__ == "__main__":
    main()
