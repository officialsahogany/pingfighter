# -*- coding: utf-8 -*-
"""환격전화 효과음 4종 합성 (2026-09-24).

- horn_call      : 뿔피리 호출(해동청·신기화전 호출). 옛 radio.wav 대체, 단발 3.4s.
- skyship_flight : 한지 기구 수송선 비행(바람·한지 떨림·밧줄/목재 삐걱·풍경). 옛 airplane.wav 대체, 10s 루프.
- firebird_flight: 화조뢰 불새 비행(불길·타닥임·날갯짓). 옛 drone.wav 대체, 8s 루프.
- qinggong_float : 세린 경공 부유(가벼운 바람 소용돌이·옷자락·기운). 옛 jetpack.wav 대체, 6s 루프.

루프 3종은 모든 성분을 루프 길이에 대해 원형(주기)으로 만든다: FFT 잡음은 원형이고, 정적 필터·잔향은
주파수 영역 곱(원형 합성곱), 변조 주파수는 1/L 의 정수배, 사건(삐걱·풍경·타닥임)은 끝에서 앞으로 감아 더한다.
그래서 교차 페이드 없이 끝→처음이 이어진다. 출력은 RIFF(fmt+data)만 있는 44.1kHz 16bit 스테레오.
usage: py -3 tools/synth_hwangyeok_sfx_20260924.py <out_dir>  (seeds are fixed; output is deterministic)
"""
import os
import sys

import numpy as np
import soundfile as sf

SR = 44100


# ---------------------------------------------------------------- helpers
def freqs_for(n):
    return np.fft.rfftfreq(n, 1.0 / SR)


def fd_filter(x, gain):
    """Circular (zero-phase) filtering: multiply the spectrum by a real gain curve."""
    X = np.fft.rfft(x)
    return np.fft.irfft(X * gain, len(x))


def band_gain(f, lo, hi, order=2.0):
    f = np.maximum(f, 1e-3)
    g = np.ones_like(f)
    if lo:
        g *= 1.0 / np.sqrt(1.0 + (lo / f) ** (2 * order))
    if hi:
        g *= 1.0 / np.sqrt(1.0 + (f / hi) ** (2 * order))
    return g


def log_bump(f, center, width_oct):
    f = np.maximum(f, 1e-3)
    return np.exp(-(np.log2(f / center) / width_oct) ** 2)


def colored_noise(n, rng, slope):
    """Circular noise with power ~ 1/f^slope (0 white, 1 pink, 2 brown)."""
    X = np.fft.rfft(rng.standard_normal(n))
    f = freqs_for(n)
    f[0] = f[1]
    X = X / f ** (slope * 0.5)
    y = np.fft.irfft(X, n)
    return y / (np.std(y) + 1e-12)


def periodic_lfo(t, L, terms):
    """Sum of sines whose frequencies are integer multiples of 1/L (so the LFO is L-periodic)."""
    y = np.zeros_like(t)
    for k, amp, ph in terms:
        y += amp * np.sin(2 * np.pi * k * t / L + ph)
    return y


def add_wrapped(buf, start, seg):
    n = len(buf)
    idx = (np.arange(len(seg)) + start) % n
    np.add.at(buf, idx, seg)


def circular_reverb(x, rng, t60, pre_delay, wet, lp=6000.0, early=()):
    """Circular convolution with a synthetic room IR (decorrelated per channel by the caller)."""
    n = len(x)
    ir_len = int(min(t60 * 1.2, n / SR * 0.8) * SR)
    t = np.arange(ir_len) / SR
    ir = rng.standard_normal(ir_len) * np.exp(-6.91 * t / t60)
    ir = fd_filter(ir, band_gain(freqs_for(ir_len), 120.0, lp, 1.0))
    ir[: int(pre_delay * SR)] = 0.0
    for delay, gain in early:
        ir[int(delay * SR)] += gain * 3.0
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-12
    pad = np.zeros(n)
    pad[:ir_len] = ir
    y = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(pad), n)
    return x + wet * y


def normalize(stereo, target_rms_db, peak_db=-1.0):
    rms = np.sqrt(np.mean(stereo ** 2))
    y = stereo * (10 ** (target_rms_db / 20.0) / (rms + 1e-12))
    peak_lin = 10 ** (peak_db / 20.0)
    over = np.max(np.abs(y))
    if over > peak_lin:
        # soft knee: pointwise tanh above 70% of the ceiling (loop-safe, no lookahead)
        knee = 0.7 * peak_lin
        mag = np.abs(y)
        sgn = np.sign(y)
        hot = mag > knee
        mag[hot] = knee + (peak_lin - knee) * np.tanh((mag[hot] - knee) / (peak_lin - knee))
        y = sgn * mag
    return y


def write_wav(path, stereo):
    data = np.clip(stereo, -1.0, 1.0)
    sf.write(path, data.T if data.shape[0] == 2 else data, SR, subtype='PCM_16', format='WAV')


# ---------------------------------------------------------------- 1. horn call (one-shot)
def horn_tone(dur, f0, rng, slur_to=None, slur_at=0.0, slur_time=0.12):
    n = int(dur * SR)
    t = np.arange(n) / SR
    cents = -160.0 * np.exp(-t / 0.075)                      # lip bend up into the note
    if slur_to is not None:
        target = 1200.0 * np.log2(slur_to / f0)
        ramp = np.clip((t - slur_at) / slur_time, 0.0, 1.0)
        ramp = ramp * ramp * (3 - 2 * ramp)
        cents += target * ramp
        cents += -45.0 * np.exp(-np.maximum(t - slur_at - slur_time, 0.0) / 0.05) * (t > slur_at + slur_time)
    vib = 8.5 * np.clip((t - 0.42) / 0.35, 0.0, 1.0)
    cents += vib * np.sin(2 * np.pi * 5.2 * t)
    cents += 3.0 * np.sin(2 * np.pi * 0.8 * t + 0.4)
    f = f0 * 2 ** (cents / 1200.0)
    phase = 2 * np.pi * np.cumsum(f) / SR

    att, rel = 0.11, 0.30
    amp = np.clip(t / att, 0, 1) ** 1.6
    amp *= np.clip((dur - t) / rel, 0, 1) ** 1.3
    amp *= 0.86 + 0.14 * np.clip((t - att) / (dur * 0.6), 0, 1)       # gentle swell
    amp *= 1.0 + 0.05 * colored_noise(n, rng, 2.0) * 0.4
    if slur_to is not None:
        amp *= 1.0 - 0.28 * np.exp(-((t - slur_at - slur_time * 0.5) / 0.05) ** 2)

    k = 1.75 - 0.75 * amp                                            # brighter when louder (brass)
    out = np.zeros(n)
    for h in range(1, 44):
        fh = h * f
        if np.min(fh) > 9000:
            break
        form = (0.30 + log_bump(fh, 560.0, 0.55) + 0.55 * log_bump(fh, 1350.0, 0.40)
                + 0.12 * log_bump(fh, 2400.0, 0.35))
        form /= 1.0 + (fh / 2600.0) ** 6
        a_h = h ** (-k) * form
        out += a_h * np.sin(h * phase + rng.uniform(0, 2 * np.pi))
    out *= amp
    out = np.tanh(out / (np.max(np.abs(out)) + 1e-9) * 1.1)         # a little conch rasp
    out = fd_filter(out, band_gain(freqs_for(n), 70.0, 3000.0, 2.0))  # keep the rasp from buzzing

    breath = fd_filter(colored_noise(n, rng, 1.0), band_gain(freqs_for(n), 600.0, 3500.0, 1.5))
    breath *= 0.035 * amp + 0.20 * np.exp(-t / 0.025) * (t < 0.08)
    return out + breath


def make_horn_call(rng):
    dur = 3.4
    n = int(dur * SR)
    mono = np.zeros(n)
    c1 = horn_tone(1.42, 174.6, rng)                                  # F3 long call
    c2 = horn_tone(1.08, 174.6, rng, slur_to=261.6, slur_at=0.24)      # F3 -> C4 overblow slur
    s1, s2 = 0, int(1.62 * SR)
    mono[s1:s1 + len(c1)] += c1
    mono[s2:s2 + len(c2)] += 0.92 * c2
    # open-air mountain echo + short ambience (linear, not circular: one-shot)
    L = np.zeros((2, n))
    for ch, (pan_dry, echo_pan) in enumerate(((1.0, 0.72), (0.95, 1.0))):
        y = mono * pan_dry
        for delay, gain in ((0.43, 0.24 * echo_pan), (0.87, 0.12 * (1.7 - echo_pan))):
            d = int(delay * SR)
            e = np.zeros(n)
            e[d:] = mono[: n - d]
            e = fd_filter(e, band_gain(freqs_for(n), 160.0, 2400.0, 1.2))
            y = y + gain * e
        L[ch] = y
    rv_rng = np.random.default_rng(424)
    for ch in range(2):
        t60 = 1.5
        ir_len = int(t60 * SR)
        tt = np.arange(ir_len) / SR
        ir = rv_rng.standard_normal(ir_len) * np.exp(-6.91 * tt / t60)
        ir = fd_filter(ir, band_gain(freqs_for(ir_len), 150.0, 4200.0, 1.0))
        ir[: int(0.025 * SR)] = 0
        ir /= np.sqrt(np.sum(ir ** 2))
        wet = np.convolve(L[ch], ir)[:n]
        L[ch] = L[ch] + 0.16 * wet
    fade = np.clip((dur - np.arange(n) / SR) / 0.35, 0, 1)
    return normalize(L * fade, -17.0)


# ---------------------------------------------------------------- 2. skyship flight (loop)
def creak(rng, dur, r0, r1, formants):
    n = int(dur * SR)
    t = np.arange(n) / SR
    rate = r0 + (r1 - r0) * (t / dur) ** 0.8
    rate *= 1.0 + 0.06 * np.sin(2 * np.pi * rng.uniform(5, 9) * t)
    pulse_phase = np.cumsum(rate) / SR
    ticks = np.diff(np.floor(pulse_phase), prepend=0.0) > 0
    env = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.7
    train = ticks * env * (0.7 + 0.3 * rng.random(n))
    ir_n = int(0.05 * SR)
    ti = np.arange(ir_n) / SR
    ir = np.zeros(ir_n)
    for fc, decay, g in formants:
        ir += g * np.exp(-ti / decay) * np.sin(2 * np.pi * fc * ti)
    y = np.convolve(train, ir)[:n]
    return y / (np.max(np.abs(y)) + 1e-9)


def chime(rng, dur=2.2, f1=1480.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for ratio, decay, g in ((1.0, 1.6, 1.0), (2.32, 0.95, 0.42), (4.25, 0.5, 0.22), (6.63, 0.28, 0.12)):
        y += g * np.exp(-t / decay) * np.sin(2 * np.pi * f1 * ratio * t + rng.uniform(0, 6.28))
    y *= 1 - np.exp(-t / 0.002)
    y[: int(0.004 * SR)] += 0.3 * rng.standard_normal(int(0.004 * SR))
    return y / np.max(np.abs(y))


def make_skyship(rng, L=10.0):
    n = int(L * SR)
    t = np.arange(n) / SR
    f = freqs_for(n)
    out = np.zeros((2, n))
    gust = 0.62 + periodic_lfo(t, L, ((1, 0.20, 0.3), (2, 0.10, 1.9), (3, 0.07, 4.0), (7, 0.035, 2.2)))
    for ch in range(2):
        body = fd_filter(colored_noise(n, rng, 1.0), band_gain(f, 110.0, 1100.0, 1.4))
        air = fd_filter(colored_noise(n, rng, 0.6), band_gain(f, 900.0, 5200.0, 1.2))
        out[ch] += 0.55 * body * gust + 0.10 * air * gust ** 2
        # rigging howl: a band that slowly drifts 420..760 Hz (bank of fixed bands, L-periodic weights)
        centre = 560.0 * np.exp(0.26 * periodic_lfo(t, L, ((1, 1.0, 0.8 + ch), (3, 0.35, 2.0))))
        howl = np.zeros(n)
        base = colored_noise(n, rng, 0.0)
        for fc in np.geomspace(380.0, 860.0, 9):
            band = fd_filter(base, log_bump(f, fc, 0.045))
            band /= np.std(band) + 1e-12
            w = np.exp(-(np.log2(centre / fc) / 0.07) ** 2)
            howl += band * w
        out[ch] += 0.045 * howl * gust ** 1.5
    # hanji envelope flutter: AM noise at 17 Hz (170 cycles / 10 s) swelling with the gusts
    flutter_src = fd_filter(colored_noise(n, rng, 0.8), band_gain(f, 180.0, 2200.0, 1.3))
    flutter_am = (0.5 + 0.5 * np.sin(2 * np.pi * 17.0 * t)) ** 3
    flutter_env = np.clip((gust - 0.66) / 0.25, 0, 1) ** 1.5
    out[0] += 0.22 * flutter_src * flutter_am * flutter_env
    out[1] += 0.18 * np.roll(flutter_src * flutter_am * flutter_env, int(0.013 * SR))
    # pennant snapping: faster, brighter flutter in two short episodes
    pen_src = fd_filter(colored_noise(n, rng, 0.3), band_gain(f, 900.0, 6500.0, 1.2))
    pen_am = (0.5 + 0.5 * np.sin(2 * np.pi * 11.0 * t)) ** 4
    pen_env = np.zeros(n)
    for c, w in ((2.4, 0.45), (7.3, 0.38)):
        pen_env += np.exp(-((((t - c + L / 2) % L) - L / 2) / w) ** 2)
    out[1] += 0.09 * pen_src * pen_am * pen_env
    out[0] += 0.05 * pen_src * pen_am * pen_env
    # rope / hull creaks (wrapped events)
    for start, dur, r0, r1, pan, g in ((1.15, 0.55, 28, 55, 0.3, 0.16), (4.05, 0.8, 22, 38, 0.7, 0.13),
                                       (6.55, 0.42, 40, 70, 0.45, 0.10), (8.9, 0.65, 25, 46, 0.25, 0.14)):
        seg = creak(rng, dur, r0, r1, ((rng.uniform(480, 620), 0.010, 1.0), (rng.uniform(1050, 1300), 0.007, 0.55),
                                       (rng.uniform(2100, 2600), 0.004, 0.25)))
        add_wrapped(out[0], int(start * SR), g * (1 - pan) * 2 * seg)
        add_wrapped(out[1], int(start * SR), g * pan * 2 * seg)
    # 풍경 (wind-bell under the lanterns): two soft double taps on gust peaks
    for start, f1, pan in ((3.05, 1480.0, 0.35), (3.24, 1480.0, 0.35), (8.1, 1320.0, 0.68)):
        seg = chime(rng, 2.2, f1)
        add_wrapped(out[0], int(start * SR), 0.05 * (1 - pan) * 2 * seg)
        add_wrapped(out[1], int(start * SR), 0.05 * pan * 2 * seg)
    for ch in range(2):
        out[ch] = circular_reverb(out[ch], np.random.default_rng(90 + ch), 0.9, 0.018, 0.18, 5000.0)
    return normalize(out, -17.0)


# ---------------------------------------------------------------- 3. firebird flight (loop)
def make_firebird(rng, L=8.0):
    n = int(L * SR)
    t = np.arange(n) / SR
    f = freqs_for(n)
    out = np.zeros((2, n))
    flicker = 0.78 + periodic_lfo(t, L, ((24, 0.09, 0.1), (37, 0.07, 1.3), (53, 0.05, 2.9), (5, 0.08, 0.6), (2, 0.06, 4.2)))
    beat_period = 0.4                                                  # 2.5 Hz wing beats, 20 per loop
    beat_env = np.zeros(n)
    beat_idx = np.arange(20)
    for i in beat_idx:
        c = i * beat_period
        x = (t - c) % L
        a = 0.85 + 0.15 * np.sin(2 * np.pi * i / 20 * 3 + 0.7)
        beat_env += a * np.where(x < 0.06, (x / 0.06) ** 1.5, np.exp(-(x - 0.06) / 0.16)) * (x < 0.38)
    for ch in range(2):
        roar = fd_filter(colored_noise(n, rng, 1.7), band_gain(f, 45.0, 700.0, 1.3))
        hiss = fd_filter(colored_noise(n, rng, 0.4), band_gain(f, 1600.0, 7000.0, 1.2))
        out[ch] += 0.60 * roar * flicker + 0.07 * hiss * flicker ** 2
        whoosh = fd_filter(colored_noise(n, rng, 0.9), band_gain(f, 260.0, 1900.0, 1.6))
        out[ch] += 0.42 * whoosh * beat_env
        thump = fd_filter(colored_noise(n, rng, 1.5), band_gain(f, 50.0, 180.0, 2.0))
        out[ch] += 0.30 * thump * beat_env ** 2
    # two flame flares per loop
    flare_env = np.zeros(n)
    for c in (1.3, 5.3):
        x = (t - c) % L
        flare_env += np.where(x < 0.18, (x / 0.18) ** 2, np.exp(-(x - 0.18) / 0.35)) * (x < 1.6)
    flare = fd_filter(colored_noise(n, rng, 1.2), band_gain(f, 70.0, 1400.0, 1.2))
    out += 0.45 * flare * flare_env
    # crackles: sparse pops, high-passed, a few larger low pops
    crack = np.zeros((2, n))
    count = int(15 * L)
    for _ in range(count):
        pos = rng.integers(0, n)
        ln = int(rng.uniform(0.0008, 0.005) * SR)
        seg = rng.standard_normal(ln) * np.exp(-np.arange(ln) / (ln * 0.25))
        amp = rng.lognormal(-0.2, 0.7)
        pan = rng.uniform(0.2, 0.8)
        add_wrapped(crack[0], pos, amp * (1 - pan) * seg)
        add_wrapped(crack[1], pos, amp * pan * seg)
    for ch in range(2):
        crack[ch] = fd_filter(crack[ch], band_gain(f, 1300.0, 9000.0, 1.5))
    out += 0.16 * crack / (np.std(crack) * 6 + 1e-9)
    for ch in range(2):
        out[ch] = circular_reverb(out[ch], np.random.default_rng(70 + ch), 0.7, 0.012, 0.14, 5200.0)
    return normalize(out, -20.0)


# ---------------------------------------------------------------- 4. qinggong float (loop)
def make_qinggong(rng, L=6.0):
    n = int(L * SR)
    t = np.arange(n) / SR
    f = freqs_for(n)
    out = np.zeros((2, n))
    swell = 0.7 + periodic_lfo(t, L, ((1, 0.12, 0.2), (2, 0.20, 2.4), (5, 0.04, 1.1)))
    for ch in range(2):
        air = fd_filter(colored_noise(n, rng, 0.9), band_gain(f, 260.0, 3200.0, 1.3))
        out[ch] += 0.20 * air * swell
        sweep_phase = 2 * np.pi * 2 * t / L + ch * 0.9                  # two swirls per loop
        centre = 950.0 * np.exp(0.48 * np.sin(sweep_phase))
        whoosh = 0.55 + 0.45 * np.abs(np.cos(sweep_phase)) ** 1.5      # loudest where the sweep moves fastest
        base = colored_noise(n, rng, 0.0)
        swirl = np.zeros(n)
        for fc in np.geomspace(480.0, 1900.0, 16):
            band = fd_filter(base, log_bump(f, fc, 0.04))
            band /= np.std(band) + 1e-12
            swirl += band * np.exp(-(np.log2(centre / fc) / 0.08) ** 2)
        out[ch] += 0.22 * swirl * swell * whoosh
    # qi shimmer: soft G-D pad, every partial an integer number of cycles per loop
    pad = np.zeros((2, n))
    for fr, g in ((392.0, 1.0), (588.0, 0.55), (784.0, 0.32), (1176.0, 0.12)):
        for ch, det in ((0, -0.5), (1, 0.5)):
            fr2 = fr + det
            pad[ch] += g * np.sin(2 * np.pi * fr2 * t + 0.7 * ch)
    trem = 0.75 + 0.25 * np.sin(2 * np.pi * 3 * t / L)
    out += 0.034 * pad * trem * swell
    # robe flutter: gentle AM bursts at 11 Hz (66 cycles per loop)
    cloth = fd_filter(colored_noise(n, rng, 0.7), band_gain(f, 420.0, 3600.0, 1.3))
    cloth_am = (0.5 + 0.5 * np.sin(2 * np.pi * 11.0 * t)) ** 3
    cloth_env = np.zeros(n)
    for c, w in ((1.2, 0.35), (4.1, 0.30)):
        cloth_env += np.exp(-((((t - c + L / 2) % L) - L / 2) / w) ** 2)
    out[0] += 0.14 * cloth * cloth_am * cloth_env
    out[1] += 0.10 * np.roll(cloth * cloth_am * cloth_env, int(0.009 * SR))
    for ch in range(2):
        out[ch] = circular_reverb(out[ch], np.random.default_rng(50 + ch), 1.1, 0.02, 0.22, 6000.0)
    return normalize(out, -21.0)


def main():
    out_dir = sys.argv[1]
    os.makedirs(out_dir, exist_ok=True)
    jobs = (
        ('commando_horn_call_hwangyeok_v1.wav', lambda: make_horn_call(np.random.default_rng(924001))),
        ('commando_skyship_flight_hwangyeok_v1.wav', lambda: make_skyship(np.random.default_rng(924002))),
        ('commando_firebird_flight_hwangyeok_v1.wav', lambda: make_firebird(np.random.default_rng(924003))),
        ('viper_qinggong_float_hwangyeok_v1.wav', lambda: make_qinggong(np.random.default_rng(924004))),
    )
    for name, fn in jobs:
        y = fn()
        write_wav(os.path.join(out_dir, name), y)
        rms = 20 * np.log10(np.sqrt(np.mean(y ** 2)))
        pk = 20 * np.log10(np.max(np.abs(y)))
        jump = np.max(np.abs(y[:, 0] - y[:, -1]))
        step = np.percentile(np.abs(np.diff(y, axis=1)), 99.9)
        print('%-44s %.2fs rms %.1f dBFS peak %.1f dBFS wrap-jump %.4f (p99.9 step %.4f)'
              % (name, y.shape[1] / SR, rms, pk, jump, step))


if __name__ == '__main__':
    main()
