// A quiet plucked pentatonic pattern and separate, short feedback cues.
const {master,music:musicGain,sfx} = parent.RoggeLantern.config;
let audio=null,bus,enabled=true,total=0,level=sfx;
window.addEventListener('pagehide',()=>{audio?.close().catch(()=>{});});
export function sound(on){
  enabled=on;
  if(!enabled && !audio)return;
  try{
    if(!audio){
      audio=new (window.AudioContext||window.webkitAudioContext)();
      bus=audio.createGain();bus.gain.value=.2*master;bus.connect(audio.destination);
    }
    if(audio.state==='suspended')audio.resume().catch(()=>{});
    bus.gain.setTargetAtTime(enabled ? .20*master : 0,audio.currentTime,.025);
  }catch{}
}
function note(hz,length,amount,delay=0,kind='sine',fall=0){
  if(!level||!master)return;
  amount *= level;
  if(!enabled||!audio||audio.state!=='running'||total>=28)return;
  const t=audio.currentTime+delay,o=audio.createOscillator(),g=audio.createGain();
  o.type=kind;o.frequency.setValueAtTime(hz,t);
  if(fall)o.frequency.exponentialRampToValueAtTime(fall,t+length);
  g.gain.setValueAtTime(.0001,t);g.gain.exponentialRampToValueAtTime(amount,t+.009);
  g.gain.exponentialRampToValueAtTime(.0001,t+length);
  o.connect(g);g.connect(bus);o.start(t);o.stop(t+length+.01);
  total++;
  o.onended=()=>{o.disconnect();g.disconnect();total--};
}
const seq=[0,7,12,14,19,14,12,7,3,10,15,19,22,19,15,10,-2,5,10,14,17,14,10,5,0,7,15,14,12,10,7,3];
export function music(f){
  if(f%15!==0)return;
  level=musicGain;
  const i=Math.floor(f/15)%seq.length, a=Math.floor(f/1200),hz=146.832*2**(seq[i]/12);
  if(i%8===0){note(hz*.5,2.15,.52);note(hz*.75,1.58,.23,.13)}
  if(i%4===0)note(91,.33,.35,0,'sine',38);
  if(i%2===0||a>=1){
    note(hz,1.04,.16,0,'triangle');
    note(hz*2,.37,.07,.006);note(hz*2,.55,.053,.19);
  }
  if(a===2&&i%4===1)note(hz*1.5,.54,.10,.115,'triangle');
}
export function cue(type){
  level=sfx;
  if(type==='start'||type==='act'){note(587.33,.7,.28);note(880,.94,.19,.12);}
  if(type==='graze')note(1510,.127,.052,.008,'sine',2400);
  if(type==='hit'){note(162,.44,.54,0,'triangle',43);note(290,.18,.31,.033,'sawtooth',77);}
  if(type==='win')[0,3,7,12,14,19,24].forEach((d,i)=>note(293.66*2**(d/12),1.6,.32,i*.11));
  if(type==='lost')[440,392,293.66,220].forEach((v,i)=>note(v,1.3,.24,i*.16));
}
