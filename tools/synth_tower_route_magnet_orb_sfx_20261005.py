# -*- coding: utf-8 -*-
"""오색 영기 구슬(노드 선택 공 경로의 무지개 자석 구체) 효과음 후보 합성 (2026-10-05).

공이 구슬을 지나가는 틱에 한 번 울린다. 구슬이 오색 빛으로 터지고(0.62초), 경로에 남은 보너스가 한꺼번에
붙잡혀 떨다가(떨림 31 rad/s, 붙잡힘 0.32초·섬광 0.42초) 자력장이 0.40초에 걸쳐 차오르고, 가까운 것부터
0.30~0.75초에 떠나 가속하며 1.70초부터 플레이어에게 도착한다. 도착은 기존 획득음(금화·무혼 수집음, 불씨 획득음,
아이템 획득)이 하나씩 맡으므로 이 큐는 터짐 + 붙잡힘 + 빨아들이기 시작까지를 맡고 첫 도착 무렵 잦아든다.
시간 상수는 tower_ascent_route_magnet_state.gd 와 같다.

후보
  A spirit : 오색 방울 꽃피움(G5 C6 D6 G6 C7 위로 빠른 펼침) + 유리 부서짐 반짝이 + 낮은 웅(G1) +
             붙잡힌 보너스의 떨림 화음(G4 D5 G5, 4.9 Hz 떨림) + 자력 울림(G2 D3 G3 맥놀이) + 빨아들이는 바람.
  B magnet : 음은 하나(D6 방울)만, 묵직한 웅 + 자력 충전 웅웅(G2 톱니, 필터 흔들림이 3 -> 12 Hz 로 빨라짐) +
             강한 흡입 바람 + 짧은 불꽃 튐.
  C ritual : 무구 방울 다발이 짤랑 터지고(C7 D7 G7) 징(G2 놋 울림)이 은은하게 받친다. 보너스가 떠나는 동안
             방울이 잦아들며 따라가고 숨 들이쉬는 바람이 깔린다.

음 높이가 있는 층은 타워 노드 배경음악과 부딪힘이 적은 C·G·D 만 쓴다(모닥불 점화음과 같은 규칙).

usage: py -3 tools/synth_tower_route_magnet_orb_sfx_20261005.py <out_dir>
           후보 3안(A_spirit.wav, B_magnet.wav, C_ritual.wav) + 수치 보고
       py -3 tools/synth_tower_route_magnet_orb_sfx_20261005.py --ship <A|B|C> <sounds_dir>
           게임에 넣는 tower_route_magnet_orb.wav
(seeds fixed; deterministic) 48 kHz 16 bit 스테레오, RIFF(fmt+data)만.
"""
import os
import sys

import numpy as np
import soundfile as sf
from scipy import signal
from scipy.ndimage import minimum_filter1d

SR = 48000
DUR = 2.4
N = int(round(DUR * SR))
CEILING_DB = -1.0
# 가장 큰 400 ms 창(BS.1770 K 가중) 목표. 런타임 이득(CUE_SPECS gain_db -2)을 더하면 약 -16 LUFS-M:
# 같은 장면의 노드 도착음(-14.8)·불씨 획득음(-15.1)보다 조금 작고 모닥불 점화음(-15.6~-17.0) 자리.
TARGET_M400 = -14.0

# ---------------------------------------------------------------- presentation clock (magnet state)
BURST_SEC = 0.62
CATCH_SEC = 0.32
CATCH_FLASH_SEC = 0.42
FIELD_ATTACK_SEC = 0.40
DEPART_FIRST_SEC = 0.30
DEPART_LAST_SEC = 0.30 + 0.45
ARRIVE_FIRST_SEC = 1.70
# 붙잡힌 보너스의 떨림: sin(elapsed * 31) -> 31 / 2pi Hz.
TREMBLE_HZ = 31.0 / (2.0 * np.pi)


def smoothstep(e0, e1, x):
    u = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return u * u * (3.0 - 2.0 * u)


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


# 탑 지도의 열린 밤 공기(모닥불 점화음과 같은 골짜기 잔향 대역, 씨앗만 다르다).
VALLEY_BANDS = ((0, 450, 0.9), (450, 1800, 1.25), (1800, 5500, 0.95), (5500, 24000, 0.5))
VALLEY = [make_ir(61011, 2.0, VALLEY_BANDS, 0.019), make_ir(61012, 2.0, VALLEY_BANDS, 0.024)]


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


# ---------------------------------------------------------------- tonal voices
BRONZE = (
    # ratio, amp, decay, beat-partner level
    (1.0, 1.00, 2.1, 0.42),
    (2.405, 0.34, 0.95, 0.30),
    (2.96, 0.20, 0.62, 0.0),
    (4.08, 0.13, 0.36, 0.22),
    (5.43, 0.075, 0.21, 0.0),
    (6.94, 0.045, 0.12, 0.0),
)
# 유리·수정 같은 맑은 방울: 배음이 덜 거칠고 빨리 걷힌다.
CRYSTAL = (
    (1.0, 1.00, 1.6, 0.25),
    (2.76, 0.22, 0.55, 0.0),
    (5.40, 0.08, 0.22, 0.0),
    (8.93, 0.03, 0.10, 0.0),
)


def bell(f0, dur, seed, strike=0.18, decay_scale=1.0, partials=BRONZE):
    """Small bell: bright prime with slow beating, inharmonic upper partials."""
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


def thump(n, f_top=58.0, f_floor=46.0, fall=0.05, decay=0.17, level=1.0):
    """Soft low fwoomp (warm, not an explosion)."""
    tt = np.arange(n) / SR
    f = f_floor + f_top * np.exp(-tt / fall)
    ph = 2 * np.pi * np.cumsum(f) / SR
    env = np.clip(tt / 0.004, 0.0, 1.0) * np.exp(-tt / decay)
    return level * (np.sin(ph) + 0.30 * np.sin(2 * ph) + 0.10 * np.sin(3 * ph)) * env


def air_burst(rng, n, fc_top=6500.0, fc_floor=700.0, fall=0.06, decay=0.16, tail=0.6):
    """The orb's breath when it bursts: bright air that darkens fast (팍), a little body underneath."""
    tt = np.arange(n) / SR
    x = norm(rng.standard_normal(n))
    lp = svf(x, fc_floor + fc_top * np.exp(-tt / fall), 0.7, 'lp')
    body = filt(rng.standard_normal(n), 'bp', (140.0, 900.0), 2)
    env = (1.0 - np.exp(-tt / 0.002)) * (0.8 * np.exp(-tt / decay) + 0.2 * np.exp(-tt / tail))
    return (0.75 * norm(lp) + 0.45 * norm(body)) * env


def shatter_glitter(rng, n, count_rate, t0, t1, lo, hi, decay=(0.010, 0.040), width=0.95, rate_tau=0.25):
    """Glassy sparks scattering from the burst, thinning out (exponential rate from t0)."""
    out = np.zeros((2, n))
    count = rng.poisson(count_rate * rate_tau)
    for _ in range(count):
        dt = rng.exponential(rate_tau)
        if t0 + dt > t1:
            continue
        f = float(np.exp(rng.uniform(np.log(lo), np.log(hi))))
        amp = float(np.exp(rng.normal(0.0, 0.5))) * np.exp(-dt / (rate_tau * 2.5))
        place(out, t0 + dt, pan(tink(rng, f, rng.uniform(*decay)), rng.uniform(-width, width)), amp, 2.0)
    return out


def catch_tremble(rng, n, freqs, level_curve, depth=0.55):
    """붙잡힘: every bonus trembles in place; a soft chord shivers at the same rate, swelling with the catch."""
    t = np.arange(n) / SR
    out = np.zeros(n)
    for k, f in enumerate(freqs):
        out += (1.0 / (1 + 0.6 * k)) * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28))
    shiver = 1.0 - depth * (0.5 + 0.5 * np.sin(2 * np.pi * TREMBLE_HZ * t + rng.uniform(0, 6.28)))
    breath = norm(svf(norm(rng.standard_normal(n)), freqs[0] * 2.0, 4.0, 'bp')) * 0.12
    return (out + breath) * shiver * level_curve


def field_hum(rng, n, f0, attack_end, hold_end, release, rate_from=3.0, rate_to=9.0, wobble=0.35):
    """자력장: a low fifth-and-octave hum with slow beating whose wobble quickens as the pull speeds up."""
    t = np.arange(n) / SR
    out = np.zeros(n)
    for ratio, amp in ((1.0, 1.0), (1.5, 0.55), (2.0, 0.38), (3.0, 0.12)):
        f = f0 * ratio
        out += amp * (np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28))
                      + 0.6 * np.sin(2 * np.pi * (f + rng.uniform(0.5, 0.9)) * t + rng.uniform(0, 6.28)))
    rate = rate_from + (rate_to - rate_from) * smoothstep(DEPART_FIRST_SEC, ARRIVE_FIRST_SEC, t)
    wob = 1.0 - wobble * (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(rate) / SR))
    env = smoothstep(0.02, attack_end, t) * np.exp(-np.maximum(t - hold_end, 0.0) / release)
    return out * wob * env


def suction(rng, n, start, peak, f_lo=450.0, f_hi=4200.0, q=1.2, release=0.16, shape=2.2):
    """빨아들이는 바람: band-swept air rising as the bonuses depart and speed toward the player (stereo)."""
    t = np.arange(n) / SR
    k = smoothstep(start, peak, t)
    fc = f_lo * (f_hi / f_lo) ** (k ** 1.25)
    env = k ** shape * np.exp(-np.maximum(t - peak, 0.0) / release)
    left = norm(svf(norm(rng.standard_normal(n)), fc, q, 'bp'))
    right = norm(svf(norm(rng.standard_normal(n)), fc * 1.03, q, 'bp'))
    # 바람이지 치익 하는 소리가 아니다: 6 kHz 위는 눌러 둔다(첫 모닥불 합성이 고역 탓에 따갑다는 평을 받았다).
    left = filt(left, 'low', 6000.0, 2)
    right = filt(right, 'low', 6000.0, 2)
    return np.vstack([left, right]) * env


def wub_charge(rng, n, f0, start, peak, release, rate_from=3.0, rate_to=12.0):
    """자력 충전 웅웅: a band-limited saw whose low-pass cutoff wobbles faster and faster."""
    t = np.arange(n) / SR
    saw = np.zeros(n)
    for h in range(1, 24):
        if f0 * h > 9000.0:
            break
        saw += ((-1) ** (h + 1)) * np.sin(2 * np.pi * f0 * h * t) / h
    rate = rate_from + (rate_to - rate_from) * smoothstep(start, peak, t)
    lfo = 0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(rate) / SR - np.pi / 2)
    fc = 180.0 + (380.0 + 1700.0 * smoothstep(start, peak, t)) * lfo
    env = smoothstep(0.03, start + 0.15, t) * np.exp(-np.maximum(t - peak, 0.0) / release)
    return svf(norm(saw), fc, 1.4, 'lp') * env


def spark_snaps(rng, n, rate_peak, t1, lo=1800.0, hi=7000.0):
    """Tiny electric-looking sparks right after the burst (a few bandpassed clicks)."""
    out = np.zeros((2, n))
    times = np.sort(rng.uniform(0.01, t1, rng.poisson(rate_peak * t1)))
    for tc in times:
        if rng.uniform() > np.exp(-tc / (t1 * 0.45)):
            continue
        m = int(rng.uniform(0.0006, 0.0025) * SR) + 16
        g = filt(rng.standard_normal(m), 'bp', (lo, hi), 2) * np.exp(-np.arange(m) / (m * 0.25))
        place(out, tc, pan(g / (np.max(np.abs(g)) + 1e-12), rng.uniform(-0.8, 0.8)), float(np.exp(rng.normal(0.0, 0.45))), 1.0)
    return out


def jingle_burst(rng, n, base_freqs, count, t0, spread, level_decay=0.18):
    """무구 방울 다발: many tiny bells shaken at once, then a few stragglers."""
    out = np.zeros((2, n))
    for k in range(count):
        f = base_freqs[k % len(base_freqs)] * 2.0 ** (rng.normal(0.0, 0.012))
        at = t0 + abs(rng.normal(0.0, spread))
        m = int(0.16 * SR)
        tt = np.arange(m) / SR
        d = rng.uniform(0.025, 0.07)
        g = np.sin(2 * np.pi * f * tt) + 0.35 * np.sin(2 * np.pi * f * 2.71 * tt) * np.exp(-tt / (d * 0.4))
        g += 0.18 * np.sin(2 * np.pi * f * 4.95 * tt) * np.exp(-tt / (d * 0.25))
        g *= np.clip(tt / 0.0004, 0.0, 1.0) * np.exp(-tt / d)
        clink = filt(rng.standard_normal(m), 'high', 4000.0, 2) * np.exp(-tt / 0.0012)
        g += 0.25 * clink / (np.max(np.abs(clink)) + 1e-12)
        amp = float(np.exp(rng.normal(0.0, 0.35))) * np.exp(-(at - t0) / level_decay)
        place(out, at, pan(g, rng.uniform(-0.85, 0.85)), amp, 2.0)
    return out


def jingle_trail(rng, n, base_freqs, rate_peak, t0, t1):
    """Bells keep shivering while the bonuses fly off, thinning toward the first arrival."""
    out = np.zeros((2, n))
    times = np.sort(rng.uniform(t0, t1, rng.poisson(rate_peak * (t1 - t0))))
    for tc in times:
        p_keep = 1.0 - smoothstep(t0, t1, np.array([tc]))[0]
        if rng.uniform() > 0.25 + 0.75 * p_keep:
            continue
        f = base_freqs[int(rng.integers(len(base_freqs)))] * 2.0 ** (rng.normal(0.0, 0.01))
        m = int(0.09 * SR)
        tt = np.arange(m) / SR
        d = rng.uniform(0.018, 0.04)
        g = np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * f * 2.71 * tt) * np.exp(-tt / (d * 0.4))
        g *= np.clip(tt / 0.0004, 0.0, 1.0) * np.exp(-tt / d)
        place(out, tc, pan(g, rng.uniform(-0.7, 0.7)), float(np.exp(rng.normal(0.0, 0.35))) * (0.4 + 0.6 * p_keep), 2.0)
    return out


# 놋 징(작은 징): 비조화 배음, 느린 맥놀이, 부드럽게 피어난다. 모닥불 C 후보의 놋 화로와 같은 계열.
GONG = (
    (1.000, 1.00, 2.0, 0.9),
    (2.760, 0.50, 1.3, 1.6),
    (5.400, 0.26, 0.8, 2.3),
    (8.930, 0.12, 0.5, 0.0),
)


def soft_gong(f0, n, seed, bloom=0.025):
    rng = np.random.default_rng(seed)
    tt = np.arange(n) / SR
    out = np.zeros(n)
    for ratio, amp, decay, beat in GONG:
        f = f0 * ratio
        s = np.sin(2 * np.pi * f * tt + rng.uniform(0, 6.28))
        if beat > 0:
            s += 0.8 * np.sin(2 * np.pi * (f + beat) * tt + rng.uniform(0, 6.28))
        out += amp * np.exp(-tt / decay) * s
    return out * (1.0 - np.exp(-tt / bloom))


def reverse_into(stereo, n, end_s, length, shape_pow=2.2, release=0.04):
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
    stereo = stereo if stereo.ndim == 2 else np.vstack([stereo, stereo])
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


def mix(stems):
    return sum(stems.values())


# ---------------------------------------------------------------- candidates
T = np.arange(N) / SR
# 오색 펼침: G5 C6 D6 G6 C7 (C·G·D 만). 터지는 순간 아래에서 위로 빠르게 퍼진다.
FIVE_COLOR = (783.99, 1046.50, 1174.66, 1567.98, 2093.00)
FIVE_COLOR_AT = (0.000, 0.021, 0.043, 0.067, 0.094)
FIVE_COLOR_PAN = (-0.62, -0.30, 0.0, 0.30, 0.62)
# 붙잡힘 떨림 화음 G4 D5 G5, 자력 울림 기음 G2.
CATCH_CHORD = (392.00, 587.33, 783.99)
G1 = 49.0
G2 = 98.0
D3 = 146.83


def catch_curve(t):
    """Swells with the catch ramp (0..0.32 s), peaks with the catch flash, gone as the bonuses leave."""
    return smoothstep(0.015, CATCH_SEC, t) * (1.0 - smoothstep(CATCH_FLASH_SEC, DEPART_LAST_SEC + 0.1, t))


def make_a(seed):
    rng = np.random.default_rng(seed)
    st = {}
    bloom = np.zeros((2, N))
    for k, (f, at, p) in enumerate(zip(FIVE_COLOR, FIVE_COLOR_AT, FIVE_COLOR_PAN)):
        place(bloom, at, pan(bell(f, 1.6, 62101 + k, 0.14, 0.40 + 0.05 * k, CRYSTAL), p), 0.85 + 0.05 * k)
    st['bloom'] = fit(reverb(bloom, VALLEY, 0.42), -16.0)
    glitter = shatter_glitter(rng, N, 140.0, 0.004, 1.9, 3200.0, 8600.0, rate_tau=0.22)
    glitter = np.vstack([filt(glitter[c], 'low', 9000.0, 2) for c in range(2)])
    st['shatter'] = fit(reverb(glitter, VALLEY, 0.35), -21.5)
    burst = np.vstack([air_burst(rng, N), air_burst(rng, N)])
    st['air'] = fit(reverb(burst, VALLEY, 0.25), -19.0)
    st['whomp'] = fit(np.vstack([thump(N, f_top=64.0, f_floor=G1, fall=0.06, decay=0.24)] * 2), -15.5)
    tremble = catch_tremble(rng, N, CATCH_CHORD, catch_curve(T))
    st['catch'] = fit(reverb(pan(tremble, 0.0), VALLEY, 0.45), -20.0)
    hum = field_hum(rng, N, G2, FIELD_ATTACK_SEC, 0.90, 0.30)
    st['field'] = fit(np.vstack([hum, field_hum(rng, N, G2 * 1.0015, FIELD_ATTACK_SEC, 0.90, 0.30)]), -22.0)
    st['suction'] = fit(reverb(suction(rng, N, 0.24, ARRIVE_FIRST_SEC - 0.08), VALLEY, 0.30), -19.5)
    return st


def make_b(seed):
    rng = np.random.default_rng(seed)
    st = {}
    st['whomp'] = fit(np.vstack([thump(N, f_top=74.0, f_floor=G1, fall=0.05, decay=0.30)] * 2), -14.0)
    burst = np.vstack([air_burst(rng, N, 5200.0, 520.0, 0.08, 0.20, 0.7), air_burst(rng, N, 5200.0, 520.0, 0.08, 0.20, 0.7)])
    st['air'] = fit(reverb(saturate(burst), VALLEY, 0.22), -17.0)
    ding = np.zeros((2, N))
    place(ding, 0.0, pan(bell(1174.66, 1.4, 62201, 0.2, 0.55, CRYSTAL), 0.0))
    st['ding'] = fit(reverb(ding, VALLEY, 0.40), -19.0)
    st['sparks'] = fit(reverb(spark_snaps(rng, N, 90.0, 0.55), VALLEY, 0.2, wet_hp=900.0), -22.0)
    wub = wub_charge(rng, N, G2, 0.08, ARRIVE_FIRST_SEC - 0.1, 0.30)
    st['charge'] = fit(np.vstack([wub, wub_charge(rng, N, G2 * 1.002, 0.08, ARRIVE_FIRST_SEC - 0.1, 0.30)]), -17.5)
    st['suction'] = fit(reverb(suction(rng, N, 0.20, ARRIVE_FIRST_SEC - 0.06, 380.0, 5200.0, 1.0), VALLEY, 0.30), -17.0)
    return st


def make_c(seed):
    rng = np.random.default_rng(seed)
    st = {}
    bells = (2093.0, 2349.32, 3135.96, 4186.0)  # C7 D7 G7 C8
    st['jingle'] = fit(reverb(jingle_burst(rng, N, bells, 14, 0.0, 0.035), VALLEY, 0.38), -16.5)
    st['trail'] = fit(reverb(jingle_trail(rng, N, bells, 26.0, 0.18, ARRIVE_FIRST_SEC - 0.1), VALLEY, 0.35), -22.0)
    gong = soft_gong(G2, N, 62301) + 0.35 * soft_gong(D3 * 1.004, N, 62302)
    st['gong'] = fit(reverb(pan(gong, 0.0), VALLEY, 0.40, wet_hp=120.0), -17.5)
    st['whomp'] = fit(np.vstack([thump(N, f_top=58.0, f_floor=G1, fall=0.06, decay=0.20)] * 2), -17.0)
    st['suction'] = fit(reverb(suction(rng, N, 0.26, ARRIVE_FIRST_SEC - 0.08, 520.0, 3600.0, 1.3), VALLEY, 0.30), -20.0)
    return st


VARIANTS = (
    ('A', 'A_spirit', make_a, 60051),
    ('B', 'B_magnet', make_b, 60052),
    ('C', 'C_ritual', make_c, 60053),
)

SHIP_FILE = 'tower_route_magnet_orb.wav'


def render(key):
    for k, name, maker, seed in VARIANTS:
        if k == key:
            stems = maker(seed)
            return name, stems, master(mix(stems), TARGET_M400, 42.0, DUR - 0.55, DUR - 0.004)
    raise SystemExit('unknown candidate ' + key)


def write(path, stereo):
    sf.write(path, np.clip(stereo, -1.0, 1.0).T, SR, subtype='PCM_16', format='WAV')


CONTOUR = (0.02, 0.08, 0.15, 0.25, 0.35, 0.5, 0.7, 0.9, 1.1, 1.3, 1.5, 1.7, 1.9, 2.1, 2.3)


def contour(stereo, times):
    ms = k_series(stereo, 0.1)
    w = int(0.1 * SR)
    out = []
    for tm in times:
        i = int(np.clip(tm * SR - w // 2, 0, len(ms) - 1))
        out.append(-0.691 + 10 * np.log10(ms[i] + 1e-20))
    return out


def spectral_centroid(stereo):
    """Power-weighted centroid (힘 무게중심), the meter used when the campfire cue was tuned for body."""
    mono = stereo.mean(axis=0)
    spec = np.abs(np.fft.rfft(mono)) ** 2
    freqs = np.fft.rfftfreq(len(mono), 1.0 / SR)
    return float(np.sum(freqs * spec) / (np.sum(spec) + 1e-20))


def low_share(stereo, cutoff=500.0):
    """Share of signal power below cutoff (the user preferred fire sounds with ~92% < 500 Hz)."""
    mono = stereo.mean(axis=0)
    spec = np.abs(np.fft.rfft(mono)) ** 2
    freqs = np.fft.rfftfreq(len(mono), 1.0 / SR)
    return float(np.sum(spec[freqs < cutoff]) / (np.sum(spec) + 1e-20))


def max_step(stereo):
    """Largest sample-to-sample jump relative to full scale (click / discontinuity check)."""
    return float(np.max(np.abs(np.diff(stereo, axis=1))))


def report(label, y):
    print('  %-9s %.2fs  I %.1f  M400 %.1f  M100 %.1f  tp %.1f dBTP  centroid %4.0f Hz  <500Hz %.0f%%  max_step %.3f  edges %.4f/%.4f' % (
        label, y.shape[1] / SR, lufs(y), mom_max(y), mom_max(y, 0.1), true_peak_db(y), spectral_centroid(y),
        100.0 * low_share(y), max_step(y), float(np.max(np.abs(y[:, 0]))), float(np.max(np.abs(y[:, -1])))))
    print('            ' + ' '.join('%5.0f' % v for v in contour(y, CONTOUR)))


def main():
    if len(sys.argv) > 1 and sys.argv[1] == '--ship':
        key = sys.argv[2]
        out_dir = sys.argv[3]
        name, _stems, y = render(key)
        os.makedirs(out_dir, exist_ok=True)
        write(os.path.join(out_dir, SHIP_FILE), y)
        print('%s -> %s' % (name, os.path.join(out_dir, SHIP_FILE)))
        report(name, y)
        return
    out_dir = sys.argv[1] if len(sys.argv) > 1 else '.'
    os.makedirs(out_dir, exist_ok=True)
    print('contour @  ' + ' '.join('%5.2f' % v for v in CONTOUR))
    for key, name, _maker, _seed in VARIANTS:
        name, stems, y = render(key)
        write(os.path.join(out_dir, '%s.wav' % name), y)
        report(name, y)
        scale = 10 ** ((mom_max(y) - mom_max(np.vstack([filt(mix(stems)[c], 'high', 42.0, 2) for c in range(2)]))) / 20.0)
        for k, v in stems.items():
            print('    %-10s' % k + ' '.join('%5.0f' % c for c in contour(v * scale, CONTOUR)))


if __name__ == '__main__':
    main()
