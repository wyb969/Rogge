"""Render short melee cues with the same 24 kHz mixer as the pickup sounds.

Run with python tools/generate_melee_audio.py, then import the WAV files in Godot.
"""
from math import cos, exp, sin, tau
from pathlib import Path

import generate_pulse_sfx as pulse


class Sound(pulse.Cue):
    def sweep(self, start, length, strength, lo, hi, attack, *, q=1.0, tail=2.0):
        """Filtered air passing the listener, with a fast rise and soft release."""
        first = round(start * pulse.RATE)
        count = round(length * pulse.RATE)
        self.samples.extend([0.0] * max(0, first + count - len(self.samples)))
        x1 = x2 = y1 = y2 = 0.0
        for i in range(count):
            u = i / (count - 1)
            phase = tau * lo * (hi / lo) ** u / pulse.RATE
            # Bandpass biquad. The center frequency follows the arc of the swing.
            a = sin(phase) / (2 * q)
            x = self.rng.uniform(-1.0, 1.0)
            y = (a * (x - x2) + 2 * cos(phase) * y1 - (1 - a) * y2) / (1 + a)
            x2, x1 = x1, x
            y2, y1 = y1, y
            fade = (u / attack) ** 1.5 if u < attack else ((1 - u) / (1 - attack)) ** tail
            self.samples[first + i] += strength * fade * y

    def glide(self, start, length, strength, lo, hi, attack):
        """A clean pitch glissando with an octave overtone for small speakers."""
        first = round(start * pulse.RATE)
        count = round(length * pulse.RATE)
        self.samples.extend([0.0] * max(0, first + count - len(self.samples)))
        phase = 0.0
        for i in range(count):
            u = i / (count - 1)
            phase += tau * lo * (hi / lo) ** u / pulse.RATE
            amp = min(1, u / attack) * (1 - exp((u - 1) * 20))
            self.samples[first + i] += strength * amp * (sin(phase) + 0.19 * sin(phase * 2))


def render():
    # Light slash and finisher share their metallic undertone.
    slash = Sound()
    slash.sweep(0, .102, 1.4, 3200, 510, .16)
    slash.sweep(.007, .078, 1.3, 1080, 240, .23, q=1.5)
    slash.layer(.012, .079, .36, 147, bend=340, slide=.009, decay=.021, harmonics=(1, .24))
    slash.layer(.016, .122, .225, 1174.66, bend=92, slide=.01, decay=.036)
    slash.save("twin_fangs", -7)

    spin = Sound()
    spin.sweep(0, .137, 1.5, 760, 5200, .32)
    spin.sweep(.043, .169, 1.7, 3550, 245, .18)
    spin.sweep(.124, .137, .89, 2900, 270, .17, tail=3)
    spin.layer(.045, .18, .62, 98, bend=235, slide=.028,
               attack=.007, decay=.053, harmonics=(1, .33, .2))
    for t, note in ((.052, 587.33), (.082, 880), (.119, 1174.66)):
        spin.bell(t, note, .14, .151)
    spin.save("crescent", -7)

    # The rising cue leaves a brief gap before the separate impact at 280 ms.
    lift = Sound()
    lift.sweep(0, .27, 1.46, 110, 2400, .84, q=1.25)
    lift.glide(.01, .25, .14, 96, 280, .91)
    lift.glide(.064, .201, .095, 197, 570, .95)
    lift.layer(.019, .068, .39, 260, bend=320, slide=.007, decay=.017)
    lift.layer(.208, .072, .17, 880, bend=-370, slide=.018, decay=.02)
    lift.save("windup", -8)

    slam = Sound()
    slam.layer(0, .276, .92, 66, bend=188, slide=.026,
               attack=.001, decay=.073, harmonics=(1, .45, .26))
    slam.layer(.005, .118, .57, 142, bend=417, slide=.007,
               decay=.03, harmonics=(1, .18, .12))
    slam.sweep(0, .084, 1.85, 4400, 560, .04)
    slam.sweep(.006, .222, 2.6, 730, 120, .08, q=.75)
    # Short, staggered fragments on top of the low thud.
    for t, hz, amp in ((.021, 1160, .46), (.043, 870, .38), (.081, 580, .31),
                       (.129, 1290, .22), (.162, 710, .18), (.219, 440, .12)):
        slam.sweep(t, .042, amp * 2, hz * 2.7, hz, .04, q=1.4)
        slam.layer(t, .054, amp * .38, hz, bend=80, slide=.007, decay=.013)
    slam.save("star_maul", -7)

    thrust = Sound()
    thrust.sweep(0, .068, 1.6, 960, 4900, .25)
    thrust.glide(.002, .037, .21, 260, 1090, .74)
    thrust.sweep(.03, .135, 1.08, 2940, 820, .07, q=1.6)
    thrust.layer(.032, .076, .58, 206, bend=465, slide=.006,
                 attack=.0005, decay=.018, harmonics=(1, .29))
    thrust.layer(.036, .154, .22, 739.99, bend=206, slide=.024, decay=.051)
    thrust.save("cloud_pike", -7)

    accent = Sound()
    accent.sweep(0, .024, .74, 5300, 1680, .06)
    for hz, amp, decay in ((1108.73, .54, .04), (1661.22, .29, .034),
                           (2250, .18, .016), (3392, .13, .01)):
        accent.layer(.001, .113, amp, hz, bend=66, slide=.003,
                     attack=.0007, decay=decay)
    accent.save("sweet", -9)

    # A broad, dry leather snap followed by a short flutter of thorns.
    whip = Sound()
    whip.sweep(0, .106, 2.0, 370, 4800, .32, q=1.5)
    whip.sweep(.021, .092, 1.2, 4850, 470, .05, tail=3)
    whip.layer(.022, .094, .55, 156, bend=623, slide=.007, attack=.0008,
               decay=.023, harmonics=(1, .35, .24))
    for t, hz in ((.053, 1450), (.082, 900), (.112, 610)):
        whip.sweep(t, .068, 1.08, hz * 2, hz / 2, .05)
    whip.save("thorn_whip", -7)

    # Already wound up in-game, so put the glassy crack right on impact.
    thorn = Sound()
    thorn.sweep(0, .064, 1.68, 4920, 570, .065)
    thorn.layer(0, .078, .46, 246, bend=660, slide=.005, attack=.001, decay=.016)
    thorn.bell(.004, 880, .39, .136)
    thorn.bell(.022, 1318.51, .23, .101)
    thorn.sweep(.011, .107, .74, 2340, 690, .09, q=1.5)
    thorn.save("light_thorn", -8)


if __name__ == "__main__":
    pulse.OUT = Path(__file__).resolve().parents[1] / "assest/sounds/melee"
    render()
