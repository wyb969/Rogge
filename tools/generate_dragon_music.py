"""Synthesize the original six-second Eighteen Palms theme and boxing sounds.

Run with Python 3, NumPy and SciPy. No samples, external synths or runtime DSP.
"""
from pathlib import Path
from math import tau
import numpy as np
from scipy import signal
from scipy.io.wavfile import write

OUT = Path(__file__).resolve().parents[1] / "assest/sounds/dragon"
RATE = 24000
BEAT = 60 / 160  # Adventure tracks use this pulse too.


def clock(duration):
    return np.arange(round(duration * RATE)) / RATE


def pitch(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def phase(hz):
    return np.cumsum(hz) * (tau / RATE)


def env(t, attack=.005, release=.035):
    return np.minimum(np.clip(t / attack, 0, 1), np.clip((t[-1] - t) / release, 0, 1))


def noise(t, lo, hi):
    filt = signal.butter(2, [lo, hi], fs=RATE, btype="bandpass", output="sos")
    y = signal.sosfilt(filt, rng.standard_normal(t.size))
    return y / np.std(y)


def pluck(note, damp=1):
    """Bent lute string, with stiffer, faster decaying upper partials."""
    t = clock(.78 * damp)
    hz = pitch(note)
    ph = phase(hz * (1 + .033*np.exp(-t/.016) + .002*np.sin(27*t)))
    string = sum(np.sin(i*ph*(1+.00019*i*i) + i*.4) * np.exp(-t*(4+i*2.8)/damp)
                 * np.sin(i*.66) / i**.54 for i in range(1, 11) if i*hz < RATE*.43)
    nail = noise(t, 1800, 6900) * np.exp(-t/.008)
    return env(t, .001, .06) * (string + .18 * nail)


def lead(note, beats, flute=False, scoop=1):
    """A pair of detuned horns answered by a breathy bamboo flute."""
    t = clock(beats * BEAT)
    bend = 1 - .064*scoop*np.exp(-t/.023)
    hz = pitch(note) * (bend + .005 * np.sin(t*tau*5.5) * np.minimum(1, 7*t))
    ph = phase(hz)
    if flute:
        breath = noise(t, 2200, 5300)
        tone = np.sin(ph) + .26*np.sin(2*ph+.5) + .08*np.sin(3*ph)
        return env(t, .022, .037) * (tone + breath*(.036+.1*np.exp(-t/.021)))
    edge = 1.4 + .42*np.sin(np.pi*t/t[-1]) + .4*np.exp(-t/.08)
    def horn(x):
        return np.sin(x + .45*np.sin(x)) + .26*np.sin(2*x) + .23*np.sin(3*x)
    twins = .6*horn(ph*.997) + .5*horn(ph*1.003 + .53)
    square = sum(np.sin(i*ph) / i for i in (1,3,5,7))
    return env(t, .018, .05) * (np.tanh(twins*edge) + square*.14)


def drum(hz):
    t = clock(.49)
    ph = phase(hz * (1 + .34*np.exp(-t/.042) + 2.2*np.exp(-t/.006)))
    skin = np.sin(ph)+.45*np.sin(1.51*ph)*np.exp(-t*11)+.17*np.sin(2.21*ph)
    mallet = noise(t, 270, 2600)*.56*np.exp(-t/.017)
    return env(t,.001) * (skin*np.exp(-t*8.3) + mallet)


def gong():
    t = clock(1.45)
    wash = noise(t, 2800, 8800) * np.exp(-t*5.2)
    metal = sum(np.sin(phase(f * (1 + .047*np.exp(-t/.095)))) * np.exp(-t*f*.0035)
                for f in (392, 488, 719, 961, 1292, 1697, 2247, 3703))
    return env(t,.002,.24) * (wash*.44 + metal*.25*np.exp(-t*2))


def save(name, track, peak):
    track = signal.sosfilt(signal.butter(2, 47, "highpass", fs=RATE, output="sos"), track, axis=0)
    track *= env(clock(len(track)/RATE), .0009, .063 if track.ndim == 2 else .012).reshape((-1,)+(1,)*(track.ndim-1))
    track *= 10 ** (peak/20) / np.max(np.abs(track))
    write(OUT / (name+".wav"), RATE, np.rint(track*32767).astype("<i2"))
    print(f"{name:16s} {len(track)/RATE:.3f} s    {peak} dB peak  {20*np.log10(np.std(track)):.1f} dB RMS")


def anthem():
    out = np.zeros((RATE*6, 2))

    def add(beat, wave, gain, pan=0):
        start = round(beat*BEAT*RATE)
        window = out[start:start+len(wave)]
        window += np.outer(wave[:len(window)]*gain, np.sqrt([1-pan, 1+pan]))

    # The rising call, a half-beat breath, a second call an octave higher, then
    # an answering descent over the final drum roll. D minor pentatonic.
    for beat, note, length in [(0,62,.92), (1,69,.45), (1.5,67,.4), (2,69,1.6),
                                (4,72,.45), (4.5,69,.45), (5,67,.68), (5.75,65,.25),
                                (6,67,1.48), (8,69,.74), (8.75,72,.26), (9,74,1.35),
                                (10.5,72,.48), (11,69,.74), (11.75,67,.26),
                                (12,65,.46), (12.5,62,.42), (13,60,.72), (14,62,1.66)]:
        add(beat, lead(note,length,False,.35 if length<.5 else 1), .315, -.1)
        if length>.7:
            add(beat+.02, lead(note-12,length*.94), .18, .15)
    for beat, note, length in [(2.5,74,.35),(3,77,.41),(3.5,79,.47),(4,81,.8),
                                (6.5,77,.35),(7,79,.36),(7.38,81,.22),(7.65,84,.28),(8,81,.74),
                                (9.5,86,1),(10.5,84,.45),(11,81,.7),(11.75,79,.25),
                                (12,77,.47),(12.5,74,.42),(13,72,.7),(14,74,1.47)]:
        add(beat,lead(note,length,True),.175,.34)

    # Open fifths, bass pedals and syncopated plucked-string ostinato.
    for beat, root in [(0,38),(2,41),(4,36),(6,43),(8,38),(10,36),(12,41),(13,36),(14,38)]:
        t = clock(.71 if beat not in (12,13) else .34)
        ph = tau*t*pitch(root)
        add(beat,env(t,.009,.12)*(np.sin(ph)+.36*np.sin(2*ph)+.19*np.sin(3*ph)), .47)
        for i, gap in enumerate([0,7,12]):
            add(beat+i*.023, pluck(root+12+gap), .265, -.31+i*.24)
        if beat not in (12,13,14):
            for i, gap in enumerate([19,12,24]):
                add(beat+.48+i*.5,pluck(root+12+gap,.69),.16, -.45+.35*i)
    for beat in [0,4,8,11,14]:
        add(beat,gong(),.24 if beat in (0,8,14) else .1,.04)
    for beat in [0,1.5,2,3.5,4,5,6,7.5,8,9,10.5,11,12,13,14]:
        add(beat,drum(79),.64 if beat%2==0 else .42)
    for beat in [.75,1,2.75,3,3.25,4.75,5.5,6.75,7,7.25,8.5,8.75,9.5,10,11.75,
                 12.5,12.75,13.25,13.5,13.75,14.04]:
        add(beat,drum(138+int(beat*4)%2*28),.33 if beat%1==0 else .235, .38 if beat%1 else -.4)
    for beat in [0,7.27,13.3]:
        for i, note in enumerate([62,65,67,69,72,74,77,79]):
            add(beat+i*.077,pluck(note,.42), .15, -.6+i*.16)
    # Short room response, a low-volume slap echo, and soft bus compression.
    t = clock(.73)
    for side in [0,1]:
        room = noise(t,310,5400) * np.exp(-t*9) * env(t,.022)
        room /= np.linalg.norm(room)
        out[:,side] += .23*signal.fftconvolve(out[:,side],room)[:len(out)]
    delay = round(RATE * BEAT * .75)
    out[delay:] += out[:-delay,::-1]*.076
    save("eighteen_palms",np.tanh(out*1.07),-3)


def punches():
    for name, duration, fundamental, strike, air in [
        ("left_fist", .105, 168, 2530, .45),
        ("right_fist", .152, 101, 1540, .37),
        ("finisher", .268, 78, 1300, .5)
    ]:
        t = clock(duration)
        u = np.maximum(0,t-.011)
        thud = phase(fundamental * (1+1.2*np.exp(-u/.013)+2.3*np.exp(-u/.0035)))
        leather = np.sin(thud)+.49*np.sin(2.05*thud)+.23*np.sin(3.3*thud)
        snap = noise(t,strike*.7, strike*2.34) * np.exp(-u/.012)
        swish = noise(t,290,1240) * np.exp(-t/.024) * air
        wave = (leather*np.exp(-u/(.24*duration)) + .69*snap)*np.minimum(1,u/.0008)+swish
        if name=="left_fist":
            wave += .2*np.sin(tau*1318*t)*np.exp(-t/.028)
        if name=="finisher":
            wave += .26*gong()[:len(t)] + .4*noise(t,100,490)*np.exp(-t/.068)
        save(name,np.tanh(wave*1.13),-6)


if __name__=="__main__":
    rng = np.random.default_rng(1806)
    OUT.mkdir(parents=True,exist_ok=True)
    anthem()
    punches()
