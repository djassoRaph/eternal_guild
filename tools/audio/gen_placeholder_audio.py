#!/usr/bin/env python3
"""gen_placeholder_audio.py: every placeholder sound of the demo's audio (Stories 24.1 to 24.3), made in code.

Story 24.1 (AU-1). Nothing is downloaded and nothing is recorded: each file is built from the recipe below, with its
own fixed seed, so the same command always writes the same bytes.

Needs: Python 3.11 and numpy (any recent version: the only random source is np.random.PCG64(seed).random_raw(), whose
output doesn't change between numpy versions).

Run it from the game repo's root:
    python tools/audio/gen_placeholder_audio.py           # writes assets/audio/placeholder/placeholder_<name>.wav
    python tools/audio/gen_placeholder_audio.py --check   # rebuilds them in memory and compares with the files on disk
Then import once, so Godot makes their .import files:
    godot --headless --path . --import                    # exit code 139 is normal; load the files to verify

Real audio replaces a placeholder through data/sound_manifest.json (drop the file in, edit its key's "path"), never by
editing this file.

Every file is RIFF/WAVE, PCM 16-bit, mono, 22050 Hz. A loop is built circularly, so the whole file loops with no seam:
filtering and reverb in the FFT domain over the loop's length, anything that lasts the whole loop on whole cycles per
loop (qf), and every event wrapped modulo the length; it is then turned by at most a second so its first and last 50 ms
match (rotate_for_seam). A loop carries one forward `smpl` loop (0 ... frames - 1); a one-shot carries none.
Levels: ambience normalised to -18 dBFS RMS, the music beds to their recipe's RMS, the cues to -3 dBFS peak; a peak is
never over -1 dBFS (a soft limit, only where a bed's peaks would pass it).
"""
import argparse
import hashlib
import struct
import sys
from pathlib import Path

import numpy as np

SR = 22050
OUT_DIR = Path(__file__).resolve().parents[2] / "assets" / "audio" / "placeholder"
PEAK_CAP_DB = -1.0
TWO_PI = 2.0 * np.pi


# --- the random source: PCG64's raw output only -------------------------------------------------------------------

class Rand:
    def __init__(self, seed):
        self.bg = np.random.PCG64(seed)

    def uniforms(self, n):
        raw = np.asarray(self.bg.random_raw(n), dtype=np.uint64)
        return ((raw >> np.uint64(11)).astype(np.float64) + 0.5) * (1.0 / 9007199254740992.0)

    def uniform(self):
        return float(self.uniforms(1)[0])

    def between(self, lo, hi):
        return lo + (hi - lo) * self.uniform()

    def integer(self, lo, hi):   # lo..hi, both included
        return lo + min(int(self.uniform() * (hi - lo + 1)), hi - lo)

    def choice(self, seq):
        return seq[self.integer(0, len(seq) - 1)]

    def normals(self, n):
        u1 = self.uniforms(n)
        u2 = self.uniforms(n)
        return np.sqrt(-2.0 * np.log(u1)) * np.cos(TWO_PI * u2)

    def phase(self):
        return TWO_PI * self.uniform()


# --- small helpers ------------------------------------------------------------------------------------------------

def frames(seconds):
    return int(round(seconds * SR))


def times(n):
    return np.arange(n) / SR


NOTE_STEPS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def note(name):
    """'F#4', 'Bb2', 'D1' -> Hz (A4 = 440)."""
    step = NOTE_STEPS[name[0]]
    i = 1
    while name[i] in "#b":
        step += 1 if name[i] == "#" else -1
        i += 1
    midi = 12 * (int(name[i:]) + 1) + step
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def qf(f, length_s):
    """f rounded to whole cycles per loop."""
    return round(f * length_s) / length_s


def lin(db_value):
    return 10.0 ** (db_value / 20.0)


def rms(x):
    return float(np.sqrt(np.mean(np.square(x))))


def raised_cos_env(n, n_in, n_out):
    env = np.ones(n)
    if n_in > 0:
        env[:n_in] = 0.5 - 0.5 * np.cos(np.pi * np.arange(n_in) / n_in)
    if n_out > 0:
        env[n - n_out:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(n_out) / n_out)
    return env


def fade_out(x, seconds):
    n = frames(seconds)
    x = x.copy()
    x[-n:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(n) / n)
    return x


def band_mask(freqs, lo=None, hi=None, order=4, tilt_db_oct=0.0, tilt_ref=100.0):
    m = np.ones_like(freqs)
    safe = np.maximum(freqs, 1e-9)
    if lo:
        m = m / np.sqrt(1.0 + (lo / safe) ** (2 * order))
    if hi:
        m = m / np.sqrt(1.0 + (safe / hi) ** (2 * order))
    if tilt_db_oct:
        m = m * (safe / tilt_ref) ** (tilt_db_oct / 6.0206)
    m[0] = 0.0 if lo else m[0]
    return m


def fft_filter(x, lo=None, hi=None, order=4, tilt_db_oct=0.0, tilt_ref=100.0, circular=True):
    """Circular (a loop's whole length) or linear (zero-padded, cut back to the length)."""
    n = len(x) if circular else 2 * len(x)
    spec = np.fft.rfft(x, n)
    spec *= band_mask(np.fft.rfftfreq(n, 1.0 / SR), lo, hi, order, tilt_db_oct, tilt_ref)
    return np.fft.irfft(spec, n)[: len(x)]


def noise(rng, n, lo, hi, tilt_db_oct=0.0, tilt_ref=100.0):
    """White noise shaped in the FFT domain over n samples: circular by construction."""
    return fft_filter(rng.normals(n), lo, hi, 4, tilt_db_oct, tilt_ref, circular=True)


def add_wrapped(buf, sig, start):
    """A loop's event: added modulo the length."""
    idx = (start + np.arange(len(sig))) % len(buf)
    np.add.at(buf, idx, sig)


def add_at(buf, sig, start):
    """A one-shot's event: cut at the end of the buffer."""
    end = min(len(buf), start + len(sig))
    if end > start:
        buf[start:end] += sig[: end - start]


def reverb(x, t60, rng, loop, wet=0.3):
    """Convolution with exponentially decaying noise (circular for a loop); the wet part level-matched to the dry."""
    n_ir = frames(t60)
    ir = rng.normals(n_ir) * np.exp(-6.91 * times(n_ir) / t60)
    ir[: frames(0.005)] *= np.linspace(0.0, 1.0, frames(0.005))
    if loop:
        y = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(ir, len(x)), len(x))
    else:
        m = len(x) + n_ir
        y = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)[: len(x)]
    y *= rms(x) / max(rms(y), 1e-12)
    return (1.0 - wet) * x + wet * y


def normalise(x, rms_db=None, peak_db=None):
    """To an RMS (beds, ambience) or a peak (cues); never over PEAK_CAP_DB (a soft limit where it would be)."""
    cap = lin(PEAK_CAP_DB)
    if peak_db is not None:
        return x * (lin(peak_db) / np.max(np.abs(x)))
    target = lin(rms_db)
    for _ in range(10):
        x = x * (target / rms(x))
        if np.max(np.abs(x)) <= cap:
            return x
        x = cap * np.tanh(x / cap)
    return x


# --- voices -------------------------------------------------------------------------------------------------------

BELL = ((1.0, 1.0), (2.0, 0.5), (2.76, 0.3), (5.4, 0.1))


def bell(rng, f, decay, mallet=0.008, partials=BELL, bright=1.0, length=None):
    """Partials x1, 2.0, 2.76, 5.4 (amps 1, .5, .3, .1), a short mallet, exponential decay (`decay` = the
    fundamental's time to -60 dB; higher partials die sooner)."""
    n = frames(length if length else decay * 1.1)
    t = times(n)
    sig = np.zeros(n)
    for ratio, amp in partials:
        fk = f * ratio
        if fk > 9000.0:
            continue
        t60 = decay / ratio ** 0.6
        a = amp * (bright if ratio > 1.5 else 1.0)
        sig += a * np.sin(TWO_PI * fk * t + rng.phase()) * np.exp(-6.91 * t / t60)
    sig *= np.minimum(t / mallet, 1.0)
    return fade_out(sig, 0.03)


def pad(rng, buf, segments, harmonics, edge, amp, chorus=0.12, lowpass=None, swell=0.0):
    """Chords: each (start s, length s, [notes]) held with raised-cosine edges `edge` long, centred on its bounds,
    so neighbours cross-fade; every note is its harmonics plus a chorus twin `chorus` Hz above. Wrapped (a loop)."""
    for start, length, notes in segments:
        n = frames(length + edge)
        t = times(n)
        sig = np.zeros(n)
        for name in notes:
            f = note(name)
            for ff in ((f, f + chorus) if chorus else (f,)):
                ph = rng.phase()
                for k, a in harmonics:
                    if ff * k < 8000.0:
                        sig += a * np.sin(TWO_PI * ff * k * t + ph * k)
        env = raised_cos_env(n, frames(edge), frames(edge))
        if swell:
            env *= 1.0 - swell + swell * np.sin(np.pi * np.arange(n) / n)
        add_wrapped(buf, amp * env * sig, frames(start - edge / 2.0))
    if lowpass:
        buf[:] = fft_filter(buf, hi=lowpass, circular=True)


def damped_sine(rng, f, tau, amp, attack=0.001):
    n = frames(5.0 * tau) + 1
    t = times(n)
    return amp * np.sin(TWO_PI * f * t + rng.phase()) * np.exp(-t / tau) * np.minimum(t / attack, 1.0)


def poisson_times(rng, rate, length):
    out, t = [], 0.0
    while True:
        t += -np.log(rng.uniform()) / rate
        if t >= length:
            return out
        out.append(t)


# --- the recipes (keys = data/sound_manifest.json's keys) ---------------------------------------------------------

def room_tone(rng, L):
    n = frames(L)
    x = noise(rng, n, 40.0, 350.0, tilt_db_oct=-4.5, tilt_ref=40.0)   # power ~ 1/f^1.5
    x *= 1.0 + 0.15 * np.sin(TWO_PI * qf(0.125, L) * times(n) + rng.phase())
    return normalise(x, rms_db=-18.0)


def fire(rng, L):
    n = frames(L)
    t = times(n)
    flicker = 1.0 + 0.35 * sum(np.sin(TWO_PI * qf(f, L) * t + rng.phase()) for f in (0.7, 1.3, 2.1)) / 3.0
    roar = noise(rng, n, 80.0, 600.0) * flicker
    roar *= lin(-14.0) / rms(roar)
    crack = np.zeros(n)
    for at in poisson_times(rng, 9.0, L):
        count = rng.integer(2, 5) if rng.uniform() < 0.3 else 1
        for i in range(count):
            when = at + (rng.between(0.0, 0.06) if i else 0.0)
            tau = rng.between(0.002, 0.008)
            m = frames(5.0 * tau) + 1
            burst = rng.normals(m) * np.exp(-times(m) / tau)
            burst = fft_filter(burst, lo=1500.0, circular=False)
            burst *= lin(-rng.between(0.0, 20.0)) / max(np.max(np.abs(burst)), 1e-12)
            add_wrapped(crack, burst, frames(when))
    for at in poisson_times(rng, 0.6, L):
        add_wrapped(crack, damped_sine(rng, rng.between(400.0, 1200.0), 0.015, 0.5 * lin(-rng.between(0.0, 6.0))), frames(at))
    x = reverb(roar + crack, 0.25, rng, loop=True)
    return normalise(x, rms_db=-18.0)


VOWELS = ((730.0, 1090.0), (270.0, 2290.0), (300.0, 870.0), (530.0, 1840.0), (570.0, 840.0))


def syllable(rng, f0, dur, vowel, glide):
    n = frames(dur)
    t = times(n)
    f_t = f0 * (1.0 + glide * t / dur)
    phase = TWO_PI * np.cumsum(f_t) / SR
    f1, f2 = vowel
    sig = np.zeros(n)
    k = 1
    while k * f0 < 3500.0:
        fk = k * f0
        a = (1.0 / k) * (1.0 / (1.0 + ((fk - f1) / 90.0) ** 2) + 0.7 / (1.0 + ((fk - f2) / 120.0) ** 2))
        sig += a * np.sin(k * phase + rng.phase())
        k += 1
    return sig * np.hanning(n)


def murmur(rng, L):
    n = frames(L)
    voices = np.zeros(n)
    for _ in range(8):
        f0 = rng.between(95.0, 210.0)
        gain = lin(-rng.between(0.0, 10.0))
        t = rng.between(0.0, 2.0)
        while t < L:
            for _w in range(rng.integer(2, 6)):
                for _s in range(rng.integer(1, 3)):
                    d = rng.between(0.09, 0.25)
                    sig = syllable(rng, f0 * rng.between(0.95, 1.05), d, rng.choice(VOWELS), rng.between(-0.08, 0.08))
                    add_wrapped(voices, gain * sig, frames(t))
                    t += d
                t += rng.between(0.04, 0.12)
            t += rng.between(0.3, 1.5)
    voices = fft_filter(voices, hi=1800.0, circular=True)
    voices = reverb(voices, 0.5, rng, loop=True)
    peak = np.max(np.abs(voices))
    for _ in range(6):
        m = frames(0.2)
        tt = times(m)
        clink = sum(a * np.sin(TWO_PI * f * tt + rng.phase()) for f, a in ((2100.0, 1.0), (3400.0, 0.6), (5000.0, 0.4)))
        clink *= np.exp(-tt / 0.04) * np.minimum(tt / 0.001, 1.0)
        add_wrapped(voices, peak * lin(-18.0) * clink / np.max(np.abs(clink)), frames(rng.between(0.0, L)))
    return normalise(voices, rms_db=-18.0)


def rain_wind(rng, L):
    n = frames(L)
    t = times(n)
    rain = noise(rng, n, 300.0, 2200.0, tilt_db_oct=-3.0, tilt_ref=300.0)
    rain *= 1.0 + 0.25 * np.sin(TWO_PI * (2.0 / L) * t + rng.phase())
    rain /= rms(rain)
    peak = np.max(np.abs(rain))
    for at in poisson_times(rng, 3.0, L):
        add_wrapped(rain, damped_sine(rng, rng.between(600.0, 900.0), 0.02, peak * lin(-20.0)), frames(at))
    wind = noise(rng, n, 150.0, 500.0)
    wind *= 1.0 + 0.4 * np.sin(TWO_PI * (1.0 / L) * t + rng.phase())
    wind *= lin(-3.0) / rms(wind)
    return normalise(rain + wind, rms_db=-18.0)


def pillar_hum(rng, L):
    n = frames(L)
    t = times(n)
    x = sum(a * np.sin(TWO_PI * qf(f, L) * t + rng.phase()) for f, a in ((55.0, 1.0), (110.0, 0.5), (165.0, 0.2), (55.25, 0.6)))
    x *= 1.0 + 0.10 * np.sin(TWO_PI * qf(0.125, L) * t + rng.phase())
    return normalise(x, rms_db=-18.0)


SOFT = ((1, 1.0), (2, 0.2), (3, 0.05))
WARM = ((1, 1.0), (3, 1.0 / 9.0), (5, 1.0 / 25.0), (2, 0.15))
DARK = tuple((k, 1.0 / (k * k)) for k in range(1, 7))


def bells_at(rng, buf, line, decay, amp, bright=1.0):
    for at, name in line:
        add_wrapped(buf, amp * bell(rng, note(name), decay, bright=bright), frames(at))


def music_morning(rng, L):
    x = np.zeros(frames(L))
    pad(rng, x, ((0, 4, ("D4", "F#4", "A4", "E5")), (4, 4, ("D4", "G4", "B4", "F#5")), (8, 4, ("B3", "D4", "F#4", "A4")),
                 (12, 2, ("A3", "D4", "E4")), (14, 2, ("A3", "C#4", "E4"))), SOFT, edge=1.2, amp=0.2)
    bells_at(rng, x, ((1.0, "A5"), (6.5, "F#5"), (11.0, "E5")), 3.0, 0.5)
    return normalise(reverb(x, 2.0, rng, loop=True), rms_db=-21.0)


def music_day(rng, L):
    x = np.zeros(frames(L))
    chords = ((0, 4, ("D3", "A3", "D4", "F#4"), "D2"), (4, 4, ("B2", "F#3", "B3", "D4"), "B1"),
              (8, 4, ("G2", "D3", "G3", "B3"), "G1"), (12, 4, ("A2", "E3", "A3", "C#4"), "A1"))
    pad(rng, x, tuple(c[:3] for c in chords), WARM, edge=0.8, amp=0.2)
    pad(rng, x, tuple((c[0], c[1], (c[3],)) for c in chords), ((1, 1.0), (2, 0.3)), edge=0.8, amp=0.3, chorus=0.0)
    bells_at(rng, x, tuple((0.5 + i * L / 6.0, nm) for i, nm in enumerate(("F#5", "E5", "D5", "A4", "B4", "A4"))), 2.5, 0.5)
    return normalise(reverb(x, 1.8, rng, loop=True), rms_db=-19.0)


def music_evening(rng, L):
    n = frames(L)
    x = np.zeros(n)
    chords = ((0, 4, ("B2", "F#3", "B3", "D4"), "B1"), (4, 4, ("G2", "D3", "G3", "B3"), "G1"),
              (8, 4, ("D3", "A3", "D4", "F#4"), "D2"), (12, 4, ("A2", "E3", "A3", "C#4"), "A1"))
    pad(rng, x, tuple(c[:3] for c in chords), WARM, edge=0.8, amp=0.14)
    for beat in range(16):   # 60 BPM: a walking bass on every beat (root, 5th, octave, 5th), sine + h2
        root = note(chords[beat // 4][3])
        f = root * (1.0, 1.5, 2.0, 1.5)[beat % 4]
        m = frames(1.0)
        t = times(m)
        tone_ = (np.sin(TWO_PI * f * t + rng.phase()) + 0.5 * np.sin(TWO_PI * 2 * f * t + rng.phase()))
        tone_ *= np.exp(-t / 0.35) * np.minimum(t / 0.005, 1.0)
        add_wrapped(x, 0.45 * fade_out(tone_, 0.03), frames(beat))
        if beat % 4 in (1, 3):   # brushes on 2 and 4
            k = frames(0.03)
            tick = fft_filter(rng.normals(k) * np.exp(-times(k) / 0.008), lo=2000.0, hi=6000.0, circular=False)
            add_wrapped(x, 0.45 * lin(-24.0) * tick / max(np.max(np.abs(tick)), 1e-12), frames(beat))
    bells_at(rng, x, tuple((0.5 + 2.0 * i, nm) for i, nm in enumerate(("F#5", "A5", "B5", "A5", "F#5", "E5", "D5", "E5"))), 1.8, 0.35)
    return normalise(reverb(x, 1.6, rng, loop=True), rms_db=-18.0)


def music_late_night(rng, L):
    n = frames(L)
    t = times(n)
    x = np.zeros(n)
    bells_at(rng, x, ((0.0, "D4"), (3.5, "A3"), (7.0, "F4"), (10.5, "E4"), (13.0, "D4")), 3.0, 1.0)
    d2 = qf(note("D2"), L)
    x += lin(-18.0) * (np.sin(TWO_PI * d2 * t + rng.phase()) + 0.2 * np.sin(TWO_PI * 2 * d2 * t + rng.phase()))
    return normalise(reverb(x, 2.5, rng, loop=True), rms_db=-24.0)


def music_reveal(rng, L):
    x = np.zeros(frames(L))
    pad(rng, x, ((0, 4, ("D3", "F3", "A3")), (4, 4, ("Bb2", "F3", "D4")), (8, 4, ("D3", "G3", "Bb3")),
                 (12, 2, ("A2", "D3", "E3")), (14, 2, ("A2", "C#3", "E3"))), DARK, edge=2.0, amp=0.25,
        lowpass=1500.0, swell=0.3)
    return normalise(reverb(x, 2.2, rng, loop=True), rms_db=-22.0)


def music_menu(rng, L):
    x = np.zeros(frames(L))
    pad(rng, x, ((0, 4, ("D3", "A3", "D4", "F#4")), (4, 4, ("C#3", "A3", "C#4", "E4")), (8, 4, ("B2", "F#3", "B3", "D4")),
                 (12, 4, ("G2", "D3", "G3", "B3"))), WARM, edge=0.8, amp=0.2)
    bells_at(rng, x, tuple((0.5 + 2.0 * i, nm) for i, nm in enumerate(("D5", "F#5", "A5", "B5", "A5", "F#5", "E5", "D5"))), 2.2, 0.45)
    return normalise(reverb(x, 2.0, rng, loop=True), rms_db=-19.0)


def music_exterior(rng, L):
    n = frames(L)
    t = times(n)
    d2, a2 = qf(note("D2"), L), qf(note("A2"), L)
    x = np.zeros(n)
    for f, a in ((d2, 1.0), (a2, 0.8), (d2 + 0.125, 0.7)):   # the open fifth, the low D beating at 0.125 Hz
        x += a * (np.sin(TWO_PI * f * t + rng.phase()) + 0.3 * np.sin(TWO_PI * 3 * f * t + rng.phase()))
    for start, name in ((4.0, "E4"), (8.0, "F4")):   # one E4 -> F4 swell
        m = frames(4.5)
        swell = np.sin(TWO_PI * note(name) * times(m) + rng.phase()) * np.hanning(m)
        add_wrapped(x, lin(-14.0) * swell, frames(start))
    air = noise(rng, n, 2000.0, 5000.0)
    x += air * (rms(x) * lin(-30.0) / rms(air))
    # -20, not the recipe's -22 (2026-12-09): a drone this smooth peaks under -12 dBFS at -22, below Test 60's floor
    return normalise(reverb(x, 2.5, rng, loop=True), rms_db=-20.0)


def cue_reveal_open(rng, L):
    x = np.zeros(frames(L))
    for name in ("D4", "A4"):
        add_at(x, bell(rng, note(name), 2.5, mallet=0.02), 0)
    return normalise(fade_out(reverb(x, 1.5, rng, loop=False), 0.1), peak_db=-3.0)


def cue_success(rng, L):
    x = np.zeros(frames(L))
    for at, name in ((0.0, "D5"), (0.18, "F#5"), (0.36, "A5")):
        add_at(x, bell(rng, note(name), 1.8), frames(at))
    return normalise(fade_out(x, 0.1), peak_db=-3.0)


def cue_failed(rng, L):
    x = np.zeros(frames(L))
    for at, name in ((0.0, "D5"), (0.35, "C5")):
        add_at(x, bell(rng, note(name), 1.8), frames(at))
    return normalise(fade_out(fft_filter(x, hi=2000.0, circular=False), 0.1), peak_db=-3.0)


def cue_wounded(rng, L):
    x = np.zeros(frames(L))
    for at, name in ((0.0, "A4"), (0.4, "F4")):
        f = note(name)
        for df, a in ((0.0, 1.0), (0.8, 0.5), (-0.8, 0.5)):
            add_at(x, a * bell(rng, f + df, 1.8), frames(at))
    return normalise(fade_out(fft_filter(x, hi=2000.0, circular=False), 0.1), peak_db=-3.0)


def cue_death_sting(rng, L):
    n = frames(L)
    t = times(n)
    gong_partials = ((1.0, 1.0), (2.0, 0.6), (2.76, 0.45), (4.07, 0.3), (5.4, 0.2))
    d2 = note("D2")
    x = np.zeros(n)
    for i, (ratio, amp) in enumerate(gong_partials):
        t60 = 6.0 + (1.0 - 6.0) * i / (len(gong_partials) - 1)   # 6 s for the lowest down to 1 s
        x += amp * np.sin(TWO_PI * d2 * ratio * t + rng.phase()) * np.exp(-6.91 * t / t60)
    x *= np.minimum(t / 0.010, 1.0)
    swell = np.where(t < 1.0, 0.5 - 0.5 * np.cos(np.pi * t), np.exp(-6.91 * (t - 1.0) / 5.0))
    x += lin(-10.0) * swell * np.sin(TWO_PI * note("D1") * t + rng.phase())
    return normalise(fade_out(fft_filter(x, hi=2000.0, circular=False), 0.3), peak_db=-3.0)


def cue_death_tone(rng, L):
    n = frames(L)
    t = times(n)
    d3, a2 = qf(note("D3"), L), qf(note("A2"), L)
    x = sum(a * np.sin(TWO_PI * d3 * k * t + rng.phase()) for k, a in ((1, 1.0), (3, 0.33), (5, 0.12), (7, 0.05)))
    x += lin(-12.0) * np.sin(TWO_PI * a2 * t + rng.phase())
    x *= 1.0 + 0.10 * np.sin(TWO_PI * qf(0.25, L) * t + rng.phase())
    return normalise(reverb(x, 2.0, rng, loop=True), peak_db=-3.0)


def cue_new_day(rng, L):
    x = np.zeros(frames(L))
    for at, name in ((0.0, "D5"), (0.15, "A5"), (0.30, "D6"), (0.45, "F#6")):
        add_at(x, bell(rng, note(name), 2.0, bright=1.6), frames(at))
    return normalise(fade_out(reverb(x, 1.8, rng, loop=False), 0.15), peak_db=-3.0)


# key, file name (placeholder_<name>.wav), kind, seconds, loop, seed, recipe, the recipe in words (the manifest's source)
TABLE = (
    ("amb_room_tone", "room_tone", "ambience", 8, True, 2401, room_tone, "room tone"),
    ("amb_fire", "fire", "ambience", 12, True, 2402, fire, "fire crackle"),
    ("amb_murmur", "murmur", "ambience", 16, True, 2403, murmur, "patron murmur"),
    ("amb_weather", "rain_wind", "ambience", 12, True, 2404, rain_wind, "rain and wind through the walls"),
    ("amb_pillar_hum", "pillar_hum", "ambience", 8, True, 2405, pillar_hum, "pillar hum"),
    ("music_morning", "music_morning", "music", 16, True, 2411, music_morning, "morning bed"),
    ("music_day", "music_day", "music", 16, True, 2412, music_day, "day bed"),
    ("music_evening", "music_evening", "music", 16, True, 2413, music_evening, "evening bed"),
    ("music_late_night", "music_late_night", "music", 16, True, 2414, music_late_night, "late night bed"),
    ("music_reveal", "music_reveal", "music", 16, True, 2415, music_reveal, "reveal bed"),
    ("music_menu", "music_menu", "music", 16, True, 2416, music_menu, "menu theme"),
    ("music_exterior", "music_exterior", "music", 16, True, 2417, music_exterior, "exterior theme"),
    ("cue_reveal_open", "cue_reveal_open", "cue", 3, False, 2421, cue_reveal_open, "reveal open cue"),
    ("cue_reveal_success", "cue_success", "cue", 3, False, 2422, cue_success, "reveal success cue"),
    ("cue_reveal_failed", "cue_failed", "cue", 3, False, 2423, cue_failed, "reveal failed cue"),
    ("cue_reveal_wounded", "cue_wounded", "cue", 3, False, 2424, cue_wounded, "reveal wounded cue"),
    ("cue_death_sting", "cue_death_sting", "cue", 6, False, 2425, cue_death_sting, "death sting"),
    ("cue_death_tone", "cue_death_tone", "cue", 8, True, 2426, cue_death_tone, "death tone (held)"),
    ("cue_new_day", "cue_new_day", "cue", 4, False, 2427, cue_new_day, "new day cue"),
)


# --- the file -----------------------------------------------------------------------------------------------------

def quantise(x):
    return np.clip(np.round(x * 32767.0), -32768, 32767).astype("<i2")


def seam_stats(q):
    w = frames(0.05)
    a, b = q[:w].astype(np.float64), q[-w:].astype(np.float64)
    ratio_db = 20.0 * np.log10(max(rms(a), 1e-9) / max(rms(b), 1e-9))
    step = abs(int(q[-1]) - int(q[0]))
    median = float(np.median(np.abs(np.diff(q.astype(np.int64)))))
    return ratio_db, step, median


def rotate_for_seam(x, max_s=1.0):
    """A loop is circular, so where it starts is free: the first offset (10 ms steps, at most max_s) whose first and
    last 50 ms are within 1.5 dB and whose wrap step is an ordinary step."""
    for off in range(0, frames(max_s), frames(0.01)):
        r = np.roll(x, -off)
        ratio_db, step, median = seam_stats(quantise(r))
        if abs(ratio_db) <= 1.5 and step <= max(200.0, 2.0 * median):
            return r
    raise RuntimeError("no seam within %.1f s" % max_s)


def wav_bytes(q, loop):
    data = q.astype("<i2").tobytes()
    body = struct.pack("<4sIHHIIHH", b"fmt ", 16, 1, 1, SR, SR * 2, 2, 16)
    body += struct.pack("<4sI", b"data", len(data)) + data
    if loop:   # one forward loop, 0 ... frames - 1
        body += struct.pack("<4sI9I", b"smpl", 60, 0, 0, int(round(1e9 / SR)), 60, 0, 0, 0, 1, 0)
        body += struct.pack("<6I", 0, 0, 0, len(q) - 1, 0, 0)
    return struct.pack("<4sI4s", b"RIFF", 4 + len(body), b"WAVE") + body


def build(row):
    key, name, kind, seconds, loop, seed, recipe, _words = row
    x = recipe(Rand(seed), float(seconds))
    if loop:
        x = rotate_for_seam(x)
    q = quantise(x)
    return q, wav_bytes(q, loop)


def file_for(row):
    return OUT_DIR / ("placeholder_%s.wav" % row[1])


def describe(row, q, blob):
    peak = 20.0 * np.log10(max(np.max(np.abs(q.astype(np.float64))), 1.0) / 32768.0)
    level = 20.0 * np.log10(max(rms(q.astype(np.float64)), 1e-9) / 32768.0)
    step = abs(int(q[-1]) - int(q[0])) if row[4] else 0
    return "%-26s %5.1f s %9d B  peak %6.2f dBFS  rms %6.2f dBFS  seam %5d  %s" % (
        file_for(row).name, len(q) / SR, len(blob), peak, level, step, hashlib.sha256(blob).hexdigest()[:16])


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="rebuild in memory and compare with the files on disk")
    args = parser.parse_args()
    total, bad = 0, 0
    if not args.check:
        OUT_DIR.mkdir(parents=True, exist_ok=True)
    for row in TABLE:
        q, blob = build(row)
        total += len(blob)
        path = file_for(row)
        if args.check:
            if not path.exists():
                print("MISSING %s" % path.name)
                bad += 1
                continue
            disk = path.read_bytes()
            if disk == blob:
                print("OK   " + describe(row, q, blob))
            else:
                theirs = np.frombuffer(disk[44:44 + 2 * len(q)], dtype="<i2") if len(disk) >= 44 + 2 * len(q) else None
                off_by = int(np.max(np.abs(theirs.astype(np.int64) - q.astype(np.int64)))) if theirs is not None else -1
                print("DIFF %s (largest sample difference %d LSB)" % (path.name, off_by))
                bad += 1
        else:
            with open(path, "wb") as fh:
                fh.write(blob)
            print(describe(row, q, blob))
    print("%d files, %.2f MB" % (len(TABLE), total / 1e6))
    if bad:
        sys.exit(1)


if __name__ == "__main__":
    main()
