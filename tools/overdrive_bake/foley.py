"""Bake original 24 kHz mono sounds. Run with NumPy and SciPy."""
import numpy as np
from scipy.signal import butter, sosfilt, resample_poly
from scipy.io.wavfile import write
from pathlib import Path
sr=48000
R=np.random.default_rng(901184)
pi=np.pi
def low(x,h,n=2):
 return sosfilt(butter(n,h,btype='low',fs=sr,output='sos'),x)
def hi(x,l,n=2):
 return sosfilt(butter(n,l,btype='high',fs=sr,output='sos'),x)
def wind(t,l,h,n=2):
 s=low(hi(R.normal(0,1,len(t)),l,n),h,n)
 return s/(np.std(s)+1e-7)
def phase(t,f):return np.cumsum(np.broadcast_to(f,t.shape))*2*pi/sr
def wave(t,f,p=0):return np.sin(phase(t,f)+p)
def smooth(v):v=np.clip(v,0,1);return v*v*(3-2*v)
def sh(t,a,b):return smooth((t-a)/(b-a))
def arc(t,a,d):return (1-np.exp(-t/a))*np.exp(-t/d)
def mix(s,d,w,fun,r=.008):
 a=round(s*sr); l=min(round(d*sr),len(track)-a)
 t=np.arange(l)/sr
 y=fun(t)
 track[a:a+l]+=y*w*sh(t,l/sr,max(0,l/sr-r))
def ping(s,f,w,d=.21,att=.0013,mat='bright'):
 def tone(t):
  if mat=='bright':
   return sum(a*wave(t,f*k*(1+.002*np.sin(t*34)))*arc(t,att,d/(1+.65*i)) for i,(k,a) in enumerate([(1,1),(2.003,.24),(3.996,.12),(5.115,.043)]))
  return sum(a*wave(t,f*k*(1+.026*np.exp(-t/.008)),p)*arc(t,att,d/(1+i*.35)) for i,(k,a,p) in enumerate([(1,1,.08),(1.67,.58,.21),(2.172,.42,.6),(3.813,.26,.11),(5.37,.17,.25),(8.76,.07,1.6)]))
 mix(s,d*5,w,tone)
def impact(s,vol,scale=1,body=1):
 # Coupled armor thud, chassis resonance, bright joint tick.
 def pulse(t):
  b=t*scale
  a=arc(b,.00027,.024)
  return a*(.4*wind(t,320,1750)+.215*wind(t,1800,4100)*np.exp(-b/.006))+.66*wave(t,scale*(106+164*np.exp(-b*102)))*arc(b,.0008,.044)*body
 mix(s,.31/scale,vol,pulse)
 ping(s+.0004,236*scale,.19*vol,.043/scale,.0007,'iron')
 ping(s+.003,506*scale,.086*vol,.034/scale,.0006,'iron')
def twang(s,vol,f,k):
 # Charged spring pitch zipper, followed by damped torque.
 def spring(t):
  p=phase(t,f*(.64+.95*np.exp(-t*24)+.36*np.sin(t*79)*np.exp(-t*18)))
  tone=np.sin(p+.66*np.sin(p*2.03)+.35*np.sin(p*3.03)*np.exp(-t*42))
  return (tone+.22*wave(t,f*1.97*(1-.41*np.exp(-t*15))))*arc(t,.001,.048)*(.66+.34*np.cos(t*k))
 mix(s,.232,vol,spring)
def crackle(s,vol,f=.97,length=.09):
 def spark(t):
  n=wind(t,550*f,4900*f)
  p=phase(t,f*(190+1350*np.exp(-52*t)+710*np.exp(-182*t)))
  return (np.tanh(.95*n)*.71+.32*np.sin(p+.73*np.sin(p*3.1)))*arc(t,.00012,length*.21)*(.4+.6*(np.cos(t*495)**2))
 mix(s,length,vol,spark,.002)
def writeclip(name,target):
 # Small room reflections, no long delay between cuts.
 y=track.copy()
 for lag,gain in [(0.0167,.086),(.028,-.055),(.049,.082),(.067,.054),(.084,.038),(.107,-.021),(.149,.019)]:
  a=round(lag*sr); y[a:]+=low(track[:-a],4200)*gain
 y=hi(low(y,7000),40)
 y*=sh(np.arange(len(y))/sr,len(y)/sr,len(y)/sr-.065)
 y=np.tanh(y/np.max(abs(y))*1.68)
 y/=np.max(abs(y))
 y*=10**(target/20)
 # Short, retriggerable grid attacks. Preserve the full board timeline.
 if name.startswith('terrain_'):
  y=y[:round(sr*.235)]
  y*=sh(np.arange(len(y))/sr,.235,.195)
 out = Path(__file__).resolve().parents[2]/'assest'/'sounds'/(name+'.wav')
 write(out,24000,np.rint(resample_poly(y,1,2)*32767).astype('<i2'))

def bake(electric_only=False):
 global track, R
 R=np.random.default_rng(901184)
 # Electric grid: three broken surges and a deflating release.
 track=np.zeros(round(sr*1.5))
 crackle(0,1.12,1.04,.093)
 mix(0,.097,.54,lambda t:wave(t,98+440*np.exp(-t/.015))*arc(t,.00063,.029))
 for i,(s,f,d,v) in enumerate([(0,425,.13,.86),(.134,261,.092,.56),(.229,412,.066,.52),(.316,607,.142,.88),(.482,308,.081,.55),(.575,395,.055,.59),(.652,522,.137,.85),(.797,311,.093,.6),(.91,403,.087,.59)]):
  def surge(t):
   p=phase(t,f*(.61+.64*np.exp(-t*23)+.16*wave(t,31)+.064*wave(t,74)+.033*wind(t,33,88)))
   b=np.tanh(2.85*np.sin(p+1.15*np.sin(p*1.99)+.28*np.sin(p*4.021)))
   n=wind(t,510,3000)
   gate=(.23+.77*(.5+.5*wave(t,37+23*wave(t,13)))**.75)
   return (.27*b+.17*n+.09*wave(t,139+32*wave(t,79)))*gate*arc(t,.001,d*.69)
  mix(s,d,v,surge,.01)
  for q in range(2):
   crackle(s+q*.055,v*R.uniform(.21,.37),R.uniform(.68,1.16),R.uniform(.015,.049))
 for s,f in [(.042,466),(.317,654),(.653,553)]:twang(s,.24,f,119)
 mix(.039,.97,.035,lambda t:np.tanh(2.4*wave(t,94+6*wave(t,16)))*(.68+.32*wave(t,24))*sh(t,0,.025))
 crackle(.982,.48,.87,.062)
 mix(.985,.227,.141,lambda t:wave(t,104+743*np.exp(-t/.036))*arc(t,.0017,.044))
 ping(1.013,876,.063,.067)
 writeclip('terrain_electric_player',-5.5)
 # Short answer on a conducted strike, deliberately less bass.
 track=np.zeros(round(sr*.4))
 crackle(.0,.43,1.07,.051)
 mix(.0,.127,.18,lambda t:wave(t,352+616*np.exp(-t*23),.6*wave(t,760))*arc(t,.0009,.025))
 crackle(.036,.20,.75,.032)
 ping(.043,1050,.081,.054)
 ping(.062,1570,.026,.029)
 writeclip('terrain_electric',-7.0)
 if electric_only: return
 # Boarding. Foot halo, vertical rush, paired piston landing, actuators, jump, seal, igniter.
 track=np.zeros(round(3.96*sr))
 ping(.05,440,.136,.151,.002)
 ping(.111,659.25,.131,.169,.002)
 ping(.182,880,.12,.16,.002)
 ping(.249,1318.5,.064,.147,.004)
 mix(.055,.58,.116,lambda t:arc(t,.104,.27)*(wave(t,146+82*sh(t,0,.36))+.35*wave(t,441)+.18*wind(t,370,1600))*sh(t,.58,.39))
 def fall(t):
  k=sh(t,0,.54)
  g=.05+.95*(t/.55)**1.68
  air=wind(t,168,585)*.155+wind(t,1050,2280)*.088+wind(t,3400,6300)*.03
  eng=wave(t,113+90*k)*.246+wave(t,850-582*k)*.166+wave(t,1250-830*k)*.047
  return g*((.65+.35*(.5+.5*wave(t,20+34*k)))*air+eng)*sh(t,0,.09)
 mix(.548,.565,1.,fall,.024)
 for i,s in enumerate([.63,.792,.903,.979,1.03,1.067]):
  mix(s,.067,.022+.013*i,lambda t:(wind(t,200,800)*.43+wave(t,152+191*np.exp(-t*70))*.5)*arc(t,.001,.015))
 # Widen transient by staging a second heel plant 39ms later.
 impact(1.10,.97,.81)
 impact(1.139,.58,.96)
 mix(1.10,.63,.708,lambda t:wave(t,53+86*np.exp(-t/.018))*arc(t,.0024,.135))
 mix(1.105,.56,.292,lambda t:(.62*wind(t,66,227)+.21*wind(t,230,1110)+.135*wind(t,1000,3800))*arc(t,.0034,.132))
 ping(1.104,105,.201,.14,.0011,'iron')
 ping(1.148,364,.126,.083,.0018,'iron')
 impact(1.219,.27,1.62,.4)
 impact(1.307,.171,2.51,.4)
 for i in range(18):
  s=1.15+R.random()*.28
  impact(s,R.uniform(.015,.052),R.uniform(1.9,3.78),.24)
 def piston(s,d,up,power):
  def motor(t):
   h=sh(t,0,d*.81);f=220+254*(h if up else 1-h)
   gate=sh(t,0,.03)*sh(t,d,d*.77)
   return gate*(.26*wind(t,401,1617)+.19*wind(t,1622,4600)+.39*wave(t,f+.83*wave(t,50))+.16*wave(t,f*2.03))*(.87+.13*wave(t,29))
  mix(s,d,power,motor)
  for i in range(5):
   impact(s+.022+i*d*.18,power*.315,1.86,.25)
 piston(1.19,.221,False,.124)
 impact(1.442,.29,1.7,.41)
 piston(1.452,.314,True,.18)
 mix(1.458,.377,.135,lambda t:arc(t,.006,.115)*wind(t,1152,4600))
 impact(1.754,.227,1.27,.66)
 ping(1.778,659.25,.064,.074,.002)
 # Pilot foot release, rise, and catch.
 impact(1.982,.113,2.17,.33)
 mix(2.018,.17,.24,lambda t:wave(t,99+314*sh(t,0,.10))*arc(t,.0022,.041))
 mix(2.02,.39,.253,lambda t:(wind(t,360,1250)+.39*wind(t,1540,3220))*arc(t,.052,.109))
 mix(2.032,.326,.061,lambda t:wave(t,239+504*sh(t,0,.235))*sh(t,0,.039)*sh(t,.312,.14))
 impact(2.476,.285,1.21,.83)
 impact(2.513,.113,2.17,.5)
 piston(2.548,.203,False,.213)
 impact(2.734,.45,1.03,.74)
 impact(2.782,.327,1.48,.96)
 # Engine start with short boot chord.
 def boot(t):
  k=sh(t,.0,.415)
  return (wave(t,59+51*k)+.44*wave(t,118+102.2*k)+.2*wave(t,236+204*k)+.24*wind(t,85,402))*(.96+.04*wave(t,23))*sh(t,0,.167)*(.22+.78*sh(t,.625,.352))*sh(t,1.15,.655)
 mix(2.774,1.158,.217,boot)
 mix(2.824,.626,.087,lambda t:sh(t,.032,.31)*sh(t,.626,.3)*(wave(t,241+419*sh(t,0,.38))+.22*wind(t,1000,3200)))
 for s,f,v in [(3.007,440,.115),(3.069,659.25,.121),(3.129,880,.099),(3.156,1320,.045)]:
  ping(s,f,v,.139,.002)
 impact(3.108,.301,.88,1.22)
 mix(3.11,.604,.286,lambda t:wave(t,63+45*np.exp(-t/.038))*arc(t,.003,.116))
 mix(3.123,.495,.094,lambda t:wind(t,310,1350)*arc(t,.014,.113))
 writeclip('atlas_boarding',-3)

if __name__=='__main__':
 bake()
