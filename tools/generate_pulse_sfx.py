"""Render the original combat cues as small, mono 24 kHz PCM files. No runtime DSP."""
from math import exp, sin, sqrt, tanh, tau
from pathlib import Path
from random import Random
import struct
import wave

OUT = Path(__file__).resolve().parents[1] / "assest/sounds/pulse"
RATE = 24000


class Cue:
    def __init__(self):
        self.samples = []
        self.rng = Random(12459)

    def layer(self, start, length, amp, hz, *, bend=0, slide=.02, attack=.002,
              decay=.04, harmonics=(1,), noise=0):
        """Exponentially bending additive voice or band-limited noise."""
        first, size = round(start * RATE), round(length * RATE)
        self.samples.extend([0.] * max(0, first + size - len(self.samples)))
        phase = low = high = 0.
        for i in range(size):
            t = i / RATE
            f = hz + bend * exp(-t / slide)
            if noise:
                low += (1 - exp(-tau * f / RATE)) * (self.rng.uniform(-1, 1) - low)
                high += (1 - exp(-tau * noise / RATE)) * (low - high)
                value = low - high
            else:
                phase += tau * f / RATE
                value = sum(v * sin(n * phase) for n, v in enumerate(harmonics, 1))
            fade = min(1., t / attack, (size - i - 1) / (RATE * .008))
            self.samples[first + i] += amp * value * exp(-t / decay) * fade

    def bell(self, start, hz, amp, length):
        self.layer(start, length, amp, hz, decay=length * .32, harmonics=(1, .15, .07))
        self.layer(start, length * .62, amp * .45, hz * 2.017, decay=length * .14)
        self.layer(start, length * .45, amp * .23, hz * 3.45, decay=length * .1)

    def save(self, name, peak_db):
        # Saturate the initial click slightly, remove DC and taper both ends.
        shaped = [tanh(v * 1.15) for v in self.samples]
        dc = sum(shaped) / len(shaped)
        samples = [(v - dc) * min(1, i / 12, (len(shaped) - 1 - i) / 12)
                   for i, v in enumerate(shaped)]
        gain = 10 ** (peak_db / 20) / max(map(abs, samples))
        pcm = [round(v * 32767 * gain) for v in samples]
        rms = sqrt(sum(v * v for v in pcm) / len(pcm)) / 32767
        OUT.mkdir(exist_ok=True)
        with wave.open(str(OUT / f"{name}.wav"), "wb") as wav:
            wav.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
            wav.writeframes(struct.pack(f"<{len(pcm)}h", *pcm))
        print(f"{name:16} {len(pcm) / RATE:.3f}s   peak {peak_db:3}dB   rms {rms:.3f}")


def render():
    # Two coin articulations share a root so even the highest combo keeps its pitch.
    for soft in [False, True]:
        coin = Cue()
        coin.bell(0, 784, .7, .064)
        if not soft:
            coin.layer(.014, .046, .34, 1174.66, decay=.018)
            coin.layer(0, .011, .32, 5400, noise=1400, decay=.003)
        coin.save("coin_soft" if soft else "coin", -5)

    rise = Cue()
    for i, note in enumerate([392, 493.88, 587.33, 880, 784]):
        rise.bell(.058 * i, note, .48, .15 if i != 4 else .28)
        rise.layer(.058 * i, .13, .24, note / 2, harmonics=(1, 0, .2), decay=.049)
    rise.save("level", -7)

    # Combo signatures occupy different registers and never loop.
    prism = Cue()
    prism.bell(0, 659.25, .56, .15)
    prism.bell(.034, 987.77, .4, .18)
    prism.layer(0, .085, .32, 1318.51, bend=-650, slide=.014)
    prism.save("prism", -8)

    storm = Cue()
    storm.layer(0, .32, .7, 64, bend=155, slide=.03, decay=.105, harmonics=(1,.39,.2))
    for delay in (0, .018, .07):
        storm.layer(delay, .14, 1.2, 480, bend=6200, slide=.018, decay=.042, noise=180)
    storm.save("storm", -7)

    miasma = Cue()
    miasma.layer(0, .24, .78, 740, bend=1510, slide=.041, decay=.083, noise=340)
    for i, hz in enumerate((311, 466, 622)):
        miasma.layer(.042*i, .09, .5, hz, bend=-hz*.72, slide=.024, decay=.026)
    miasma.save("miasma", -8)

    hurt = Cue()
    hurt.layer(0, .15, 1, 92, bend=300, slide=.018, harmonics=(1, .33, .23))
    hurt.layer(.055, .14, .58, 69, bend=170, slide=.022, harmonics=(1, .6, .28, .17))
    hurt.layer(0, .138, 1.5, 900, noise=250, bend=4300, decay=.027)
    hurt.save("hurt", -6)

    hit = Cue()
    hit.layer(0, .052, .7, 235, bend=560, slide=.004, decay=.013, attack=.0008)
    hit.layer(.003, .036, 1, 3800, noise=700, decay=.009, attack=.0008)
    hit.layer(.008, .032, .33, 940, decay=.008)
    hit.save("impact", -5)

    pop = Cue()
    pop.layer(0, .112, .88, 95, bend=245, slide=.02, harmonics=(1, .3, .07))
    pop.layer(0, .064, 1.8, 1650, noise=360, decay=.014, bend=2600)
    pop.layer(.018, .052, .39, 445, bend=370, decay=.015)
    pop.save("pop", -6)

    dash = Cue()
    dash.layer(0, .16, 1.4, 3800, bend=-3200, slide=.047, attack=.04, noise=500, decay=.046)
    dash.layer(.037, .096, .38, 126, bend=224, slide=.025, decay=.022)
    dash.layer(.018, .13, .2, 1320, bend=-1120, slide=.077, attack=.043, decay=.032)
    dash.save("dash", -7)

    drone = Cue()
    drone.layer(0, .077, .65, 415, bend=1120, slide=.019, decay=.022, harmonics=(1, .15, .1))
    drone.layer(.016, .067, .37, 370, bend=540, slide=.016, decay=.018)
    drone.save("drone", -7)

    # Pre-render the three calls aligned with the red flashes. No delayed callbacks.
    warning, alarm = Cue(), Cue()
    warning.layer(0, .7, 1, 73.42, bend=160, slide=.032, decay=.20, harmonics=(1, .5, .25, .17))
    warning.layer(0, .5, 1.7, 490, noise=100, bend=4400, slide=.038, decay=.128)
    warning.layer(.09, .65, .35, 110, decay=.21, harmonics=(1, 0, .33, 0, .2))
    for i, note in enumerate([293.66, 349.23, 415.30]):
        for detune in [.994, 1.006]:
            alarm.layer(.1 + i * .23, .205 + i * .065, .33, note * detune,
                        bend=-48, slide=.016, attack=.01, decay=.084 + .019 * i,
                        harmonics=(1, .32, .39, .04, .11))
    warning.save("warning", -8)
    alarm.save("alarm", -10)


if __name__ == "__main__":
    render()
