# -*- coding: utf-8 -*-
"""재약 전달(포졸이 호란에게 화약을 건넬 때) 효과음 후보 3종 합성 (2026-09-26).

옛 reload.wav(현대식 탄창·노리쇠 장전음, 1.14s) 대체 후보. 호란의 화기는 화승총 계열이라 장전은
화약섬(화약 주머니)을 건네고, 화약을 붓고, 꽂을대로 다지는 소리여야 한다.

- A hwasom_ramrod : 보자기 탄약궤 건네는 툭 + 화약 붓는 사르륵 + 꽂을대 스윽-탁, 스윽-탁 (약 1.1s)
- B crate_pour    : 나무 궤짝 내려놓는 쿵 + 보자기 푸는 바스락 + 화약 붓기 (약 0.95s)
- C ramrod_quick  : 짧은 화약 붓기 + 꽂을대 탁탁 (약 0.65s)

사용자 2026-09-26 미리듣기 뒤 C 채택 → godot/assets/sounds/commando_reload_ramrod_hwangyeok_v1.wav
(reload_C_ramrod_quick.wav 와 바이트 동일). A·B 는 채택하지 않았고 파일로 남기지 않는다.

usage: py -3 synth_hwangyeok_reload_sfx_20260926.py <out_dir>   (seeds fixed; deterministic)
44.1kHz 16bit 스테레오, RIFF(fmt+data)만.
"""
import os
import sys

import numpy as np
import soundfile as sf

SR = 44100


def freqs_for(n):
    return np.fft.rfftfreq(n, 1.0 / SR)


def fd_filter(x, gain):
    return np.fft.irfft(np.fft.rfft(x) * gain, len(x))


def band_gain(f, lo, hi, order=2.0):
    f = np.maximum(f, 1e-3)
    g = np.ones_like(f)
    if lo:
        g *= 1.0 / np.sqrt(1.0 + (lo / f) ** (2 * order))
    if hi:
        g *= 1.0 / np.sqrt(1.0 + (f / hi) ** (2 * order))
    return g


def band_noise(n, rng, lo, hi, order=2.0):
    y = fd_filter(rng.standard_normal(n), band_gain(freqs_for(n), lo, hi, order))
    return y / (np.std(y) + 1e-12)


def env_ad(n, attack, decay, curve=1.0):
    t = np.arange(n) / SR
    a = np.clip(t / max(attack, 1e-4), 0.0, 1.0)
    d = np.exp(-np.maximum(t - attack, 0.0) / max(decay, 1e-4)) ** curve
    return a * d


def place(buf, start_s, seg, gain=1.0):
    s = int(start_s * SR)
    e = min(len(buf), s + len(seg))
    if e > s:
        buf[s:e] += gain * seg[: e - s]


# ---------------------------------------------------------------- material voices
def cloth_rustle(dur, rng, lo=700.0, hi=4200.0, grain_rate=90.0):
    """보자기 천이 스치는 바스락: 대역 잡음을 불규칙 알갱이로 여닫는다."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    noise = band_noise(n, rng, lo, hi, 1.5)
    grains = np.zeros(n)
    count = int(grain_rate * dur)
    for _ in range(count):
        c = rng.uniform(0, dur)
        w = rng.uniform(0.006, 0.022)
        grains += rng.uniform(0.3, 1.0) * np.exp(-((t - c) / w) ** 2)
    body = np.sin(np.pi * np.clip(t / dur, 0.0, 1.0)) ** 0.8
    return noise * (0.25 + grains) * body


def bag_thump(rng):
    """무게 있는 보자기 탄약궤가 손에 툭 얹히는 소리: 낮은 몸통 + 천 스침."""
    dur = 0.34
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = 118.0 * np.exp(-t / 0.05) + 62.0
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_ad(n, 0.004, 0.085)
    knock = band_noise(n, rng, 60.0, 420.0, 1.5) * env_ad(n, 0.002, 0.045)
    rustle = cloth_rustle(0.22, rng, 900.0, 5200.0, 140.0)
    out = 0.9 * body + 0.55 * knock
    out[: len(rustle)] += 0.22 * rustle
    return out


def crate_set(rng):
    """나무 궤짝을 땅에 내려놓는 쿵: 나무 몸체 모드 + 짧은 딸깍."""
    dur = 0.42
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for freq, decay, amp in ((172.0, 0.090, 1.0), (395.0, 0.055, 0.55), (930.0, 0.030, 0.30), (1880.0, 0.016, 0.14)):
        out += amp * np.sin(2 * np.pi * freq * t + rng.uniform(0, 2 * np.pi)) * env_ad(n, 0.0015, decay)
    out += 0.5 * band_noise(n, rng, 80.0, 900.0, 1.5) * env_ad(n, 0.001, 0.03)
    click = band_noise(n, rng, 1500.0, 6000.0, 1.5) * env_ad(n, 0.0005, 0.006)
    return out + 0.25 * click


def powder_pour(dur, rng, density=900.0, level=1.0):
    """화약이 주둥이에서 쏟아지는 사르륵: 촘촘한 모래 알갱이 + 옅은 쉬익."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    grains = np.zeros(n)
    count = int(density * dur)
    grain_len = int(0.0025 * SR)
    shape = np.hanning(grain_len)
    for _ in range(count):
        s = int(rng.uniform(0, max(1, n - grain_len)))
        grains[s:s + grain_len] += rng.uniform(0.2, 1.0) * shape * rng.choice((-1.0, 1.0))
    grains = fd_filter(grains, band_gain(freqs_for(n), 1800.0, 7500.0, 1.5))
    hiss = band_noise(n, rng, 2200.0, 6500.0, 1.2)
    flutter = 1.0 + 0.35 * np.sin(2 * np.pi * rng.uniform(9, 14) * t + rng.uniform(0, 6.28))
    flutter *= 1.0 + 0.2 * np.sin(2 * np.pi * rng.uniform(3, 5) * t)
    attack = np.clip(t / 0.03, 0.0, 1.0)
    release = np.clip((dur - t) / 0.09, 0.0, 1.0)
    grains /= np.std(grains) + 1e-12
    return level * (0.9 * grains + 0.18 * hiss) * flutter * attack * release


def ramrod_stroke(rng, f0, level=1.0):
    """꽂을대가 총열 안을 스윽 미끄러져 화약을 탁 다지는 소리(나무 막대 + 무딘 쇠 대롱 울림)."""
    dur = 0.24
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    # 스윽: 막대가 대롱 안을 미끄러지는 짧은 마찰음
    slide_len = int(0.07 * SR)
    slide = band_noise(slide_len, rng, 900.0, 3800.0, 1.5)
    ts = np.arange(slide_len) / SR
    slide *= np.sin(np.pi * np.clip(ts / 0.07, 0, 1)) ** 1.5 * (0.6 + 0.4 * ts / 0.07)
    out[:slide_len] += 0.20 * slide
    # 탁: 나무 끝이 다져진 화약에 닿는 순간
    hit = int(0.075 * SR)
    m = n - hit
    th = np.arange(m) / SR
    tap = np.zeros(m)
    for ratio, decay, amp in ((1.0, 0.040, 1.0), (2.31, 0.022, 0.45), (3.92, 0.012, 0.22)):
        tap += amp * np.sin(2 * np.pi * f0 * ratio * th + rng.uniform(0, 6.28)) * env_ad(m, 0.0008, decay)
    tap += 0.55 * np.sin(2 * np.pi * 190.0 * th) * env_ad(m, 0.001, 0.05)
    tap += 0.35 * band_noise(m, rng, 1200.0, 7000.0, 1.5) * env_ad(m, 0.0003, 0.004)
    out[hit:] += tap
    return level * out


def small_room(mono, rng, t60=0.32, wet=0.14):
    n = len(mono)
    ir_len = int(t60 * 1.3 * SR)
    t = np.arange(ir_len) / SR
    ir = rng.standard_normal(ir_len) * np.exp(-6.91 * t / t60)
    ir = fd_filter(ir, band_gain(freqs_for(ir_len), 180.0, 5200.0, 1.0))
    ir[: int(0.006 * SR)] = 0.0
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-12
    return mono + wet * np.convolve(mono, ir)[:n]


def finish(mono, rng_seed, target_rms_db, peak_db=-3.0):
    rng = np.random.default_rng(rng_seed)
    stereo = np.zeros((2, len(mono)))
    for ch in range(2):
        stereo[ch] = small_room(mono, np.random.default_rng(rng_seed + 11 * (ch + 1)))
    stereo[1] = np.roll(stereo[1], int(0.0006 * SR))  # a hair of width
    rms = np.sqrt(np.mean(stereo ** 2))
    stereo *= 10 ** (target_rms_db / 20.0) / (rms + 1e-12)
    peak = np.max(np.abs(stereo))
    ceiling = 10 ** (peak_db / 20.0)
    if peak > ceiling:
        stereo *= ceiling / peak
    n = stereo.shape[1]
    fade = np.clip((n / SR - np.arange(n) / SR) / 0.04, 0.0, 1.0)
    return stereo * fade


def make_a(rng):
    dur = 1.14
    mono = np.zeros(int(dur * SR))
    place(mono, 0.00, bag_thump(rng), 1.0)
    place(mono, 0.19, powder_pour(0.36, rng, 950.0), 0.28)
    place(mono, 0.58, ramrod_stroke(rng, 540.0), 0.95)
    place(mono, 0.82, ramrod_stroke(rng, 600.0), 0.80)
    return finish(mono, 2601, -18.0)


def make_b(rng):
    dur = 0.98
    mono = np.zeros(int(dur * SR))
    place(mono, 0.00, crate_set(rng), 1.0)
    place(mono, 0.07, cloth_rustle(0.20, rng, 800.0, 4600.0, 120.0), 0.30)
    place(mono, 0.30, powder_pour(0.55, rng, 1100.0), 0.40)
    return finish(mono, 2602, -19.0)


def make_c(rng):
    dur = 0.66
    mono = np.zeros(int(dur * SR))
    place(mono, 0.00, powder_pour(0.18, rng, 900.0), 0.26)
    place(mono, 0.14, ramrod_stroke(rng, 560.0), 1.0)
    place(mono, 0.36, ramrod_stroke(rng, 620.0), 0.85)
    return finish(mono, 2603, -18.0)


def main():
    out_dir = sys.argv[1] if len(sys.argv) > 1 else '.'
    os.makedirs(out_dir, exist_ok=True)
    for name, maker, seed in (
        ('reload_A_hwasom_ramrod.wav', make_a, 26091),
        ('reload_B_crate_pour.wav', make_b, 26092),
        ('reload_C_ramrod_quick.wav', make_c, 26093),
    ):
        stereo = maker(np.random.default_rng(seed))
        path = os.path.join(out_dir, name)
        sf.write(path, np.clip(stereo, -1.0, 1.0).T, SR, subtype='PCM_16', format='WAV')
        rms = 20 * np.log10(np.sqrt(np.mean(stereo ** 2)) + 1e-12)
        peak = 20 * np.log10(np.max(np.abs(stereo)) + 1e-12)
        print('%s %.2fs rms %.1f dB peak %.1f dB' % (name, stereo.shape[1] / SR, rms, peak))


main()
