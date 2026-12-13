"""ROGGE field score. Eight original 32-bar arrangements at 160 BPM.

Run with Python 3, NumPy, SciPy and FFmpeg (libvorbis). No sample files.
Each string contains four measures: digits extend a note in eighth notes,
upper-case letters play the second octave, '-' is a rest, s = C sharp.
The start and end bars leave space for the runtime's one-bar crossfade.
"""
from pathlib import Path
from functools import lru_cache
from math import tau
import sys, subprocess, re, json, hashlib
import numpy as np
from scipy import signal

OUT = Path(__file__).resolve().parents[1] / "assest/music/adventure"
SR = 32000
PULSE = 60 / 160 / 2
# Entry, rising answer, middle eight, cadence. Two distinct strains per
# section alternate solo voices and octave answers over an independent bass.
SCORES = {
"jianghu": ("江湖行","d b c d F c g d","b c d a b F g A",
 ("reed","flute","lute","horn"),
 ["d2 a g a3 f | g2 f d c2 d2 | f g a2 C2 a g | a4 -2 d f",
  "g2 a C D2 C a | g a g f d3 c | w2 c d f2 g f | d5 - a C",
  "D3 C a2 g f | g2 a C a3 g | f2 d f a2 g f | e4 -2 d e",
  "f a D2 C D2 a | C3 a g2 f e | d f g a C a g f | e3 s w2 c s"]),
"ruins": ("古堡夜行","d d b A g e A d","F c b a g d e A",
 ("bell","bow","keys","reed"),
 ["a3 - f2 e d | s2 d e d2 -2 | w2 d f e2 d c | s4 w2 -2",
  "g2 - d b2 a g | e2 g b a2 g f | e f e d s2 e2 | d5 - s d",
  "f3 g a2 C2 | E2 D C g3 - | f2 a b D2 C b | a3 g e2 -2",
  "g - d g b2 a g | a2 f d w2 c d | e2 b g f2 e d | s3 w s2 e2"]),
"tide": ("碧潮回响","b F c d b g c d","g c F b g a d d",
 ("flute","glass","lute","bow"),
 ["- f a C D3 C | a2 g f c3 - | - e g a C2 g e | d5 -2 d",
  "f3 g a2 - f | g2 b a g2 d f | e g C3 a g e | d4 - f a C",
  "D3 a b2 - g | C3 g a2 g e | f2 g a C3 a | f4 d2 -2",
  "g d g a b3 a | e2 a C E2 D C | D2 a g f2 a g | d6 -2"]),
"thunder": ("风雷疾驰","d c b A d F g A","b g d c b g A d",
 ("wire","reed","keys","horn"),
 ["d d - a d2 f g | c c - g c2 e g | d2 f3 d f a | s2 e s w2 -2",
  "a2 - d a g f d | f2 - c a C a f | b a g d g2 f e | s3 e w2 - s",
  "D2 - f D2 C a | b2 g d b a g f | a2 - d a2 f a | C2 g f e2 -2",
  "f d f a D2 C a | g2 d g b2 g d | e s e a G2 E S | D2 - a d3 -"]),
"gale": ("云上漫游","F c d b F c g A","b F g c d a b c",
 ("flute","reed","glass","bow"),
 ["a4 g f a C | G3 E C3 - | D2 C a f2 d f | b4 a2 -2",
  "a2 C F E2 C a | C2 g e g3 e | d g a b D2 b g | a5 -2 w",
  "d2 f d b3 a | C2 a g f2 - c | d2 g a b2 d f | g4 -2 e g",
  "a3 C D2 a f | E3 D C2 e g | f2 d f a2 D C | g4 c2 -2"]),
"ember": ("熔火行军","d d g A b c d A","g g d b F c A d",
 ("horn","wire","bow","reed"),
 ["d3 a g2 f d | a3 - d2 f2 | g3 d b2 a g | e2 s e a2 -2",
  "f3 d f2 b2 | g3 e g2 C2 | a2 a D C a f d | s4 -2 s e",
  "g2 d g b2 g d | D3 b g2 - f | a3 f d2 w d | f3 b a2 f2",
  "C3 a C2 F2 | E2 C g e2 g e | a2 s e a2 C S | D5 d2 -"]),
"daybreak": ("逐光冒险","F c g b F a g c","d b F c g b c F",
 ("lute","flute","reed","glass"),
 ["f g a2 C2 a f | g2 e c g2 - c | d2 g b a2 g d | f4 -2 d e",
  "f a C2 D2 C a | E3 C a2 -2 | b a g f d2 f g | e4 c2 -2",
  "d f a2 f2 g a | b2 a f d3 - | c f a C F2 E C | g3 e c3 -",
  "g2 d g b2 a g | f2 a b D2 C a | E2 C g a2 g e | f5 -2 c"]),
"banners": ("旌旗如风","d F b c g d A d","b c d F g b A d",
 ("horn","keys","flute","lute"),
 ["d2 - f a2 a C | F3 E C2 -2 | b2 - a f2 d f | e g C g e2 -2",
  "d2 g b D2 b a | a2 f a d2 w d | s2 e a g2 e s | d4 -2 w c",
  "d3 f b2 a f | e3 g C2 g e | d f a D F2 E D | C4 a2 -2",
  "b2 d g b2 D2 | f2 D b a2 f d | s e a2 S2 E S | D4 d2 -2"]),
}
PITCH = dict(zip("wc sdefgabC SDEFG".replace(" ",""),[57,60,61,62,64,65,67,69,70,72,73,74,76,77,79]))
# Chord tones for the 6-string dulcimer and lower string section.
CHORD = {"d":(38,3), "b":(34,4), "F":(41,4), "c":(36,4), "A":(33,4),
         "a":(33,3), "g":(31,3), "e":(40,3)}
# Syncopations place accents in different positions within a measure.
GROOVE = [
 ("x..x..x.x..x....","....x.......x...","x..x.xx.xx..x.x.",0),
 ("x.....x.x.......","....x......x....","x...x.x...x...x.",.12),
 ("x.....x...x.....","........x.....x.","x..x..x.x..x..x.",.30),
 ("x.x...x..x.x..x.","....x.......x...","x.x..xx.x.x.x.xx",0),
 ("x.....x....x....","........x.......","x...x..xx...x.x.",.08),
 ("x..x..x.x..x..x.","......x.......x.","x..x..x.x..x..x.",0),
 ("x...x..x..x.....","....x.......x...","x.x.x.x.x..xx.x.",.20),
 ("x..x....x.x...x.","....x....x..x...","x.x...x.x.x...x.",.06),
]
ARP = [(0,2,3,4,2,3,1,2),(0,2,1,2,3,4,1,2),(0,2,4,3,5,4,3,2),(0,3,2,3,1,2,0,4),
       (0,1,3,4,5,2,4,3),(0,2,0,3,2,1,4,2),(0,3,1,4,2,3,4,3),(0,2,4,1,3,4,2,3)]

def parse(line):
    out=[]
    for measure in line.split("|"):
        pos=0
        for token in measure.split():
            dur=int(token[1:] or 1)
            if token[0] != "-": out.append((pos,PITCH[token[0]],dur))
            pos += dur
        assert pos==8, measure
        yield out
        out=[]

def env(t, attack, release):
    return np.clip(t/attack,0,1)*np.clip((t[-1]-t)/release,0,1)

def filtered(t, rng, lo, hi):
    coeff=signal.butter(2,[lo,hi],fs=SR,btype="bandpass",output="sos")
    y=signal.sosfilt(coeff,rng.normal(size=len(t)))
    return y/(np.std(y)+1e-8)

@lru_cache(maxsize=512)
def note(kind, midi, ticks, variant=0):
    # A tick is a sixteenth. Attacks and release tails are independent of
    # gate length, so short double strokes still let the strings ring.
    rng=np.random.default_rng(7020 + 53*midi + 173*variant)
    freq=440*2**((midi-69)/12)
    length=ticks*PULSE/2
    t=np.arange(round(SR*(length+.05)))/SR
    sin=np.sin
    if kind in ("skin","rim","brush","wash","stick","clap"):
        n=filtered(t,rng,1600,10400)
        if kind in ("wash","brush"):
            z=n+.5*sum(sin(tau*t*freq*x) for x in [2.1,3.65,4.93,6.48])
            z*=np.exp(-t*(3.9 if kind=="wash" else 37))
        elif kind=="stick":
            z=(sin(tau*t*freq)+.7*sin(tau*t*freq*1.48)+.5*n)*np.exp(-t*47)
        else:
            ph=np.cumsum(tau*freq/SR*(1+.85*np.exp(-32*t)+2.1*np.exp(-235*t)))
            z=(sin(ph)+.5*sin(ph*1.58)*np.exp(-7*t)+.24*sin(ph*2.17))*np.exp(-9*t)
            z+=filtered(t,rng,270,3100)*np.exp(-t*63)*.53
            z+=n*np.exp(-t*16)*(.54 if kind=="clap" else .03)
        z*=env(t,.0009,.03)
    elif kind in ("lute","keys","glass","bell"):
        metal=kind in ("glass","bell")
        count=9 if not metal else 5
        bend=1+(.006 if metal else .024)*np.exp(-t/.018)
        p=np.cumsum(tau*freq/SR*bend)
        z=np.zeros(len(t))
        for i in range(1,count+1):
            part=(1,2.002,3.02,4.2,6.33)[i-1] if metal else i*(1+.00028*i*i)
            if part*freq>12500: continue
            weight=(.65+.35*sin(i*.84)) / i**(.94 if metal else .56)
            if kind=="keys" and i%2==0: weight*=.45
            z+=weight*sin(part*p+.22*i)*np.exp(-t*((1.45 if metal else 3.3)+i*1.55))
        z+=filtered(t,rng,1900,7800)*np.exp(-t*130)*(.06 if metal else .22)
        z*=env(t,.001,.07)
    else:
        attack={"reed":.019,"flute":.024,"wire":.007,"horn":.02,"bow":.056,"bass":.004,"cloud":.11}[kind]
        release=min(length*.35,.086 if kind in ("cloud","bow") else .059)
        swell=np.minimum(1,t*4)
        bend=(.005 if kind in ("bass","cloud") else .037)*np.exp(-t/.025)
        p=np.cumsum(tau*freq/SR*(1-bend+.0045*sin(tau*t*(5.13+.12*variant))*swell))
        if kind=="flute":
            z=sin(p+.14*sin(2*p))+.21*sin(p*2+.4)+.08*sin(p*3)+filtered(t,rng,2300,6200)*(.041+.105*np.exp(-t*27))
        elif kind=="bass":
            z=np.tanh(1.5*(sin(p)+.36*sin(2*p)+.16*sin(3*p)*np.exp(-t*8)))*np.exp(-t*1.9)
        elif kind=="wire":
            z=sin(p+.6*sin(p*2)*np.exp(-t*6))+.24*sin(2*p)+.17*sin(4*p)
            z=np.tanh(2*z)*(.68+.32*np.exp(-t*10))
        else:
            z=0
            for detune in [-.003,.003]:
                q=p*(1+detune)
                if kind=="reed": z+=sin(q+.31*sin(q))+.28*sin(q*2)+.21*sin(q*3)*np.exp(-t*2)+.08*sin(q*5)
                if kind=="bow": z+=sum(sin(q*i+.21*i)/i**1.36 for i in range(1,9))
                if kind=="horn": z+=np.tanh(1.85*sin(q)+.6*sin(q*2)-.21*sin(q*3))+.12*sin(q*2)
                if kind=="cloud": z+=sin(q)+.23*sin(q*2)+.14*sin(q*3)
            z*=.85+.15*sin(np.pi*t/length)
        z*=env(t,min(attack,length*.37),release)
    return (z/(np.percentile(abs(z),99.98)+1e-8)).astype('f')

def arrange(index, score):
    title,first,second,voices,lines=score
    drums,snare,hats,swing=GROOVE[index]
    rng=np.random.default_rng(index+1937)
    song=np.zeros((SR*48,2))
    def add(beat,kind,midi,ticks,gain,pan=0,variant=0):
        voice=note(kind,midi,ticks,variant)
        start=max(0,round(SR*PULSE*(beat + (.45*swing if beat%2==1 else 0))))
        dest=song[start:start+len(voice)]
        dest+=np.outer(voice[:len(dest)]*gain,np.sqrt([1-pan,1+pan]))
    bars=list(bar for line in lines for bar in parse(line))
    for n in range(32):
        section=n//8
        bar=n%8
        t=n*8
        root,third=CHORD[(first if section%2==0 else second).split()[bar]]
        fifth=6 if root==40 else 7
        chord=np.array([0,third,fifth,12,12+third,12+fifth])+root+12
        mode=2 if section==2 and bar<4 else (0 if section==0 and bar<2 else 1)
        # Every theme keeps its own cadence. The last eight change registers,
        # with low answers and a full ensemble return in the final four.
        melody=bars[bar+8*(section%2)]
        lead=voices[(section+int(bar>=4))%4]
        if section==3 and bar>=4: lead=voices[0]
        for j,(pos,pitch,span) in enumerate(melody):
            octave=12 if lead in ["flute","bell","glass"] and pitch<=79 else 0
            if lead=="flute" and index in (2,4): octave=0
            a=.42 if lead in ["lute","keys","glass","bell"] else .28
            if octave: a*=.77
            if span>=3 and section!=0 and j==0:
                add(t+pos-.30,'lute',pitch-2,3,.125,-.18)
            gate=span*2-(1 if span>=3 and lead=="wire" else 0)
            add(t+pos,lead,pitch+octave,max(gate,6) if lead in ["glass","bell","lute","keys"] else gate,
                a*(.86 if j%2 else 1),-.11+(bar%2)*.08,bar%3)
            if section==3 and (span>=2 or pos==0):
                add(t+pos+.02,"bow" if index!=3 else "reed",pitch-12,gate,.175,.23)
            if section==2 and (j%2==1 or span>=2):
                add(t+pos+.03,"keys",pitch,5,.16,-.38)
        # Melodic replies use the open ends of phrases.
        if bar%2==1:
            for i,tone in enumerate([1,2,3,4] if bar==3 else [4,3,2,1]):
                add(t+6+.46*i,'glass' if index in (1,2,4) else 'lute',int(chord[tone])+12,6,.142,.44-i*.20)
        if section in [1,3] or mode==2:
            for i in [0,1,2]:
                add(t+.034*i,"cloud",int(chord[i]),16,.091,(-.61,.52,.24)[i],i)
        # Displaced strokes of a second string instrument. More silence during
        # flute phrases, tremolo into the next bar at the end of a cadence.
        for i,step in enumerate(ARP[index]):
            if mode==2 and i%2: continue
            if i==0 or (index in (2,4) and i==3):
                for s in range(3): add(t+i+.046*s,'lute',int(chord[s]),7,.122,-.56+.12*s)
            elif (i+bar)%4!=0:
                add(t+i,'keys' if index in (1,5,7) else 'lute',int(chord[step]),7,
                    (.132 if i%2 else .167)*rng.uniform(.85,1.04),.35 if i%2 else -.45)
        if bar in (3,7) and section!=0:
            for i in range(6): add(t+6.5+i*.19,'lute',int(chord[i])+12,3,.082+i*.014,-.68+.21*i)
        # Bass variations follow the kick without tracing every ornament.
        pattern=[(0,0,5),(3,fifth,2),(4,12,2),(6,0,3)]
        if index in [2,4]: pattern=[(0,0,6),(4,fifth,3),(6,12,3)]
        if index in [1,5,7]: pattern=[(0,0,5),(3,12,2),(4,fifth,5),(7,0,2)]
        if mode==2: pattern=[(0,0,10),(6,fifth,3)]
        for pos,offset,length in pattern:
            add(t+pos,"bass",root+offset,length,.36 if offset==0 else .246)
        if mode!=2 and n!=31:
            for i in range(16):
                at=t+i/2
                if drums[i]=='x':
                    add(at,"skin",34 if index in [3,5] else 37,6,.69 if i in (0,8) else .445,0,i%3)
                if snare[i]=='x':
                    add(at,"clap" if index in (3,6,7) else "rim",50,5,.32,.15,i%3)
                    add(at+.03,"stick",77,3,.176,-.36)
                if hats[i]=='x' and mode:
                    add(at,"brush",88,2,rng.uniform(.071,.134),-.4 if i%4 else .49,i%3)
        else:
            add(t,'skin',36,6,.59)
            add(t+4,'stick',72,3,.159,.36)
        if bar in [3,7] and n!=31:
            for j in range(3 if bar==3 else 5):
                add(t+5.5+j*.5,"rim",54-j*2,4,.15+.066*j,-.55+.24*j)
        if bar==0:
            add(t,"wash",83,16,.14,.41)
            if section in (0,3):
                for j in range(5):
                    add(t+.064*j,"lute",int(chord[j]),8,.186,-.6+.3*j)
    dry=signal.sosfilt(signal.butter(2,42,"highpass",fs=SR,output="sos"),song,axis=0)
    for i in (0,1):
        # Small wooden hall, crossed early reflections and tempo delay.
        t=np.arange(int(SR*.86))/SR
        ir=rng.normal(size=len(t))*np.exp(-t*6.1)*(1-np.exp(-t*135))
        ir=signal.sosfilt(signal.butter(2,5100,fs=SR,output='sos'),ir)
        ir=ir/np.linalg.norm(ir)*.122
        for ms,amp in [(21,.12),(39,.10),(72,.085),(281,.074),(562,.038)]:
            ir[round((ms+i*4)*SR/1000)]+=amp
        song[:,i]=dry[:,i]+signal.fftconvolve(dry[:,1-i],ir)[:len(dry)]
    song=np.tanh(song*1.13)
    song*=env(np.arange(len(song))/SR,.003,.195)[:,None]
    return song

def render(name):
    index=list(SCORES).index(name)
    score=SCORES[name]
    song=arrange(index,score)
    raw=['-f','f32le','-ar',str(SR),'-ac','2','-i','-']
    def loudness(args, data=None):
        report=subprocess.run(['ffmpeg','-hide_banner','-nostats',*args,'-af','ebur128=peak=true','-f','null','-'],
                              input=data,stderr=subprocess.PIPE,check=True).stderr.decode().split('Summary:')[-1]
        return tuple(float(re.search(key+r':\s+(-?[.0-9]+)',report)[1]) for key in ('I','Peak'))
    level,peak=loudness(raw,song.astype('<f4').tobytes())
    gain=min(-17.0-level,-1.75-peak)
    path=OUT/(name+'.ogg')
    cmd=['ffmpeg','-loglevel','error','-y',*raw,'-map_metadata','-1','-c:a','libvorbis','-q:a','3.3',
         '-fflags','+bitexact','-metadata','title='+score[0],'-metadata','artist=ROGGE',str(path)]
    subprocess.run(cmd,input=(song*10**(gain/20)).astype('<f4').tobytes(),check=True)
    print(name,loudness(['-i',str(path)]),path.stat().st_size,flush=True)

if __name__=='__main__':
    for score in SCORES.values():
        for part in score[-1]: assert len(list(parse(part)))==4
    for name in (sys.argv[1:] or SCORES): render(name)
    catalog=[]
    for i,(name,score) in enumerate(SCORES.items()):
        data=(OUT/(name+'.ogg')).read_bytes()
        catalog.append(dict(id=name,title=score[0],stage=i+1 if i<6 else 0,bpm=160,seconds=48.0,
                            bytes=len(data),sha256=hashlib.sha256(data).hexdigest()))
    (OUT/'catalog.json').write_text(json.dumps(catalog,ensure_ascii=False,indent=2)+'\n')
