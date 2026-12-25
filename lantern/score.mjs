// 千灯渡 | All coordinates are in the same 384 x 528 world at 60 Hz.
// A score is compiled once. Live play never reads the reference path to change a shot.
export const W=384, H=528, HZ=60, ACT=1200, END=3*ACT, CORE=3;
export const NAMES=['月下花开','两岸潮生','万灯归海'];
export const CLEAR=[23,17,12];
const TAU=Math.PI*2, {sin,cos,hypot,round,min,max}=Math;
export const clamp=(x,a,b)=>min(b,max(a,x));
export function hero(x=W/2,y=408){ return {x,y,vx:0,vy:0}; }
// Same normalized input, approach, coasting and friction as ROGGE on dry ground.
// Focus and the visible bounds of this score are specific to the trial.
export function move(p,x,y,focus=false){
  const h=hypot(x,y), v=h ? (focus ? 46 : 100)/h : 0;
  const dx=x*v-p.vx,dy=y*v-p.vy, l=hypot(dx,dy), limit=(h?900:600)/HZ;
  const k=l>limit ? limit/l : 1;
  p.vx+=k*dx; p.vy+=k*dy;
  p.x=clamp(p.x+p.vx/HZ,7,W-7); p.y=clamp(p.y+p.vy/HZ,7,H-7);
  if(p.x===7||p.x===W-7) p.vx=0;
  if(p.y===7||p.y===H-7) p.vy=0;
}
// Minimum squared separation of two synchronously moving line segments in one tick.
export function swept(x,y,xx,yy){
  const u=xx-x,v=yy-y,l=u*u+v*v, f=l>0?clamp(-(x*u+y*v)/l,0,1):0;
  return (x+u*f)**2+(y+v*f)**2;
}
export function separation(b,t,x,y,xx,yy){
  const i=(t-b.start)*2,a=b.xy;
  return swept(a[i]-x,a[i+1]-y,a[i+2]-xx,a[i+3]-yy);
}
export function crane(t){return [192+65*sin(t*.013)*sin(t*.0042),81+9*sin(t*.028)];}
// Durations are real key presses, including the coast after release.
const steps=[
  [[.9,'R',36],[2.85,'L',76],[5.14,'R',40],[6.52,'U',24],
   [7.75,'R',48],[9.98,'L',96],[12.46,'D',24],[13.41,'R',48],
   [15.14,'R',39],[17.29,'L',39]],
  [[.82,'L',32],[2.04,'U',36],[3.41,'R',71],[5.32,'D',48],
   [6.87,'L',39],[8.12,'U',53],[9.72,'L',46],[11.14,'D',41],
   [12.53,'R',82],[14.81,'U',32],[16.09,'L',36],[17.43,'D',32]],
  [[.76,'RU',57],[2.35,'L',84],[4.37,'RD',57],[6.02,'R',46],
   [7.4,'LU',66],[9.2,'LD',58],[10.93,'R',84],[12.9,'LU',45],
   [14.38,'RD',53],[15.95,'R',34],[17.25,'L',46]]
];
export function route(){
  const keys=Array.from({length:END},()=>[0,0]);
  steps.forEach((s,n)=>s.forEach(([time,cmd,len])=>{
    const first=n*ACT+round(time*HZ);
    for(let t=first;t<first+len;t++) keys[t]=[Number(cmd.includes('R'))-Number(cmd.includes('L')),Number(cmd.includes('D'))-Number(cmd.includes('U'))];
  }));
  const p=hero(), path=[{...p}];
  for (let t=0;t<END;t++){move(p,...keys[t]);path.push({...p});}
  return {keys,path};
}
export function compile(){
  const {path,keys}=route(), frames=Array.from({length:END},()=>[]), shots=[], cues=[];
  let act=0,from=0,to=ACT;
  // Bake entire projectile trajectories. Discard an entire shot before it is born
  // if it ever enters the reserved corridor. No player-relative fades or clipping.
  function emit(born,life,kind,r,extra,curve,arming=0,group='petal',wave=-1){
    const start=max(from,born),end=min(to-18,born+life);
    if(end<=start+1) return;
    const safe=(CORE+r+CLEAR[act]+extra)**2;
    const a=new Float32Array((end-start+1)*2);
    const hot=max(start,born+arming);
    let outside=true;
    for(let t=start,i=0;t<=end;t++,i+=2){
      curve((t-born)/HZ,a,i);
      const x=a[i], y=a[i+1];
      if(x>=-12&&x<W+12&&y>=-12&&y<H+12) outside=false;
      if(t>hot){
        const p=path[t-1],q=path[t];
        if(swept(a[i-2]-p.x,a[i-1]-p.y,x-q.x,y-q.y)<safe) return;
      }
    }
    if(outside)return;
    const b={start,end,hot,kind,r,xy:a,group,act,wave};
    shots.push(b);
    for(let t=start,i=0;t<end;t++,i+=2){
      if(a[i]>-20&&a[i]<W+20&&a[i+1]>-20&&a[i+1]<H+20)frames[t].push(b);
    }
  }
  const tick=s=>from+round(s*HZ);
  // A solid curved curtain. Adjacent pearls overlap after expanding by the core.
  // Alternate convex and concave rows so the player has to read the next opening.
  function rain(s,index,v,curve,drift,hue){
    const impact=tick(s), y=path[impact].y, k=index%2===0?1:-1;
    const len=round(610/v*HZ)+6;
    for(let j=-24;j<=24;j++){
      const u=j*12 + (index%2)*6, lead=curve*(u/190)**2;
      const travel=(y+22-lead)/v;
      const born=impact-round(travel*HZ);
      const baseX=W/2+u, d=drift*(.5+cos(u*.017)*.5), phase=index*.53;
      emit(born,len,hue,5,0,(a,p,i)=>{
        const z=a-travel;
        p[i]=baseX+d*z+8*k*(sin(2.2*z+phase)-sin(phase));
        p[i+1]=-22+v*a;
      },0,'rain',impact);
    }
  }
  function cross(s,dir,v,level){
    const impact=tick(s), x=path[impact].x, gap=dir===1?x:W-x;
    const start=impact-round((gap+16)/v*HZ);
    cues.push({at:start,dir});
    for(let j=-4;j<=48;j++){
      const y0=j*12 + (level%2)*6;
      const arc=21*cos((y0-265)*.012+level*.5);
      const born=start+round(arc/v*HZ);
      emit(born,round(433/v*HZ),dir===1?2:3,5.5,1,(a,p,i)=>{
        p[i]=(dir===1?-16:W+16)+dir*v*a;
        p[i+1]=y0+9*sin(2.2*a+level);
      },0,'cross',impact);
    }
  }
  // Slender seeds leave the fan in rotating lobes with curved tangents.
  function rosette(s,angle,count,petals,speed,spin,kind,extra=4){
    const birth=tick(s),[x,y]=crane(birth);
    for(let j=0;j<count;j++){
      const theta=angle+TAU*j/count,bias=cos(theta*petals+angle*1.4),
            vel=speed*(1+.17*bias),twist=spin*(1+.08*bias);
      emit(birth,round(670/vel*HZ),kind,kind===4?3.7:4,extra,(a,p,i)=>{
        const rad=16+a*vel,phi=theta+twist*(1-Math.exp(-a*1.4));
        p[i]=x+rad*cos(phi);p[i+1]=y+rad*sin(phi);
      },16,'petal');
    }
  }
  function loom(s,n,strands,pace,spin,speed,hue){
    for(let j=0;j<n;j++){
      const ang=j*spin+s*3.1;
      rosette(s+j*pace,ang,strands,3,speed,spin*1.25,hue,5);
    }
  }
  // Opening. Broad five-petal flowers lead into tighter alternating pearl curtains.
  for(let i=0;i<10;i++){
    const s=.08+i*1.8;
    rosette(s,.19*i,48,5,111,.44*(i%2?-1:1),i%2?4:1,5);
    rosette(s+.27,.19*i+.09,44,5,108,.36*(i%2?-1:1),i%2?4:1,5);
  }
  [2.48,4.62,6.38,7.61,9.28,11.92,13.2,14.79,16.55,18.65].forEach((s,i)=>{
    rain(s,i,211+(i%3)*9,i%2?32:-31,i%2?9:-10,i%2?0:2);
  });
  loom(6.38,22,8,.115,-.158,134,4);
  loom(13.35,30,8,.104,.137,142,1);
  // Two banks. Vertical turns in the route are essential to clear the side gates.
  act=1;from=ACT;to=2*ACT;
  [2.98,4.95,6.55,9.34,10.9,12.04,14.38,15.86,18.54].forEach((s,i)=>cross(s,i%2?-1:1,158+10*(i%3),i));
  [2.10,4.64,6.55,7.98,10.79,12.32,14.47,17.14,18.79].forEach((s,i)=>rain(s,i,227,i%2?-23:21,12*sin(i),i%2?1:0));
  for(let i=0;i<5;i++){
    loom(.12+i*3.59,23,9,.104,i%2?.175:-.175,128,i%2?4:1);
    rosette(2.38+i*3.59,.6*i,66,7,135,.5,0,5);
  }
  // Finale. Interlock both axes. Bursts keep turning, but never home in.
  act=2;from=2*ACT;to=3*ACT;
  [1.98,3.41,4.25,5.7,7.12,8.83,10.62,12.6,14.02,15.68,16.99,18.62].forEach((s,i)=>{
    cross(s,i%2?1:-1,177+7*(i%3),i);
  });
  [2.16,3.47,4.21,5.89,7.19,8.68,10.58,11.49,12.7,14.12,15.64,16.91,18.75].forEach((s,i)=>{
    rain(s,i,243+(i%2)*11,29*cos(i*2),12*sin(i),i%2?0:1);
  });
  for(let i=0;i<7;i++){
    const s=.14+2.55*i;
    rosette(s,.3*i,64,6,134,.66,1);
    rosette(s+.18,.3*i+.1,66,6,144,-.66,4);
    loom(s+.45,16,11,.092,i%2?.166:-.166,149,i%2?3:4);
  }
  return {keys,path,frames,shots,cues};
}
export function contacts(scene,t,x,y,xx,yy,visitor){
  for(const b of scene.frames[t]){
    if(t<b.hot) continue;
    const d=separation(b,t,x,y,xx,yy), r=CORE+b.r;
    if(d<=(r+20)**2)visitor(b,d<=r*r,d);
  }
}
