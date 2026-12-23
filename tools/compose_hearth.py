"""Render ROGGE's original menu, forge and two result cues.

Requires NumPy, SciPy and FFmpeg with libvorbis. Run from any directory.
Times in the score are sixteenth notes. All sound sources are synthesized here.
"""
import json
from math import tau
from pathlib import Path
import re
import subprocess

import numpy as np
from scipy import signal

SR = 32000
DEST = Path(__file__).resolve().parents[1] / "assest/music/hearth"


def clock(length):
    return np.arange(round(SR * length)) / SR


def hz(note):
    return 440 * 2 ** ((note - 69) / 12)


def phase(freq):
    return np.cumsum(freq) * (tau / SR)


def env(t, attack, tail):
    return np.minimum(1, t / attack) * np.minimum(1, (t[-1] - t) / tail)


def noise(t, low, high):
    filt = signal.butter(2, [low, high], fs=SR, btype="bandpass", output="sos")
    x = signal.sosfilt(filt, rng.standard_normal(len(t)))
    return x / np.std(x)


def silk(note, length=1., bend=0., hammered=False):
    # The two bridges resonate at fixed body frequencies. Harder hammer
    # attacks excite an octave and the beating of paired strings.
    t = clock(length + .34)
    f = hz(note)
    pick = rng.uniform(.14, .23)
    lean = np.clip((t - .055) * 8, 0, 1)
    lean = lean**2 * (3 - 2 * lean)
    vibrato = .003 * np.sin(5.1*tau*t) * lean
    tuning = 1 + .012*np.exp(-t/.022) + (2**(bend/12) - 1)*lean + vibrato
    ph = phase(f * tuning)
    wave = np.zeros_like(t)
    for k in range(1, 19):
        if k * f > 12000:
            break
        tilt = np.sin(np.pi * k * pick) / k**.68
        body = .84 + .37*np.exp(-((k*f - 940)/270)**2)
        partial = k * (1 + .000052 * k*k) * ph
        timbre = np.sin(partial + .4*k)
        if hammered:
            timbre = .59*timbre + .48*np.sin(partial*1.004 - .26*k)
        wave += tilt * body * np.exp(-t * (1.5 + k**1.4*.63)/(length**.64)) * timbre
    buzz = noise(t, 2200, 6800) * .07 + noise(t, 510, 1550) * .10
    return (wave + buzz*np.exp(-t/.007)) * env(t, .0015, .22)


def bamboo(note, length, bend=0):
    # Finger portamento, a breath impulse and delayed vibrato, brighter at
    # the start of a phrase. The small reed buzz tracks the breath pressure.
    t = clock(length + .028)
    wobble = (.0045+.002*np.sin(t*tau*2.1))*np.sin(5.45*t*tau)*np.minimum(1,t*3)
    opening = (2**(bend/12)-1) * np.exp(-t/.022)
    ph = phase(hz(note)*(1 + opening + wobble - .009*(t/length)**7))
    pressure = .85 + .14*np.sin(t*np.pi/length) + .025*np.sin(t*tau*5.5)
    air = noise(t, 1600, 6800)
    tube = np.sin(ph) + .24*np.sin(ph*2+.27) + .093*np.sin(3*ph)
    tube += .028*np.sin(4*ph) + .023*np.sin(5*ph + .14*air)
    return (tube*pressure + air*(.032+.1*np.exp(-t*34))) * env(t, .026, .065)


def reeds(note, length):
    t = clock(length+.54)
    f = hz(note)
    ph = phase(f*(1+.002*np.sin(t*tau*4.73)))
    wave = sum((np.sin(ph*k*.996 + k*.27) + np.sin(ph*k*1.004 - .2*k))
               / k**1.4 for k in range(1, 7))
    return .5*wave*env(t, .26, .71) * (.91+.09*np.sin(t*6.3))


def bass(note, length):
    t = clock(length+.05)
    ph = phase(hz(note) * (1 + .034*np.exp(-t/.042)))
    wave = np.sin(ph) + .42*np.sin(ph*2) + .18*np.sin(ph*3)
    return np.tanh(wave*1.08) * (.63+.37*np.exp(-t/.13)) * env(t,.009,.11)


def hide(f, decay=.17):
    t = clock(decay*4)
    ph = phase(f*(1+1.8*np.exp(-t/.006)+.42*np.exp(-t/.046)))
    skin = np.sin(ph)+.47*np.sin(ph*1.53)*np.exp(-t*12)
    stick = .36*noise(t, 220, 1930)*np.exp(-t*80)
    return (skin*np.exp(-t/decay)+stick) * env(t,.001,.06)


def metal(note, duration, edge=1):
    # A rounded bronze bell at menu cadences; damped iron is the forge clock.
    t = clock(duration)
    ph = phase(hz(note) * (1 + .012*np.exp(-t/.064)))
    partials = [1, 2.012, 2.99, 4.21, 5.46, 6.78, 8.82]
    y = sum(np.sin(ph*r + i*.31) * np.exp(-t*(3+i*1.6)/duration) /
            (1+i*.88) for i, r in enumerate(partials))
    y += edge*.18 * noise(t, 2800, 7200) * np.exp(-t/.016)
    return y * env(t,.0015,.15*duration)


def tick(wood=False):
    t = clock(.108)
    if wood:
        wave = np.sin(t*tau*896) + .5*np.sin(t*tau*1373)
        wave += .74*noise(t,350,2300)
        return wave * np.exp(-t/.014) * env(t,.0008,.024)
    return noise(t,4800,10100) * np.exp(-t/.026) * env(t,.003,.016)


def wind():
    t = clock(.84)
    swell = noise(t,500,3200) + .35*noise(t,3900,8000)
    return swell * (t/t[-1])**2 * env(t,.62,.055)


class Score:
    def __init__(self, bpm, bars, loop=True):
        self.unit = 15 / bpm
        self.loop = loop
        self.dry = np.zeros((round(SR * bars * 16 * self.unit),2))
        self.send = np.zeros_like(self.dry)

    def add(self, at, wave, gain, pan=0., room=.35):
        start = round(SR * at * self.unit)
        if not self.loop and start < 0:
            wave, start = wave[-start:], 0
        if self.loop:
            start %= len(self.dry)
        direct = np.outer(wave*gain, np.sqrt([1-pan,1+pan]))
        for bus, level in [(self.dry,1.), (self.send,room)]:
            region = bus[start:start+len(wave)]
            region += level * direct[:len(region)]
            if self.loop and len(region) < len(wave):
                bus[:len(wave)-len(region)] += level * direct[len(region):]

    def strings(self, at, notes, gain, pan, gap=.105, length=1.2):
        for i, n in enumerate(notes):
            self.add(at+i*gap, silk(n,length), gain*(1-.07*i),pan+i*.09)

    def phrase(self, at, notes, level, flute=False, octave=0):
        for i,(pos, key, duration, *slide) in enumerate(notes):
            duration *= self.unit
            start = at + pos + rng.uniform(.0,.041)
            if flute:
                sound = bamboo(key+octave, duration, slide[0] if slide else -.35)
            else:
                sound = silk(key+octave,duration+.18,slide[0] if slide else 0)
            self.add(start, sound, level*(1 if i==0 else rng.uniform(.82,1)),
                     .13 if flute else -.13, .61 if flute else .49)

    def render(self):
        # Wrap the end of the room, early reflections and tempo delay around
        # to the head. At a loop seam the tails are already in progress.
        x = self.dry.copy()
        t = clock(1.52)
        for side in (0,1):
            ir = noise(t,290,5450)*np.exp(-5.9*t)*env(t,.065,.17)
            ir = .47*ir / np.linalg.norm(ir)
            ir[:round(SR*.021)] = 0
            ir[round(SR*(.033+side*.018))] += .28
            ir[round(SR*(.067-side*.011))] += .16
            ir[round(SR*self.unit*3)] += .24
            wet = signal.fftconvolve(self.send[:,1-side],ir)
            x[:,side] += wet[:len(x)]
            if self.loop:
                x[:len(wet)-len(x),side] += wet[len(x):]
        filt = signal.butter(2,39,fs=SR,btype="highpass",output="sos")
        if self.loop:
            x = signal.sosfilt(filt,np.vstack((x[-SR//2:],x)),axis=0)[SR//2:]
        else:
            x = signal.sosfilt(filt,x,axis=0)
        x = np.tanh(x*.94)
        if not self.loop:
            x[-(SR//3):] *= np.linspace(1,0,SR//3)[:,None]
        return x


# Menu • "Lantern pass". A D-F-G call picked at the bridge, then a
# breathier answer. The last eight bars give the opening call to the flute.
CALL = [
    [(0,62,6),(3,69,2),(5,72,3),(8,74,4),(12,72,2),(14,69,2)],
    [(0,67,5),(6,65,2),(8,62,4),(13,60,2)],
    [(0,57,4),(4,62,3),(7,65,4),(11,67,2),(13,69,3)],
    [(0,67,8),(8,62,4),(12,60,2),(14,62,2)],
    [(0,69,5,-2),(6,72,2),(8,74,3),(11,77,4)],
    [(0,79,4),(5,77,2),(7,74,4),(12,72,3)],
    [(0,69,4),(4,67,2),(6,65,2),(9,67,3),(12,69,2),(14,72,2)],
    [(0,74,10,-2),(12,72,2),(14,69,2)],
]
BRIDGE = [
    [(0,65,6),(8,67,5),(14,69,2)],
    [(0,67,4),(5,65,3),(8,62,5)],
    [(0,60,3),(4,62,1),(5,65,2),(7,69,4),(12,67,3)],
    [(0,62,9),(12,57,2),(14,60,2)],
    [(0,62,5),(6,65,2),(8,67,4),(13,69,3)],
    [(0,72,4),(4,69,2),(7,67,4),(13,65,2)],
    [(0,62,3),(3,65,2),(6,67,3),(10,69,3),(14,72,2)],
    [(0,69,8,-2),(10,67,2),(12,69,2),(14,72,2)],
]
# Bass roots and voicings. Open strings continue across changes of harmony.
DM = (38, 50,57,62,65,69)
C = (36, 48,55,62,64,67)
BB = (34, 50,53,58,62,69)
GM = (43, 50,55,58,62,67)
F = (41, 48,53,57,60,65)
A = (33, 45,52,57,62,67)


def menu():
    score = Score(120,24)
    harmony = [DM,C,BB,GM,F,C,GM,DM,BB,GM,F,DM,BB,C,GM,A,DM,C,BB,GM,F,C,GM,A]
    for bar, (root,*chord) in enumerate(harmony):
        t = 16*bar
        light = 8 <= bar <= 11
        reprise = bar >= 16
        score.add(t,bass(root,1.73),.39,room=.04)
        if not light:
            score.add(t+12, bass(root+12, .29),.21,room=.1)
        for i,note in enumerate(chord[1:4]):
            score.add(t,reeds(note,1.86),.109 if light else .137,[-.5,.29,.46][i],.64)
        score.strings(t, chord[:3],.19,-.54)
        for j,k in enumerate([3,4,2,1,4,3]):
            if light and j%2: continue
            score.add(t+2+j*2+.068*(j%2),silk(chord[k],.67,hammered=True),
                      .11 if j%2 else .152,.46-j*.07)
        if bar in (0,4,8,12,16,20):
            score.add(t,metal(62,1.77),.11,.43,.72)
        if bar in (3,7,11,15,19,23):
            score.add(t+9.3,wind(),.06 if light else .093,.29,.39)
            for j,n in enumerate([50,53,55,57,60,62,65,67,69]):
                score.add(t+12+j*.44,silk(n,.32),.114,-.62+.145*j,.64)
        if bar < 4:
            score.phrase(t,CALL[bar],.54)
            if bar%2:
                score.phrase(t+7,[(0,74,3),(3,72,2),(5,69,3)],.16,True)
        elif bar < 8:
            score.phrase(t,CALL[bar],.324,True)
        elif bar < 12:
            score.phrase(t,BRIDGE[bar-8],.33,True)
            if bar%2:
                score.phrase(t+9,[(0,69,2),(2,72,2),(4,74,3)],.26)
        elif bar < 16:
            score.phrase(t,BRIDGE[bar-8],.49)
        elif bar < 20:
            score.phrase(t,CALL[bar-16],.296,True)
            score.phrase(t+.05,CALL[bar-16],.33,False,-12)
        elif bar < 23:
            score.phrase(t,CALL[bar-16],.311,True)
            score.phrase(t+.03,CALL[bar-16],.28,False,-12)
        else:
            score.phrase(t,[(0,69,6),(7,67,2),(9,65,2),(12,60,4)],.274,True)
        if not light:
            for j in range(8):
                score.add(t+j*2+.086*(j%2),tick(),.038 if j%2 else .026,.31,.19)
            for j in [4,12]:
                score.add(t+j+.055,tick(True),.161,-.37,.46)
                if reprise: score.add(t+j,hide(179,.092),.18,.36)
            for j in ([0,6,8,14] if bar%2 else [0,7,10]):
                score.add(t+j,hide(81),.48 if j==0 else .3,-.09,.24)
            if bar%4==3:
                for j in [9,11,13,14,15]:
                    score.add(t+j,hide(139+(j%2)*19,.1),.22,.43 if j%2 else -.36)
        elif bar%2==0:
            score.add(t,hide(76,.28),.39,room=.54)
    return score.render()


# Forge • "Bellows". Low antiphonal hammers keep a measured 3+3+2 figure.
# Short plucks replace the sustained lead while a player is reading a card.
def forge():
    score = Score(96,16)
    chords = [DM,DM,BB,GM,DM,F,C,A,GM,BB,DM,C,BB,GM,C,A]
    riff = [
        [(0,57,3),(3,62,2),(6,65,3),(10,62,4)],
        [(2,57,3),(6,60,2),(8,62,6)],
        [(0,65,3),(3,62,3),(7,57,2),(10,53,4)],
        [(0,55,5),(7,62,4),(12,60,2),(14,57,2)],
        [(0,57,3),(3,62,2),(6,67,3),(9,65,2),(12,62,3)],
        [(1,60,3),(4,65,3),(9,69,5)],
        [(0,67,4),(6,65,2),(8,62,3),(12,60,3)],
        [(0,57,6),(10,52,2),(13,55,2)],
    ]
    for bar, (root,*chord) in enumerate(chords):
        t = bar*16
        hollow = bar in (8,9,10,11)
        for pos, gain in [(0,.49),(6,.24),(8,.36),(14,.16)]:
            if hollow and pos in (6,14): continue
            score.add(t+pos,bass(root+(12 if pos in (6,14) else 0),.73 if pos in (0,8) else .25),
                      gain,room=.065)
            score.add(t+pos,hide(74 if pos%8==0 else 132,.164),gain*.94,room=.19)
        if not hollow:
            for pos in [2,5,10,13]:
                score.add(t+pos+.053, tick(),.041,.42,.2)
            for pos in [4,12]:
                score.add(t+pos,tick(True),.193,-.36)
                score.add(t+pos+.07,metal(50 if pos==4 else 57,.25),.107,.37,.45)
        else:
            score.add(t+8, metal(62,1.4),.126,.42,.74)
            score.add(t+10.5, wind(),.052,-.31)
        for j,k in enumerate([0,2,1,3]):
            score.add(t+4*j,silk(chord[k],.92,hammered=True),.23,-.41+.064*j)
        for j,k in enumerate([0,2,3]):
            score.add(t, reeds(chord[k],2.34), .145 if hollow else .095,[-.51,.2,.49][j])
        if bar<8:
            score.phrase(t,riff[bar],.45)
        elif bar<12:
            score.phrase(t,BRIDGE[bar-8],.28,True)
        else:
            score.phrase(t,riff[bar-8],.46)
            score.add(t,metal(chord[3],1.6),.086,.5,.62)
        if bar%4==3:
            for pos in [11,14,15]:
                score.add(t+pos,hide(126,.084),.19,-.4 if pos%2 else .3)
    return score.render()


def result(won):
    score = Score(144 if won else 120,1.5,False)
    if won:
        score.phrase(0,[(0,62,2),(2,69,2),(4,72,2),(6,74,3),(9,79,1),(10,81,7)],.36,True)
        score.strings(0,[50,57,62,65,69],.36,-.5,.21)
        for i,note in enumerate([57,60,62,65,67,69,72,74,77,79]):
            score.add(5.2+i*.46,silk(note,.74),.27,-.64+i*.12)
        score.strings(10,[50,57,62,65,69,74],.35,-.24,.057)
        for step in (0,4,6,8,9,10):
            score.add(step,hide(82 if step in (0,10) else 135),.6 if step in (0,10) else .36)
        score.add(10,metal(74,1.42),.23,.32)
        score.add(10,bass(38,.86),.52)
        score.add(10,reeds(57,.61),.25,-.26)
    else:
        score.add(0,hide(70,.24),.47)
        score.add(0,metal(50,2.3),.12,.46,.68)
        score.phrase(0,[(0,69,3),(3,67,2),(5,65,4),(10,62,7,-1)],.275,True)
        score.strings(0,[58,62,65,69],.22,-.42,.19)
        score.add(0,bass(34,.98),.28)
        score.add(10,bass(38,1.23),.32)
        score.strings(10,[50,57,62,65],.29,-.32,.41)
    return score.render()


def meter(pcm):
    args = ["ffmpeg","-hide_banner","-f","f32le","-ar",str(SR),"-ac","2","-i","pipe:0",
            "-af","loudnorm=print_format=json","-f","null","-"]
    log = subprocess.run(args,input=pcm,stderr=subprocess.PIPE,check=True).stderr.decode()
    report = json.loads(re.search(r'\{[^{}]*"input_i".*?\}',log,re.S).group())
    return float(report["input_i"]), float(report["input_tp"])


def write_score(name, x):
    lu, peak = meter(x.astype("<f4").tobytes())
    gain = min(-17 - lu,-1.8 - peak)
    pcm = (x * 10**(gain/20)).astype("<f4").tobytes()
    target = DEST/(name+".ogg")
    args = ["ffmpeg","-v","error","-y","-f","f32le","-ar",str(SR),"-ac","2","-i","pipe:0",
            "-fflags","+bitexact","-flags:a","+bitexact","-c:a","libvorbis","-q:a","3",str(target)]
    subprocess.run(args,input=pcm,check=True)
    decoded = subprocess.check_output(["ffmpeg","-v","error","-i",str(target),"-f","f32le","-"])
    lu, peak = meter(decoded)
    print(f"{name:9s} {len(x)/SR:5.2f} s {lu:6.2f} LUFS {peak:5.2f} dBTP",flush=True)


if __name__ == "__main__":
    DEST.mkdir(parents=True,exist_ok=True)
    for index,(name,render) in enumerate([("menu",menu),("forge",forge),
                                          ("victory",lambda:result(True)),("defeat",lambda:result(False))]):
        rng = np.random.default_rng(8020+index)
        write_score(name,render())
