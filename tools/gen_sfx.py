#!/usr/bin/env python3
"""Generates CANVAS.EXE's chiptune sound effects as 16-bit mono WAV files in ../audio.

Every sound is synthesised here from square/triangle waves and noise, so the game ships
no third-party audio. Run from anywhere:  python3 tools/gen_sfx.py
"""
import os
import wave

import numpy as np

RATE = 22050
OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
rng = np.random.default_rng(7)


def tone(f_start, f_end, dur, shape="square", duty=0.5, vol=0.3, vibrato=0.0):
    """A pitch sweep from f_start to f_end Hz."""
    n = int(RATE * dur)
    t = np.arange(n) / RATE
    freq = np.geomspace(f_start, f_end, n)
    if vibrato:
        freq = freq * (1 + 0.04 * np.sin(2 * np.pi * vibrato * t))
    phase = np.cumsum(freq) / RATE % 1.0
    if shape == "square":
        wave_ = np.where(phase < duty, 1.0, -1.0)
    else:
        wave_ = 4 * np.abs(phase - 0.5) - 1
    return wave_ * vol


def noise(dur, vol=0.3, hold=4):
    """White noise; `hold` repeats each sample to make it crunchier and lower."""
    n = int(RATE * dur)
    samples = rng.uniform(-1, 1, n // hold + 1).repeat(hold)[:n]
    return samples * vol


def envelope(sound, attack=0.004):
    """Quick fade-in, then an exponential fade-out to silence."""
    n = len(sound)
    a = max(1, int(RATE * attack))
    env = np.exp(-4 * np.linspace(0, 1, n))
    env[:a] *= np.linspace(0, 1, a)
    return sound * env


def silence(dur):
    return np.zeros(int(RATE * dur))


def join(*parts):
    return np.concatenate(parts)


def arpeggio(notes, step, shape="square", vol=0.25):
    return join(*[envelope(tone(f, f, step, shape, vol=vol)) for f in notes])


SOUNDS = {
    "jump": envelope(tone(260, 620, 0.13, duty=0.25, vol=0.3)),
    "land": envelope(noise(0.06, vol=0.25, hold=8)),
    "draw": envelope(tone(740, 740, 0.04, "triangle", vol=0.18)),
    "erase": envelope(tone(520, 260, 0.07, duty=0.25, vol=0.25)),
    "fill": envelope(tone(180, 900, 0.28, vol=0.2) + noise(0.28, vol=0.1, hold=4)),
    "undo": join(envelope(tone(1000, 420, 0.06, "triangle", vol=0.2)), envelope(tone(800, 320, 0.07, "triangle", vol=0.18))),
    "error": join(envelope(tone(196, 196, 0.08, vol=0.3)), silence(0.03), envelope(tone(147, 147, 0.12, vol=0.3))),
    "death": envelope(tone(440, 70, 0.45, vol=0.25) + noise(0.45, vol=0.2, hold=6)),
    "save": join(arpeggio([523, 659, 784], 0.07), envelope(tone(1047, 1047, 0.25, "triangle", vol=0.35))),
    "spring": envelope(tone(220, 880, 0.22, duty=0.25, vol=0.25, vibrato=18)),
    "swim": envelope(noise(0.1, vol=0.15, hold=3)),
    "pick": join(envelope(tone(1175, 1175, 0.04, vol=0.2)), envelope(tone(1568, 1568, 0.07, vol=0.2))),
    "click": envelope(tone(1100, 1100, 0.025, "triangle", vol=0.16)),
    "glitch": envelope(noise(0.09, vol=0.12, hold=12) + tone(60, 45, 0.09, vol=0.08), attack=0.001),
    "burn": envelope(noise(0.22, vol=0.25, hold=2) + tone(660, 110, 0.22, duty=0.125, vol=0.2)),
    "boss_dead": join(envelope(tone(880, 55, 0.6, duty=0.125, vol=0.25) + noise(0.6, vol=0.2, hold=10)),
                      arpeggio([523, 659, 784, 1047], 0.08)),
    "gold": join(arpeggio([1047, 1319, 1568], 0.05), envelope(tone(2093, 2093, 0.3, "triangle", vol=0.3))),
    "power": join(envelope(tone(330, 660, 0.08, duty=0.25, vol=0.2)), envelope(tone(990, 990, 0.12, "triangle", vol=0.25))),
    "door": envelope(tone(140, 90, 0.18, vol=0.25) + noise(0.18, vol=0.1, hold=16)),
    "crunch": envelope(noise(0.07, vol=0.3, hold=5) + tone(300, 150, 0.07, duty=0.25, vol=0.12)),
}


def write_wav(path, sound):
    pcm = (np.clip(sound, -1, 1) * 32767).astype("<i2")
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(pcm.tobytes())


if __name__ == "__main__":
    os.makedirs(OUT_DIR, exist_ok=True)
    for name, sound in SOUNDS.items():
        write_wav(os.path.join(OUT_DIR, f"{name}.wav"), sound)
        print(f"{name}.wav  {len(sound) / RATE:.2f}s")
