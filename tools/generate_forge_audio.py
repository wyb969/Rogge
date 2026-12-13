"""Render the nine forge cues. Requires numpy, scipy and ffmpeg with libvorbis.

The artwork and the work cue share contacts at 100, 600 and 1100 ms.
Timing is in seconds. The bell scale is D, F, G, A, C and open fifths.
"""
from pathlib import Path
from math import tau
import subprocess

import numpy as np
from scipy import signal

RATE = 32000
SOUNDS = Path(__file__).resolve().parents[1] / "assest/sounds"


def time(seconds):
    return np.arange(round(RATE * seconds)) / RATE


def note(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def attack(t, duration):
    return np.minimum(1, t / duration) ** 1.5


def slide(hz):
    return np.sin(np.cumsum(hz) * (tau / RATE))


def grit(t, lo, hi):
    # Unit RMS. Use local seeded generators so each cue can be rebuilt alone.
    sections = signal.butter(2, [lo, hi], btype="bandpass", fs=RATE, output="sos")
    data = signal.sosfilt(sections, rng.standard_normal(t.size))
    return data / np.std(data)


def thud(hz):
    t = time(.34)
    root = hz + 190 * np.exp(-t / .011) + 56 * np.exp(-t / .052)
    body = slide(root) + .38 * slide(root * 1.99)
    crack = grit(t, 710, 3700) * np.exp(-t / .009)
    return attack(t, .0008) * (body * np.exp(-t / .065) + .48 * crack)


def ring(key, tail, hard=False):
    # A lightly detuned second bank makes the struck metal shimmer.
    t = time(tail)
    hz = note(key)
    modes = (1., 2.17, 3.72, 5.23, 8.16, 11.8) if hard else (1., 2.001, 3.02, 4.11, 6.7)
    y = np.zeros_like(t)
    for i, ratio in enumerate(modes):
        if hz * ratio > RATE * .37:
            break
        phase = t * tau * hz * ratio
        gain = .78 ** i if hard else .53 ** i
        tone = np.sin(phase + i) + .24 * np.sin(phase * 1.004 - i)
        y += gain * tone * np.exp(-t * (5.8 + i * 2.7) / tail)
    return attack(t, .0015 if hard else .003) * y


def string(key, duration):
    t = time(duration)
    hz = note(key)
    bend = hz * (1 + .027*np.exp(-t/.012) + .002*np.sin(31*t))
    ph = np.cumsum(bend) * (tau / RATE)
    y = np.zeros_like(t)
    for i in range(1, 9):
        y += np.sin(ph * i * (1 + .00011*i*i) + .45*i) * np.sin(i*.71) * np.exp(-t * (4.5 + i*1.85) / duration) / i**.54
    return attack(t, .002) * y


def rush(length, lo, hi):
    t = time(length)
    wind = grit(t, lo, hi)
    return wind * np.sin(np.pi * t / length) ** 1.8


def render(name, duration, seed, rms):
    global rng
    rng = np.random.default_rng(seed)
    track = np.zeros(round(RATE * duration))

    def add(start, wave, amp):
        start = round(start * RATE)
        n = min(len(wave), len(track) - start)
        if n > 0:
            track[start:start+n] += amp * wave[:n]

    def tick(start, key, strength):
        add(start, thud(109), .53 * strength)
        add(start + .004, ring(key, .21), .30 * strength)
        add(start, rush(.023, 1650, 5800), .14 * strength)

    if name in ('lift', 'seat', 'tap'):
        if name != 'seat':
            add(.0, rush(.085, 690, 2800), .23)
            add(.013, rush(.063, 3200, 7600), .09)
            t = time(.095)
            add(0, slide(244 + 2900*t) * np.sin(np.pi*t/.095)**2, .25)
        if name != 'lift':
            at = .077 if name == 'tap' else 0
            tick(at, 62, 1)
            add(at+.026, ring(69, .14), .18)
        else:
            add(.013, ring(69, .116), .16)

    elif name == 'work':
        # Start with the bellows. Add weight to each successive blow without
        # ratcheting up its high-frequency level. The third ends with a quench.
        add(.0, rush(1.48, 64, 340), .093)
        for i, key in enumerate((50, 57, 62)):
            at = .10 + i * .50
            add(at-.095, rush(.115, 170, 1010), .23)
            add(at-.055, rush(.064, 940, 3200), .115)
            add(at, thud(87 - 9*i), .92 + .16*i)
            add(at+.003, ring(key, .58, hard=True), .43)
            add(at+.007, ring(69, .52), .20)
            add(at+.013, rush(.025, 1950, 7100), .18)
            for j in range(7):
                add(at+rng.uniform(.023,.16), ring(int(rng.integers(84, 100)), .057), .045)
            add(at+.02, rush(.28, 1800, 6400), .041)
        add(1.144, rush(.312, 690, 3300), .13)
        t = time(.31)
        add(1.165, slide(108 + 472*t*t) * np.sin(np.pi*t/.31)**1.7, .38)

    elif name in ('upgrade', 'pink', 'orange'):
        # A struck chord opens into a short call, answer, and held resolution.
        keys = {
            'upgrade': [(0, 62), (.125, 69), (.25, 74), (.5, 77), (.75, 81), (1.125, 74)],
            'pink': [(0, 62), (.125, 65), (.25, 69), (.375, 74), (.625, 77), (.75, 81),
                     (1., 84), (1.125, 81), (1.375, 86)],
            'orange': [(0, 50), (.125, 57), (.25, 62), (.375, 65), (.50, 69), (.75, 74),
                       (.875, 77), (1.125, 81), (1.375, 79), (1.50, 77), (1.625, 81), (1.875, 86)]
        }[name]
        last = keys[-1][0]
        add(0, thud(74), .78)
        add(0, ring(50, 1.45, hard=True), .29)
        add(.014, rush(.45, 1700, 7700), .065)
        for at, key in keys:
            add(at, string(key, .76), .53)
            add(at+.012, ring(key, .75), .18 if key < 81 else .095)
            add(at+.152, string(key, .51), .09)
        # Short glass overtones for pink, larger drum / gong responses for orange.
        if name == 'pink':
            for i, key in enumerate((86, 89, 93, 96, 93, 89, 86)):
                add(.295+i*.182, ring(key, .44), .069)
        if name == 'orange':
            for at, key in [(.36, 45), (.70, 50), (1.32, 45), (1.58, 45)]:
                add(at, thud(note(key)/1.5), .62)
                add(at+.006, string(key+12, .80), .40)
            add(last-.325, rush(.4, 160, 640), .19)
            add(last, ring(45, 1.5, hard=True), .34)
        add(last, thud(73), .58)
        add(last, rush(.48, 1150, 6400), .053)
        for i, key in enumerate((50, 57, 62, 69, 74)):
            add(last+i*.015, ring(key, duration-last), .27-.025*i)
        add(last+.236, ring(81, .79), .125)

    elif name == 'hold':
        # A hollow double stop on the same fifth, with no victory cadence.
        tick(0, 57, 1)
        add(.012, string(62, .43), .4)
        add(.16, thud(89), .32)
        add(.162, ring(57, .48, hard=True), .16)
        add(.179, ring(62, .5), .14)
    elif name == 'downgrade':
        add(0, thud(72), .8)
        add(0, ring(57, .56, hard=True), .34)
        for i, key in enumerate((69, 65, 62, 57, 50)):
            add(.084*i, string(key, .64), .57)
        add(.26, rush(.68, 230, 1750), .12)
        for i in range(8):
            add(.087*i + .05, ring(int(rng.integers(56,72)), .152, hard=True), .06)
        add(.34, thud(60), .52)

    # A small, diffuse reflection with no runtime reverb or extra voices.
    dry = track.copy()
    for delay, gain in ((.013, .11), (.027, .083), (.044, .067), (.075, .039)):
        add(delay, dry, gain)
    track = signal.sosfilt(signal.butter(2, 46, 'high', fs=RATE, output='sos'), track)
    track *= np.minimum(1., (duration - time(duration)) / min(duration*.16,.095)) ** 1.7
    # Control peaks before Vorbis encoding. Avoid hard clipping sharp transients.
    track = .77 * np.tanh(track * (10 ** (rms/20) / .77) / np.std(track))
    cmd = ['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(RATE), '-ac', '1',
           '-i', '-', '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact',
           '-c:a', 'libvorbis', '-q:a', '6', str(SOUNDS / f'forge_{name}.ogg')]
    subprocess.run(cmd, input=track.astype('<f4').tobytes(), check=True)


if __name__ == '__main__':
    for index, cue in enumerate([
        ('lift', .120, -19), ('seat', .160, -17), ('tap', .237, -17),
        ('work', 1.48, -16.8), ('hold', .66, -17), ('downgrade', 1., -17),
        ('upgrade', 2.04, -16.1), ('pink', 2.52, -16.3), ('orange', 3.30, -15.9),
    ]):
        render(cue[0], cue[1], 8200 + index, cue[2])
