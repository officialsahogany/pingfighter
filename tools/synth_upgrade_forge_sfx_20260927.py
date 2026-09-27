# -*- coding: utf-8 -*-
"""무공 강화 성공 연출(카드가 타오르다 빛으로 터짐) 효과음 후보 합성 (2026-09-27).

연출 시계(구매 순간 = 0초)는 tower_reward_upgrade_success_fx_host.gd 의 envelopes_for_elapsed 와
runtime_perk_reward_upgrade_renderer.gd 의 성급·증가분 상수를 그대로 옮겨 소리 층을 몬다.

  0.00        점화: 부싯돌 칙 + 불 붙는 화륵
  0.02~0.45   도화선 두 줄이 카드 아래 모서리에서 양옆을 타고 오름 (좌우로 갈린 치지직)
  0.25~1.40   불길이 커짐 (굉음·타닥 불똥), 카드 떨림 (저음 웅웅)
  0.55~1.42   문장 빛줄기 (역재생 울림이 부풀어 오름)
  1.10~1.44   빨아들임 (치솟는 바람) → 1.43 짧은 정적
  1.45        백금 섬광·카드 교체 (폭발 + 후보별 울림 + 불티)
  1.62~1.98   사선 광택 (왼쪽→오른쪽 스윽)
  1.885       새 성급이 낙관처럼 자리 잡음 (톡)
  2.12+0.12i  수치 증가분 (띵, 런타임이 줄 수만큼 따로 울림 → ping_1..4)
  2.85~3.25   머묾이 잦아듦 → 3.30 끝

후보
  A bronze : 불 + 청동 풍경·편종 울림 (G5·C6 열린 4도, 맥놀이) — 밝고 화사한 정석
  B jing   : 불 + 징 (C3, 우웅 하고 부풀며 느린 맥놀이) — 묵직한 의식
  C fire   : 불만 (큰 불덩이 폭발 + 불티 소나기, 울림 없음) — 절제·사실적

사용자 2026-09-27 미리듣기(연출 영상에 입힌 A·B·C 비교) 뒤 "a로 가자" → A 채택.
  godot/assets/sounds/tower_reward_upgrade_forge.wav            = upgrade_forge_A_bronze.wav
  godot/assets/sounds/tower_reward_upgrade_delta_ping_{1..4}.wav = upgrade_delta_ping_{1..4}.wav
세 후보를 같은 통합 음량(가장 조용한 후보)에 맞추므로 A 의 최종 이득도 B·C 를 함께 그려야 나온다.
그래서 --ship 도 세 후보를 모두 합성하고 A 와 띵 4개만 채택 이름으로 쓴다(바이트 동일 재현).

usage: py -3 tools/synth_upgrade_forge_sfx_20260927.py <out_dir>          후보 3안 + 띵 + A 스템
       py -3 tools/synth_upgrade_forge_sfx_20260927.py --ship <sounds_dir> 채택본 5개만
(seeds fixed; deterministic) 48 kHz 16bit 스테레오, RIFF(fmt+data)만.
"""
import os
import sys

import numpy as np
import soundfile as sf
from scipy import signal
from scipy.ndimage import minimum_filter1d

SR = 48000
DUR = 3.30
N = int(round(DUR * SR))
T = np.arange(N) / SR
SWAP = 1.45
GAP_START = 1.428
STAMP = 1.885
DELTA0 = 2.12
DELTA_STEP = 0.12
TARGET_LUFS = -16.0
CEILING_DB = -1.0


# ---------------------------------------------------------------- presentation clock
def smoothstep(e0, e1, x):
    u = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return u * u * (3.0 - 2.0 * u)


def envelopes(t):
    before = (t < SWAP).astype(float)
    s = smoothstep(0.25, 1.40, t)
    ci = smoothstep(1.10, 1.44, t)
    hold_out = 1.0 - smoothstep(DUR - 0.45, DUR - 0.05, t)
    env = {
        'fuse': smoothstep(0.02, 0.45, t) * before,
        'blaze': s * s * (3.0 - 2.0 * s) * before,
        'radiance': smoothstep(0.55, 1.42, t) ** 1.6 * before,
        'charge': ci * ci * before,
        'reveal': smoothstep(1.62, 1.98, t),
        'hold_out': hold_out,
        'aura': smoothstep(1.55, 2.05, t) * hold_out,
        'motes': smoothstep(1.62, 1.90, t) * (1.0 - smoothstep(DUR - 0.95, DUR - 0.55, t)),
        'before': before,
    }
    env['tremble'] = 0.6 * env['blaze'] + 2.4 * env['charge']
    return env


ENV = envelopes(T)
# Everything that belongs to the burning old card is sucked in just before the swap tick.
PRE_GATE = 1.0 - smoothstep(GAP_START, GAP_START + 0.014, T)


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
    """Equal-power pan, p in [-1, 1]."""
    a = (np.clip(p, -1.0, 1.0) + 1.0) * np.pi / 4.0
    return np.vstack([mono * np.cos(a), mono * np.sin(a)])


def place(buf, start_s, seg, gain=1.0, tail_ms=8.0):
    seg = seg if seg.ndim == 2 else np.vstack([seg, seg])
    m = int(tail_ms * 1e-3 * SR)
    if seg.shape[1] > 2 * m and m > 0:
        seg = seg.copy()
        seg[:, -m:] *= 0.5 + 0.5 * np.cos(np.linspace(0.0, np.pi, m))
    s = int(round(start_s * SR))
    e = min(buf.shape[1], s + seg.shape[1])
    if e > s:
        buf[:, s:e] += gain * seg[:, : e - s]


def make_ir(seed, length, bands, predelay):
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
    ir *= np.clip(tt / 0.025, 0.0, 1.0)  # diffuse build-up, no hard first tap
    ir = np.concatenate([np.zeros(int(predelay * SR)), ir])[:n]
    return ir / (np.sqrt(np.sum(ir ** 2)) + 1e-12)


HALL_BANDS = ((0, 450, 2.1), (450, 1800, 1.8), (1800, 5500, 1.25), (5500, 24000, 0.7))
ROOM_BANDS = ((0, 450, 0.5), (450, 1800, 0.42), (1800, 5500, 0.3), (5500, 24000, 0.18))
HALL = [make_ir(7101, 2.8, HALL_BANDS, 0.022), make_ir(7102, 2.8, HALL_BANDS, 0.027)]
ROOM = [make_ir(7201, 0.9, ROOM_BANDS, 0.006), make_ir(7202, 0.9, ROOM_BANDS, 0.008)]


def reverb(stereo, irs, wet, dry=1.0, wet_hp=220.0):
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


# ---------------------------------------------------------------- fire voices
def crackles(rng, rate, lo, hi, dur_ms=(0.4, 3.0), sigma=0.9, pop_prob=0.0, width=0.8, amp_env=None):
    """Poisson crackle pops with a time-varying rate (events/s). Returns stereo."""
    out = np.zeros((2, N))
    peak_rate = float(np.max(rate)) + 1e-6
    times = np.sort(rng.uniform(0.0, DUR, rng.poisson(peak_rate * DUR)))
    for tc in times:
        i = int(tc * SR)
        if i >= N or rng.uniform() > rate[i] / peak_rate:
            continue
        m = max(24, int(rng.uniform(*dur_ms) * 1e-3 * SR))
        grain = rng.standard_normal(m) * np.exp(-np.arange(m) / (m * 0.22))
        fc = float(np.exp(rng.uniform(np.log(lo), np.log(hi))))
        b, a = signal.iirpeak(fc, Q=rng.uniform(1.4, 4.5), fs=SR)
        grain = signal.lfilter(b, a, grain)
        grain /= np.max(np.abs(grain)) + 1e-12
        amp = min(float(np.exp(rng.normal(0.0, sigma))), 2.4)
        size = 1.0 if amp_env is None else float(amp_env[i])
        amp *= size
        if pop_prob and rng.uniform() < pop_prob * size:
            pm = int(0.014 * SR)
            tt = np.arange(pm) / SR
            body = np.sin(2 * np.pi * rng.uniform(260.0, 820.0) * tt) * np.exp(-tt / 0.0028)
            seg = np.zeros(max(m, pm))
            seg[:m] += grain
            seg[:pm] += 0.9 * body * np.clip(tt / 0.0004, 0, 1)
            grain = seg
            amp *= 1.35
        place(out, i / SR, pan(grain, rng.uniform(-width, width)), amp)
    return out


def fire_bed(rng, level, bright):
    """Continuous flame around a burning card: fluttering mid body over a modest lapping roar,
    gusty hiss on top. Stereo, decorrelated."""
    out = np.zeros((2, N))
    lap = slow_noise(N, rng, 6.5)  # shared lapping so the roar breathes as one flame
    for ch in range(2):
        r = np.random.default_rng(int(rng.integers(1 << 31)))
        roar = norm(filt(r.standard_normal(N), 'bp', (75.0, 330.0), 2))
        body = norm(filt(r.standard_normal(N), 'bp', (280.0, 3000.0), 1))
        body = norm(svf(body, 900.0 + 3000.0 * bright, 0.6, 'lp') + 1e-9)
        hiss = norm(filt(r.standard_normal(N), 'bp', (2600.0, 7000.0), 2))
        flick = slow_noise(N, r, 13.0)
        gust = slow_noise(N, r, 2.2)
        am_roar = np.clip(0.65 + 0.35 * lap, 0.15, 1.6)
        am_body = np.clip(0.55 + 0.45 * flick, 0.05, 1.7)
        am_hiss = np.clip(0.45 + 0.45 * gust, 0.0, 1.5) ** 2
        out[ch] = level * (0.30 * roar * am_roar + 0.55 * body * am_body + 0.06 * hiss * am_hiss)
    return out


def paper_crinkle(rng, level):
    """Hanji curling in the flame: dense, small, even crackle (사르르 바스락)."""
    out = np.zeros((2, N))
    for ch in range(2):
        r = np.random.default_rng(int(rng.integers(1 << 31)))
        grains = np.zeros(N)
        rate = 260.0
        times = np.sort(r.uniform(0.0, DUR, r.poisson(rate * DUR)))
        for tc in times:
            i = int(tc * SR)
            m = int(r.uniform(0.0003, 0.0014) * SR) + 8
            g = r.standard_normal(m) * np.exp(-np.arange(m) / (m * 0.3))
            e = min(N, i + m)
            grains[i:e] += float(np.exp(r.normal(0.0, 0.5))) * g[: e - i]
        grains = filt(grains, 'bp', (1300.0, 6200.0), 2)
        out[ch] = norm(grains + 1e-12) * level
    return out


def ignition(rng):
    """부싯돌 칙 + 화륵: a flint scratch, then a bright puff that darkens as it catches."""
    n = int(0.75 * SR)
    tt = np.arange(n) / SR
    out = np.zeros(n)
    # scratch: three quick friction ticks inside 22 ms, then the spark
    for k, (t0, a) in enumerate(((0.000, 0.55), (0.007, 0.8), (0.015, 1.0))):
        m = int(0.004 * SR)
        g = filt(rng.standard_normal(m), 'bp', (2200.0, 9000.0), 2) * np.exp(-np.arange(m) / (0.0008 * SR))
        s = int(t0 * SR)
        out[s:s + m] += a * g / (np.max(np.abs(g)) + 1e-12)
    catch = norm(rng.standard_normal(n))
    catch = svf(catch, 550.0 + 4200.0 * np.exp(-tt / 0.11), 0.75, 'lp')
    catch_env = (1.0 - np.exp(-np.maximum(tt - 0.012, 0.0) / 0.022)) * np.exp(-np.maximum(tt - 0.012, 0.0) / 0.19)
    out += 0.55 * norm(catch) * catch_env
    f = 58.0 + 70.0 * np.exp(-tt / 0.06)
    whump = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.clip((tt - 0.012) / 0.006, 0.0, 1.0) * np.exp(-np.maximum(tt - 0.012, 0.0) / 0.085)
    out += 0.55 * whump
    return out


def fuse_sizzle(rng, env):
    """Two fuses climb the card's left and right edges: 치지직, split left/right, brightening as they rise."""
    out = np.zeros((2, N))
    progress = ENV['fuse']
    burning = smoothstep(0.02, 0.06, T) * (1.0 - smoothstep(0.43, 0.62, T))
    for side, p in ((0, -0.7), (1, 0.7)):
        r = np.random.default_rng(int(rng.integers(1 << 31)))
        hiss = norm(r.standard_normal(N))
        hiss = svf(hiss, 3000.0 + 1800.0 * progress, 1.1, 'bp')
        sputter = np.clip(0.5 + 0.6 * slow_noise(N, r, 38.0), 0.0, 1.8)
        grains = np.zeros(N)
        rate = 320.0
        times = np.sort(r.uniform(0.02, 0.62, r.poisson(rate * 0.6)))
        for tc in times:
            i = int(tc * SR)
            m = int(r.uniform(0.0004, 0.0018) * SR) + 8
            g = r.standard_normal(m) * np.exp(-np.arange(m) / (m * 0.3))
            e = min(N, i + m)
            grains[i:e] += r.uniform(0.2, 1.0) * g[: e - i]
        grains = filt(grains, 'bp', (2000.0, 7500.0), 2)
        mono = (0.55 * norm(hiss) * sputter + 0.8 * norm(grains + 1e-9)) * burning * env
        out += pan(mono, p)
    return out


def ring_close(rng):
    """The two fuses meet at the top and the whole border takes: a short soft fwoom."""
    n = int(0.7 * SR)
    tt = np.arange(n) / SR
    x = norm(rng.standard_normal(n))
    fc = 450.0 + 2400.0 * np.sin(np.pi * np.clip(tt / 0.45, 0.0, 1.0)) ** 1.5
    x = svf(x, fc, 0.7, 'lp')
    env = np.sin(np.pi * np.clip(tt / 0.55, 0.0, 1.0)) ** 2.2
    return norm(x) * env


def tremble_rumble(rng):
    """The card shakes harder as the blaze and the charge build: a low 웅웅 shudder."""
    x = norm(filt(rng.standard_normal(N), 'bp', (48.0, 140.0), 2))
    shake = np.clip(0.5 + 0.7 * slow_noise(N, rng, 16.0), 0.0, 2.0)
    amt = ENV['tremble'] / 3.0
    return x * shake * amt ** 1.3


def inhale(rng):
    """1.10~1.44: air rushes into the card before it bursts (rising band sweep)."""
    x = norm(rng.standard_normal(N))
    ci = smoothstep(1.10, 1.44, T)
    x = svf(x, 650.0 * 10.0 ** ci, 1.3, 'bp')
    return norm(x) * ENV['charge'] ** 1.25


# ---------------------------------------------------------------- burst voices
def boom():
    n = int(1.2 * SR)
    tt = np.arange(n) / SR
    f = 41.0 + 88.0 * np.exp(-tt / 0.075)
    ph = 2 * np.pi * np.cumsum(f) / SR
    env = np.clip(tt / 0.0025, 0.0, 1.0) * np.exp(-tt / 0.23)
    return (np.sin(ph) + 0.32 * np.sin(2 * ph) + 0.12 * np.sin(3 * ph)) * env


def whoomph(rng, dur=2.2, fc_top=7200.0, fc_floor=380.0, fall=0.11, decay=0.30, tail=0.9):
    n = int(dur * SR)
    tt = np.arange(n) / SR
    x = norm(rng.standard_normal(n))
    lp = svf(x, fc_floor + fc_top * np.exp(-tt / fall), 0.65, 'lp')
    body = filt(rng.standard_normal(n), 'bp', (150.0, 900.0), 2)
    env = np.clip(tt / 0.004, 0.0, 1.0) * (0.78 * np.exp(-tt / decay) + 0.22 * np.exp(-tt / tail))
    return (0.75 * norm(lp) + 0.45 * norm(body)) * env


def crack(rng):
    m = int(0.012 * SR)
    g = filt(rng.standard_normal(m), 'bp', (1400.0, 8000.0), 2) * np.exp(-np.arange(m) / (0.0022 * SR))
    return g / (np.max(np.abs(g)) + 1e-12)


def glitter(rng, start, rate0, fall, lo, hi, level_sigma=0.6, ring=(0.008, 0.035)):
    """Magic glitter after the flash: tiny high bronze tinks at random pitch, sprayed across the stereo field."""
    out = np.zeros((2, N))
    span = DUR - start
    count = rng.poisson(rate0 * fall * 1.1)
    for _ in range(count):
        dt = rng.exponential(fall)
        if dt > span:
            continue
        m = int(0.06 * SR)
        tt = np.arange(m) / SR
        f = float(np.exp(rng.uniform(np.log(lo), np.log(hi))))
        d = rng.uniform(*ring)
        g = np.sin(2 * np.pi * f * tt)
        if f * 2.76 < 14000.0:
            g = g + 0.3 * np.sin(2 * np.pi * f * 2.76 * tt) * np.exp(-tt / (d * 0.4))
        g *= np.clip(tt / 0.0006, 0.0, 1.0) * np.exp(-tt / d)
        amp = float(np.exp(rng.normal(0.0, level_sigma))) * np.exp(-dt / (fall * 1.6))
        place(out, start + dt, pan(g, rng.uniform(-0.95, 0.95)), amp)
    return out


BRONZE = (
    # ratio, amp, decay, beat-partner level
    (0.5, 0.10, 1.5, 0.0),
    (1.0, 1.00, 2.1, 0.42),
    (2.405, 0.34, 0.95, 0.30),
    (2.96, 0.20, 0.62, 0.0),
    (4.08, 0.13, 0.36, 0.22),
    (5.43, 0.075, 0.21, 0.0),
    (6.94, 0.045, 0.12, 0.0),
)


def bronze_chime(f0, dur, seed, strike=0.22, decay_scale=1.0):
    """청동 풍경·편종: bright prime with slow beating (맥놀이), inharmonic upper partials."""
    rng = np.random.default_rng(seed)
    n = int(dur * SR)
    tt = np.arange(n) / SR
    out = np.zeros(n)
    for ratio, amp, decay, partner in BRONZE:
        f = f0 * ratio
        if f >= SR * 0.42:
            continue
        s = np.sin(2 * np.pi * f * tt + rng.uniform(0, 2 * np.pi))
        if partner > 0:
            s += partner * np.sin(2 * np.pi * (f + rng.uniform(1.1, 2.6)) * tt + rng.uniform(0, 2 * np.pi))
        out += amp * np.exp(-tt / (decay * decay_scale)) * s
    out *= np.clip(tt / 0.0007, 0.0, 1.0)
    pk = np.max(np.abs(out))
    m = int(0.008 * SR)
    click = filt(rng.standard_normal(m), 'bp', (2600.0, 9500.0), 2) * np.exp(-np.arange(m) / (0.0011 * SR))
    out[:m] += strike * pk * click / (np.max(np.abs(click)) + 1e-12)
    return out


JING = (
    # ratio, amp, decay, bloom(s), beat-partner level
    (1.00, 1.00, 3.8, 0.00, 0.75),
    (1.52, 0.26, 2.2, 0.05, 0.0),
    (2.02, 0.44, 2.6, 0.09, 0.45),
    (2.55, 0.24, 1.8, 0.13, 0.0),
    (3.06, 0.30, 1.5, 0.17, 0.35),
    (3.58, 0.20, 1.15, 0.20, 0.0),
    (4.11, 0.16, 0.95, 0.22, 0.25),
    (4.67, 0.12, 0.75, 0.25, 0.0),
    (5.24, 0.095, 0.58, 0.27, 0.0),
    (6.35, 0.065, 0.42, 0.30, 0.0),
    (7.52, 0.045, 0.30, 0.30, 0.0),
)


def jing(f0, dur, seed, decay_scale=1.0):
    """징: padded mallet, tone that blooms after the hit, slow 우웅 rise and deep slow beating."""
    rng = np.random.default_rng(seed)
    n = int(dur * SR)
    tt = np.arange(n) / SR
    glide = 1.0 + 0.0095 * (1.0 - np.exp(-tt / 0.38))
    out = np.zeros(n)
    for ratio, amp, decay, bloom, partner in JING:
        f = f0 * ratio * glide
        ph0 = rng.uniform(0, 2 * np.pi)
        s = np.sin(2 * np.pi * np.cumsum(f) / SR + ph0)
        if partner > 0:
            s += partner * np.sin(2 * np.pi * np.cumsum(f * (1.0 + 0.0063)) / SR + rng.uniform(0, 2 * np.pi))
        env = np.exp(-tt / (decay * decay_scale))
        if bloom > 0:
            env *= 0.25 + 0.75 * (1.0 - np.exp(-tt / bloom))
        out += amp * env * s
    out *= np.clip(tt / 0.0035, 0.0, 1.0)
    mallet_f = 62.0 + 55.0 * np.exp(-tt / 0.02)
    mallet = np.sin(2 * np.pi * np.cumsum(mallet_f) / SR) * np.clip(tt / 0.003, 0, 1) * np.exp(-tt / 0.05)
    out += 0.35 * np.max(np.abs(out)) * mallet
    return out


def reverse_swell(tone_stereo, end_s, length, shape_pow=2.2):
    """Reverse the (reverbed) burst tone so it swells into the swap tick."""
    seg = tone_stereo[:, : int(length * SR)][:, ::-1].copy()
    m = seg.shape[1]
    ramp = (np.arange(m) / m) ** shape_pow
    seg *= ramp
    seg[:, -int(0.004 * SR):] *= np.linspace(1.0, 0.0, int(0.004 * SR))
    out = np.zeros((2, N))
    place(out, end_s - length, seg)
    return out


def gloss_swish(rng):
    """1.62~1.98 diagonal gloss: an airy band sweep travelling left to right."""
    x = norm(rng.standard_normal(N))
    r = smoothstep(1.62, 1.98, T)
    x = svf(x, 2300.0 * 4.2 ** r, 2.4, 'bp')
    env = np.sin(np.pi * np.clip((T - 1.62) / 0.36, 0.0, 1.0)) ** 2
    mono = norm(x) * env
    return pan(mono, -0.75 + 1.5 * r)


def seal_stamp(rng):
    """낙관 톡: stone seal pressed onto hanji on a wooden desk."""
    n = int(0.4 * SR)
    tt = np.arange(n) / SR
    f = 148.0 + 64.0 * np.exp(-tt / 0.011)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.clip(tt / 0.0012, 0, 1) * np.exp(-tt / 0.048)
    wood = np.zeros(n)
    for fr, dc, a in ((610.0, 0.030, 1.0), (1530.0, 0.017, 0.55), (2870.0, 0.009, 0.3)):
        wood += a * np.sin(2 * np.pi * fr * tt + rng.uniform(0, 6.28)) * np.clip(tt / 0.0005, 0, 1) * np.exp(-tt / dc)
    paper = filt(rng.standard_normal(n), 'bp', (900.0, 4600.0), 2) * np.exp(-tt / 0.011)
    out = 0.95 * body + 0.32 * wood + 0.30 * norm(paper) * np.exp(-tt / 0.011)
    return out


def motes_ticks(rng, level):
    """Sparse, quiet embers drifting up during the hold."""
    rate = 9.0 * ENV['motes']
    ticks = crackles(rng, rate, 2200.0, 6000.0, (0.3, 1.2), 0.5, 0.0, 0.9) * level
    return np.vstack([filt(ticks[c], 'low', 6500.0, 2) for c in range(2)])


# ---------------------------------------------------------------- mastering
K_SHELF = ([1.53512485958697, -2.69169618940638, 1.19839281085285], [1.0, -1.69065929318241, 0.73248077421585])
K_HP = ([1.0, -2.0, 1.0], [1.0, -1.99004745483398, 0.99007225036621])


def lufs(stereo):
    """ITU-R BS.1770-4 integrated loudness (48 kHz coefficients)."""
    ms_blocks = []
    kw = []
    for ch in range(stereo.shape[0]):
        y = signal.lfilter(*K_SHELF, stereo[ch])
        kw.append(signal.lfilter(*K_HP, y))
    kw = np.array(kw)
    blk = int(0.4 * SR)
    hop = int(0.1 * SR)
    for s in range(0, kw.shape[1] - blk + 1, hop):
        ms_blocks.append(np.sum(np.mean(kw[:, s:s + blk] ** 2, axis=1)))
    ms_blocks = np.array(ms_blocks)
    lk = -0.691 + 10 * np.log10(ms_blocks + 1e-20)
    gated = ms_blocks[lk > -70.0]
    if len(gated) == 0:
        return -70.0
    rel = -0.691 + 10 * np.log10(np.mean(gated)) - 10.0
    gated = ms_blocks[(lk > -70.0) & (lk > rel)]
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
    # Every sample within +-la/2 of a peak was already pulled down to that peak's need by the
    # lookahead minimum, so the centred average still meets the ceiling at the peak.
    g = np.convolve(g, np.ones(la) / la, mode='same') if la > 1 else g
    return stereo * g


def master(stereo, ceiling_db=CEILING_DB, max_gr_db=2.5, end_fade=True):
    """High-pass, end fade, then drive into the ceiling by at most max_gr_db of limiting."""
    y = np.vstack([filt(stereo[ch], 'high', 35.0, 2) for ch in range(2)])
    if end_fade:
        y *= 1.0 - smoothstep(DUR - 0.40, DUR - 0.012, np.arange(y.shape[1]) / SR)
    y *= 10 ** ((ceiling_db - 0.35 + max_gr_db - true_peak_db(y)) / 20.0)
    y = limiter(y, ceiling_db - 0.35)
    tp = true_peak_db(y)
    if tp > ceiling_db - 0.1:
        y *= 10 ** ((ceiling_db - 0.1 - tp) / 20.0)
    return y


def saturate(stereo, drive=1.6):
    """Round the burst's peaks (tanh) so it reads louder without leaning on the limiter."""
    pk = np.max(np.abs(stereo)) + 1e-12
    return np.tanh(drive * stereo / pk) / np.tanh(drive) * pk


# ---------------------------------------------------------------- loudness-targeted mix
def mom_series(stereo, win=0.1):
    """K-weighted mean-square over a sliding window (sum of channels)."""
    stereo = stereo if stereo.ndim == 2 else np.vstack([stereo, stereo])
    w = int(win * SR)
    acc = None
    for ch in range(stereo.shape[0]):
        y = signal.lfilter(*K_HP, signal.lfilter(*K_SHELF, stereo[ch]))
        c = np.cumsum(np.concatenate([[0.0], y ** 2]))
        ms = (c[w:] - c[:-w]) / w
        acc = ms if acc is None else acc + ms
    return acc


def mom_max(stereo, win=0.1):
    return -0.691 + 10 * np.log10(np.max(mom_series(stereo, win)) + 1e-20)


def fit(stereo, target_db):
    return stereo * 10 ** ((target_db - mom_max(stereo)) / 20.0)


CONTOUR_TIMES = (0.03, 0.25, 0.5, 0.8, 1.1, 1.3, 1.40, 1.44, 1.5, 1.7, 1.89, 2.15, 2.5, 2.9, 3.2)


def contour(stereo):
    ms = mom_series(stereo)
    w = int(0.1 * SR)
    out = []
    for tm in CONTOUR_TIMES:
        i = int(np.clip(tm * SR - w // 2, 0, len(ms) - 1))
        out.append(-0.691 + 10 * np.log10(ms[i] + 1e-20))
    return out


PRE_TARGETS = {
    'ignite': -17.0, 'fuse': -23.0, 'ring': -22.0, 'bed': -17.5, 'crinkle': -24.5,
    'crackle': -21.0, 'rumble': -26.0, 'inhale': -19.0,
}


def pre_stems(rng):
    """0 -> 1.44: ignition, two fuses, the blaze growing, the card trembling, the inhale."""
    st = {}
    ig = np.zeros((2, N))
    place(ig, 0.0, ignition(rng))
    st['ignite'] = ig
    st['fuse'] = fuse_sizzle(rng, 1.0)
    rc = np.zeros((2, N))
    place(rc, 0.40, ring_close(rng))
    st['ring'] = rc
    blaze = ENV['blaze']
    st['bed'] = fire_bed(rng, 0.18 * smoothstep(0.30, 0.60, T) + 0.82 * blaze ** 1.15, blaze)
    st['crinkle'] = paper_crinkle(rng, 0.25 * smoothstep(0.30, 0.60, T) + 0.75 * blaze)
    rate = (5.0 + 30.0 * blaze ** 1.1) * smoothstep(0.08, 0.35, T)
    st['crackle'] = crackles(rng, rate, 1100.0, 6800.0, (0.5, 3.2), 0.8, 0.18, 0.85, 0.3 + 0.7 * blaze)
    st['rumble'] = np.vstack([tremble_rumble(rng)] * 2)
    st['inhale'] = pan(inhale(rng), 0.0)
    gate = PRE_GATE * ENV['before']
    return {k: fit(v * gate, PRE_TARGETS[k]) for k, v in st.items()}


def burst_fire(rng, whoomph_gain=0.95, boom_gain=0.55, crack_gain=0.3):
    b = np.zeros((2, N))
    place(b, SWAP, boom(), boom_gain)
    w = whoomph(rng)
    place(b, SWAP, np.vstack([w, np.roll(w, int(0.0009 * SR))]), whoomph_gain)
    place(b, SWAP, crack(rng), crack_gain)
    return reverb(saturate(b), HALL, 0.18)


def tone_stem(tone_st):
    b = np.zeros((2, N))
    place(b, SWAP, tone_st)
    return b


def post_common(rng, targets):
    st = {}
    st['gloss'] = fit(reverb(gloss_swish(rng), HALL, 0.25), targets['gloss'])
    stamp = np.zeros((2, N))
    place(stamp, STAMP, reverb(seal_stamp(rng), ROOM, 0.25, wet_hp=150.0))
    st['stamp'] = fit(stamp, targets['stamp'])
    st['motes'] = fit(reverb(motes_ticks(rng, 1.0), HALL, 0.3), targets['motes'])
    return st


def bronze_tone():
    tone = np.zeros(int(2.4 * SR))
    tone += bronze_chime(1046.5, 2.4, 3101, 0.20, 0.62)             # C6
    tone += 0.62 * bronze_chime(783.99, 2.4, 3102, 0.16, 0.62)      # G5
    tone += 0.22 * bronze_chime(2093.0, 2.4, 3103, 0.10, 0.40)      # C7 sparkle
    st = pad_to(reverb(np.vstack([tone, tone]), HALL, 0.42), int(2.4 * SR))
    return st / (np.max(np.abs(st)) + 1e-12)


def jing_tone():
    tone = jing(130.81, 2.6, 3201, 0.62)
    tone = tone / (np.max(np.abs(tone)) + 1e-12)
    tone += 0.10 * bronze_chime(1046.5, 2.6, 3202, 0.12, 0.8) / 1.8
    st = pad_to(reverb(np.vstack([tone, tone]), HALL, 0.38), int(2.6 * SR))
    return st / (np.max(np.abs(st)) + 1e-12)


def make_a(rng):
    """A bronze: fire -> bronze wind-bell chord (G5 + C6, open fourth) with 맥놀이 and glitter."""
    stems = pre_stems(rng)
    tone = bronze_tone()
    stems['burst'] = fit(burst_fire(rng, 0.85, 0.55, 0.26), -9.0)
    stems['tone'] = fit(tone_stem(tone), -8.0)
    stems['swell'] = fit(reverse_swell(tone, GAP_START, 0.92), -17.0)
    stems['glitter'] = fit(reverb(glitter(rng, SWAP + 0.01, 90.0, 0.34, 3200.0, 7600.0), HALL, 0.3), -25.0)
    stems.update(post_common(rng, {'gloss': -22.0, 'stamp': -10.0, 'motes': -36.0}))
    return stems


def make_b(rng):
    """B jing: fire -> jing (C3) that blooms and wavers, a lower, ceremonial climax."""
    stems = pre_stems(rng)
    tone = jing_tone()
    stems['burst'] = fit(burst_fire(rng, 0.9, 0.5, 0.24), -9.0)
    stems['tone'] = fit(tone_stem(tone), -8.0)
    stems['swell'] = fit(reverse_swell(tone, GAP_START, 0.95, 2.6), -18.0)
    stems['glitter'] = fit(reverb(glitter(rng, SWAP + 0.01, 60.0, 0.30, 3000.0, 7000.0), HALL, 0.3), -27.0)
    stems.update(post_common(rng, {'gloss': -22.0, 'stamp': -10.0, 'motes': -36.0}))
    return stems


def make_c(rng):
    """C fire: no bell. A big fireball burst, a spark shower, embers settling."""
    stems = pre_stems(rng)
    stems['burst'] = fit(burst_fire(rng, 1.15, 0.6, 0.34), -6.5)
    w = whoomph(rng, 1.2, 5200.0, 300.0, 0.14, 0.35, 0.8)
    w_st = reverb(np.vstack([w, w]), HALL, 0.45)
    w_st /= np.max(np.abs(w_st)) + 1e-12
    stems['swell'] = fit(reverse_swell(w_st, GAP_START, 0.85, 2.4), -20.0)
    t_rel = np.clip(T - SWAP, 0.0, None)
    after = (T >= SWAP).astype(float)
    shower = crackles(rng, 150.0 * np.exp(-t_rel / 0.22) * after, 1800.0, 7600.0, (0.3, 2.2), 0.7, 0.04, 0.95)
    stems['shower'] = fit(reverb(shower, HALL, 0.25), -16.0)
    settle = fire_bed(rng, np.exp(-t_rel / 0.35) * after, 0.4 * np.exp(-t_rel / 0.4))
    stems['settle'] = fit(settle * smoothstep(SWAP, SWAP + 0.05, T), -22.0)
    stems.update(post_common(rng, {'gloss': -22.0, 'stamp': -9.5, 'motes': -34.0}))
    return stems


# ---------------------------------------------------------------- delta pings
PING_SEMITONES = (0, 2, 5, 7)  # G6 A6 C7 D7: pentatonic steps up for each stat that rises
PING_TARGET = -14.0  # loudest 100 ms window of each ping file


def make_ping(index):
    f0 = 1567.98 * 2 ** (PING_SEMITONES[index] / 12.0)
    dur = 1.1
    tone = bronze_chime(f0, dur, 3301 + index, 0.16, 0.34)
    st = reverb(np.vstack([tone, tone]), HALL, 0.30)
    st = pad_to(st, int(dur * SR))
    st = np.vstack([filt(st[ch], 'high', 120.0, 2) for ch in range(2)])
    st *= 1.0 - smoothstep(dur - 0.25, dur - 0.005, np.arange(st.shape[1]) / SR)
    st = fit(st, PING_TARGET)
    tp = true_peak_db(st)
    if tp > CEILING_DB - 0.1:
        st *= 10 ** ((CEILING_DB - 0.1 - tp) / 20.0)
    return st


def write(path, stereo):
    sf.write(path, np.clip(stereo, -1.0, 1.0).T, SR, subtype='PCM_16', format='WAV')


VARIANTS = (
    ('upgrade_forge_A_bronze', make_a, 27091),
    ('upgrade_forge_B_jing', make_b, 27092),
    ('upgrade_forge_C_fire', make_c, 27093),
)


SHIPPED_FORGE = 'tower_reward_upgrade_forge.wav'
SHIPPED_FORGE_SOURCE = 'upgrade_forge_A_bronze'
SHIPPED_PING = 'tower_reward_upgrade_delta_ping_%d.wav'


def main():
    ship = len(sys.argv) > 1 and sys.argv[1] == '--ship'
    args = sys.argv[2:] if ship else sys.argv[1:]
    out_dir = args[0] if args else '.'
    os.makedirs(out_dir, exist_ok=True)
    if ship:
        rendered = []
        for name, maker, seed in VARIANTS:
            rendered.append((name, master(sum(maker(np.random.default_rng(seed)).values()))))
        match = min(lufs(y) for _, y in rendered)
        for name, y in rendered:
            if name == SHIPPED_FORGE_SOURCE:
                y = y * 10 ** ((match - lufs(y)) / 20.0)
                write(os.path.join(out_dir, SHIPPED_FORGE), y)
                print('%s %.2fs  %.1f LUFS  tp %.1f dBTP' % (SHIPPED_FORGE, y.shape[1] / SR, lufs(y), true_peak_db(y)))
        for i in range(len(PING_SEMITONES)):
            st = make_ping(i)
            write(os.path.join(out_dir, SHIPPED_PING % (i + 1)), st)
            print('%s %.2fs  mom %.1f  tp %.1f dBTP' % (SHIPPED_PING % (i + 1), st.shape[1] / SR, mom_max(st), true_peak_db(st)))
        return
    stems_dir = os.path.join(out_dir, 'stems')
    os.makedirs(stems_dir, exist_ok=True)
    print('contour @ ' + ' '.join('%5.2f' % t for t in CONTOUR_TIMES))
    rendered = []
    for name, maker, seed in VARIANTS:
        stems = maker(np.random.default_rng(seed))
        mix = sum(stems.values())
        rendered.append((name, stems, mix, master(mix)))
    match = min(lufs(y) for _, _, _, y in rendered)
    for name, stems, mix, y in rendered:
        y = y * 10 ** ((match - lufs(y)) / 20.0)
        pre = np.vstack([filt(mix[c], 'high', 35.0, 2) for c in range(2)])
        pre *= 1.0 - smoothstep(DUR - 0.40, DUR - 0.012, np.arange(pre.shape[1]) / SR)
        # gain that maps the unlimited mix onto the output away from the limited peak
        quiet = contour(y)[0] - contour(pre)[0]
        scale = 10 ** (quiet / 20.0)
        gr = mom_max(pre * scale) - mom_max(y)
        write(os.path.join(out_dir, name + '.wav'), y)
        print('%s %.2fs  %.1f LUFS  tp %.1f dBTP  (limiter ~%.1f dB at the loudest window)' % (
            name, y.shape[1] / SR, lufs(y), true_peak_db(y), gr))
        print('  mix     ' + ' '.join('%5.0f' % v for v in contour(y)))
        for k, v in stems.items():
            print('  %-8s' % k + ' '.join('%5.0f' % c for c in contour(v * scale)))
            if name.endswith('A_bronze'):
                write(os.path.join(stems_dir, '%s_%s.wav' % (name, k)), v * scale)
    for i in range(len(PING_SEMITONES)):
        st = make_ping(i)
        name = 'upgrade_delta_ping_%d.wav' % (i + 1)
        write(os.path.join(out_dir, name), st)
        print('%s %.2fs  %.1f LUFS  mom %.1f  tp %.1f dBTP' % (name, st.shape[1] / SR, lufs(st), mom_max(st), true_peak_db(st)))


if __name__ == '__main__':
    main()
