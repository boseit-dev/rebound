#!/usr/bin/env python3
"""Synthesises every REBOUND sound effect, music loop and ambience bed from scratch.

All audio is original: oscillators, filtered noise and simple FM, no samples.
Output: assets/audio/sfx/*.wav, assets/audio/music/*.ogg (ffmpeg native vorbis encoder; libvorbis not required).
Usage:  python3 tools/gen_audio.py [--only name1,name2] [--sfx] [--music]
Deterministic: every sound seeds its own RNG from its name.
"""
import os, sys, subprocess, zlib, wave
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX_DIR = os.path.join(ROOT, "assets/audio/sfx")
MUS_DIR = os.path.join(ROOT, "assets/audio/music")
SR = 44100
MSR = 32000  # music sample rate (smaller files, still clean for this style)

rng = np.random.default_rng(0)


def seed(name):
    global rng
    rng = np.random.default_rng(zlib.crc32(name.encode()))


# ---------------------------------------------------------------- primitives
def t_axis(dur, sr=SR):
    return np.arange(int(dur * sr)) / sr


def env(n, a=0.005, d=0.1, s=0.0, r=0.05, sr=SR, curve=3.0):
    """ADSR over n samples; sustain lasts until release starts at the end."""
    out = np.zeros(n)
    A, D, R = int(a * sr), int(d * sr), int(r * sr)
    A = max(1, min(A, n)); D = min(D, n - A); R = min(R, max(0, n - A - D))
    out[:A] = np.linspace(0, 1, A)
    if D > 0:
        out[A:A + D] = s + (1 - s) * np.exp(-curve * np.linspace(0, 1, D))
    out[A + D:n - R] = s if D > 0 else 1.0
    if R > 0:
        start = out[n - R - 1] if n - R - 1 >= 0 else s
        out[n - R:] = start * np.linspace(1, 0, R) ** 2
    return out


def expdecay(n, k, sr=SR):
    return np.exp(-k * np.arange(n) / sr)


def osc(freq, dur, wave="sine", sr=SR, phase=0.0):
    """freq may be scalar or array (sweep)."""
    n = int(dur * sr)
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,)) if np.ndim(freq) == 0 else np.asarray(freq)[:n]
    ph = 2 * np.pi * np.cumsum(f) / sr + phase
    if wave == "sine":
        return np.sin(ph)
    frac = (ph / (2 * np.pi)) % 1.0
    if wave == "saw":
        return 2 * frac - 1
    if wave == "square":
        return np.where(frac < 0.5, 1.0, -1.0)
    if wave == "tri":
        return 4 * np.abs(frac - 0.5) - 1
    raise ValueError(wave)


def sweep(f0, f1, dur, sr=SR, curve="exp"):
    n = int(dur * sr)
    x = np.linspace(0, 1, n)
    if curve == "exp":
        return f0 * (f1 / f0) ** x
    return f0 + (f1 - f0) * x


def noise(dur, sr=SR):
    return rng.uniform(-1, 1, int(dur * sr))


def filt(x, kind, f, sr=SR, order=2):
    nyq = sr / 2
    if kind == "band":
        lo, hi = max(20, f[0]) / nyq, min(nyq * 0.99, f[1]) / nyq
        sos = butter(order, [lo, hi], btype="band", output="sos")
    else:
        sos = butter(order, min(f, nyq * 0.99) / nyq, btype=kind, output="sos")
    return sosfilt(sos, x)


def fm(fc, ratio, index, dur, sr=SR, idx_env=None):
    n = int(dur * sr)
    t = np.arange(n) / sr
    fcv = np.broadcast_to(np.asarray(fc, dtype=float), (n,)) if np.ndim(fc) == 0 else np.asarray(fc)[:n]
    mod = np.sin(2 * np.pi * np.cumsum(fcv * ratio) / sr)
    I = index * (idx_env if idx_env is not None else 1.0)
    return np.sin(2 * np.pi * np.cumsum(fcv) / sr + I * mod)


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def pad_to(x, n):
    return np.concatenate([x, np.zeros(max(0, n - len(x)))])[:n] if len(x) < n else x


def at(x, delay, sr=SR):
    return np.concatenate([np.zeros(int(delay * sr)), x])


def reverb(x, sr=SR, decay=1.2, wet=0.25, pre=0.012, bright=5000):
    n = int(decay * sr)
    ir = rng.normal(0, 1, n) * np.exp(-6.9 * np.arange(n) / n)
    ir = filt(ir, "low", bright, sr)
    ir = np.concatenate([np.zeros(int(pre * sr)), ir])
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    w = fftconvolve(x, ir)[:len(x) + n]
    return mix(x * (1 - wet * 0.5), w * wet)


def norm(x, peak=0.89):
    m = np.max(np.abs(x)) + 1e-9
    return x * (peak / m)


def soft(x, drive=1.5):
    return np.tanh(x * drive) / np.tanh(drive)


def fade_edges(x, sr=SR, fin=0.002, fout=0.01):
    a, b = int(fin * sr), int(fout * sr)
    x = x.copy()
    if a: x[:a] *= np.linspace(0, 1, a)
    if b: x[-b:] *= np.linspace(1, 0, b)
    return x


def write_wav(path, x, sr=SR):
    x = np.clip(x, -1, 1)
    data = (x * 32767).astype("<i2").tobytes()
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes(data)


def write_ogg(path, stereo, sr=MSR, q=4):
    tmp = path + ".tmp.wav"
    s = np.clip(stereo, -1, 1)
    data = (s.T.reshape(-1) * 32767).astype("<i2").tobytes()
    with wave.open(tmp, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(sr); w.writeframes(data)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "vorbis", "-strict", "experimental", "-b:a", "112k", path], check=True)
    os.remove(tmp)


# ---------------------------------------------------------------- sound effects
def thump(f0=160, f1=45, dur=0.25, k=14, click=0.3):
    body = osc(sweep(f0, f1, dur), dur) * expdecay(int(dur * SR), k)
    c = filt(noise(0.012), "high", 2000) * click
    return mix(body, c)


def whoosh(dur=0.25, f0=600, f1=3000, amp=1.0):
    n = noise(dur)
    centre = sweep(f0, f1, dur)
    # cheap moving band: blend two filtered copies by sweep position
    lo = filt(n, "band", (f0 * 0.7, f0 * 1.6))
    hi = filt(n, "band", (f1 * 0.6, f1 * 1.4))
    x = np.linspace(0, 1, len(n))
    return (lo * (1 - x) + hi * x) * np.sin(np.pi * x) ** 1.5 * amp * 2.5


def chime(freqs, dur=0.9, k=5.0, spacing=0.0, wave="sine", bright=0.25):
    parts = []
    for i, f in enumerate(freqs):
        n = int(dur * SR)
        tone = osc(f, dur, wave) + bright * osc(f * 2.01, dur) + bright * 0.4 * osc(f * 3.98, dur)
        parts.append(at(tone * env(n, 0.002, dur, 0, 0.05) * expdecay(n, k), i * spacing))
    return mix(*parts)


def zap(f0, f1, dur, wave="square", k=6, lp=4000):
    x = osc(sweep(f0, f1, dur), dur, wave) * expdecay(int(dur * SR), k)
    return filt(x, "low", lp)


def crunch(dur=0.3, lp=2500, k=10):
    n = noise(dur)
    grain = (rng.uniform(0, 1, len(n)) > 0.985).astype(float) * rng.uniform(0.5, 1, len(n))
    g = filt(grain, "low", 1800) * 4
    return mix(filt(n, "low", lp) * expdecay(len(n), k), g * expdecay(len(n), k * 0.7))


def metal(f=420, dur=0.6, k=7):
    ratios = [1.0, 2.76, 5.4, 8.93]
    x = mix(*[osc(f * r, dur) * (0.8 ** i) * expdecay(int(dur * SR), k * (1 + i * 0.6)) for i, r in enumerate(ratios)])
    return mix(x, filt(noise(0.02), "high", 3000) * 0.6)


def S_jump():
    d = 0.14
    return mix(zap(260, 620, d, "tri", 18, 3000) * 0.7, whoosh(0.12, 900, 2400, 0.25))

def S_land():
    return mix(thump(120, 50, 0.14, 26, 0.0) * 0.9, filt(noise(0.08), "low", 900) * expdecay(int(0.08 * SR), 40) * 0.6)

def S_step():
    return filt(noise(0.05), "band", (300, 1600)) * expdecay(int(0.05 * SR), 70) * 0.8

def S_walljump():
    return mix(S_jump(), filt(noise(0.06), "band", (1200, 4000)) * expdecay(int(0.06 * SR), 50) * 0.6)

def S_dash():
    return mix(whoosh(0.22, 500, 3500, 1.0), zap(300, 900, 0.12, "saw", 20, 2200) * 0.25)

def S_rebound():
    d = 0.35
    rise = osc(sweep(330, 990, d), d, "tri") * env(int(d * SR), 0.003, 0.3, 0, 0.05)
    return mix(rise * 0.6, chime([1318.5, 1975.5], 0.5, 9, 0.04) * 0.4, thump(140, 60, 0.12, 30, 0.2) * 0.7)

def S_superbounce():
    d = 0.6
    rise = fm(sweep(180, 720, d), 2.0, 3.0, d, idx_env=np.linspace(1, 0.2, int(d * SR))) * env(int(d * SR), 0.005, 0.55, 0, 0.05)
    return mix(thump(90, 40, 0.3, 10, 0.4), rise * 0.55, chime([880, 1318.5, 1760], 0.6, 6, 0.05) * 0.3)

def S_pad():
    d = 0.45
    boing = osc(sweep(140, 420, d) * (1 + 0.06 * np.sin(2 * np.pi * 18 * t_axis(d))), d, "sine") * expdecay(int(d * SR), 6)
    return mix(boing * 0.8, thump(100, 50, 0.15, 20, 0.2) * 0.6)

def S_recover():
    return mix(whoosh(0.3, 400, 2000, 0.8), chime([987.8, 1480], 0.45, 8, 0.03) * 0.35)

def S_overcharge():
    d = 1.0
    x = fm(sweep(110, 440, d), 1.5, 4.0, d) * env(int(d * SR), 0.05, 0.9, 0.3, 0.1)
    return mix(soft(x * 0.9, 2.0) * 0.6, chime([659, 988, 1319, 1976], 1.0, 3, 0.07) * 0.3)

def S_overcharge_end():
    d = 0.5
    return osc(sweep(440, 110, d), d, "tri") * expdecay(int(d * SR), 6) * 0.6

def S_slam_start():
    return mix(whoosh(0.25, 2500, 400, 0.9), zap(700, 200, 0.2, "saw", 10, 2000) * 0.25)

def S_slam():
    return soft(mix(thump(110, 30, 0.55, 7, 0.6) * 1.2, crunch(0.45, 1800, 8) * 0.7), 1.8)

def S_ricochet():
    return mix(metal(900, 0.35, 12) * 0.7, zap(600, 1800, 0.1, "tri", 25, 5000) * 0.4)

def S_gravity():
    d = 0.9
    return mix(osc(sweep(80, 400, d), d, "saw") * env(int(d * SR), 0.02, 0.85, 0, 0.05) * 0.2,
               filt(noise(d), "band", (200, 900)) * np.sin(np.pi * np.linspace(0, 1, int(d * SR))) * 0.6)

def S_gravity_warn():
    return mix(*[at(zap(520, 520, 0.08, "square", 25, 3000) * 0.5, i * 0.14) for i in range(3)])

def S_swing():
    return whoosh(0.13, 1200, 3800, 0.8)

def S_charged_slash():
    return mix(whoosh(0.26, 800, 5000, 1.1), chime([1760, 2637], 0.35, 12) * 0.25, thump(160, 70, 0.1, 30, 0.1) * 0.4)

def S_charge():
    d = 0.45
    return osc(sweep(300, 900, d), d, "tri") * env(int(d * SR), 0.05, 0.4, 0, 0.02) * 0.45

def S_hit():
    return soft(mix(thump(220, 80, 0.1, 35, 0.6), crunch(0.08, 3500, 40) * 0.6), 2)

def S_clang():
    return metal(520, 0.5, 9)

def S_hurt():
    return mix(zap(500, 150, 0.22, "saw", 12, 1800) * 0.5, thump(150, 60, 0.15, 20, 0.4) * 0.6)

def S_death():
    d = 1.2
    return mix(osc(sweep(400, 60, d), d, "tri") * expdecay(int(d * SR), 3) * 0.6, crunch(0.6, 1500, 5) * 0.3)

def S_parry_swing():
    return whoosh(0.1, 2000, 5000, 0.6)

def S_parry():
    return mix(metal(1200, 0.5, 10) * 0.6, chime([1568, 2349], 0.5, 8) * 0.35)

def S_parry_perfect():
    return mix(metal(1400, 0.7, 7) * 0.5, chime([1568, 2093, 3136], 0.9, 4, 0.03) * 0.5, thump(200, 60, 0.12, 25, 0.3) * 0.5)

def S_enemy_die():
    return mix(crunch(0.4, 3000, 9) * 0.7, zap(700, 120, 0.3, "square", 9, 1600) * 0.3)

def S_crumble():
    return crunch(0.6, 1400, 6)

def S_checkpoint():
    return reverb(chime([523.3, 659.3, 784, 1046.5], 1.2, 3.5, 0.09), decay=1.5, wet=0.35)

def S_aether():
    return chime([1760 * rng.choice([1, 1.122, 1.26]), 2637], 0.35, 12, 0.03) * 0.6

def S_heal():
    return reverb(chime([659.3, 830.6, 987.8], 0.7, 5, 0.06), decay=1, wet=0.3)

def S_energy_orb():
    return mix(zap(600, 1400, 0.12, "tri", 18, 5000) * 0.4, chime([1318.5], 0.3, 12) * 0.4)

def S_shard():
    return reverb(chime([784, 987.8, 1174.7, 1568], 1.4, 3, 0.11, bright=0.4), decay=2, wet=0.4)

def S_upgrade():
    return reverb(mix(chime([392, 523.3, 659.3, 784, 1046.5], 1.4, 3, 0.07),
                      osc(sweep(200, 800, 0.6), 0.6, "tri") * env(int(0.6 * SR), 0.01, 0.55, 0, 0.04) * 0.2), decay=2, wet=0.4)

def S_ability():
    d = 2.2
    pad = mix(*[osc(f, d, "saw") for f in (261.6, 329.6, 392, 523.3)])
    pad = filt(pad, "low", 1600) * env(int(d * SR), 0.3, 1.5, 0.4, 0.6) * 0.15
    return reverb(mix(pad, at(chime([1046.5, 1318.5, 1568, 2093], 1.6, 2.5, 0.12), 0.25) * 0.5, thump(80, 35, 0.6, 5, 0.3) * 0.5), decay=2.5, wet=0.45)

def S_fragment():
    d = 3.0
    pad = mix(*[osc(f * (1 + 0.003 * k), d, "saw") for k, f in enumerate((220, 277.2, 329.6, 440, 554.4))])
    pad = filt(pad, "low", 2000) * env(int(d * SR), 0.6, 2.0, 0.3, 0.6) * 0.15
    return reverb(mix(pad, at(chime([880, 1108.7, 1318.5, 1760, 2217.5], 2.0, 2, 0.15, bright=0.4), 0.4) * 0.45), decay=3, wet=0.5)

def S_gate():
    d = 1.2
    rumble = filt(noise(d), "low", 220) * env(int(d * SR), 0.05, 1.0, 0.5, 0.15) * 2.2
    return mix(rumble, at(thump(90, 40, 0.4, 9, 0.5), d - 0.35) * 0.8, metal(180, 0.6, 8) * 0.3)

def S_switch():
    return mix(metal(700, 0.3, 15) * 0.6, thump(200, 80, 0.08, 40, 0.5) * 0.6)

def S_telegraph():
    d = 0.3
    return osc(sweep(800, 1200, d), d, "square") * env(int(d * SR), 0.005, 0.25, 0, 0.04) * 0.12

def S_heavy_hit():
    return soft(mix(thump(90, 30, 0.5, 8, 0.7) * 1.2, crunch(0.35, 1500, 10) * 0.6, metal(160, 0.4, 10) * 0.25), 2)

def S_swoop():
    return whoosh(0.4, 400, 1800, 0.9)

def S_shoot():
    return mix(zap(900, 300, 0.18, "square", 16, 3000) * 0.35, filt(noise(0.06), "high", 2500) * expdecay(int(0.06 * SR), 50) * 0.4)

def S_charge_enemy():
    d = 0.5
    return filt(osc(sweep(70, 160, d), d, "saw"), "low", 900) * env(int(d * SR), 0.02, 0.45, 0, 0.04) * 0.7

def S_charge_roar():
    d = 0.8
    x = filt(osc(110 * (1 + 0.08 * np.sin(2 * np.pi * 7 * t_axis(d))), d, "saw") + noise(d) * 0.4, "band", (90, 1400))
    return soft(x * env(int(d * SR), 0.05, 0.7, 0, 0.1), 2) * 0.8

def S_shield_break():
    return mix(crunch(0.5, 6000, 8) * 0.7, metal(1100, 0.6, 8) * 0.4, chime([2093, 2794], 0.6, 7) * 0.3)

def S_shield_up():
    d = 0.4
    return osc(sweep(300, 700, d), d, "tri") * env(int(d * SR), 0.02, 0.35, 0, 0.04) * 0.4

def S_beep():
    return zap(1400, 1400, 0.07, "square", 30, 4000) * 0.3

def S_explode():
    return soft(mix(thump(80, 25, 0.8, 5, 0.8) * 1.1, crunch(0.9, 2200, 4) * 1.0), 1.8)

def S_boss_hit():
    return soft(mix(thump(140, 50, 0.2, 18, 0.6), metal(300, 0.3, 14) * 0.35, crunch(0.15, 2500, 20) * 0.5), 1.8)

def S_boss_roar():
    d = 1.6
    f = 70 * (1 + 0.1 * np.sin(2 * np.pi * 5 * t_axis(d))) * np.linspace(1.15, 0.85, int(d * SR))
    x = osc(f, d, "saw") + 0.5 * osc(f * 1.5, d, "saw") + noise(d) * 0.5
    x = filt(x, "band", (60, 1600)) * env(int(d * SR), 0.15, 1.2, 0.4, 0.3)
    return reverb(soft(x, 2.5) * 0.9, decay=1.8, wet=0.35)

def S_boss_stagger():
    return mix(metal(240, 0.9, 5) * 0.5, thump(120, 40, 0.5, 8, 0.5) * 0.8, zap(400, 90, 0.6, "saw", 5, 1400) * 0.25)

def S_steam():
    d = 0.9
    return filt(noise(d), "high", 2500) * env(int(d * SR), 0.03, 0.7, 0.3, 0.2) * 0.7

def S_root():
    return mix(crunch(0.5, 900, 7) * 0.8, thump(70, 35, 0.4, 8, 0.2) * 0.6)

def S_chime():
    return reverb(chime([1046.5, 1568], 0.9, 4, 0.08), decay=1.5, wet=0.35)

def S_crystal():
    return reverb(chime([2093 * rng.choice([1, 1.189]), 3136], 0.7, 6, 0.02, bright=0.5), decay=1.2, wet=0.35) * 0.7

def S_beam():
    d = 1.0
    x = fm(220, 3.01, 2.5, d) + 0.5 * osc(440 * (1 + 0.01 * np.sin(2 * np.pi * 30 * t_axis(d))), d, "saw")
    return filt(x, "low", 3000) * env(int(d * SR), 0.05, 0.8, 0.6, 0.15) * 0.5

def S_sundering():
    d = 3.5
    rumble = filt(noise(d), "low", 160) * env(int(d * SR), 0.4, 2.5, 0.3, 0.6) * 3
    crack = at(crunch(1.5, 3000, 2.5), 0.6)
    tone = osc(sweep(220, 55, d), d, "saw") * env(int(d * SR), 0.5, 2.8, 0, 0.2) * 0.25
    return reverb(soft(mix(rumble, crack, filt(tone, "low", 900)), 1.6), decay=3, wet=0.4)

def S_echo_chirp():
    return mix(zap(1500, 2400, 0.06, "sine", 20, 8000) * 0.4, at(zap(2000, 2800, 0.06, "sine", 20, 8000) * 0.35, 0.07))

def S_blip():
    return zap(900, 900, 0.03, "square", 50, 3000) * 0.18

def S_ui_select():
    return chime([880, 1318.5], 0.3, 14, 0.04) * 0.5

def S_ui_move():
    return zap(1200, 1200, 0.04, "tri", 60, 5000) * 0.35

def S_ui_open():
    return mix(whoosh(0.18, 600, 2000, 0.4), chime([659.3, 987.8], 0.35, 10, 0.05) * 0.35)

def S_ui_deny():
    return mix(zap(220, 180, 0.14, "square", 14, 1500) * 0.3, at(zap(180, 150, 0.14, "square", 14, 1500) * 0.3, 0.1))


SFX = {k[2:]: v for k, v in globals().items() if k.startswith("S_")}


# ---------------------------------------------------------------- music
NOTE = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}
MODES = {"major": [0, 2, 4, 5, 7, 9, 11], "minor": [0, 2, 3, 5, 7, 8, 10], "dorian": [0, 2, 3, 5, 7, 9, 10],
         "lydian": [0, 2, 4, 6, 7, 9, 11], "phrygian": [0, 1, 3, 5, 7, 8, 10], "harmonic": [0, 2, 3, 5, 7, 8, 11]}


def mfreq(m):
    return 440.0 * 2 ** ((m - 69) / 12)


class Song:
    """Tiny step sequencer. Renders a seamless loop: the reverb/release tail wraps onto the start."""

    def __init__(self, key, mode, bpm, bars, prog):
        self.root = 48 + NOTE[key]  # C3-ish
        self.scale = MODES[mode]
        self.bpm, self.bars, self.prog = bpm, bars, prog
        self.beat = 60.0 / bpm
        self.length = bars * 4 * self.beat
        self.n = int(self.length * MSR)
        self.L = np.zeros(self.n + MSR * 4)
        self.R = np.zeros(self.n + MSR * 4)

    def deg(self, d, octave=0):
        o, i = divmod(d, 7)
        return self.root + 12 * (o + octave) + self.scale[i]

    def chord(self, bar):
        return self.prog[bar % len(self.prog)]

    def triad(self, bar, octave=0, size=3):
        d = self.chord(bar)
        return [self.deg(d + 2 * k, octave) for k in range(size)]

    def put(self, x, start, pan=0.0, gain=1.0):
        i = int(start * MSR) % self.n
        x = x * gain
        l, r = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        end = min(len(self.L), i + len(x))
        self.L[i:end] += x[:end - i] * l
        self.R[i:end] += x[:end - i] * r

    # instruments ------------------------------------------------
    def pad(self, gain=0.12, octave=1, cutoff=1400, size=4, pan=0.0, every=1):
        for b in range(0, self.bars, every):
            dur = self.beat * 4 * every
            for k, m in enumerate(self.triad(b, octave, size)):
                f = mfreq(m)
                x = osc(f * 1.003, dur + 1.0, "saw", MSR) + osc(f * 0.997, dur + 1.0, "saw", MSR, phase=1.3)
                x = filt(x, "low", cutoff, MSR) * env(len(x), 0.6, 0.4, 0.8, 1.2, MSR)
                self.put(x, b * self.beat * 4, pan=pan + (k - 1.5) * 0.25, gain=gain / size)

    def choir(self, gain=0.1, octave=1, size=3):
        for b in range(self.bars):
            dur = self.beat * 4
            for k, m in enumerate(self.triad(b, octave, size)):
                f = mfreq(m)
                vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t_axis(dur + 1.0, MSR) + k)
                x = osc(f * vib, dur + 1.0, "tri", MSR) + 0.3 * osc(f * 2 * vib, dur + 1.0, "sine", MSR)
                x = filt(x, "band", (f * 0.7, 2600), MSR) * env(len(x), 0.8, 0.3, 0.85, 1.0, MSR)
                self.put(x, b * self.beat * 4, pan=(k - 1) * 0.4, gain=gain / size)

    def bass(self, pattern, gain=0.32, octave=-1, wave="tri", cutoff=700, decay=4.0):
        """pattern: list of (beat_offset, length_beats, degree_offset) per bar."""
        for b in range(self.bars):
            for (o, ln, dd) in pattern:
                m = self.deg(self.chord(b) + dd, octave)
                dur = ln * self.beat
                x = osc(mfreq(m), dur + 0.1, wave, MSR) + 0.5 * osc(mfreq(m), dur + 0.1, "sine", MSR)
                x = filt(x, "low", cutoff, MSR) * env(len(x), 0.005, dur, 0.5, 0.08, MSR, curve=decay)
                self.put(x, (b * 4 + o) * self.beat, gain=gain)

    def arp(self, steps, gain=0.1, octave=2, rate=0.5, wave="tri", decay=7.0, pan=0.3, cutoff=4500, swing=0.0, prob=1.0):
        for b in range(self.bars):
            tones = self.triad(b, octave, 4)
            cnt = int(4 / rate)
            for s in range(cnt):
                if rng.uniform() > prob:
                    continue
                m = tones[steps[s % len(steps)] % len(tones)] + 12 * (steps[s % len(steps)] // len(tones))
                dur = 0.6
                x = osc(mfreq(m), dur, wave, MSR) + 0.25 * osc(mfreq(m) * 2, dur, "sine", MSR)
                x = filt(x, "low", cutoff, MSR) * expdecay(len(x), decay, MSR) * env(len(x), 0.003, dur, 1, 0.05, MSR)
                off = s * rate + (swing * rate if s % 2 else 0)
                self.put(x, (b * 4 + off) * self.beat, pan=pan * (1 if s % 2 else -1), gain=gain)

    def bell(self, notes, gain=0.12, octave=2, pan=-0.2):
        """notes: list of (bar, beat, degree, beats)."""
        for (b, bt, d, ln) in notes:
            if b >= self.bars:
                continue
            m = self.deg(d, octave)
            dur = ln * self.beat + 1.2
            I = np.exp(-4 * t_axis(dur, MSR))
            x = fm(mfreq(m), 3.5, 2.0, dur, MSR, idx_env=I) * expdecay(int(dur * MSR), 2.5, MSR)
            x = x * env(len(x), 0.003, dur, 1, 0.3, MSR)
            self.put(x, (b * 4 + bt) * self.beat, pan=pan, gain=gain)

    def lead(self, notes, gain=0.12, octave=2, wave="tri", pan=0.1, vib=0.006, cutoff=3500):
        for (b, bt, d, ln) in notes:
            if b >= self.bars:
                continue
            m = self.deg(d, octave)
            dur = ln * self.beat
            tt = t_axis(dur + 0.3, MSR)
            f = mfreq(m) * (1 + vib * np.sin(2 * np.pi * 5.5 * tt) * np.clip(tt * 2, 0, 1))
            x = osc(f, dur + 0.3, wave, MSR) + 0.3 * osc(f * 2, dur + 0.3, "sine", MSR)
            x = filt(x, "low", cutoff, MSR) * env(len(x), 0.03, 0.2, 0.75, 0.3, MSR)
            self.put(x, (b * 4 + bt) * self.beat, pan=pan, gain=gain)

    def drums(self, kick="x...x...x...x...", snare="....x.......x...", hat="..x...x...x...x.", gain=1.0,
              start_bar=0, perc=None, tom=None, every=1):
        step = self.beat / 4
        kick, snare, hat = kick or ".", snare or ".", hat or "."
        K = soft(osc(sweep(140, 42, 0.32, MSR), 0.32, "sine", MSR) * expdecay(int(0.32 * MSR), 11, MSR), 1.4)
        Sn = mix(filt(noise(0.2, MSR), "band", (900, 7000), MSR) * expdecay(int(0.2 * MSR), 18, MSR) * 0.8,
                 osc(sweep(260, 180, 0.12, MSR), 0.12, "tri", MSR) * expdecay(int(0.12 * MSR), 25, MSR) * 0.5)
        H = filt(noise(0.05, MSR), "high", 7000, MSR) * expdecay(int(0.05 * MSR), 70, MSR) * 0.5
        T = osc(sweep(120, 70, 0.4, MSR), 0.4, "sine", MSR) * expdecay(int(0.4 * MSR), 8, MSR)
        P = metal_m(900, 0.25)
        for b in range(start_bar, self.bars, every):
            for s in range(16):
                t0 = (b * 4) * self.beat + s * step
                if kick[s % len(kick)] == "x": self.put(K, t0, gain=0.55 * gain)
                if snare[s % len(snare)] == "x": self.put(Sn, t0, pan=0.05, gain=0.32 * gain)
                if hat[s % len(hat)] == "x": self.put(H, t0, pan=0.3, gain=0.18 * gain)
                if hat[s % len(hat)] == "o": self.put(H, t0, pan=0.3, gain=0.09 * gain)
                if tom and tom[s % len(tom)] == "x": self.put(T, t0, pan=-0.2, gain=0.4 * gain)
                if perc and perc[s % len(perc)] == "x": self.put(P, t0, pan=-0.35, gain=0.08 * gain)

    def anvil(self, beats, gain=0.12):
        x = metal_m(620, 0.8)
        for b in range(self.bars):
            for bt in beats:
                self.put(x, (b * 4 + bt) * self.beat, pan=-0.3, gain=gain)

    def drone(self, gain=0.12, octave=-1, cutoff=300):
        f = mfreq(self.deg(0, octave))
        d = self.length
        x = osc(f, d, "saw", MSR) + osc(f * 1.5 * 1.002, d, "saw", MSR) * 0.5
        lfo = 0.5 + 0.5 * np.sin(2 * np.pi * np.arange(len(x)) / len(x) * 2)
        x = filt(x, "low", cutoff, MSR) * (0.6 + 0.4 * lfo)
        self.put(x, 0, gain=gain)

    def render(self, rev=0.3, decay=2.2):
        out = []
        for ch in (self.L, self.R):
            ch = reverb(ch, MSR, decay=decay, wet=rev)
            loop = ch[:self.n].copy()
            tail = ch[self.n:]
            k = 0
            while k < len(tail):  # wrap tail for a seamless loop
                seg = tail[k:k + self.n]
                loop[:len(seg)] += seg
                k += self.n
            out.append(loop)
        st = np.array(out)
        st = np.tanh(st / (np.max(np.abs(st)) + 1e-9) * 1.4)
        return st / np.max(np.abs(st)) * 0.8


def metal_m(f, dur):
    ratios = [1.0, 2.76, 5.4]
    return mix(*[osc(f * r, dur, "sine", MSR) * (0.7 ** i) * expdecay(int(dur * MSR), 9 * (1 + i * 0.7), MSR) for i, r in enumerate(ratios)])


def melody(spec, start_bar=0):
    """spec: string of 'degree:beats' tokens, '-' rest; bars of 4 beats flow on."""
    out, pos = [], start_bar * 4.0
    for tok in spec.split():
        d, ln = tok.split(":")
        ln = float(ln)
        if d != "-":
            b, bt = divmod(pos, 4)
            out.append((int(b), bt, int(d), ln * 0.95))
        pos += ln
    return out


def M_menu():
    s = Song("D", "lydian", 72, 16, [0, 4, 5, 3])
    s.pad(0.16, 1, 1200)
    s.bass([(0, 4, 0)], 0.22, -1, "sine", 400)
    s.arp([0, 2, 1, 3, 2, 4, 3, 1], 0.07, 2, 0.5, "sine", 5)
    theme = "4:2 5:1 6:1 7:3 6:1 5:2 4:2 2:4 4:2 5:1 6:1 7:2 9:2 8:6 - :2"
    s.bell(melody(theme.replace("- :2", "-:2")) + melody(theme.replace("- :2", "-:2"), 8), 0.13, 1)
    return s.render(0.45, 3.0)


def M_opening():
    s = Song("A", "minor", 64, 16, [0, 5, 2, 6])
    s.pad(0.18, 0, 1000, every=1)
    s.choir(0.12, 1)
    s.drone(0.1)
    s.drums(kick="x...............", snare="", hat="", tom="........x.......", gain=0.8, start_bar=8)
    s.bell(melody("4:4 2:2 3:2 4:4 6:4 7:6 6:2 4:8", 4), 0.12, 1)
    return s.render(0.5, 3.5)


def M_city():
    s = Song("G", "major", 100, 16, [0, 4, 5, 3, 0, 4, 3, 4])
    s.pad(0.1, 1, 1600)
    s.bass([(0, 1.5, 0), (1.5, 0.5, 0), (2, 1.5, 4), (3.5, 0.5, 2)], 0.28, -1)
    s.arp([0, 1, 2, 3, 2, 1, 3, 2], 0.07, 2, 0.5, "tri", 6, swing=0.12)
    s.drums(kick="x.....x...x.....", snare="....x.......x...", hat="..x...x...x...x.", gain=0.8, start_bar=4)
    th = "4:1 5:1 6:2 4:1 2:1 4:2 3:1 4:1 5:2 1:2 - :2 4:1 5:1 6:2 8:1 7:1 6:2 5:1 4:1 5:2 4:4"
    th = th.replace("- :2", "-:2")
    s.lead(melody(th, 4) + melody(th, 12), 0.1, 2, "tri")
    return s.render(0.3, 2.0)


def M_depths():
    s = Song("E", "phrygian", 92, 16, [0, 1, 0, 6, 0, 1, 5, 6])
    s.drone(0.14, -1, 260)
    s.pad(0.08, 0, 900)
    s.bass([(0, 0.5, 0), (0.75, 0.25, 0), (1.5, 0.5, 0), (2, 0.5, 1), (3, 1, 0)], 0.32, -1, "saw", 500)
    s.drums(kick="x..x....x.x.....", snare="....x.......x..x", hat="x.x.x.x.x.x.x.x.", gain=0.85, start_bar=2)
    s.anvil([1.5, 3.5], 0.1)
    s.lead(melody("0:2 1:2 3:4 4:2 3:1 1:1 0:4 - :4".replace("- :4", "-:4"), 8) +
           melody("4:2 5:2 4:2 3:2 1:4 0:4", 12), 0.08, 1, "saw", cutoff=1800)
    return s.render(0.25, 1.8)


def M_wilds():
    s = Song("F", "dorian", 84, 16, [0, 3, 4, 3, 0, 6, 5, 4])
    s.pad(0.12, 1, 1500)
    s.bass([(0, 2, 0), (2, 1, 4), (3, 1, 2)], 0.22, -1, "sine", 500)
    s.arp([0, 2, 4, 2, 1, 3, 5, 3], 0.08, 2, 0.5, "sine", 4.5, swing=0.18)
    s.drums(kick="x.......x.......", snare="", hat="......x.......x.", perc="..x..x....x..x..", gain=0.7, start_bar=4)
    th = "4:2 3:1 4:1 6:4 5:2 4:2 2:4 3:2 4:1 3:1 1:4 0:4"
    s.lead(melody(th, 4) + melody(th, 12), 0.1, 2, "sine", vib=0.01)
    return s.render(0.4, 2.8)


def M_core():
    s = Song("C", "harmonic", 96, 16, [0, 5, 3, 4, 0, 5, 1, 4])
    s.drone(0.12, -1, 300)
    s.pad(0.1, 1, 1800)
    s.arp([0, 3, 1, 2, 0, 3, 2, 1, 0, 3, 1, 2, 3, 2, 1, 0], 0.07, 2, 0.25, "square", 9, cutoff=2400)
    s.bass([(0, 1, 0), (1, 1, 0), (2, 1, 0), (3, 0.5, 4), (3.5, 0.5, 3)], 0.25, -1, "saw", 600)
    s.drums(kick="x...x...x...x...", snare="....x.......x...", hat="o.x.o.x.o.x.o.xx", gain=0.75, start_bar=4)
    return s.render(0.35, 2.4)


def M_boss_mech():
    s = Song("D", "minor", 138, 16, [0, 0, 5, 6, 0, 0, 3, 4])
    s.bass([(o * 0.5, 0.45, 0) for o in range(8)], 0.3, -1, "saw", 800, 6)
    s.pad(0.08, 1, 1400)
    s.drums(kick="x..x..x.x..x..x.", snare="....x.......x...", hat="xxxxxxxxxxxxxxxx", tom="..............xx", gain=1.0)
    s.anvil([0, 2.5], 0.12)
    s.lead(melody("0:1 1:1 2:1 4:1 3:2 2:2 0:1 1:1 2:1 4:1 5:4 4:1 3:1 2:1 1:1 2:4 0:2 -:2", 4) +
           melody("7:2 6:2 5:2 4:2 5:1 4:1 3:2 4:4 2:4 1:4 0:4", 10), 0.11, 2, "square", cutoff=2600)
    return s.render(0.2, 1.4)


def M_boss_stag():
    s = Song("B", "minor", 112, 16, [0, 5, 3, 4, 0, 5, 6, 4])
    s.choir(0.14, 1)
    s.pad(0.07, 0, 1200)
    s.bass([(0, 1.5, 0), (1.5, 1, 0), (2.5, 1.5, 4)], 0.26, -1, "tri", 600)
    s.drums(kick="x.....x.x.......", snare="....x.......x...", hat="..x...x...x...x.", tom="x.....x.....x.x.", gain=0.9, start_bar=2)
    s.lead(melody("4:3 3:1 2:2 1:2 0:4 2:4 4:3 5:1 6:2 7:2 6:8", 4) + melody("7:3 6:1 5:2 4:2 3:4 4:4 2:8", 12), 0.1, 2, "tri", vib=0.012)
    return s.render(0.4, 2.6)


def M_boss_heart():
    s = Song("C#", "harmonic", 128, 16, [0, 5, 4, 0, 3, 5, 6, 4])
    s.drone(0.12, -1, 380)
    s.choir(0.1, 1)
    s.arp([0, 2, 1, 3] * 4, 0.07, 2, 0.25, "saw", 10, cutoff=2600)
    s.bass([(o * 0.5, 0.4, 0 if o % 4 else 0) for o in range(8)], 0.28, -1, "saw", 700, 6)
    s.drums(kick="x...x...x..xx...", snare="....x.......x...", hat="xxxxxxxxxxxxxxxx", tom="............x.x.", gain=0.95)
    return s.render(0.3, 2.0)


def M_boss_heart_final():
    s = Song("C#", "minor", 146, 16, [0, 5, 2, 6, 0, 5, 3, 4])
    s.choir(0.14, 1)
    s.pad(0.08, 1, 2200)
    s.bass([(o * 0.5, 0.4, 0) for o in range(8)], 0.3, -1, "saw", 900, 6)
    s.drums(kick="x.x.x.x.x.x.x.x.", snare="....x.......x..x", hat="xxxxxxxxxxxxxxxx", tom="xx..............", gain=1.0)
    s.lead(melody("4:2 7:2 6:1 5:1 4:2 2:2 4:2 5:4 4:2 7:2 9:1 8:1 7:2 6:2 7:2 4:4", 0) * 1 +
           melody("4:2 7:2 6:1 5:1 4:2 2:2 4:2 5:4 4:2 7:2 9:1 8:1 7:2 6:2 7:2 4:4", 8), 0.11, 2, "saw", cutoff=3000)
    return s.render(0.3, 1.8)


def M_escape():
    s = Song("E", "minor", 160, 16, [0, 5, 6, 4])
    s.bass([(o * 0.5, 0.4, 0) for o in range(8)], 0.3, -1, "saw", 900, 6)
    s.arp([0, 1, 2, 3, 2, 1, 2, 3] * 2, 0.07, 2, 0.25, "square", 10, cutoff=3000)
    s.pad(0.07, 1, 2000)
    s.drums(kick="x...x...x...x...", snare="....x.......x.x.", hat="xxxxxxxxxxxxxxxx", gain=1.0)
    s.lead(melody("7:1 6:1 7:1 9:1 7:4 6:1 5:1 6:1 7:1 4:4 5:2 6:2 7:2 9:2 7:8", 4), 0.1, 2, "saw", cutoff=3200)
    return s.render(0.2, 1.4)


def M_core_calm():
    s = Song("C", "lydian", 66, 8, [0, 1, 0, 4])
    s.pad(0.18, 1, 1100)
    s.choir(0.08, 1)
    s.bell(melody("4:4 6:4 7:6 5:2 4:8 - :8".replace("- :8", "-:8")), 0.1, 1)
    return s.render(0.55, 3.5)


def M_ending():
    s = Song("F", "major", 76, 16, [0, 4, 5, 3, 0, 4, 1, 4])
    s.pad(0.14, 1, 1500)
    s.choir(0.08, 1)
    s.bass([(0, 2, 0), (2, 2, 4)], 0.2, -1, "sine", 450)
    s.arp([0, 2, 4, 2] * 2, 0.06, 2, 0.5, "sine", 4)
    th = "2:2 3:1 4:1 4:3 2:1 3:2 4:2 5:4 4:2 5:1 6:1 7:3 6:1 5:2 4:2 4:4"
    s.bell(melody(th, 0), 0.11, 1)
    s.lead(melody(th, 8), 0.09, 2, "tri", vib=0.01)
    s.drums(kick="x.......x.......", snare="........x.......", hat="....x.......x...", gain=0.55, start_bar=8)
    return s.render(0.45, 3.0)


def A_city():
    d = 24.0
    wind = filt(noise(d, MSR), "band", (180, 900), MSR)
    lfo = 0.6 + 0.4 * np.sin(2 * np.pi * np.arange(len(wind)) / len(wind) * 3)
    out = wind * lfo * 0.6
    for _ in range(10):  # distant chimes
        f = rng.choice([1568, 1760, 2093, 2349])
        c = chime([f], 2.0, 2, 0, bright=0.2)
        c = filt(np.interp(np.arange(int(2 * MSR)) * SR / MSR, np.arange(len(c)), c), "low", 3000, MSR) * 0.08
        i = int(rng.uniform(0, d - 2) * MSR)
        out[i:i + len(c)] += c[:len(out) - i]
    return out


def A_depths():
    d = 24.0
    rumble = filt(noise(d, MSR), "low", 120, MSR) * 2.5
    hiss = filt(noise(d, MSR), "high", 4000, MSR) * 0.05
    out = rumble + hiss
    for _ in range(14):  # far machinery clanks + drips
        dur = 0.8
        if rng.uniform() < 0.5:
            x = metal_m(rng.uniform(140, 260), dur) * 0.08
        else:
            x = osc(sweep(1800, 900, 0.12, MSR), 0.12, "sine", MSR) * expdecay(int(0.12 * MSR), 30, MSR) * 0.07
        i = int(rng.uniform(0, d - 1) * MSR)
        out[i:i + len(x)] += x[:len(out) - i]
    return out


def A_wilds():
    d = 24.0
    leaves = filt(noise(d, MSR), "band", (1500, 6000), MSR)
    lfo = 0.5 + 0.5 * np.sin(2 * np.pi * np.arange(len(leaves)) / len(leaves) * 4) ** 2
    out = leaves * lfo * 0.15 + filt(noise(d, MSR), "low", 300, MSR) * 0.4
    for _ in range(18):  # birds: short FM chirps
        dur = rng.uniform(0.08, 0.2)
        f0 = rng.uniform(2500, 4200)
        x = fm(sweep(f0, f0 * rng.uniform(0.8, 1.4), dur, MSR), 2.0, 0.6, dur, MSR) * env(int(dur * MSR), 0.01, dur, 0, 0.02, MSR) * 0.06
        for rep in range(rng.integers(1, 4)):
            i = int((rng.uniform(0, d - 1) if rep == 0 else i / MSR + dur + 0.05) * MSR)
            out[i:i + len(x)] += x[:len(out) - i]
    return out


def A_core():
    d = 24.0
    hum = osc(55, d, "sine", MSR) * 0.25 + osc(110.4, d, "sine", MSR) * 0.1
    crackle = (rng.uniform(0, 1, int(d * MSR)) > 0.9993).astype(float)
    crackle = filt(crackle, "band", (1500, 6000), MSR) * 1.2
    wind = filt(noise(d, MSR), "band", (300, 1200), MSR) * 0.3
    lfo = 0.5 + 0.5 * np.sin(2 * np.pi * np.arange(int(d * MSR)) / (d * MSR) * 2)
    return hum + crackle + wind * lfo


MUSIC = {k[2:]: v for k, v in globals().items() if k.startswith("M_")}
AMB = {k[2:]: v for k, v in globals().items() if k.startswith("A_")}


def loop_amb(x):
    """Crossfade the end into the start so ambience loops without a click."""
    f = int(1.5 * MSR)
    head, tail = x[:f], x[-f:]
    w = np.linspace(0, 1, f)
    y = x[:-f].copy()
    y[:f] = head * w + tail * (1 - w)
    return y


def main():
    args = sys.argv[1:]
    only = None
    if "--only" in args:
        only = set(args[args.index("--only") + 1].split(","))
    do_sfx = "--music" not in args
    do_music = "--sfx" not in args
    os.makedirs(SFX_DIR, exist_ok=True)
    os.makedirs(MUS_DIR, exist_ok=True)
    if do_sfx:
        for name, fn in SFX.items():
            if only and name not in only:
                continue
            seed(name)
            x = fade_edges(norm(fn(), 0.85))
            write_wav(os.path.join(SFX_DIR, name + ".wav"), x)  # Godot compresses WAV (QOA) on import
        print("sfx:", len(SFX))
    if do_music:
        for name, fn in MUSIC.items():
            if only and name not in only:
                continue
            seed(name)
            write_ogg(os.path.join(MUS_DIR, name + ".ogg"), fn())
            print("music", name, flush=True)
        for name, fn in AMB.items():
            if only and ("amb_" + name) not in only:
                continue
            seed("amb_" + name)
            x = loop_amb(norm(fn(), 0.6))
            write_ogg(os.path.join(MUS_DIR, "amb_" + name + ".ogg"), np.array([x, np.roll(x, int(0.013 * MSR))]))
            print("amb", name, flush=True)


if __name__ == "__main__":
    main()
