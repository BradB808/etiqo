#!/usr/bin/env python3
"""score: the launch film's soundtrack.

No samples and no stock library. Every sound is built from oscillators and shaped noise, so the
track is unambiguously ours to run under a paid App Store ad with no licence to clear.

This is a commercial bed, not a trailer cue. There is deliberately NO transition sound design on
the cuts - no noise sweeps, no whooshes, and nothing struck. That vocabulary reads as a movie
trailer and fights a warm brand film. Sync is carried entirely by the arrangement: the chord
changes and melody phrases land on the cuts, and the kit drops out and returns to mark the turn,
which is what a well-scored ad actually does.

The film cuts on a 13-point frame map at 30fps (B in Tools/launch2/main.swift). In seconds, the
run 5.6 / 7.2 / 8.8 / 10.4 / 12.0 is five cuts exactly 1.6s apart - one bar of 4/4 at 150 BPM. So
the music runs at 150 with its bar line offset to 0.8s and those five land on downbeats.

Key is C major (I-V-vi-IV), arranged so the film arrives home on C at its four biggest moments:
the first title (5.6), the turn (12.0), the confetti peak (18.4) and the sign-off (23.2).

Usage: score.py OUT.wav
"""
import sys
import wave
import numpy as np

SR = 44100
DUR = 24.0                      # must equal the film exactly
N = int(SR * DUR)
BEAT = 0.4                      # 150 BPM
BAR = BEAT * 4
BAR0 = 0.8                      # offset that puts the five big cuts on downbeats

rng = np.random.default_rng(11)  # fixed, so the track re-renders identically

Lb = np.zeros(N)
Rb = np.zeros(N)


def place(sig, at, gain=1.0, pan=0.0):
    """Mix sig into the stereo bed at `at` seconds. pan -1 left .. +1 right, equal power."""
    i = int(at * SR)
    if i >= N:
        return
    if i < 0:
        sig, i = sig[-i:], 0
    n = min(len(sig), N - i)
    if n <= 0:
        return
    a = (pan + 1) * np.pi / 4
    Lb[i:i + n] += sig[:n] * gain * np.cos(a)
    Rb[i:i + n] += sig[:n] * gain * np.sin(a)


def k_(n):
    return np.arange(n) / SR


def hp(x, w):
    """Crude high pass: subtract a moving average. Enough for shaping percussion noise."""
    return x - np.convolve(x, np.ones(w) / w, mode="same")


# ---------------------------------------------------------------- voices

def marimba(freq, dur=0.55, decay=0.16):
    """The hook. A wooden bar is a strong fundamental plus a loud 4th partial that dies fast."""
    n = int(SR * dur)
    k = k_(n)
    o = np.sin(2 * np.pi * freq * k) * np.exp(-k / decay)
    o += 0.30 * np.sin(2 * np.pi * freq * 4 * k) * np.exp(-k / (decay * 0.30))
    o += 0.08 * np.sin(2 * np.pi * freq * 9.2 * k) * np.exp(-k / (decay * 0.14))
    return o * np.minimum(1, k / 0.002)


def lead(freq, dur):
    """Warm sustained melody voice - sings rather than plucks."""
    n = int(SR * dur)
    k = k_(n)
    o = (np.sin(2 * np.pi * freq * k)
         + 0.26 * np.sin(2 * np.pi * freq * 2 * k + 0.3)
         + 0.09 * np.sin(2 * np.pi * freq * 3 * k + 1.1))
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * k) * np.minimum(1, k / 0.25)
    o *= vib
    return o * np.minimum(1, k / 0.022) * np.minimum(1, (dur - k) / 0.14) \
        * np.exp(-k / (dur * 1.5))


def bass(freq, dur=0.44):
    n = int(SR * dur)
    k = k_(n)
    o = (np.sin(2 * np.pi * freq * k) + 0.30 * np.sin(2 * np.pi * freq * 2 * k)
         + 0.07 * np.sin(2 * np.pi * freq * 3 * k))
    return o * np.minimum(1, k / 0.010) * np.exp(-k / (dur * 0.85))


def pad(freqs, dur, attack=0.35, tail=0.6):
    n = int(SR * dur)
    k = k_(n)
    o = np.zeros(n)
    for f in freqs:
        for det, ph in ((1.0, 0.0), (1.003, 1.7)):
            o += np.sin(2 * np.pi * f * det * k + ph) / 2
    env = np.minimum(1, k / attack) * (tail + (1 - tail) * np.exp(-k / (dur * 0.9)))
    return o / len(freqs) * env * np.minimum(1, (dur - k) / 0.30)


def kick(dur=0.36):
    """Rounded, almost no click. An ad bed should not have a club kick in it."""
    n = int(SR * dur)
    k = k_(n)
    f = 52 + 92 * np.exp(-k / 0.030)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-k / 0.10)


def clap(dur=0.38):
    """Three bursts a few ms apart, which is what makes a clap sound like hands."""
    n = int(SR * dur)
    out = np.zeros(n)
    for off, g in ((0.0, 0.65), (0.011, 0.85), (0.025, 1.0)):
        i = int(off * SR)
        m = n - i
        out[i:] += hp(rng.standard_normal(m), 7) * np.exp(-k_(m) / 0.036) * g
    return out


def shaker(dur=0.10):
    n = int(SR * dur)
    k = k_(n)
    return hp(rng.standard_normal(n), 3) * np.minimum(1, k / 0.007) * np.exp(-k / 0.026)


# ---------------------------------------------------------------- arrangement

# One chord per bar, 15 bars from BAR0. I-V-vi-IV, rotated so the film's four biggest moments
# (5.6 first title, 12.0 the turn, 18.4 the peak, 23.2 the sign-off) all arrive on C.
ROOT = {"C": 65.41, "G": 98.00, "Am": 110.00, "F": 87.31}
TONES = {"C": [261.63, 329.63, 392.00], "G": [196.00, 246.94, 293.66],
         "Am": [220.00, 261.63, 329.63], "F": [174.61, 220.00, 261.63]}
ARP = {"C": [261.63, 329.63, 392.00, 523.25], "G": [196.00, 246.94, 293.66, 392.00],
       "Am": [220.00, 261.63, 329.63, 440.00], "F": [174.61, 220.00, 261.63, 349.23]}
CHORD = ["Am", "F", "G", "C", "G", "Am", "F", "C", "G", "Am", "F", "C", "F", "G", "C"]
NBARS = len(CHORD)


def chord_at(t):
    return CHORD[max(0, min(NBARS - 1, int((t - BAR0) // BAR)))]


# --- pad: the harmonic floor, under everything
for b in range(NBARS):
    t0 = BAR0 + b * BAR
    if t0 >= DUR:
        break
    g = 0.15 if t0 < 5.6 else 0.20
    if 12.0 <= t0 < 13.6:
        g = 0.26                                      # the breath: pad carries it
    if t0 >= 19.2:
        g = 0.28
    place(pad(TONES[CHORD[b]], min(BAR + 0.4, DUR - t0)), t0, g)

# --- marimba hook: runs almost the whole film, and is the first thing you hear
t = 0.0
i = 0
while t < 23.2:
    ch = chord_at(max(t, BAR0))
    fig = ARP[ch]
    n = fig[[0, 2, 1, 3, 2, 1, 2, 0][i % 8] % len(fig)]
    if t >= 13.6:
        n *= 2                                        # lifts an octave for the back half
    g = 0.20 if t < 2.6 else (0.15 if t < 12.0 else 0.13)
    if 12.0 <= t < 13.6:
        g = 0.24                                      # exposed during the breath
    place(marimba(n, 0.5), t, g, [-0.28, 0.10, 0.30, -0.12][i % 4])
    t += BEAT / 2
    i += 1

# --- bass: from the flag wall, resting through the breath
t = 2.6
while t < 21.6:
    if 12.0 <= t < 13.6:
        t += BEAT
        continue
    off = (t - BAR0) % BAR
    place(bass(ROOT[chord_at(t)] * (2 if abs(off - BEAT * 3) < 1e-6 else 1)),
          t, 0.34 if off == 0 else 0.24)
    t += BEAT

# --- kit: kick on 1 and 3, claps on the backbeat, shaker on eighths. No hats, no snare.
t = 2.6
while t < 21.7:
    off = round((t - BAR0) % BAR, 6)
    if not 12.0 <= t < 13.6:
        if off in (0.0, BEAT * 2):
            place(kick(), t, 0.50 if off == 0 else 0.38)
        if t >= 5.6 and off in (BEAT, BEAT * 3) and t < 20.0:
            place(clap(), t, 0.26, 0.05)
        if t >= 2.6:
            e = int(round((t - BAR0) / (BEAT / 2)))
            place(shaker(), t, 0.10 if e % 2 else 0.14, 0.25 if e % 2 else -0.20)
    t += BEAT / 2

# --- melody. One eight-bar phrase, stated quietly, then restated full and finally resolved.
# C major pentatonic, so it stays consonant over all four chords without needing to be rewritten.
C5, D5, E5, G5, A5, C6 = 523.25, 587.33, 659.25, 783.99, 880.00, 1046.50
PHRASE = [(0.0, E5, 0.8), (1.0, G5, 0.5), (1.5, A5, 0.5), (2.0, G5, 1.0),
          (3.0, E5, 0.5), (3.5, D5, 0.5), (4.0, C5, 1.4), (5.5, E5, 0.5),
          (6.0, G5, 1.8)]


def phrase(bar_start, gain, oct_=1.0, pan=0.0):
    t0 = BAR0 + bar_start * BAR
    for bo, f, d in PHRASE:
        at = t0 + bo * BEAT
        if at >= DUR - 0.1:
            break
        place(lead(f * oct_, d * BEAT + 0.12), at, gain, pan)


phrase(3, 0.17)                       # 5.6  first statement, under the opening title
phrase(5, 0.15, pan=-0.06)            # 8.8  answers it across the rule cards
place(lead(C5, 1.3), 12.05, 0.20)     # 12.0 the breath: one held note, nothing else
phrase(8, 0.22)                       # 13.6 full statement as the phone arrives
phrase(10, 0.24, pan=0.05)            # 16.8 into the peak
phrase(10, 0.10, oct_=2.0)            # doubled an octave up, peak only
for at, f, d in ((19.8, G5, 1.4), (21.6, E5, 1.4), (23.2, C5, 0.8)):
    place(lead(f, d), at, 0.22)       # sign-off resolves G - E - C

# No struck accent on the cuts at all. The chord changes already land on them, and the kit
# dropping out at 12.0 and returning at 13.6 marks the turn better than anything struck would.

# --- final chord rings out under the badge
place(pad([261.63, 329.63, 392.00, 523.25, 659.25], DUR - 23.2, attack=0.05, tail=0.8),
      23.2, 0.30)

# ---------------------------------------------------------------- master

def widen(l, r, ms=9, g=0.24):
    d = int(SR * ms / 1000)
    l2, r2 = l.copy(), r.copy()
    l2[d:] += r[:-d] * g
    r2[d:] += l[:-d] * g
    return l2, r2


L, R = widen(Lb, Rb)

for dl, g in ((0.075, 0.13), (0.117, 0.08)):
    d = int(SR * dl)
    tail = np.zeros(N)
    tail[d:] = (L[:-d] + R[:-d]) * 0.5 * g
    tail = np.convolve(tail, np.ones(28) / 28, mode="same")
    L += tail * 0.9
    R += tail * 1.1

peak = max(np.abs(L).max(), np.abs(R).max())
L, R = np.tanh(L / peak * 1.35), np.tanh(R / peak * 1.35)
peak = max(np.abs(L).max(), np.abs(R).max())
L, R = L / peak * 0.92, R / peak * 0.92

fi, fo = int(SR * 0.012), int(SR * 0.55)
for buf in (L, R):
    buf[:fi] *= np.linspace(0, 1, fi)
    buf[-fo:] *= np.linspace(1, 0, fo) ** 1.4

inter = np.empty(N * 2)
inter[0::2], inter[1::2] = L, R
pcm = (np.clip(inter, -1, 1) * 32767).astype("<i2")

out = sys.argv[1]
with wave.open(out, "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes(pcm.tobytes())
print(f"wrote {out}  {DUR}s  150bpm  C major  no transition FX")
