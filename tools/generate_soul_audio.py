"""Rogge • Soul Crossing — a 4.25 s original stereo effects score.
Rebuild with Python 3, NumPy and SciPy. No samples or downloaded assets.
Timing is absolute (seconds); the two voices trade stereo sides in flight.
"""
from pathlib import Path
import numpy as np
from scipy import signal
from scipy.io import wavfile

RATE = 32000
DURATION = 4.25
N = int(DURATION * RATE)
rng = np.random.default_rng(80419)
direct = np.zeros((N, 2))
room = np.zeros_like(direct)
TAU = 2*np.pi

def clock(duration):
    return np.arange(round(RATE * duration)) / RATE

def ease(q):
    q = np.clip(q, 0, 1)
    return q*q*(3 - 2*q)

def smooth(t, onset, fall):
    return ease(t/onset) * ease((t[-1]-t)/fall)

def trace(t, points):
    return np.interp(t, *zip(*points))

def filt(y, band, kind='bandpass', order=2):
    return signal.sosfilt(signal.butter(order, band, btype=kind, fs=RATE, output='sos'),y,axis=0)

def noise(t, lo, hi):
    x = filt(rng.standard_normal(t.size), [lo,hi], order=3)
    return x / np.std(x)

def wave(t, hz, shape='silk', pm=0.0):
    # Slight odd/even overtones suggest a wavetable synth. No harsh square edges.
    p = np.cumsum(np.broadcast_to(hz,t.shape)) * TAU/RATE + pm
    y = np.sin(p)
    if shape=='reed':
        y += .34*np.sin(2*p+.15) + .17*np.sin(3*p) + .075*np.sin(5*p)
    elif shape=='plum':
        y += .24*np.sin(2*p) - .10*np.sin(3*p) + .055*np.sin(4*p)
    elif shape=='chip':
        y += .19*np.sin(3*p) + .087*np.sin(5*p)
    return y

def place(start, x, strength, pan=0., wet=.18):
    i = round(start * RATE)
    n = min(x.size, N-i)
    if n <= 0: return
    # Eased equal-power panning; leave a strong mono-compatible centre.
    a = (1+np.broadcast_to(pan, x.shape)[:n])*np.pi/4
    z = (x[:n]*strength)[:,None]*np.column_stack((np.cos(a),np.sin(a)))
    direct[i:i+n] += z
    room[i:i+n] += z * wet

def ping(at, hz, amp, pan, life=.32, bell=False):
    t = clock(life)
    front = np.exp(-5*t/life)
    y = wave(t, hz * (1+.012*np.exp(-t*120)))
    if bell:
        y += .29*np.exp(-14*t)*wave(t,hz*2.006)
        y += .12*np.exp(-27*t)*wave(t,hz*3.02)
        y += .07*np.exp(-40*t)*wave(t,min(hz*4.72,11900))
    place(at,y*smooth(t,.003,.020)*front,amp,pan,.52)

def brush(at, length, peak, lo, hi, amp, pan, flutter=0):
    t = clock(length)
    curve = smooth(t,peak,length-peak)**1.55
    if flutter:
        curve *= .85+.15*np.sin(TAU*flutter*t)
    place(at,curve*noise(t,lo,hi),amp,pan,.22)

# The lake. Soft stereo surf and a resonant low hollow behind the action.
for sign in [-1,1]:
    t = clock(DURATION)
    air = .014*noise(t,280,1270)+.004*noise(t,1850,4300)
    air *= .82 + .18*np.sin(TAU*.71*t+2.3*sign)
    air += .017*noise(t,88,320)
    place(0,air*smooth(t,.29,.91),1.,sign*.91,.06)
    for at in [.11,1.39,2.73]:
        brush(at+rng.uniform(0,.22),.76,.25,420,1650,.012,.75*sign)
for at,hz in [(0.10,540),(.17,731),(.255,463)]:
    t=clock(.070)
    place(at,wave(t,hz*(1+2.2*t))*np.exp(-t*65)*smooth(t,.005,.01),.028,-.72,.44)

# A light startled squeak at left and a heavier hollow answer at right.
for at,base,side,size in [(.38,617.34,-.63,1.),(.51,295.,.63,1.13)]:
    brush(at-.021,.094,.029,650,4200,.053,side)
    t=clock(.183*size)
    u=t/size
    f=base*trace(u,[(0,.8),(.017,1.1),(.037,.92),(.074,1.77),(.085,1.93),(.145,1.81),(.18,1.79)])
    f *= 1+.009*np.sin(2*np.pi*31*t)
    gate=smooth(t,.005,.035)*(.48+.52*ease((u-.036)/.018))*(1-.59*ease((u-.093)/.058))
    x=wave(t,f,'chip' if side<0 else 'reed',.10*wave(t,2.03*f))
    place(at,gate*x,.232,side,.20)
    ping(at+.078*size,base*3.73,.066,side,.133)
    for k in range(4):
        v=clock(.044)
        f=base*(.9-.067*k)*(1-.32*ease(v/.04))
        place(at+.139+k*.039,wave(v,f,'plum')*smooth(v,.002,.041),.103-.013*k,side+(-1)**k*.065,.14)
        brush(at+.138+k*.039,.039,.007,1100,2700,.029,side)
# Both phantoms stretch out of the bodies. A rising, lightly modulated suction.
for offset,side,root in [(1.21,-.61,740.),(1.31,.61,493.88)]:
    length=offset-.78
    t=clock(length)
    u=t/length
    level=(.16+.84*u**1.6)*smooth(t,.09,.019)
    f=root*(.16+.22*u+.59*u**3 + .018*np.sin(TAU*(6*t+7*t*t)))
    shimmer = .34*wave(t,2.004*f) + wave(t,f,'plum')
    breath = .57*noise(t,460,2150)*(.3+.7*u)+.58*noise(t,96,470)
    place(.78, level*(shimmer+.47*breath),.145,side,.24)
    brush(offset-.165,.189,.151,1480,5500,.051,side)
    # Quick release, rubbery overshoot, then a little glint.
    v=clock(.268)
    bend=1+1.71*np.exp(-v*20)*np.cos(2*np.pi*(9*v+13*v*v))
    tone=wave(v,root*bend,'plum',.31*np.sin(2*np.pi*root*1.5*v)*np.exp(-v*44))
    place(offset,tone*smooth(v,.002,.07)*np.exp(-14*v),.32,side,.37)
    place(offset,wave(v,80+215*np.exp(-65*v),'reed')*smooth(v,.002,.05)*np.exp(-26*v),.275,side,.06)
    brush(offset-.005,.057,.007,720,6200,.079,side)
    ping(offset+.026,root*2,.124,side,.43,True)

# A meteor burns across the sky, high right to low left.
t=clock(1.65)
pan=.94-1.88*ease(t/1.59)
approach=smooth(t,.96,.68)**1.5
whistle=wave(t,1800-1170*ease((t-.35)/1.1)+7*np.sin(23*t),pm=.27*noise(t,60,260))
meteor=.023*whistle + .037*noise(t,580,2820)+.018*noise(t,3300,7200)
meteor += .071*noise(t,78,332)*ease((t-.55)/.56)
place(1.0,meteor*approach,1.,pan,.35)
for _ in range(42):
    sec=rng.uniform(.07,1.61)
    brush(1+sec,.029,.005,1400,7050,rng.uniform(.005,.033)*np.sin(sec/1.65*np.pi),pan[round(RATE*sec)])
# Independent, tuned voices weave in different registers. At the crossing each
# has its own harmonic fingerprint and side on the way into the opposite body.
for at,hit,start_side,root in [(1.21,2.91,-1,740.),(1.31,3.05,1,493.88)]:
    t=clock(hit-at)
    u=t/(hit-at)
    center=2.13-at
    pan=.67*start_side*(1-2*ease((t-center+.59)/1.18))
    pan+=start_side*.07*np.sin(2*np.pi*u*3)
    curve=trace(t,[(0,.98),(.155,1),(.35,.93),(.53,1.11),(center,1.334),(center+.195,1.26),(center+.38,1.11),(hit-at-.21,1.23),(hit-at,.55)])
    f=root*curve*(1+.007*np.sin(2*np.pi*t*6))
    tone=wave(t,f)+.25*wave(t,2.003*f)+.13*wave(t,3*f)
    level=(.055+.019*np.sin(2*np.pi*u*4)+.037*u**5)*smooth(t,.098,.043)
    place(at,tone*level,1.,pan,.53)
    swell=.015*noise(t,380,1350)+.006*noise(t,2400,8500)
    place(at,swell*smooth(t,.41,.29),1.,pan,.34)
    for i in range(10):
        offset=(i+1)*.123+rng.uniform(-.02,.021)
        pitch=root*rng.choice([1.,1.334,1.5,2.,2.667])
        ping(at+offset,pitch,rng.uniform(.021,.057),pan[round(RATE*offset)],.16)
# Crossing-flash: a restrained glassy chord, spark cracks and warm undertone.
brush(1.86,.39,.269,1480,6200,.059,0.)
brush(1.99,.31,.145,100,460,.091,0.)
for i,hz in enumerate([987.77,1479.98,1975.53,2349.32]):
    ping(2.13+i*.021,hz,.175/(1+.42*i),(-1)**i*(.06+.19*i),.69,True)
# Injection, rebound. The bass and sharp edge coincide with each impact.
for hit,side,base in [(2.91,.61,120.),(3.05,-.61,161.)]:
    t=clock(.32)
    f=780*(1-.72*ease(t/.32))
    lead=wave(t,f,'chip')*.068+noise(t,190,990)*.084+noise(t,1010,4200)*.044
    place(hit-.32,lead*smooth(t,.305,.015)**1.5,1.,side,.17)
    t=clock(.44)
    f=base*(.62+1.86*np.exp(-t*39))
    body=(wave(t,f,'reed')+.15*wave(t,2.03*f))*smooth(t,.002,.067)*np.exp(-14*t)
    place(hit,body,.53,side*.61,.13)
    spring=base*3.04*(1-.58*np.exp(-t*9)*np.sin(2*np.pi*10*t)+1.4*np.exp(-92*t))
    place(hit,wave(t,spring,'plum')*np.exp(-10*t)*smooth(t,.002,.11),.237,side,.24)
    brush(hit-.007,.105,.01,475,4600,.126,side)
    ping(hit+.01,base*7.34,.124,side,.31,True)
    for i in range(3):
        u=clock(.081)
        kick=wave(u,base*(.9+.48*i+u*6),'plum')*np.exp(-26*u)*smooth(u,.004,.033)
        place(hit+.123+.081*i,kick,.151*(.65**i),side,.16)
# Short sparkle after the last rebound. The remaining air dies before gameplay.
for hz,spread,amp,lag in [(293.665,.07,.108,0.),(440.,-.18,.086,0.),(740.,.4,.098,.026),(987.76,-.52,.076,.06),(1174.66,.48,.085,.097),(1760.,-.21,.077,.121)]:
    ping(3.45+lag,hz,amp,spread,.66,True)
brush(3.31,.74,.168,1750,5350,.022,0.)

# A lake-scale space with quick early reflections; the impacts stay dry and present.
tail=np.zeros_like(room)
for channel in range(2):
    t=clock(.72)
    ir=rng.standard_normal(t.size)*np.exp(-8*t)*ease((t-.026)/.035)
    ir=filt(ir,[145,5300])
    ir/=np.linalg.norm(ir)
    for delay,weight in [(.022,.4),(.047,.28),(.074,.22),(.103,.17)]:
        ir[round((delay+rng.uniform(-.005,.006))*RATE)]+=weight
    tail[:,channel]=signal.fftconvolve(ir,.80*room[:,channel]+.48*room[:,1-channel])[:N]
mix=filt(direct+.78*tail,[38,12700])
mix*=smooth(clock(DURATION),.035,.43)[:,None]
# A soft crest limiter at the two largest impacts. Retain headroom and avoid pumping.
mix=np.tanh(mix*1.8)
mix*=.765/np.max(np.abs(mix))
mix[round(RATE*4.22):]=0.
out=Path(__file__).resolve().parents[1]/'assest/reversal/soul_crossing.wav'
wavfile.write(out,RATE,np.round(mix*32767).astype('<i2'))
print(out.name, 'seconds',len(mix)/RATE,'peak dBFS',20*np.log10(np.max(abs(mix))))
print('rms dBFS',20*np.log10(np.sqrt(np.mean(mix**2,axis=0))),'correlation',np.corrcoef(mix.T)[0,1])
for a,b in zip([0,.38,.51,.78,1.21,1.31,1.6,2.13,2.4,2.91,3.05,3.45,4],[.38,.51,.78,1.21,1.31,1.6,2.13,2.4,2.91,3.05,3.45,4,4.25]):
    clip=mix[round(RATE*a):round(RATE*b)]
    print(f'{a:.2f}-{b:.2f} RMS',np.round(10*np.log10(np.mean(clip**2,axis=0)),1),'peak',round(20*np.log10(np.max(abs(clip))),1))
