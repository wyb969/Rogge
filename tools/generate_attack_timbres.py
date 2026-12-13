"""Bake the attack bank into assest/sounds. Run last, after legacy cue bakers.

Python with NumPy/SciPy. The millisecond offsets below are on the animation
clock. Layers are summed offline so even the big finishers use one mono voice.
Individual textures have independent seeds to keep rebuilds deterministic.
"""
from math import tau
from pathlib import Path
from zlib import crc32

import numpy as np
from scipy import signal
from scipy.io.wavfile import write

ROOT = Path(__file__).resolve().parents[1] / "assest/sounds"
RATE = 24000


def samples(ms):
    return round(ms * RATE / 1000)


def db(amplitude):
    return 20 * np.log10(amplitude)


def taper(t, attack, release):
    return np.clip(np.minimum(t / attack, (t[-1] - t) / release), 0, 1)


class Cue:
    def __init__(self, name, length):
        self.name = name
        self.rng = np.random.default_rng(crc32(name.encode()))
        self.out = np.zeros(samples(length))

    def layer(self, start, length):
        a = samples(start)
        wave = self.out[a:a + samples(length)]
        return wave, np.arange(wave.size) * (1000 / RATE)

    def note(self, start, length, hz, amp, decay, *, bend=0, fall=8, attack=.6,
             overtones=(1,), detune=.0):
        wave, t = self.layer(start, length)
        phase = np.cumsum(hz + bend * np.exp(-t / fall)) * (tau / RATE)
        voice = sum(g * np.sin(phase * i * (1 + detune * (i - 1))) *
                    np.exp(-t * (1 + (i - 1)*.42) / decay)
                    for i, g in enumerate(overtones, 1))
        wave += amp * voice * taper(t, attack, 7)

    def air(self, start, length, amp, low, high, rise, decay):
        wave, t = self.layer(start, length)
        band = signal.butter(2, [low, high], fs=RATE, btype="bandpass", output="sos")
        noise = signal.sosfilt(band, self.rng.standard_normal(t.size))
        wave += amp * noise / np.std(noise) * taper(t, rise, 9) * np.exp(-np.maximum(0, t-rise)/decay)

    def arc(self, start, length, amp, freq, end, accent=.35):
        # A moving octave of air follows the gesture. Crossfade overlapping
        # bands so the filter sweep stays smooth on both low and high arcs.
        for i, f in enumerate(np.geomspace(freq, end, 5)):
            w = i / 4
            energy = np.interp(w, [0, accent, 1], [.22, 1, .07])
            self.air(start + w * length * .7, length * .30, amp * energy,
                     .55*f, 1.55*f, length*.103, length*.095)

    def body(self, start, hz, decay, strength=1):
        # Short bending drum skin plus a tighter edge. The second and third
        # partials carry the weight on speakers that cannot reproduce the bass.
        self.note(start, decay*4, hz, strength, decay, bend=hz*2.65, fall=decay*.25,
                  overtones=(1, .54, .29, .12), detune=.019)
        self.note(start+1.7, decay*2, hz*1.58, strength*.31, decay*.39, bend=hz*3.7, fall=2.4)
        self.air(start, decay*1.8, strength*.22, .88*hz, 4.3*hz, 1.1, decay*.6)

    def ring(self, start, hz, amp, decay):
        for ratio, partial, time in [(1, 1, 1), (1.47, .38, .64), (2.608, .2, .48), (4.13, .15, .18)]:
            f = hz * ratio
            if f < RATE * .4:
                self.note(start, decay*4, f, amp * partial, decay*time, bend=f*.043, fall=4)

    def crack(self, start, hz=2100, amp=.55):
        self.air(start, 19, amp, hz*.55, hz*2.12, .38, 4.5)
        self.air(start+3, 29, amp*.72, hz*.25, hz*.83, .7, 8.5)

    def write(self, peak, target_rms):
        # Drive into a soft knee to keep the initial spike audible without
        # pushing the entire tail up to the same level. Place an upper bound
        # on drive so the very short transients retain definition.
        x = self.out
        filt = signal.butter(2, [50, 8800], btype="bandpass", fs=RATE, output="sos")
        x = signal.sosfilt(filt, x)
        x /= np.max(abs(x))
        lo, hi = .15, 3.5
        for _ in range(14):
            drive = (lo+hi)/2
            y = np.tanh(x*drive)
            y -= np.mean(y)
            y *= taper(np.arange(y.size) * 1000 / RATE, .55, 8)
            y *= (10**(peak/20)) / np.max(abs(y))
            rms = db(np.std(y))
            if rms < target_rms:
                lo = drive
            else:
                hi = drive
        assert np.isfinite(y).all() and abs(y).max() < .8 and y[0] == y[-1] == 0
        dest = ROOT / (self.name + ".wav")
        dest.parent.mkdir(exist_ok=True, parents=True)
        write(dest, RATE, np.rint(y * 32767).astype("<i2"))
        print(f"{self.name:24} {len(y)/RATE:.3f} s    {peak:5.1f} peak  {rms:5.1f} rms")


def strikes():
    # Round-robin contact colours share a brief, low first transient. The
    # aftersound identifies hide, timber, metal or magic.
    for kind, hz, texture in [
        ("impact", 154, 1630), ("impact_wood", 188, 920),
        ("impact_steel", 208, 2720), ("impact_arcane", 173, 2010)
    ]:
        c = Cue("pulse/"+kind, 88)
        c.body(1, hz, 18)
        c.crack(0, texture)
        if kind == "impact_steel":
            c.ring(3, 1151, .46, 22)
            c.ring(6, 1663, .26, 18)
        elif kind == "impact_wood":
            c.note(6, 59, 492, .63, 16, overtones=(1,.15,.33))
            c.crack(17, 1300, .24)
        elif kind == "impact_arcane":
            c.note(4, 78, 778, .47, 23, bend=-465, fall=11, overtones=(1,.42))
            c.ring(20, 1175, .25, 16)
        else:
            c.air(7, 61, .30, 290, 820, 2, 15)
        c.write(-5.8, -17.6)

    c = Cue("pulse/critical", 132)
    c.crack(0, 2800, .53)
    c.body(0, 205, 21, .68)
    c.ring(3, 988, .58, 34)
    c.ring(18, 1482, .46, 30)
    c.ring(25, 1976, .28, 20)
    c.write(-7, -18.7)

    c = Cue("pulse/pop", 117)
    c.body(0, 129, 23)
    c.air(3, 72, .43, 510, 1530, 1, 17)
    c.note(8, 58, 526, .49, 20, bend=-308, fall=9, overtones=(1,.35))
    c.note(31, 62, 751, .21, 14, bend=-283, fall=5)
    c.write(-6, -17.5)

    c = Cue("pulse/hurt", 198)
    c.crack(0, 1010)
    c.body(1, 108, 49)
    c.note(5, 162, 181, .47, 55, bend=198, fall=56, overtones=(1,.43,.3), detune=.03)
    c.note(13, 140, 142, .42, 40, bend=146, fall=34, overtones=(1,.37))
    c.air(12, 144, .38, 232, 785, 9, 42)
    c.write(-6.5, -17.8)

    c = Cue("pulse/dash", 174)
    c.arc(0, 134, .64, 2320, 242)
    c.arc(14, 155, .42, 550, 1990)
    c.note(6, 132, 125, .48, 38, bend=380, fall=27, attack=8, overtones=(1,.29))
    c.write(-7.3, -20.7)

    c = Cue("pulse/guard", 173)
    c.crack(0, 1840, .49)
    c.body(2, 224, 21, .91)
    c.ring(1, 634, .36, 20)
    c.ring(12, 1318, .32, 47)
    c.ring(15, 1760, .16, 37)
    c.air(19, 106, .16, 1800, 3500, 4, 24)
    c.write(-6.7, -18.4)

    c = Cue("pulse/ghost_dash", 251)
    # The high hiss sweeps out before the shadow repeats it an octave down.
    c.arc(0, 174, .62, 3190, 317, .23)
    c.arc(62, 184, .42, 1700, 149, .48)
    c.note(6, 175, 148, .55, 59, bend=505, fall=28, attack=11, overtones=(1,.4,.2))
    c.note(58, 190, 73, .46, 89, bend=247, fall=42, attack=17, overtones=(1,.5,.26))
    c.ring(44, 784, .27, 58)
    c.write(-7.1, -19.3)


def projectiles():
    # Three lightly different reports. All tails end before the 94 ms gate.
    for i, (length, pitch, snap) in enumerate([(62, 151, 2100), (60, 170, 2720), (64, 142, 1810)]):
        c = Cue(f"juice_shot_{i}", length)
        c.crack(0, snap, .67)
        c.body(1, pitch, 15)
        c.air(2, 48, .31, 330, 1620, 2, 12)
        c.note(1, 24, pitch*3.7, .4, 6, bend=1260, fall=3.1)
        c.ring(25, 690+102*i, .21, 9)
        c.write(-6.8, -17.4)

    c = Cue("pulse/drone", 87)
    c.body(1, 272, 14, .62)
    c.crack(2, 2710, .28)
    c.note(0, 78, 408, .58, 24, bend=1440, fall=9.5, overtones=(1,.23))
    c.note(11, 64, 774, .32, 17, bend=1100, fall=6, attack=1.4)
    c.write(-7, -17.8)

    c = Cue("drone_spawn", 328)
    c.arc(0, 260, .25, 196, 1280, .69)
    for i, f in enumerate([294, 440, 880]):
        c.note(22+55*i, 182, f, .43, 54, attack=5, bend=-f*.52, fall=12, overtones=(1,.24,.12))
    c.write(-9, -21.5)

    c = Cue("drone_despawn", 152)
    c.arc(0, 138, .34, 790, 186)
    c.note(0, 144, 163, .62, 44, bend=719, fall=38, overtones=(1,.4))
    c.write(-7.2, -17.8)

    c = Cue("pulse/silver_knife", 108)
    c.arc(0, 83, .55, 4050, 810)
    c.note(11, 81, 610, .49, 21, bend=926, fall=14)
    c.ring(3, 1446, .28, 15)
    c.body(0, 244, 13, .44)
    c.write(-6.7, -18.7)

    c = Cue("pulse/cross_blade", 185)
    for t, amp in [(0,1), (53,.74), (98,.46)]:
        c.arc(t, 84, .62*amp, 2570, 561)
        c.note(t+5, 83, 393, .39*amp, 24, bend=540, fall=19, overtones=(1,.29))
    c.ring(5, 880, .33, 26)
    c.write(-6.6, -18.1)

    c = Cue("pulse/axe", 173)
    c.body(1, 144, 18, .66)
    c.arc(0, 104, .54, 1470, 285)
    c.arc(68, 98, .42, 1270, 278)
    c.ring(17, 561, .34, 30)
    c.ring(79, 418, .25, 27)
    c.write(-6.5, -17.9)

    c = Cue("pulse/circle", 128)
    c.body(5, 165, 23)
    for t in (0, 21, 38):
        c.air(t, 46, .43, 830, 2680, 4, 12)
    c.ring(12, 587, .26, 35)
    c.write(-6.3, -18.6)

    c = Cue("bomb_burst", 281)
    c.body(5, 74, 63, 1.14)
    c.crack(1, 1530)
    c.air(3, 224, .61, 95, 760, 3, 50)
    c.air(0, 121, .49, 600, 2570, 1, 31)
    for t in [45, 68, 112, 161]:
        c.crack(t, c.rng.uniform(850, 1760), .22*(1-t/210))
    c.write(-5.4, -16.4)


def melee():
    # Time the scything metallic edges to WINDUP in melee_weapons.gd.
    for kind, length, hz in [("twin_fangs", 181, 1140), ("crescent", 266, 762)]:
        c = Cue("melee/"+kind, length)
        c.arc(0, 119, .58, 613, 4030, .75)
        c.arc(46, 122, .54, 3190, 410)
        c.body(74, 136 if kind == "twin_fangs" else 106, 22)
        c.crack(75, 2750, .62)
        c.ring(76, hz, .51, 32)
        if kind == "crescent":
            c.arc(114, 143, .56, 2400, 325)
            c.body(143, 133, 28, .7)
            c.ring(131, 1175, .32, 39)
        c.write(-6.3, -17.9)

    c = Cue("melee/windup", 274)
    c.arc(0, 272, .72, 132, 2340, .81)
    c.note(0, 247, 286, .21, 342, attack=104, bend=-221, fall=160, overtones=(1,.33,.16))
    for i, f in enumerate([294, 440, 587]):
        c.ring(41+i*66, f, .22, 43)
    c.write(-8, -20.7)

    c = Cue("melee/star_maul", 338)
    c.body(1, 71, 71, 1.24)
    c.body(6, 118, 34, .86)
    c.crack(0, 1440, .78)
    c.air(0, 239, .55, 95, 600, 4, 62)
    c.ring(4, 294, .45, 71)
    c.ring(4, 491, .29, 53)
    for i, t in enumerate([37, 52, 86, 105, 146, 156, 217]):
        f = c.rng.uniform(700,1750)
        c.ring(t, f, .19-i*.021, 14)
        c.crack(t, f, .25-i*.025)
    c.write(-5.8, -17.8)

    c = Cue("melee/cloud_pike", 236)
    c.arc(0, 153, .50, 451, 3770, .88)
    c.note(12, 109, 944, .31, 104, bend=-797, fall=106, attack=41)
    c.body(108, 172, 29, .92)
    c.crack(110, 2540)
    c.ring(112, 887, .43, 37)
    c.ring(112, 1320, .22, 21)
    c.arc(109, 111, .43, 1940, 594)
    c.write(-6, -17.5)

    c = Cue("melee/sweet", 145)
    c.crack(2, 3010, .32)
    c.ring(0, 1320, .41, 26)
    c.ring(15, 1760, .27, 27)
    c.note(1, 84, 880, .47, 23, bend=1002, fall=4)
    c.write(-8, -20)

    c = Cue("melee/thorn_whip", 176)
    c.arc(0, 87, .63, 390, 4300)
    c.crack(18, 2290, .86)
    c.body(18, 192, 19)
    c.arc(32, 115, .34, 3020, 290)
    for t in [67, 81, 103]:
        c.crack(t, 1860, .18)
    c.write(-6.5, -17.9)

    c = Cue("melee/light_thorn", 161)
    c.crack(0, 3170)
    c.body(1, 229, 20)
    c.ring(5, 887, .44, 35)
    c.ring(23, 1320, .34, 29)
    c.arc(12, 122, .34, 1840, 507)
    c.write(-7, -18.8)


def magic():
    c = Cue("pulse/rune_bolt", 187)
    for i, f in enumerate([587, 880]):
        c.note(22*i, 124, f, .35, 49, bend=-f*.6, fall=10, overtones=(1,.14,.18))
        c.ring(10+22*i, f, .24, 36)
    c.arc(16, 148, .39, 1080, 3260)
    c.body(5, 215, 17, .64)
    c.write(-7, -18.6)

    c = Cue("pulse/pulse_aura", 255)
    c.body(9, 105, 41)
    c.note(3, 232, 146.83, .43, 103, bend=138, fall=23, overtones=(1,.64,.32))
    c.note(20, 192, 440, .32, 84, attack=21, bend=-85, fall=13)
    c.arc(0, 242, .33, 280, 2340)
    c.write(-6.5, -18.7)

    c = Cue("pulse/holy_water", 257)
    c.arc(0, 198, .42, 2150, 420)
    c.ring(2, 880, .33, 49)
    c.ring(27, 1318, .19, 43)
    for i in range(12):
        f = c.rng.uniform(502, 1690)
        c.note(35+i*12, 69, f, .24-i*.012, 16, bend=-f*.39, fall=10, attack=2)
    c.write(-7, -18.7)

    c = Cue("pulse/ice_wave", 402)
    for i, t in enumerate([0, 136, 272]):
        amp = 1 - i*.17
        c.body(t, 149+i*24, 23, .8*amp)
        c.crack(t, 2370, .35*amp)
        c.arc(t, 119, .39*amp, 2350, 712)
        for j in range(5):
            c.ring(t+7+j*9, c.rng.uniform(913, 2260), .21*amp, 12)
    c.write(-6.7, -18.6)

    c = Cue("banana_fan", 283)
    c.arc(0, 257, .62, 343, 2350)
    c.arc(31, 216, .57, 1900, 188)
    for t in [16, 29, 41]:
        c.air(t, 95, .29, 623, 2970, 6, 22)
    c.note(19, 155, 258, .31, 97, bend=274, fall=77, attack=27)
    c.write(-6, -17.8)

    c = Cue("black_hole", 363)
    c.arc(0, 326, .44, 2210, 166, .74)
    for f in [98, 147, 219]:
        c.note(0, 334, f, .51, 157, bend=f*2.7, attack=45, fall=66, overtones=(1,.31))
    c.body(224, 89, 28)
    c.write(-5.6, -16.4)

    c = Cue("lightning_ring", 191)
    for t, f, amp in [(0,2440,.78), (17,2850,.54), (46,1770,.48), (87,1940,.27)]:
        c.crack(t, f, amp)
        c.note(t, 46, f*.23, amp*.48, 9, bend=f*1.32, fall=3.2, overtones=(1,.26))
    c.body(4, 165, 19)
    c.ring(17, 880, .28, 41)
    c.write(-6.5, -18.9)

    c = Cue("pulse/prism", 228)
    for i, f in enumerate([587, 880, 1175, 1760]):
        c.ring(i*27, f, .46-i*.055, 43)
    c.note(0, 128, 880, .31, 74, bend=-670, fall=21)
    c.arc(0, 191, .23, 1390, 4100)
    c.write(-7.8, -19.3)

    c = Cue("pulse/storm", 329)
    c.air(0, 309, .6, 230, 1220, 6, 51)
    c.body(12, 81, 74)
    for t in [0, 11, 38, 66, 83]:
        c.crack(t, 1520, .63-t*.005)
    c.ring(34, 294, .33, 53)
    c.write(-6.9, -18.3)

    c = Cue("pulse/miasma", 254)
    c.arc(0, 234, .48, 2670, 253)
    c.note(8, 216, 176, .5, 87, bend=487, fall=38, overtones=(1,.31,.2))
    for i, f in enumerate([392, 294, 196]):
        c.note(48*i, 146, f, .43, 38, bend=-f*.61, fall=14)
    c.write(-7.8, -19.6)


def enemy_moves():
    # A light rotor for the many small attacks, with no low contact thud.
    c = Cue("pulse/hostile", 120)
    c.arc(0, 83, .6, 2110, 490)
    c.arc(43, 75, .39, 1500, 415)
    c.note(4, 99, 328, .31, 42, bend=546, fall=24, attack=7)
    c.write(-7.5, -19.7)

    # A rising, unresolved two-tone lock. The warning does not contain the
    # impact itself: cancelling an attack must never imply a release.
    c = Cue("pulse/windup", 280)
    c.arc(0, 256, .32, 282, 2540, .71)
    c.note(0, 249, 438, .34, 240, bend=-285, fall=86, attack=113, overtones=(1,.34,.17))
    for t, f in [(0, 523), (113, 739.99)]:
        c.note(t, 150, f, .37, 56, bend=-f*.19, fall=17, attack=6, overtones=(1,.24))
        c.ring(t+5, f*1.5, .25, 38)
    c.write(-6.8, -18.5)

    # Lizard: a double footfall, a low throaty bark and trailing grit.
    c = Cue("pulse/boss_lizard", 321)
    c.body(1, 92, 56, 1.18)
    c.body(66, 76, 40, .7)
    c.air(1, 163, .53, 137, 970, 4, 37)
    c.note(7, 265, 105, .51, 103, bend=162, fall=82, attack=14,
           overtones=(1,.34,.59,.32,.26,.25), detune=.025)
    c.air(23, 244, .26, 413, 880, 24, 66)
    for t in [24, 73, 120, 153]:
        c.crack(t, 1150, .27-t*.0013)
    c.write(-6, -17.8)

    # Knight: a short downstroke with two beating, inharmonic steel modes.
    c = Cue("pulse/boss_knight", 356)
    c.arc(0, 131, .85, 3900, 248, .28)
    c.body(37, 102, 46)
    c.crack(37, 2080, .7)
    c.ring(38, 439, .69, 87)
    c.ring(40, 445, .34, 71)
    c.ring(39, 1017, .35, 59)
    c.ring(43, 1693, .27, 34)
    c.write(-6.5, -18.3)

    # Tide: the crest breaks in two layers. Tiny ascending bubble resonances
    # remain audible after the broad-band surge recedes.
    c = Cue("pulse/boss_tide", 431)
    c.air(0, 341, .7, 114, 512, 17, 97)
    c.arc(1, 374, .66, 523, 2710, .31)
    c.air(18, 391, .39, 1207, 5390, 56, 93)
    c.body(20, 94, 51, .78)
    for t in [63, 104, 138, 143, 181, 212, 225, 257, 310, 343]:
        f = c.rng.uniform(480, 1430)
        c.note(t, 82, f, .29, 16, bend=-f*.51, fall=14, attack=4)
    c.write(-6, -18.3)

    # Thunder: a stepped leader, bright snap, then the low rolling return.
    c = Cue("pulse/boss_thunder", 369)
    for t, f in [(0,3250), (9,2320), (18,1700), (50,2430), (61,1100)]:
        c.crack(t, f, .7-t*.004)
        c.note(t, 31, 286, .32, 6, bend=f, fall=3, overtones=(1,.5))
    c.body(19, 84, 72, 1.1)
    c.air(20, 318, .58, 107, 1140, 3, 82)
    c.air(111, 246, .38, 73, 361, 38, 78)
    c.write(-6, -17.9)

    # Gale: high whistling dive followed by two feathered wing passes.
    c = Cue("pulse/boss_gale", 371)
    c.arc(0, 268, .7, 3600, 254, .43)
    c.note(0, 245, 283, .53, 146, bend=1148, fall=129, attack=41, overtones=(1,.21))
    c.note(6, 219, 209, .36, 134, bend=911, fall=109, attack=44)
    for t, gain in [(93,.64), (178,.39)]:
        c.arc(t, 171, gain, 641, 2800)
        c.air(t+7, 161, gain*.64, 132, 851, 16, 42)
    c.write(-6.3, -18.5)

    # Aegis: stone crunch, two low resonances and descending molten fragments.
    c = Cue("pulse/boss_aegis", 437)
    c.crack(0, 1090, .81)
    c.body(2, 68, 81, 1.3)
    c.body(17, 112, 64, .73)
    c.ring(3, 194, .47, 106)
    c.ring(8, 271, .24, 86)
    c.air(9, 388, .58, 83, 736, 7, 95)
    for i, t in enumerate([39, 54, 88, 118, 135, 183, 222, 243, 296, 351]):
        f = c.rng.uniform(840, 1570) - i*45
        c.crack(t, f, .39-i*.032)
        c.ring(t, f*.83, .23-i*.018, 24)
    c.write(-5.8, -17.8)


if __name__ == "__main__":
    strikes()
    projectiles()
    melee()
    magic()
    enemy_moves()
