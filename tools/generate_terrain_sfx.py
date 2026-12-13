"""Original mono impact cues for the three terrain hazards. Run with NumPy and SciPy."""
from math import tau
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io.wavfile import write


OUT = Path(__file__).resolve().parents[1] / "assest/sounds"
RATE = 24000


class Cue:
    def __init__(self, seconds, seed):
        self.t = np.arange(round(seconds * RATE)) / RATE
        self.wave = np.zeros_like(self.t)
        self.rng = np.random.default_rng(seed)

    def envelope(self, at, decay, attack=.0008):
        t = np.maximum(self.t - at, 0)
        return np.minimum(t / attack, 1) * np.exp(-t / decay)

    def air(self, lo, hi):
        band = signal.butter(2, [lo, hi], "bandpass", fs=RATE, output="sos")
        y = signal.sosfilt(band, self.rng.standard_normal(len(self.t)))
        return y / np.std(y)

    def snap(self, at, lo, hi, gain, decay, attack=.0008):
        self.wave += gain * self.air(lo, hi) * self.envelope(at, decay, attack)

    def strike(self, at, start, end, glide, gain, decay, attack=.0008):
        t = np.maximum(self.t - at, 0)
        phase = tau * (end * t + (start - end) * glide * (1 - np.exp(-t / glide)))
        # A little asymmetric body in the octave carries the transient on mobile.
        self.wave += gain * (np.sin(phase) + .28*np.sin(2*phase)) * self.envelope(at, decay, attack)

    def save(self, name, drive):
        y = np.tanh(self.wave * drive)
        band = signal.butter(2, [45, 9200], "bandpass", fs=RATE, output="sos")
        y = signal.sosfilt(band, y)
        y *= np.minimum(1, self.t/.00065) * np.minimum(1, self.t[::-1]/.014)
        y *= 10**(-6/20) / np.max(np.abs(y))
        rms = 20*np.log10(np.std(y))
        print(f"{name:18} {len(y)/RATE:.3f}s  peak -6dB  RMS {rms:.1f}dB")
        write(OUT / ("terrain_" + name + ".wav"), RATE, np.rint(y*32767).astype("<i2"))


def electric(player):
    cue = Cue(.238 if player else .19, 761 + player)
    t = cue.t
    # A wet switch snap, then a ragged, stepped spark train. The body falls
    # with each arc so one batched zap reads separately from rapid attacks.
    cue.snap(0, 1800, 7800, .58, .009)
    cue.strike(.001, 480, 142, .011, .67, .036)
    phase = tau*np.cumsum(104 + 236*np.exp(-t/.052) + 13*np.sin(tau*49*t)) / RATE
    buzz = np.tanh(2.3*np.sin(phase + .46*np.sin(3.7*phase)))
    gate = np.maximum(.08, .52 + .48*np.sin(tau*(86*t - 138*t*t)))
    cue.wave += .49 * (buzz + .28*cue.air(1150, 4900)) * gate * cue.envelope(.002,.092)
    for i, at in enumerate([.003, .023, .041, .048, .08, .102, .132]):
        cue.snap(at, 1800, 7600, .33-.028*i, .004)
        cue.strike(at, 1940-135*i, 750-72*i, .003, .38-.031*i, .008)
    if player:
        # A second, low tearing bend marks contact with the player.
        cue.strike(.082, 600, 83, .024, .64, .051)
        cue.snap(.092, 380, 3400, .33, .026)
        cue.strike(.125, 1380, 205, .018, .26, .03)
    cue.save("electric_player" if player else "electric", 1.35)


def mine_fuse():
    # Two mechanical clicks inside the 160 ms visual fuse, with room before impact.
    cue = Cue(.127, 630)
    for at, hz in [(0, 882), (.056, 1320)]:
        cue.strike(at, hz*1.12, hz, .002, .32, .015)
        cue.snap(at, 2000, 5300, .33, .005)
        cue.strike(at, 662, 313, .004, .29, .008)
    cue.strike(.025, 440, 1174, .024, .13, .044, .018)
    cue.save("mine_fuse", 1.65)


def mine(kind):
    empty, player = kind == "_empty", kind == "_player"
    cue = Cue(.235 if empty else .38 if player else .333, 931 + player + 2*empty)
    # Pressure wave with progressively darker air behind the initial crack.
    cue.snap(0, 720, 6450, .62, .013)
    cue.snap(.005, 190, 1440, .42, .052, .004)
    cue.snap(.01, 60, 335, .47, .079, .012)
    cue.strike(.002, 235, 60, .023, .74, .079, .0015)
    if not empty:
        cue.strike(.008, 396, 111, .016, .57, .039)
        cue.strike(.034, 135, 53, .021, .51, .101, .005)
        # Fragments lose energy and spread out as the cloud dissipates.
        for i, at in enumerate([.04, .059, .078, .101, .129, .166, .205, .252]):
            hz = cue.rng.uniform(540, 1780)
            cue.snap(at, hz, 4620, .21/(1+.28*i), .009)
            cue.strike(at, hz*1.17, hz, .004, .11/(1+.28*i), .014)
    if player:
        cue.snap(.054, 190, 2600, .36, .058)
        cue.strike(.047, 382, 81, .031, .69, .07)
        cue.strike(.116, 630, 310, .047, .16, .066)
    cue.save("mine" + kind, 1.2)


def spikes(player):
    cue = Cue(.222 if player else .18, 228 + player)
    # Narrow ascending scrape, a short knock, and D–A glass fragments.
    cue.strike(.001, 610, 2020, .01, .32, .02)
    cue.snap(0, 1300, 7700, .45, .014)
    cue.strike(.007, 420, 182, .008, .79, .026)
    cue.snap(.01, 255, 1430, .48, .02)
    for i, (at, hz) in enumerate([(.011, 587), (.026, 1760), (.044, 1174), (.074, 2360), (.108, 880)]):
        amp = .8**i
        cue.strike(at, hz*1.051, hz, .001, amp*.33, .031)
        cue.strike(at, hz*2.65, hz*2.52, .002, amp*.16, .016)
        cue.snap(at, 2010, 6900, amp*.19, .006)
    if player:
        cue.strike(.069, 1400, 246, .014, .45, .027)
        cue.strike(.077, 270, 130, .008, .39, .031)
        cue.snap(.071, 540, 4350, .28, .022)
        cue.strike(.115, 1120, 698, .008, .2, .032)
    cue.save("spikes_player" if player else "spikes", 1.48)


if __name__ == "__main__":
    for human in (False, True):
        electric(human)
        spikes(human)
    mine_fuse()
    for variant in ("_empty", "", "_player"):
        mine(variant)
