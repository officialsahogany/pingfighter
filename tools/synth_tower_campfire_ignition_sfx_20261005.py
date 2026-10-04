# -*- coding: utf-8 -*-
"""모닥불 노드 점화 연출 효과음 후보 합성 (2026-10-05).

처음 모닥불을 누르면 도깨비불 세 개(청·분홍·옥빛)가 화로 위로 모여 하나가 되고(모임 0.72초),
그 자리에서 오색 불꽃이 반동하며 피어오른다(피어남 0.36초, 그 뒤 16칸 반복).
연출 시계와 경로는 tower_campfire_presentation_state.gd(IGNITION_GATHER_SEC 0.72,
IGNITION_BLOOM_SEC 0.36)와 tower_campfire_presentation_renderer.gd(CAMPFIRE_WISP_STARTS,
모이는 점 = 불꽃 바닥에서 불꽃 높이 0.42 위, 이차 가감속, 크기 1.0 -> 0.76, 불꽃 크기 0.72 -> 1.0
TRANS_BACK)를 그대로 옮긴다.

큐 두 개
  tower_campfire_wisp_merge : 누르는 순간(0초)에 울린다. 세 불씨가 각자 자리에서 날아와
                              0.72초에 한 점으로 모인다. 1.0초 길이(0.72초 뒤는 빠른 풀림과 잔향).
  tower_campfire_ignite     : 불꽃이 처음 그려지는 틱(0.72초를 처음 넘는 틱)에 울린다. 화르륵 붙고
                              반동(약 0.2초)한 뒤 타닥타닥 타는 소리가 4초에 걸쳐 잦아든다.

후보
  A spirit : 도깨비불마다 숨결 섞인 맑은 음(C5·G5·C6 열린 5도, 처음엔 살짝 어긋나 맥놀이하다가
             모일 때 순정 음정으로 맞물림) + 불씨 날갯짓 + 반짝이 꼬리.
             점화는 화르륵 + 오색(G5 C6 D6 G6 C7) 반짝 오름 + 은은한 빛 울림 + 타닥 불.
  B nature : 음 없는 불 소리만. 작은 불꽃 세 개가 펄럭이며 날아와 빨려 들어가고, 큰 화르륵 + 불티 + 타닥 불.
  C ritual : 불씨마다 작은 무구 방울이 짤랑이며 모여든다. 점화 때 청동 화로가 웅 하고 울린다(놋그릇
             비조화 배음) + 화르륵 + 타닥 불.

음 높이가 있는 층은 타워 노드 배경음악 6곡의 음 분포(F G E A C D 순)와 부딪힘이 적은 C·G·D 만 쓴다.

usage: py -3 tools/synth_tower_campfire_ignition_sfx_20261005.py <out_dir>
           후보 3안(큐 두 개씩) + 이어 붙인 미리듣기(merge 0초, ignite 0.7167초 = 60 Hz 첫 피어남 틱)
       py -3 tools/synth_tower_campfire_ignition_sfx_20261005.py --ship <A|B|C> <sounds_dir>
           게임에 넣는 tower_campfire_wisp_merge.wav · tower_campfire_ignite.wav
(seeds fixed; deterministic) 48 kHz 16 bit 스테레오, RIFF(fmt+data)만.
"""
import os
import sys

import numpy as np
import soundfile as sf
from scipy import signal
from scipy.ndimage import minimum_filter1d

SR = 48000
GATHER = 0.72
BLOOM = 0.36
MERGE_DUR = 1.0
IGNITE_DUR = 4.0
# 누른 프레임도 연출을 한 번 진행하므로(입력 -> advance -> 그리기) 피어남 큐는 모임 큐보다
# 43틱 뒤(60 Hz, 0.7167 s)에 울린다. 실녹화(10/05) 클릭 60번째 프레임, 첫 피어남 103번째 프레임.
FIRST_BLOOM_TICK = 43.0 / 60.0
# 갱신 주기별 피어남 큐 시각: 72 Hz 0.708 s, 144 Hz 0.715 s, 60·120·240 Hz 0.717 s. 빨림은 그 끝에 맞춘다.
SWELL_END = 0.716
CEILING_DB = -1.0
# 가장 큰 400 ms 창(BS.1770 K 가중) 목표. 런타임 이득은 CUE_SPECS gain_db 가 정한다.
MERGE_TARGET_M400 = -15.0
IGNITE_TARGET_M400 = -13.0

# ---------------------------------------------------------------- presentation geometry
# 760x750 기준 캔버스. 화로 몸통 190 px, 원본 512 px, 가장자리 띠 중심 y = 223 + 212.5 * 190/512.
WISP_STARTS = {
    'cyan': np.array([220.0, 330.0]),
    'violet': np.array([545.0, 320.0]),
    'jade': np.array([380.0, 160.0]),
}
FLAME_ANCHOR = np.array([380.0, 223.0 + 212.5 * 190.0 / 512.0])
GATHER_TARGET = FLAME_ANCHOR - np.array([0.0, 104.0 * 0.42])
PAN_WIDTH = 1.4  # (x - 380) / 380 를 좌우 위치로 펼치는 폭 (모달이 화면 가운데를 넓게 차지)


def smoothstep(e0, e1, x):
    u = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return u * u * (3.0 - 2.0 * u)


def quad_in_out(u):
    u = np.clip(u, 0.0, 1.0)
    return np.where(u < 0.5, 2.0 * u * u, 1.0 - 2.0 * (1.0 - u) ** 2)


def back_out(u, s=1.70158):
    """Godot TRANS_BACK + EASE_OUT (Penner back-out)."""
    u = np.clip(u, 0.0, 1.0) - 1.0
    return u * u * ((s + 1.0) * u + s) + 1.0


def wisp_track(name, n):
    """Position, pan, speed (0..1) and progress of one wisp, sample-accurate."""
    t = np.arange(n) / SR
    u = np.clip(t / GATHER, 0.0, 1.0)
    p = quad_in_out(u)
    start = WISP_STARTS[name]
    pos = start[None, :] + (GATHER_TARGET - start)[None, :] * p[:, None]
    dp = np.where(u < 0.5, 4.0 * u, 4.0 * (1.0 - u)) * (t < GATHER)
    dist = float(np.linalg.norm(GATHER_TARGET - start))
    speed = dp * dist / GATHER  # px/s
    pan_pos = np.clip((pos[:, 0] - 380.0) / 380.0 * PAN_WIDTH, -1.0, 1.0)
    return {
        't': t,
        'p': p,
        'speed01': speed / 487.0,  # the fastest wisp peaks at 487 px/s
        'pan': pan_pos,
        'height': np.clip((300.0 - pos[:, 1]) / 140.0, 0.0, 1.0),
        'dist': dist,
    }


# ---------------------------------------------------------------- dsp helpers
def filt(x, kind, f, order=2):
    if kind == 'bp':
        lo, hi = f
        sos = signal.butter(order, [lo, min(hi, SR * 0.45)], btype='bandpass', fs=SR, output='sos')
    else:
        sos = signal.butter(order, f, btype=kind, fs=SR, output='sos')
    return signal.sosfilt(sos, x)


def norm(x):
    return x / (np.sqrt(np.mean(x ** 2)) + 1e-12)


def slow_noise(n, rng, cutoff):
    """Smooth zero-mean unit-std random control signal."""
    return norm(filt(rng.standard_normal(n), 'low', cutoff, 2))


def svf(x, fc, q, mode):
    """Zavalishin TPT state-variable filter with per-sample cutoff (Hz)."""
    n = len(x)
    fc = np.broadcast_to(np.asarray(fc, dtype=float), (n,))
    q = np.broadcast_to(np.asarray(q, dtype=float), (n,))
    g = np.tan(np.pi * np.clip(fc, 20.0, SR * 0.45) / SR)
    k = 1.0 / np.maximum(q, 0.3)
    a1 = 1.0 / (1.0 + g * (g + k))
    a2 = g * a1
    a3 = g * a2
    xs = x.tolist()
    A1 = a1.tolist()
    A2 = a2.tolist()
    A3 = a3.tolist()
    K = k.tolist()
    out = [0.0] * n
    ic1 = 0.0
    ic2 = 0.0
    for i in range(n):
        v3 = xs[i] - ic2
        v1 = A1[i] * ic1 + A2[i] * v3
        v2 = ic2 + A2[i] * ic1 + A3[i] * v3
        ic1 = 2.0 * v1 - ic1
        ic2 = 2.0 * v2 - ic2
        if mode == 'lp':
            out[i] = v2
        elif mode == 'bp':  # unity gain at the centre
            out[i] = K[i] * v1
        else:
            out[i] = xs[i] - K[i] * v1 - v2
    return np.array(out)


def pan(mono, p):
    """Equal-power pan, p in [-1, 1] (scalar or per-sample)."""
    a = (np.clip(p, -1.0, 1.0) + 1.0) * np.pi / 4.0
    return np.vstack([mono * np.cos(a), mono * np.sin(a)])


def place(buf, start_s, seg, gain=1.0, tail_ms=6.0):
    seg = seg if seg.ndim == 2 else np.vstack([seg, seg])
    m = int(tail_ms * 1e-3 * SR)
    if seg.shape[1] > 2 * m and m > 0:
        seg = seg.copy()
        seg[:, -m:] *= 0.5 + 0.5 * np.cos(np.linspace(0.0, np.pi, m))
    s = int(round(start_s * SR))
    if s < 0:
        seg = seg[:, -s:]
        s = 0
    e = min(buf.shape[1], s + seg.shape[1])
    if e > s:
        buf[:, s:e] += gain * seg[:, : e - s]


def make_ir(seed, length, bands, predelay, build=0.02):
    rng = np.random.default_rng(seed)
    n = int(length * SR)
    tt = np.arange(n) / SR
    ir = np.zeros(n)
    for lo, hi, t60 in bands:
        nb = rng.standard_normal(n)
        if lo <= 0:
            nb = filt(nb, 'low', hi, 2)
        elif hi >= SR * 0.45:
            nb = filt(nb, 'high', lo, 2)
        else:
            nb = filt(nb, 'bp', (lo, hi), 2)
        ir += nb * np.exp(-6.91 * tt / t60)
    ir *= np.clip(tt / build, 0.0, 1.0)  # diffuse build-up, no hard first tap
    ir = np.concatenate([np.zeros(int(predelay * SR)), ir])[:n]
    return ir / (np.sqrt(np.sum(ir ** 2)) + 1e-12)


# 밤 골짜기의 열린 공기: 저역은 빨리 걷히고 중역이 조금 남는다(돌담·누각 반사).
VALLEY_BANDS = ((0, 450, 0.9), (450, 1800, 1.25), (1800, 5500, 0.95), (5500, 24000, 0.5))
VALLEY = [make_ir(51011, 2.0, VALLEY_BANDS, 0.019), make_ir(51012, 2.0, VALLEY_BANDS, 0.024)]
# 가까운 작은 공간: 화로 둘레의 짧은 반사(불 소리 몸통이 뜨지 않게).
NEAR_BANDS = ((0, 450, 0.32), (450, 1800, 0.30), (1800, 5500, 0.22), (5500, 24000, 0.14))
NEAR = [make_ir(51021, 0.7, NEAR_BANDS, 0.005, 0.008), make_ir(51022, 0.7, NEAR_BANDS, 0.007, 0.008)]


def reverb(stereo, irs, wet, dry=1.0, wet_hp=200.0):
    """Convolution send; the wet return is high-passed so the tail never turns into low mud."""
    stereo = stereo if stereo.ndim == 2 else np.vstack([stereo, stereo])
    out = np.zeros_like(stereo)
    for ch in range(2):
        w = signal.fftconvolve(stereo[ch], irs[ch])[: stereo.shape[1]]
        if wet_hp:
            w = filt(w, 'high', wet_hp, 2)
        out[ch] = dry * stereo[ch] + wet * w
    return out


def pad_to(x, n):
    if x.ndim == 1:
        return np.concatenate([x, np.zeros(max(0, n - len(x)))])[:n]
    return np.concatenate([x, np.zeros((x.shape[0], max(0, n - x.shape[1])))], axis=1)[:, :n]


# ---------------------------------------------------------------- shared tonal voices
BRONZE = (
    # ratio, amp, decay, beat-partner level
    (1.0, 1.00, 2.1, 0.42),
    (2.405, 0.34, 0.95, 0.30),
    (2.96, 0.20, 0.62, 0.0),
    (4.08, 0.13, 0.36, 0.22),
    (5.43, 0.075, 0.21, 0.0),
    (6.94, 0.045, 0.12, 0.0),
)


def bell(f0, dur, seed, strike=0.18, decay_scale=1.0, partials=BRONZE):
    """Small bronze/glass bell: bright prime with slow beating, inharmonic upper partials."""
    rng = np.random.default_rng(seed)
    n = int(dur * SR)
    tt = np.arange(n) / SR
    out = np.zeros(n)
    for ratio, amp, decay, partner in partials:
        f = f0 * ratio
        if f >= SR * 0.42:
            continue
        s = np.sin(2 * np.pi * f * tt + rng.uniform(0, 2 * np.pi))
        if partner > 0:
            s += partner * np.sin(2 * np.pi * (f + rng.uniform(1.1, 2.6)) * tt + rng.uniform(0, 2 * np.pi))
        out += amp * np.exp(-tt / (decay * decay_scale)) * s
    out *= np.clip(tt / 0.0007, 0.0, 1.0)
    pk = np.max(np.abs(out)) + 1e-12
    if strike > 0:
        m = int(0.007 * SR)
        click = filt(rng.standard_normal(m), 'bp', (2600.0, 9500.0), 2) * np.exp(-np.arange(m) / (0.0010 * SR))
        out[:m] += strike * pk * click / (np.max(np.abs(click)) + 1e-12)
    return out


def tink(rng, f, decay):
    """One tiny glassy spark: sine + a quick inharmonic upper partial."""
    m = int(min(0.12, decay * 6.0) * SR) + 16
    tt = np.arange(m) / SR
    g = np.sin(2 * np.pi * f * tt + rng.uniform(0, 2 * np.pi))
    if f * 2.76 < 15000.0:
        g += 0.28 * np.sin(2 * np.pi * f * 2.76 * tt) * np.exp(-tt / (decay * 0.35))
    return g * np.clip(tt / 0.0005, 0.0, 1.0) * np.exp(-tt / decay)


# ---------------------------------------------------------------- fire voices
def crackles(rng, n, rate, lo, hi, dur_ms=(0.4, 2.6), sigma=0.8, cluster=0.3, pop_prob=0.0,
             width=0.8, amp_env=None):
    """Poisson wood crackles with a time-varying rate (events/s). Some come as tiny 2-4 click
    clusters (톡-토독), some carry a low pop body (탁). Returns stereo."""
    out = np.zeros((2, n))
    dur = n / SR
    peak_rate = float(np.max(rate)) + 1e-6
    times = np.sort(rng.uniform(0.0, dur, rng.poisson(peak_rate * dur)))
    for tc in times:
        i = int(tc * SR)
        if i >= n or rng.uniform() > rate[i] / peak_rate:
            continue
        size = 1.0 if amp_env is None else float(amp_env[i])
        amp = min(float(np.exp(rng.normal(0.0, sigma))), 2.4) * size
        p = rng.uniform(-width, width)
        clicks = 1 if rng.uniform() > cluster else int(rng.integers(2, 5))
        offset = 0.0
        for c in range(clicks):
            m = max(24, int(rng.uniform(*dur_ms) * 1e-3 * SR))
            grain = rng.standard_normal(m) * np.exp(-np.arange(m) / (m * 0.22))
            fc = float(np.exp(rng.uniform(np.log(lo), np.log(hi))))
            b, a = signal.iirpeak(fc, Q=rng.uniform(1.4, 4.5), fs=SR)
            grain = signal.lfilter(b, a, grain)
            grain *= np.clip(np.arange(m) / (0.00015 * SR), 0.0, 1.0)
            grain /= np.max(np.abs(grain)) + 1e-12
            ca = amp * (1.0 if c == 0 else rng.uniform(0.25, 0.7))
            if c == 0 and pop_prob and rng.uniform() < pop_prob * size:
                pm = int(0.016 * SR)
                tt = np.arange(pm) / SR
                body = np.sin(2 * np.pi * rng.uniform(240.0, 760.0) * tt) * np.exp(-tt / 0.0032)
                seg = np.zeros(max(m, pm))
                seg[:m] += grain
                seg[:pm] += 0.9 * body * np.clip(tt / 0.0004, 0, 1)
                grain = seg
                ca *= 1.35
            place(out, (i / SR) + offset, pan(grain, p + rng.uniform(-0.08, 0.08)), ca, 2.0)
            offset += rng.uniform(0.004, 0.022)
    return out


def log_snap(rng, big=1.0):
    """One satisfying 탁: a sharp broadband snap with a short woody body and a tiny ember spray."""
    n = int(0.16 * SR)
    tt = np.arange(n) / SR
    snap = filt(rng.standard_normal(n), 'bp', (700.0, 6500.0), 2) * np.exp(-tt / 0.0016)
    body_f = rng.uniform(260.0, 440.0)
    body = np.sin(2 * np.pi * body_f * tt) * np.exp(-tt / 0.006) + 0.5 * np.sin(2 * np.pi * body_f * 2.3 * tt) * np.exp(-tt / 0.003)
    spray = np.zeros(n)
    for _ in range(int(rng.integers(3, 7))):
        s = int(rng.uniform(0.006, 0.07) * SR)
        m = int(rng.uniform(0.0004, 0.0016) * SR) + 8
        g = filt(rng.standard_normal(m), 'bp', (2200.0, 8000.0), 2) * np.exp(-np.arange(m) / (m * 0.3))
        e = min(n, s + m)
        spray[s:e] += rng.uniform(0.15, 0.45) * g[: e - s]
    out = norm(snap) * 1.0 + 0.85 * norm(body) * np.exp(-tt / 0.012) + 0.5 * norm(spray + 1e-9) * (spray != 0)
    out *= np.clip(tt / 0.0003, 0.0, 1.0)
    out = filt(out, 'low', 9000.0, 2)
    return big * out / (np.max(np.abs(out)) + 1e-12)


def fire_bed(rng, n, level, bright):
    """Burning flame: lapping low roar, fluttering mid body, gusty hiss. Stereo, decorrelated."""
    out = np.zeros((2, n))
    lap = slow_noise(n, rng, 5.5)  # shared lapping so the roar breathes as one flame
    for ch in range(2):
        r = np.random.default_rng(int(rng.integers(1 << 31)))
        roar = norm(filt(r.standard_normal(n), 'bp', (55.0, 300.0), 2))
        body = norm(filt(r.standard_normal(n), 'bp', (220.0, 2400.0), 1))
        body = norm(svf(body, 600.0 + 1800.0 * bright, 0.6, 'lp') + 1e-9)
        hiss = norm(filt(r.standard_normal(n), 'bp', (2600.0, 7000.0), 2))
        flick = slow_noise(n, r, 12.0)
        gust = slow_noise(n, r, 2.0)
        am_roar = np.clip(0.65 + 0.35 * lap, 0.15, 1.6)
        am_body = np.clip(0.55 + 0.45 * flick, 0.05, 1.7)
        am_hiss = np.clip(0.4 + 0.45 * gust, 0.0, 1.5) ** 2
        out[ch] = level * (0.55 * roar * am_roar + 0.45 * body * am_body + 0.04 * hiss * am_hiss)
    return out


def whoomph(rng, n, fc_top=5200.0, fc_floor=360.0, fall=0.12, decay=0.34, tail=1.0, swell=0.13, roll=0.55):
    """화르륵: the catch. Bright noise that darkens as it takes, swelling over the first ~0.13 s
    (the flame grows into its back-out overshoot), with a rolling turbulent flutter (르르)."""
    tt = np.arange(n) / SR
    x = norm(rng.standard_normal(n))
    lp = svf(x, fc_floor + fc_top * np.exp(-tt / fall), 0.65, 'lp')
    body = filt(rng.standard_normal(n), 'bp', (90.0, 700.0), 2)
    deep = filt(rng.standard_normal(n), 'low', 220.0, 2)
    roll_am = np.clip(1.0 + roll * slow_noise(n, rng, 26.0), 0.1, 2.2)
    roll_am = 1.0 + (roll_am - 1.0) * np.exp(-tt / 0.45)
    env = (1.0 - np.exp(-tt / 0.010)) * (0.74 * np.exp(-tt / decay) + 0.26 * np.exp(-tt / tail))
    env *= 0.62 + 0.38 * smoothstep(0.0, swell, tt)
    return (0.62 * norm(lp) + 0.62 * norm(body) + 0.50 * norm(deep)) * env * roll_am


def thump(n, f_top=58.0, f_floor=46.0, fall=0.05, decay=0.17, level=1.0):
    """Soft low fwoomp under the catch (warm, not an explosion)."""
    tt = np.arange(n) / SR
    f = f_floor + f_top * np.exp(-tt / fall)
    ph = 2 * np.pi * np.cumsum(f) / SR
    env = np.clip(tt / 0.004, 0.0, 1.0) * np.exp(-tt / decay)
    return level * (np.sin(ph) + 0.30 * np.sin(2 * ph) + 0.10 * np.sin(3 * ph)) * env


# ---------------------------------------------------------------- merge voices
def alive_env(t, fade_in=0.07, release=0.055):
    """The wisps exist from the click; they are absorbed at the gather point."""
    rel = np.exp(-np.maximum(t - GATHER, 0.0) / release)
    return smoothstep(0.0, fade_in, t) * rel


def wisp_flutter(rng, n, tr, f_base, level=1.0):
    """A small spirit flame flying: a soft breathy flutter (팔락) whose band rises with speed."""
    t = tr['t']
    s = tr['speed01']
    p = tr['p']
    x = norm(rng.standard_normal(n))
    fc = f_base * (0.72 + 0.55 * s + 0.30 * p + 0.25 * tr['height'])
    body = svf(x, fc, 0.85 + 0.6 * s, 'bp')
    soft = svf(norm(rng.standard_normal(n)), 300.0 + 420.0 * s, 0.7, 'lp')
    flick = np.clip(0.55 + 0.5 * slow_noise(n, rng, 15.0), 0.05, 1.8)
    lick_rate = 8.0 + 3.0 * slow_noise(n, rng, 1.5)
    lick = 1.0 + 0.30 * np.sin(2 * np.pi * np.cumsum(lick_rate) / SR + rng.uniform(0, 6.28))
    amp = (0.10 + 0.90 * np.clip(s, 0.0, 1.2) ** 1.4) * (0.35 + 0.65 * p ** 0.8) * flick * lick * alive_env(t)
    mono = (0.80 * norm(body) + 0.70 * norm(soft)) * amp * level
    return pan(mono, tr['pan'])


def spirit_tone(rng, n, tr, f_target, detune_cents, level=1.0):
    """도깨비불의 숨결 음: breathy glassy tone, slightly off (맥놀이) until the wisps meet in tune."""
    t = tr['t']
    p = tr['p']
    s = tr['speed01']
    approach = np.clip(s, 0.0, 1.0)
    cents = detune_cents * (1.0 - p) ** 1.4 + 16.0 * approach * (1.0 - p) + 3.0 * slow_noise(n, rng, 3.0)
    vib = 0.0042 * np.sin(2 * np.pi * 5.3 * t + rng.uniform(0, 6.28)) * (0.35 + 0.65 * (1.0 - p))
    f = f_target * 2.0 ** (cents / 1200.0) * (1.0 + vib)
    ph = 2 * np.pi * np.cumsum(f) / SR + rng.uniform(0, 6.28)
    tone = np.sin(ph) + 0.20 * np.sin(2 * ph + 0.7) + 0.06 * np.sin(3 * ph + 1.9)
    breath = norm(svf(norm(rng.standard_normal(n)), f, 7.5, 'bp'))
    glass = 0.05 * np.sin(4.07 * ph)
    flick = np.clip(0.8 + 0.25 * slow_noise(n, rng, 9.0), 0.4, 1.3)
    env = smoothstep(0.03, 0.26, t) * (0.15 + 0.85 * p ** 1.5) * flick * alive_env(t, 0.07, 0.07)
    mono = (0.62 * tone + 0.22 * breath + glass) * env * level
    return pan(mono, tr['pan'] * 0.85)


def sparkle_trail(rng, n, tr, lo, hi, rate_peak, level=1.0, decay=(0.010, 0.032)):
    """Tiny sparks shed by a flying wisp (its loose flame curls), panned with it."""
    out = np.zeros((2, n))
    t = tr['t']
    rate = rate_peak * (0.12 + 0.88 * np.clip(tr['speed01'], 0.0, 1.0)) * smoothstep(0.03, 0.10, t) * (t < GATHER - 0.02)
    peak = float(np.max(rate)) + 1e-6
    times = np.sort(rng.uniform(0.0, GATHER, rng.poisson(peak * GATHER)))
    for tc in times:
        i = int(tc * SR)
        if rng.uniform() > rate[i] / peak:
            continue
        f = float(np.exp(rng.uniform(np.log(lo), np.log(hi))))
        g = tink(rng, f, rng.uniform(*decay))
        amp = float(np.exp(rng.normal(0.0, 0.45))) * (0.55 + 0.45 * tr['p'][i])
        place(out, tc, pan(g, float(tr['pan'][i]) + rng.uniform(-0.12, 0.12)), amp * level, 2.0)
    return out


def bell_jingle(rng, n, tr, base, rate_peak, level=1.0):
    """무구 방울: a cluster of tiny bells on a wisp, jingling faster as it flies."""
    out = np.zeros((2, n))
    t = tr['t']
    rate = rate_peak * (0.10 + 0.90 * np.clip(tr['speed01'], 0.0, 1.0)) * smoothstep(0.02, 0.10, t) * (t < GATHER - 0.01)
    peak = float(np.max(rate)) + 1e-6
    times = np.sort(rng.uniform(0.0, GATHER, rng.poisson(peak * GATHER)))
    ratios = (1.0, 1.122, 1.335, 1.498)
    for tc in times:
        i = int(tc * SR)
        if rng.uniform() > rate[i] / peak:
            continue
        f = base * ratios[int(rng.integers(len(ratios)))] * 2.0 ** (rng.normal(0.0, 0.01))
        m = int(0.09 * SR)
        tt = np.arange(m) / SR
        d = rng.uniform(0.018, 0.045)
        g = np.sin(2 * np.pi * f * tt) + 0.35 * np.sin(2 * np.pi * f * 2.71 * tt) * np.exp(-tt / (d * 0.4))
        g += 0.18 * np.sin(2 * np.pi * f * 4.95 * tt) * np.exp(-tt / (d * 0.25))
        g *= np.clip(tt / 0.0004, 0.0, 1.0) * np.exp(-tt / d)
        clink = filt(rng.standard_normal(m), 'high', 4000.0, 2) * np.exp(-tt / 0.0012)
        g += 0.25 * clink / (np.max(np.abs(clink)) + 1e-12)
        amp = float(np.exp(rng.normal(0.0, 0.35))) * (0.5 + 0.5 * tr['p'][i])
        place(out, tc, pan(g, float(tr['pan'][i]) + rng.uniform(-0.1, 0.1)), amp * level, 2.0)
    return out


def awaken_puff(rng, n, level=1.0):
    """The click wakes the three wisps: a soft breathy flick (후) from each of their places."""
    out = np.zeros((2, n))
    for k, name in enumerate(('cyan', 'violet', 'jade')):
        m = int(0.09 * SR)
        tt = np.arange(m) / SR
        x = norm(rng.standard_normal(m))
        puff = svf(x, 900.0 + 1600.0 * np.exp(-tt / 0.03), 0.9, 'bp')
        env = (1.0 - np.exp(-tt / 0.004)) * np.exp(-tt / 0.028)
        place(out, 0.004 + 0.011 * k, pan(norm(puff) * env, float(TRACKS[name]['pan'][0])), level * (1.0 - 0.15 * k), 3.0)
    return out


def inhale(rng, n, end=GATHER, level=1.0):
    """The air is drawn to the gather point: a rising band sweep that swells into 0.72."""
    t = np.arange(n) / SR
    k = smoothstep(0.10, end, t)
    x = norm(rng.standard_normal(n))
    swept = svf(x, 520.0 * 9.0 ** (k ** 1.3), 1.25, 'bp')
    env = k ** 2.3 * np.exp(-np.maximum(t - end, 0.0) / 0.035)
    st = np.vstack([swept, svf(norm(rng.standard_normal(n)), 520.0 * 9.0 ** (k ** 1.3), 1.25, 'bp')])
    return np.vstack([norm(st[0]), norm(st[1])]) * env * level


def reverse_into(stereo, n, end_s, length, shape_pow=2.2, release=0.03):
    """Reverse a (reverbed) source so it swells into end_s, then lets go quickly."""
    seg = stereo[:, : int(length * SR)][:, ::-1].copy()
    m = seg.shape[1]
    seg *= (np.arange(m) / m) ** shape_pow
    out = np.zeros((2, n))
    place(out, end_s - length, seg, 1.0, 1.0)
    t = np.arange(n) / SR
    out *= np.where(t > end_s, np.exp(-(t - end_s) / release), 1.0)
    return out


# ---------------------------------------------------------------- loudness / mastering
K_SHELF = ([1.53512485958697, -2.69169618940638, 1.19839281085285], [1.0, -1.69065929318241, 0.73248077421585])
K_HP = ([1.0, -2.0, 1.0], [1.0, -1.99004745483398, 0.99007225036621])


def k_series(stereo, win):
    stereo = stereo if stereo.ndim == 2 else np.vstack([stereo, stereo])
    w = int(win * SR)
    acc = None
    for ch in range(stereo.shape[0]):
        y = signal.lfilter(*K_HP, signal.lfilter(*K_SHELF, stereo[ch]))
        y = np.concatenate([y, np.zeros(max(0, w - len(y)))])
        c = np.cumsum(np.concatenate([[0.0], y ** 2]))
        ms = (c[w:] - c[:-w]) / w
        acc = ms if acc is None else acc + ms
    return acc


def mom_max(stereo, win=0.4):
    return -0.691 + 10 * np.log10(np.max(k_series(stereo, win)) + 1e-20)


def fit(stereo, target_db, win=0.1):
    """Scale a stem so its loudest window lands on target_db (stem balance, before mastering)."""
    return stereo * 10 ** ((target_db - mom_max(stereo, win)) / 20.0)


def lufs(stereo):
    """ITU-R BS.1770-4 integrated loudness (48 kHz coefficients)."""
    kw = np.array([signal.lfilter(*K_HP, signal.lfilter(*K_SHELF, stereo[ch])) for ch in range(stereo.shape[0])])
    blk = int(0.4 * SR)
    hop = int(0.1 * SR)
    ms = np.array([np.sum(np.mean(kw[:, s:s + blk] ** 2, axis=1)) for s in range(0, kw.shape[1] - blk + 1, hop)])
    lk = -0.691 + 10 * np.log10(ms + 1e-20)
    gated = ms[lk > -70.0]
    if len(gated) == 0:
        return -70.0
    rel = -0.691 + 10 * np.log10(np.mean(gated)) - 10.0
    gated = ms[(lk > -70.0) & (lk > rel)]
    return -0.691 + 10 * np.log10(np.mean(gated))


def true_peak_db(stereo):
    up = signal.resample_poly(stereo, 4, 1, axis=1)
    return 20 * np.log10(np.max(np.abs(up)) + 1e-12)


def limiter(stereo, ceiling_db, release=0.08, lookahead=0.0025):
    c = 10 ** (ceiling_db / 20.0)
    level = np.max(np.abs(stereo), axis=0)
    need = np.minimum(1.0, c / (level + 1e-12))
    la = int(lookahead * SR)
    need = minimum_filter1d(need, size=2 * la + 1)
    rel = float(np.exp(-1.0 / (release * SR)))
    g = need.tolist()
    cur = 1.0
    for i in range(len(g)):
        cur = g[i] if g[i] < cur else rel * cur + (1.0 - rel) * g[i]
        g[i] = cur
    g = np.array(g)
    g = np.convolve(g, np.ones(la) / la, mode='same') if la > 1 else g
    return stereo * g


def master(stereo, target_m400, hp, fade_from, fade_to, max_gr_db=3.0):
    """High-pass, tail fade, loudest 400 ms window onto target, at most max_gr_db of limiting."""
    n = stereo.shape[1]
    t = np.arange(n) / SR
    y = np.vstack([filt(stereo[ch], 'high', hp, 2) for ch in range(2)])
    y *= 1.0 - smoothstep(fade_from, fade_to, t)
    y *= 10 ** ((target_m400 - mom_max(y)) / 20.0)
    over = true_peak_db(y) - (CEILING_DB - 0.3)
    if over > 0.0:
        if over > max_gr_db:
            # Too peaky to limit cleanly: give up loudness rather than squash the transient.
            y *= 10 ** ((max_gr_db - over) / 20.0)
        y = limiter(y, CEILING_DB - 0.3)
    tp = true_peak_db(y)
    if tp > CEILING_DB - 0.1:
        y *= 10 ** ((CEILING_DB - 0.1 - tp) / 20.0)
    # 0.5 ms fade at both ends so the player never starts or stops on a step.
    edge = int(0.0005 * SR)
    y[:, :edge] *= np.linspace(0.0, 1.0, edge)
    y[:, -edge:] *= np.linspace(1.0, 0.0, edge)
    return y


def saturate(stereo, drive=1.5):
    pk = np.max(np.abs(stereo)) + 1e-12
    return np.tanh(drive * stereo / pk) / np.tanh(drive) * pk


# ---------------------------------------------------------------- shared builds
MERGE_N = int(round(MERGE_DUR * SR))
IGNITE_N = int(round(IGNITE_DUR * SR))
TRACKS = {name: wisp_track(name, MERGE_N) for name in WISP_STARTS}
# Each wisp's own flutter band (청 가장 낮고 옥빛이 위에서 내려오며 가장 밝다).
FLUTTER_BASE = {'cyan': 820.0, 'violet': 1000.0, 'jade': 1250.0}


def flame_level(t):
    """Flame size after the catch, from the renderer's back-out scale (0.72 -> 1.0 over 0.36 s),
    then the steady burn settling and slowly dying away over the cue."""
    b = back_out(t / BLOOM)
    grow = smoothstep(0.0, 0.03, t) * (0.25 + 0.75 * b)  # overshoot peaks ~0.2 s at ~1.1
    settle = 0.62 + 0.38 * np.exp(-np.maximum(t - 0.22, 0.0) / 0.18)
    die = np.exp(-np.maximum(t - 0.6, 0.0) / 1.9)
    return grow * settle * die


def ignite_fire_stems(rng, whoomph_db, bed_db, crackle_db, snap_db, thump_db, big=1.0):
    n = IGNITE_N
    t = np.arange(n) / SR
    st = {}
    # Mono-safe width: one shared catch plus an independent turbulent side per channel
    # (a delayed copy would comb-filter when a laptop speaker sums the channels).
    roll = 0.55 + 0.15 * (big - 1.0)
    w_c = whoomph(rng, n, roll=roll)
    w_l = whoomph(rng, n, roll=roll)
    w_r = whoomph(rng, n, roll=roll)
    w_st = np.vstack([0.85 * w_c + 0.40 * w_l, 0.85 * w_c + 0.40 * w_r])
    st['whoomph'] = fit(reverb(saturate(w_st), VALLEY, 0.20), whoomph_db)
    st['thump'] = fit(np.vstack([thump(n)] * 2), thump_db)
    level = flame_level(t)
    st['bed'] = fit(reverb(fire_bed(rng, n, level, np.clip(level, 0.0, 1.1)), NEAR, 0.35, wet_hp=150.0), bed_db)
    # Spark shower right at the catch, then a campfire's steady crackle that thins as it settles.
    rate = 85.0 * np.exp(-t / 0.20) * smoothstep(0.0, 0.015, t) + 11.0 * smoothstep(0.08, 0.30, t) * np.exp(-np.maximum(t - 0.5, 0.0) / 2.2)
    cr = crackles(rng, n, rate, 1100.0, 7200.0, (0.4, 2.4), 0.75, 0.32, 0.16, 0.85, 0.35 + 0.65 * np.clip(level, 0.0, 1.0))
    cr = np.vstack([filt(cr[c], 'low', 9000.0, 2) for c in range(2)])
    st['crackle'] = fit(reverb(cr, NEAR, 0.25, wet_hp=600.0), crackle_db)
    snaps = np.zeros((2, n))
    for k, (ts, a) in enumerate(((0.46, 1.0), (1.02, 0.78), (1.71, 0.66), (2.48, 0.52), (3.18, 0.36))):
        ts += rng.uniform(-0.06, 0.06)
        place(snaps, ts, pan(log_snap(rng), rng.uniform(-0.5, 0.5)), a * (1.0 if big <= 1.0 else 1.1))
    st['snap'] = fit(reverb(snaps, VALLEY, 0.22, wet_hp=400.0), snap_db)
    return st


def merge_flutters(rng, levels_db):
    st = {}
    for name in ('cyan', 'violet', 'jade'):
        st['flutter_' + name] = fit(wisp_flutter(rng, MERGE_N, TRACKS[name], FLUTTER_BASE[name]), levels_db[name])
    return st


def mix(stems):
    return sum(stems.values())


# ---------------------------------------------------------------- candidates
# 도깨비불 음: 청 C5, 분홍 G5, 옥빛 C6 (순정 5도·8도, 모일 때 맥놀이가 멎는다).
SPIRIT_NOTES = {'cyan': (523.25, -21.0), 'violet': (523.25 * 1.5, 17.0), 'jade': (523.25 * 2.0, -13.0)}
# 오색 반짝 오름: G5 C6 D6 G6 C7 (C·G·D 만, 배경음악과 덜 부딪힌다).
FIVE_COLOR = (783.99, 1046.50, 1174.66, 1567.98, 2093.00)
FIVE_COLOR_AT = (0.030, 0.085, 0.140, 0.200, 0.268)
FIVE_COLOR_PAN = (-0.65, -0.32, 0.0, 0.32, 0.65)


def ignite_spirit_magic(rng):
    """A: five-colour shimmer rising across the stereo field + a faint glow + glitter."""
    n = IGNITE_N
    t = np.arange(n) / SR
    arp = np.zeros((2, n))
    for k, (f, at, p) in enumerate(zip(FIVE_COLOR, FIVE_COLOR_AT, FIVE_COLOR_PAN)):
        b = bell(f, 1.4, 52101 + k, 0.10, 0.42 + 0.05 * k)
        place(arp, at, pan(b, p), 0.82 + 0.06 * k)
    glow = np.zeros(n)
    for f, a in ((1046.50, 1.0), (1567.98, 0.55), (2093.0, 0.25)):
        glow += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * (1.0 + 0.003 * np.sin(2 * np.pi * 4.6 * t))
    glow *= smoothstep(0.02, 0.22, t) * np.exp(-np.maximum(t - 0.22, 0.0) / 0.9)
    glitter = np.zeros((2, n))
    count = rng.poisson(70.0 * 0.45)
    for _ in range(count):
        dt = rng.exponential(0.45)
        if dt > 2.2:
            continue
        f = float(np.exp(rng.uniform(np.log(3400.0), np.log(8200.0))))
        place(glitter, 0.03 + dt, pan(tink(rng, f, rng.uniform(0.008, 0.03)), rng.uniform(-0.95, 0.95)),
              float(np.exp(rng.normal(0.0, 0.55))) * np.exp(-dt / 0.7), 2.0)
    return (
        reverb(arp, VALLEY, 0.42),
        reverb(np.vstack([glow, glow]), VALLEY, 0.5),
        reverb(glitter, VALLEY, 0.35),
    )


def make_a(seed):
    rng = np.random.default_rng(seed)
    # ---- ignite
    ig = ignite_fire_stems(rng, -10.0, -14.0, -19.0, -18.0, -15.0)
    arp, glow, glitter = ignite_spirit_magic(rng)
    ig['five_color'] = fit(arp, -17.5)
    ig['glow'] = fit(glow, -27.0)
    ig['glitter'] = fit(glitter, -25.0)
    # ---- merge
    mg = merge_flutters(rng, {'cyan': -21.5, 'violet': -21.5, 'jade': -23.0})
    tones = np.zeros((2, MERGE_N))
    for name, (f, det) in SPIRIT_NOTES.items():
        tones += spirit_tone(rng, MERGE_N, TRACKS[name], f, det, 1.0 if name != 'jade' else 0.8)
    mg['tones'] = fit(reverb(tones, VALLEY, 0.45), -16.5)
    sp = np.zeros((2, MERGE_N))
    for name in ('cyan', 'violet', 'jade'):
        sp += sparkle_trail(rng, MERGE_N, TRACKS[name], 3200.0, 7400.0, 16.0)
    mg['sparkle'] = fit(reverb(sp, VALLEY, 0.35), -24.0)
    mg['inhale'] = fit(inhale(rng, MERGE_N), -18.0)
    wake = awaken_puff(rng, MERGE_N)
    place(wake, 0.006, pan(bell(1567.98, 0.6, 52201, 0.08, 0.30), 0.0), 0.55 * np.max(np.abs(wake)))
    mg['awaken'] = fit(reverb(wake, VALLEY, 0.3), -22.0)
    swell_src = reverb(np.vstack([whoomph(rng, int(0.8 * SR))] * 2), VALLEY, 0.6)
    swell_src = swell_src / (np.max(np.abs(swell_src)) + 1e-12)
    mg['swell'] = fit(reverse_into(swell_src, MERGE_N, SWELL_END, 0.62), -17.0)
    return mg, ig


def make_b(seed):
    rng = np.random.default_rng(seed)
    ig = ignite_fire_stems(rng, -9.0, -13.0, -17.5, -16.5, -14.0, big=1.15)
    mg = merge_flutters(rng, {'cyan': -19.0, 'violet': -19.0, 'jade': -20.5})
    sp = np.zeros((2, MERGE_N))
    for name in ('cyan', 'violet', 'jade'):
        tr = TRACKS[name]
        # Instead of glassy sparks, each little flame sheds tiny fire crackles.
        rate = 22.0 * (0.15 + 0.85 * np.clip(tr['speed01'], 0.0, 1.0)) * smoothstep(0.03, 0.12, tr['t']) * (tr['t'] < GATHER - 0.02)
        c = crackles(rng, MERGE_N, rate, 1800.0, 7000.0, (0.3, 1.4), 0.5, 0.2, 0.0, 0.1)
        sp += pan((c[0] + c[1]) * 0.5, tr['pan'])
    mg['crackle_trail'] = fit(reverb(sp, NEAR, 0.3, wet_hp=600.0), -21.0)
    mg['inhale'] = fit(inhale(rng, MERGE_N), -17.5)
    mg['awaken'] = fit(reverb(awaken_puff(rng, MERGE_N), NEAR, 0.3), -21.0)
    swell_src = reverb(np.vstack([whoomph(rng, int(0.8 * SR))] * 2), VALLEY, 0.55)
    swell_src = swell_src / (np.max(np.abs(swell_src)) + 1e-12)
    mg['swell'] = fit(reverse_into(swell_src, MERGE_N, SWELL_END, 0.62), -16.5)
    return mg, ig


# 놋그릇(청동 화로) 울림: 비조화 배음, 느린 맥놀이, 길게 남는다. 기음 G3.
BOWL = (
    (1.000, 1.00, 2.2, 0.9),
    (2.760, 0.55, 1.5, 1.6),
    (5.400, 0.30, 0.9, 2.3),
    (8.930, 0.14, 0.55, 0.0),
    (13.34, 0.06, 0.30, 0.0),
)


def bronze_bowl(f0, dur, seed):
    rng = np.random.default_rng(seed)
    n = int(dur * SR)
    tt = np.arange(n) / SR
    out = np.zeros(n)
    for ratio, amp, decay, beat in BOWL:
        f = f0 * ratio
        s = np.sin(2 * np.pi * f * tt + rng.uniform(0, 6.28))
        if beat > 0:
            s += 0.8 * np.sin(2 * np.pi * (f + beat) * tt + rng.uniform(0, 6.28))
        out += amp * np.exp(-tt / decay) * s
    # Struck by the flame's breath, not a mallet: soft onset that blooms.
    out *= 1.0 - np.exp(-tt / 0.03)
    return out


def make_c(seed):
    rng = np.random.default_rng(seed)
    ig = ignite_fire_stems(rng, -10.0, -14.0, -19.0, -18.0, -15.0)
    bowl = bronze_bowl(196.0, IGNITE_DUR, 53101) + 0.45 * bronze_bowl(392.0 * 1.003, IGNITE_DUR, 53102)
    ig['bowl'] = fit(reverb(pan(bowl, 0.0), VALLEY, 0.4, wet_hp=150.0), -17.5)
    jingle_hit = np.zeros((2, IGNITE_N))
    for k in range(7):
        f = 2093.0 * (1.0, 1.122, 1.335, 1.498)[k % 4] * 2.0 ** (rng.normal(0.0, 0.01))
        place(jingle_hit, 0.01 + 0.018 * k + rng.uniform(0, 0.01), pan(bell(f, 0.5, 53200 + k, 0.2, 0.08), rng.uniform(-0.6, 0.6)),
              0.9 * np.exp(-k / 4.0))
    ig['jingle'] = fit(reverb(jingle_hit, VALLEY, 0.35), -17.5)
    mg = merge_flutters(rng, {'cyan': -21.5, 'violet': -21.5, 'jade': -23.0})
    jg = np.zeros((2, MERGE_N))
    for name, base in (('cyan', 2093.0), ('violet', 2349.3), ('jade', 2637.0)):
        jg += bell_jingle(rng, MERGE_N, TRACKS[name], base, 30.0)
    mg['jingle'] = fit(reverb(jg, VALLEY, 0.35), -17.0)
    mg['inhale'] = fit(inhale(rng, MERGE_N), -19.0)
    wake = awaken_puff(rng, MERGE_N)
    for k in range(3):
        place(wake, 0.006 + 0.013 * k, pan(bell(2093.0 * (1.0, 1.335, 1.498)[k], 0.4, 53301 + k, 0.2, 0.07), (-0.5, 0.5, 0.0)[k]),
              0.45 * np.max(np.abs(wake)))
    mg['awaken'] = fit(reverb(wake, VALLEY, 0.3), -21.0)
    swell_src = reverb(pan(bronze_bowl(196.0, 0.9, 53103), 0.0), VALLEY, 0.5)
    swell_src = swell_src / (np.max(np.abs(swell_src)) + 1e-12)
    mg['swell'] = fit(reverse_into(swell_src, MERGE_N, SWELL_END, 0.62, 2.0), -19.0)
    return mg, ig


VARIANTS = (
    ('A', 'A_spirit', make_a, 50051),
    ('B', 'B_nature', make_b, 50052),
    ('C', 'C_ritual', make_c, 50053),
)

MERGE_FILE = 'tower_campfire_wisp_merge.wav'
IGNITE_FILE = 'tower_campfire_ignite.wav'


def render(key):
    for k, name, maker, seed in VARIANTS:
        if k == key:
            mg, ig = maker(seed)
            merge = master(mix(mg), MERGE_TARGET_M400, 110.0, MERGE_DUR - 0.14, MERGE_DUR - 0.004)
            ignite = master(mix(ig), IGNITE_TARGET_M400, 38.0, IGNITE_DUR - 1.6, IGNITE_DUR - 0.01)
            return name, mg, ig, merge, ignite
    raise SystemExit('unknown candidate ' + key)


def write(path, stereo):
    sf.write(path, np.clip(stereo, -1.0, 1.0).T, SR, subtype='PCM_16', format='WAV')


CONTOUR_MERGE = (0.05, 0.15, 0.25, 0.36, 0.48, 0.60, 0.68, 0.72, 0.78, 0.90)
CONTOUR_IGNITE = (0.02, 0.08, 0.15, 0.22, 0.35, 0.5, 0.8, 1.2, 1.8, 2.5, 3.2, 3.8)


def contour(stereo, times):
    ms = k_series(stereo, 0.1)
    w = int(0.1 * SR)
    out = []
    for tm in times:
        i = int(np.clip(tm * SR - w // 2, 0, len(ms) - 1))
        out.append(-0.691 + 10 * np.log10(ms[i] + 1e-20))
    return out


def spectral_centroid(stereo):
    mono = stereo.mean(axis=0)
    spec = np.abs(np.fft.rfft(mono * np.hanning(len(mono))))
    freqs = np.fft.rfftfreq(len(mono), 1.0 / SR)
    return float(np.sum(freqs * spec) / (np.sum(spec) + 1e-12))


def max_step(stereo):
    """Largest sample-to-sample jump relative to full scale (click / discontinuity check)."""
    return float(np.max(np.abs(np.diff(stereo, axis=1))))


def report(label, y, times):
    print('  %-7s %.2fs  I %.1f  M400 %.1f  M100 %.1f  tp %.1f dBTP  centroid %4.0f Hz  max_step %.3f  edges %.4f/%.4f' % (
        label, y.shape[1] / SR, lufs(y), mom_max(y), mom_max(y, 0.1), true_peak_db(y), spectral_centroid(y),
        max_step(y), float(np.max(np.abs(y[:, 0]))), float(np.max(np.abs(y[:, -1])))))
    print('          ' + ' '.join('%5.0f' % v for v in contour(y, times)))


def main():
    if len(sys.argv) > 1 and sys.argv[1] == '--ship':
        key = sys.argv[2]
        out_dir = sys.argv[3]
        name, _mg, _ig, merge, ignite = render(key)
        os.makedirs(out_dir, exist_ok=True)
        write(os.path.join(out_dir, MERGE_FILE), merge)
        write(os.path.join(out_dir, IGNITE_FILE), ignite)
        print('%s -> %s' % (name, out_dir))
        report('merge', merge, CONTOUR_MERGE)
        report('ignite', ignite, CONTOUR_IGNITE)
        return
    out_dir = sys.argv[1] if len(sys.argv) > 1 else '.'
    os.makedirs(out_dir, exist_ok=True)
    print('merge contour @ ' + ' '.join('%5.2f' % v for v in CONTOUR_MERGE))
    print('ignite contour @ ' + ' '.join('%5.2f' % v for v in CONTOUR_IGNITE))
    for key, name, _maker, _seed in VARIANTS:
        name, mg, ig, merge, ignite = render(key)
        write(os.path.join(out_dir, '%s_merge.wav' % name), merge)
        write(os.path.join(out_dir, '%s_ignite.wav' % name), ignite)
        seq = np.zeros((2, int((FIRST_BLOOM_TICK + IGNITE_DUR + 0.2) * SR)))
        place(seq, 0.0, merge, 1.0, 0.5)
        place(seq, FIRST_BLOOM_TICK, ignite, 1.0, 0.5)
        write(os.path.join(out_dir, '%s_sequence.wav' % name), seq)
        print('%s' % name)
        report('merge', merge, CONTOUR_MERGE)
        report('ignite', ignite, CONTOUR_IGNITE)
        mg_scale = 10 ** ((mom_max(merge) - mom_max(np.vstack([filt(mix(mg)[c], 'high', 110.0, 2) for c in range(2)]))) / 20.0)
        ig_scale = 10 ** ((mom_max(ignite) - mom_max(np.vstack([filt(mix(ig)[c], 'high', 38.0, 2) for c in range(2)]))) / 20.0)
        for k, v in mg.items():
            print('    m %-14s' % k + ' '.join('%5.0f' % c for c in contour(v * mg_scale, CONTOUR_MERGE)))
        for k, v in ig.items():
            print('    i %-14s' % k + ' '.join('%5.0f' % c for c in contour(v * ig_scale, CONTOUR_IGNITE)))


if __name__ == '__main__':
    main()
