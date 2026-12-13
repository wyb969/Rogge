"""Six original ROGGE duel loops.  Run with Python, NumPy, SciPy and ffmpeg.

Each score has a 16-bar exposition, a four-bar reprise with a new orchestration,
and a four-bar turnaround. Notes use eighths, '-' ties, '.' rests, C..B for the
middle octave (B flat), lowercase for octave up, W/V for A3/Bb3 and X for C#.
The percussion and arpeggios have their own sixteenth-note grid. All instruments,
including the drum skins, are synthesized here, without external samples.
"""
from dataclasses import dataclass
from functools import lru_cache
from math import tau
from pathlib import Path
import re
import subprocess
import sys

import numpy as np
from scipy import signal

RATE = 32000
DEST = Path(__file__).resolve().parents[1] / "assest/music/duels"
NOTES = dict(zip("WVCXDEFGABcxdefga",
                 (57, 58, 60, 61, 62, 64, 65, 67, 69, 70, 72, 73, 74, 76, 77, 79, 81)))
# Bass and a compact upper voicing, with open fifths on the D and G pedals.
CHORDS = {
    "D": (38, 57, 62, 65), "P": (38, 57, 62, 67), "B": (34, 58, 62, 65),
    "F": (41, 57, 60, 65), "C": (36, 55, 60, 64), "G": (43, 55, 58, 62),
    "A": (33, 57, 61, 64), "M": (33, 57, 60, 64), "S": (33, 57, 62, 64)
}


@dataclass
class Duel:
    bpm: int
    swing: float
    instruments: str  # main, answer, accompaniment
    harmony: str
    melody: str
    kicks: str
    snare: str
    bass: str  # r = root, v = fifth, o = octave
    arp: str  # indices of the chord's voicing, 4-6 play an octave up
    beat: str  # pitched toms, L H M; capitals accent the beat


SCORES = {
    # Stalking in 3+3+2. A low horn and a short pipa rake answer each other.
    "lizard": Duel(180, .50, "horn pipa pipa",
        "DPBC DGBS FCGD BCGS DPBC GBAA",
        "D-.DFA-G A-GD-.CA B-.AF-DF G-EC--.W "
        "D.DFA-d. B-G-D.GA B-A-F-DF E-DA--.G "
        "A-c-f-dc G--.c-AG B-G-BdcB A--.G-F. "
        "F-DFB-AG E-.GEC-G V-DFG-DB A---.GFE "
        "B-G-D-GB B-AGF-DF E.XEA-GE X---.W-C",
        "X..x..X...x.X... X..x..X.x..x..x.",
        "....X.......X... ....X..g....X.g.",
        "r--o..r-.v..o-v. r-.o..v.r-.ro.v.",
        "1..2..3..1.2.3.. 1.32..1..2..31.2",
        "L..m..H..l..M.h. L..m..H...hl.mh."),
    # The knight's gallop, hammered keys, C# leading tones and an answering bow.
    "knight": Duel(160, .50, "bow horn key",
        "DBCA DGBS FCGD BGAA DBCA GDAS",
        "D-A.d-Ad cB-AF--D ECG.c-GE X-E.A-XE "
        "F-ADd-f. gd-BGFG. B-d-B-AG A--.GA-c "
        "f-ecA-cf e-dcg-ec d-BG-dcB A-.FG-A. "
        "B-AF.d-F Gd-BG-FD E-XEA-xA e--.x-A. "
        "B-GDd-GB A.FDA-FD EGA-x-e- d---.AGF",
        "X.x...x.X.x...x. X.x..x..X.x..xx.",
        "....X..g....X.g. ....X..g..g.X.gg",
        "r-.vro..r-.vro.v r-.vro..r-.vovro",
        "132.132.132.132. 132.132.132.4231",
        "L..h....m..h..m. L..h..m.l..mh.h."),
    # Rolling, nearly compound triplets, glass struck at the crest of the wave.
    "tide": Duel(160, .652, "flute bow glass",
        "DGCB DFCG BCFD GMBP DGCB FCGS",
        "A--GA-cd B--.G-DF G--EG-cG F-.DB-A. "
        "D--FA-d- c-A.F-cd e--.c-GE B---G-.D "
        "F-B-d--B c--.G-AG Ac-f--ec d--.A-GF "
        "GB-d-g-d e--.c-.A B--AF-DB A---G-A. "
        "c--Af-e- c-G.E-cG B--Gd-BG A---.DFA",
        "X.....x.X....x.. X..x..x.X...x..x",
        "........X.....g. ....g...X..g..g.",
        "r---..v.r--.o.v. r--.v-o.r---..v.",
        "1.23..5.4.32..1. 1.32..4.6.54..3.",
        "L...mh..M...h.l. L..m..h.M..h..hm"),
    # A clipped, displaced riff and a break-beat over a snarling octave bass.
    "thunder": Duel(192, .50, "chip horn wire",
        "DDCG DBCA BCFD GDAS DDCG BCAA",
        "DDA.D.A- dc.A.DFA G.Gc.cGE D.G.B-AG "
        "DDA.D.A- Bd.A.BdB c-ecGE.G A.XEA-XE "
        "F-B.d-AF G-c.e-GE Ac-fAAce d.A.F.D. "
        "GB.d.gfd A.d-fdAG E-X.A-x. e--.d-A. "
        "B.Bd.fdf e.cGEC.G AEX-.E-A x---.EGA",
        "X..x..x...X..x.. X.x...x.x..x..x.",
        "....X..g....X... ....X....g..X.g.",
        "rro.r.o.vr.oro.v r.o.r.ovr.v.o.rr",
        "..3.1..31.2.1..3 .13.1..34.3.2.1.",
        "L..m..h...M..l.. L..m..m..h.l..hh"),
    # Twin wind spirits. The second pipe plays in the spaces left by the first.
    "gale": Duel(180, .535, "flute pipa pipa",
        "DFCG BCPD FCGD BCGS DFCG BGMD",
        "d-AGF-AD c-A.FcAF G-EGc-eG B-G.DFGB "
        "d-BF.dBA G-c.e-cG AFGA.dAG F--.D.FG "
        "Ac-fafec e-cG.cAG Bd-g..fd f-AD.Adf "
        "B-d.f-dB c-G.c-AG B-G.d-GB A---.GAc "
        "f-d.BdAF G-B.dBGD E-A.c-AG F-D.A-cA",
        "X...x..xX...x... X..x..x.X...x.x.",
        "....X.......X.g. ....X..g....X...",
        "r-.v.o..r-.v.o.. r.v.o..vr-.v.o.v",
        "123.234.543.232. 132.345.654.321.",
        "L.m.h...M..l.h.. L.m.h..mL..m..h."),
    # The last guardian. Half-time parade drums open into full-time counterpoint.
    "aegis": Duel(160, .50, "horn bow key",
        "DBFC GDBA BCFD GBAA DBFC GBAA",
        "D--AG-A. B--.AF-D F--Ac-f- e-c.G--E "
        "G--Bd-g- f-d.A-DF B--.d-BF E-X.A--. "
        "d--B.F-B e--c.G-A f--e.cAf d--.c-AG "
        "B-d-g-fd B-.AF-DB A-x.e-g- e---x-A. "
        "G-B.d--g f-d.B-AF E-X.A-xe A--.EGAX",
        "X.....x.X..x..x. X...x..xX.x...x.",
        "........X.....g. ....X..g....X.g.",
        "r---..v.o---v-o. r--.o.v.r-.vo.v.",
        "1..3..2.1..4..3. 132.1..23.4.2.3.",
        "L..m..H.L...M.h. L.m.H..mL.m.H.hh"),
}


def clock(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def envelope(t, attack=.004, release=.03):
    return np.minimum(1, t / attack) * np.minimum(1, (t[-1]-t) / release)


def angle(hz):
    return np.cumsum(hz) * (tau / RATE)


def filtered(wave, band, order=2):
    return signal.sosfilt(signal.butter(order, band, fs=RATE, btype="bandpass", output="sos"), wave)


def noise(t, band, seed):
    raw = np.random.default_rng(seed).normal(size=len(t))
    x = filtered(raw, band)
    return x / np.std(x)


@lru_cache(maxsize=320)
def tone(kind, note, duration):
    """Pitch gestures and formants happen at note time, not by varispeed."""
    hz = 440 * 2 ** ((note-69) / 12)
    tail = {"pipa": .51, "glass": .76, "key": .34, "wire": .28, "strings": .12}.get(kind, .035)
    t = clock(duration + tail)
    ph = tau * hz * t
    vib = np.sin(t*tau*(5.4 + note % 7 * .09)) * np.minimum(t*5, 1)
    if kind in ("pipa", "key", "wire"):
        # Slightly stiff strings, fast pitch release, detuned sympathetic pair.
        warm = kind == "pipa"
        bend = .032 if warm else .009
        p = angle(hz * (1 + bend*np.exp(-t/.015) + .004*vib*warm))
        w = np.zeros_like(t)
        for k in range(1, min(13, int(.42*RATE/hz))):
            a = p * k * (1 + .00017*k*k)
            w += (np.sin(a)+.46*np.sin(a*1.003)) * np.exp(-(4.7+1.52*k)*t) * np.sin(.77*k) / k**.62
        w += .12*noise(t, (1500, 6800), note)*np.exp(-120*t)
        if kind == "wire":
            w = np.tanh(2.1*w) * np.exp(-2*t)
        return w * envelope(t, .001) * (1.12 if kind == "key" else 1.)
    if kind == "glass":
        return envelope(t,.0015,.12)*sum(np.sin(ph*k)*a*np.exp(-r*t)
             for k,a,r in [(1,1.,5), (2,.35,7), (2.731,.105,12), (4.02,.08,16)])
    if kind == "bass":
        p = angle(hz*(1+.038*np.exp(-t/.022)))
        y = np.sin(p)+.5*np.sin(2*p)+.26*np.sin(3*p)+.15*np.sin(4*p)*np.exp(-13*t)
        return np.tanh(1.34*y)*envelope(t,.003,.034)*(.69+.31*np.exp(-6*t))
    if kind == "strings":
        # Section voices move differently across a held chord.
        p = angle(hz*(1+.002*vib))
        y = sum((np.sin(k*p*.997)+np.sin(k*p*1.003+.5)+np.sin(k*ph+.28))/k
                for k in range(1,7))
        return y/2.3 * envelope(t,.156,.145)
    p = angle(hz*(1 - (.078 if kind == "bow" else .041)*np.exp(-t/.027)
                  + (.010 if kind == "bow" else .005)*vib))
    if kind == "bow":
        # Bow pressure rises slowly, then falls away. Resonance at the bridge
        # is modelled as a broad mid-frequency emphasis on the harmonics.
        def resonance(k):
            return .72+.84*np.exp(-((k*hz-1060)/420)**2)
        y = sum(np.sin(p*k+.21*k)*resonance(k)/k**1.06
                for k in range(1, min(13,int(12800/hz))))
        y += .055*noise(t,(700,5200),note) * (.5+np.exp(-t/.026))
        return np.tanh(1.13*y)*envelope(t,.031,.052)*(1-.09*np.cos(t*32))
    if kind == "horn":
        def brass(x):
            return np.sin(x+.68*np.sin(x))+.36*np.sin(2*x)+.24*np.sin(3*x)
        y = .6*brass(p*.997)+.58*brass(p*1.003+.73)
        return np.tanh(y*(1.35+.62*np.exp(-t/.11))) * envelope(t,.016,.046)
    if kind == "chip":
        width = .63+.3*np.sin(t*13.5)
        y = sum((np.sin(p*i)+.67*np.sin(.996*p*i+.33))*np.sin(width*i)/i
                for i in range(1,min(12,int(12500/hz))))
        return np.tanh(1.14*y)*envelope(t,.005,.034)
    assert kind == "flute"
    y = np.sin(p+.08*np.sin(2*p)) + .26*np.sin(2*p+.8)+.15*np.sin(3*p)
    breath = noise(t,(1600,7200),note)
    y += (.04+.15*np.exp(-t/.025))*breath
    return y * envelope(t,.019,.042)*(.92+.08*vib)


@lru_cache(maxsize=96)
def percussion(kind, variant):
    seed = 17885 + variant*31
    if kind in "LMHK":
        hz = dict(L=91, M=138, H=191, K=55)[kind] * (1+variant*.007)
        t = clock(.48)
        p = angle(hz * (1 + .38*np.exp(-t/.036) + (3.6 if kind=="K" else 1.9)*np.exp(-t/.008)))
        mallet = noise(t,(540,4100),seed)*np.exp(-t/.009)
        y = np.sin(p) + .34*np.sin(p*1.51)*np.exp(-t/.09) + .17*np.sin(p*2.13)
        return (y*np.exp(-t*(11 if kind=="K" else 8.8)) + .41*mallet)*envelope(t,.001)
    if kind == "S":
        t = clock(.29)
        p = angle((186+variant*2)*(1+.42*np.exp(-t/.013)))
        skin = np.sin(p)+.35*np.sin(1.55*p)
        wire = noise(t,(1300,9400),seed+3)
        return (.91*skin*np.exp(-18*t)+.61*wire*np.exp(-22*t))*envelope(t,.001)
    if kind in "htC":
        t = clock({"h":.105,"t":.24,"C":1.30}[kind])
        air = noise(t,(4800 if kind!="C" else 2600,13200),seed+6)
        zing = sum(np.sin(t*tau*f) for f in (4135,5319,6177,7391,9839))
        return (air+.14*zing)*np.exp(-t*(6/t[-1]))*envelope(t,.002)
    assert kind == "G"
    t = clock(2.3)
    metal = sum(np.sin(angle(f*(1+.048*np.exp(-t/.16)))) * np.exp(-t*(1.45+.0018*f))
                for f in (292,417,588,780,879,1174,1468,1967,3160))
    return (metal*.25+.55*noise(t,(1500,8700),seed+9)*np.exp(-t*5.1))*envelope(t,.007,.15)


def compose(name):
    score = SCORES[name]
    lead, reply, harp = score.instruments.split()
    rng = np.random.default_rng(1200+score.bpm)
    beat = 60 / score.bpm
    size = round(96*beat*RATE)
    kit, band, vocal = [np.zeros((size,2)) for _ in range(3)]
    keys = score.harmony.replace(" ", "")
    phrases = score.melody.split()
    phrases[16:16] = phrases[:4]
    assert len(keys) == len(phrases) == 24 and all(len(s)==8 for s in phrases)

    def when(step):
        q = step/4
        offset = (q%1)*2
        return (q//1 + min(offset,1)*score.swing + max(0,offset-1)*(1-score.swing))*beat

    def put(track, step, source, gain, pan=0, human=.004):
        # Circular overlap-add includes the previous iteration's reverb and tails.
        at = round(RATE*(when(step)+rng.uniform(-human,human))) % size
        pair = np.sqrt([1-pan,1+pan])*gain*rng.uniform(.955,1.045)
        wave = np.outer(source,pair)
        n = min(size-at,len(wave))
        track[at:at+n] += wave[:n]
        track[:len(wave)-n] += wave[n:]

    def hit(step, kind, gain, pan=0):
        put(kit,step,percussion(kind,int(rng.integers(4))),gain,pan,0 if kind=="K" else .0035)

    def note(track, step, voice, midi, length, gain, pan=0):
        sec = when(step+length)-when(step)
        put(track,step,tone(voice,midi,round(sec,3)),gain,pan)

    for bar, (key, phrase) in enumerate(zip(keys, phrases)):
        block, turn = divmod(bar,4)
        root, *upper = CHORDS[key]
        base = bar*16
        solo = block == 2
        high = block in (3,4,5)
        end = turn == 3
        stop = end and block in (1,3,5)
        if bar in (0, 8, 16, 22):
            hit(base,"G",.35 if bar in (0,16) else .24,-.1)
        if turn == 0 and not solo:
            hit(base,"C",.14,.3)
        # Turnarounds leave room for the next attack. The fast drum figures
        # ramp towards the bar line without swallowing the bass and melody.
        def pattern(line, alt=None):
            idx = bar % 2 if alt is None else alt
            for i, c in enumerate(line.split()[idx]):
                if c != "." and not (stop and i>=12):
                    yield i,c
        for i,c in pattern(score.kicks):
            hit(base+i,"K",.79 if c=="X" else .55)
        for i,c in pattern(score.snare, int(high) if name=="aegis" else None):
            hit(base+i,"S",.42 if c=="X" else .13,-.04)
        for i,c in pattern(score.beat):
            gain = (.33 if c.isupper() else .205) * (1.18 if name in ("aegis","lizard") else .77)
            hit(base+i,c.upper(),gain,dict(L=-.25,M=.12,H=.34)[c.upper()])
        for i in range(0, 12 if stop else 16, 2):
            if solo and i%4==0: continue
            hit(base+i,"t" if i%8==6 else "h",.076 if i%4 else .047,.39)
            if (high or name=="thunder") and i%8==2:
                hit(base+i+1,"h",.032,-.28)
        if end:
            for j,kind in enumerate("HMSL" if stop else "HMS"):
                hit(base+j+12,kind,.23+j*.054,.39-.22*j)
        for i,c in pattern(score.bass):
            if c=="-": continue
            hold = min(4,1+len(re.match("-*",score.bass.split()[bar%2][i+1:])[0]))
            midi = root+dict(r=0,v=7,o=12)[c]
            note(band,base+i,"bass",midi,hold-.14,.49 if c=="r" else .375)
            if name=="thunder" or (high and name=="lizard"):
                note(band,base+i,"wire",midi+12,.64,.20,.08)
        # Open string voicing washes in behind the foreground; each return has
        # another center of gravity, from the dry riff to a full bowed section.
        if not solo or name in ("aegis","tide"):
            for j,midi in enumerate(upper):
                gain = .066 if not high else .091
                note(band,base+.09*j,"strings",midi,12 if stop else 15,gain,(j-1)*.62)
        for i,c in pattern(score.arp):
            j = int(c)-1
            pitch = upper[j%3]+12*(j//3)
            note(band,base+i,harp,pitch,.7,.182 if c in "14" else .157, -.49+.145*j)
        if name in ("knight","aegis") and block in (0,3,4,5):
            for i in ([0,3,6,8,12] if name=="knight" else [0,6,8]):
                if stop and i>=12: continue
                for j in (0,1):
                    note(band,base+i+.046*j,"horn",root+12+j*7,1.43,.096,.52-j*.85)
        # Written ornaments, slides and short answering figures, with the two
        # gale flutes trading sides, and the thunder octave jumping the pulse.
        voice = reply if solo or (name=="gale" and turn%2) else lead
        for m in re.finditer("[A-Za-z]-*",phrase):
            i = m.start()*2
            midi = NOTES[m[0][0]]
            dur = len(m[0])*2
            long = dur>=4
            instrument = "flute" if name=="gale" and solo else voice
            amt = {"horn":.365,"flute":.346,"chip":.374,"bow":.401,"pipa":.51}[instrument]
            pan = (-.31 if turn%2==0 else .31) if name=="gale" else -.06
            if long and instrument in ("bow","flute","pipa") and i in (0,8):
                note(vocal,base+i-.42,instrument,midi-2,.48,amt*.56,pan)
            note(vocal,base+i,instrument,midi,dur-.23,amt*(1 if long else .89),pan)
            if instrument == "pipa" and long:
                for j in np.arange(.67,dur-.4,.67):
                    note(vocal,base+i+j,instrument,midi,.45,amt*.41,pan)
            if (high or (turn==3 and block==0)) and (long or block==4):
                twin = "horn" if lead!="horn" else "bow"
                note(vocal,base+i+.10,twin,midi-12,dur-.34,.17,.21)
            if name=="gale" and long:
                note(vocal,base+i+1.15,"flute",midi-12,dur-.94,.14,-pan)
            if block==4 and turn in (0,2):
                note(vocal,base+i,"glass",midi+12,.82,.135,.46)
        if end and not stop:
            for j,midi in enumerate([62,65,67,69,72,74,77,79]):
                note(vocal,base+11.5+j*.55,"pipa",midi,.45,.175,-.65+j*.18)
    # Tempo-synced echoes and a finite room, both wrapped at the loop seam.
    wet = band*.55 + vocal + kit*.27
    for i in (0,1):
        t = clock(.93)
        impulse = noise(t,(310,5850),813+i)*np.exp(-7*t)*envelope(t,.034,.16)
        impulse /= np.sqrt(np.sum(impulse**2))
        room = signal.fftconvolve(wet[:,i],impulse)
        room[:len(room)-size] += room[size:]
        band[:,i] += .21*room[:size]
    delay = round(RATE*beat*(.67 if name=="tide" else .75))
    band += np.roll(vocal[:,::-1],delay,axis=0)*(.16 if name in ("tide","gale") else .096)
    mix = kit + band + vocal
    # Filter a prefix of the previous iteration to preserve the filter state.
    wave = np.vstack((mix[-RATE//4:],mix))
    hp = signal.butter(2,39,fs=RATE,btype="highpass",output="sos")
    wave = signal.sosfilt(hp,wave,axis=0)[-size:]
    wave = np.tanh(.84*wave)
    # Vorbis overlaps blocks of different lengths at the file boundary.
    # Join near zero for decoders which pad the last block by a few samples.
    wave *= envelope(clock(size/RATE),.002,.003)[:,None]
    tone.cache_clear()
    return wave


def loudness(source, data=None):
    output = subprocess.run(["ffmpeg","-hide_banner","-nostats","-loglevel","info",*source,
                             "-af","ebur128=peak=true","-f","null","-"],
                            input=data, capture_output=True,check=True)
    summary = output.stderr.decode().split("Summary:")[-1]
    return tuple(float(re.search(label+r":\s+([-0-9.]+)",summary)[1]) for label in ("I","Peak"))


def write(name):
    wave = compose(name)
    raw = ["-f","f32le","-ar",str(RATE),"-ac","2","-i","pipe:0"]
    target = DEST / (name+".ogg")
    lufs, peak = loudness(raw,wave.astype("<f4").tobytes())
    gain = min(-16.5-lufs,-2.6-peak)
    for _ in range(3):
        subprocess.run(["ffmpeg","-v","error","-y",*raw,"-c:a","libvorbis","-q:a","2.3",
                        "-fflags","+bitexact","-flags:a","+bitexact",str(target)],
                       input=(wave*10**(gain/20)).astype("<f4").tobytes(), check=True)
        lufs, peak = loudness(["-i",str(target)])
        if peak<=-1 and abs(lufs+16.5)<.8: break
        gain += min(-16.5-lufs,-1.45-peak)
    print(f"{name:8s} {len(wave)/RATE:.2f} s {lufs:.1f} LUFS {peak:.1f} dBTP {target.stat().st_size//1024} KiB",flush=True)
    assert peak<=-1 and abs(lufs+16.5)<=1


if __name__ == "__main__":
    DEST.mkdir(exist_ok=True,parents=True)
    for theme in sys.argv[1:] or SCORES:
        write(theme)
