import {W,H,ACT,END,HZ,crane,clamp} from './score.mjs';
import {shape,line,orb,aura,layer,field} from './night.mjs';
const {PI,sin,cos,floor,round,min,max,abs}=Math,T=2*PI;
function arc(c,x,y,r,a,b,col,w=1){
  c.beginPath();c.arc(x,y,r,a,b);c.strokeStyle=col;c.lineWidth=w;c.stroke();
}
const gems=[
  ['#2766e8','#479bff','#a4ffff','#f6ffff'],
  ['#992143','#e53757','#ff907c','#fff4d6'],
  ['#ae3a18','#ff7c18','#ffcc51','#fffde5'],
  ['#9f216d','#ec3191','#ff9cdd','#fffafd'],
  ['#4222a1','#975bf4','#d7a4ff','#fff8ff']
];
// Small sprite atlas. Only the bright circular center can hit the player.
function spark(kind,r,pearled){
  const c=layer(80,80);c.scale(2,2);c.translate(20,20);
  const [low,mid,hi,white]=gems[kind];
  aura(c,0,0,3.28*r,mid+'b5',mid+'42');
  if(!pearled){
    shape(c,mid+'88',-r,0,-r*.67,-r*1.45,0,-r*3.2,r*.67,-r*1.45,r,0);
    shape(c,hi+'e5',-r*.7,0,0,-r*2.2,r*.7,0);
  }
  orb(c,0,0,r+.95,'#160e2db0');orb(c,0,0,r,low);
  orb(c,0,0,r-.65,mid);
  orb(c,0,0,r*.71,hi);
  orb(c,0,pearled?-.35:.4,r*.47,white);
  if(pearled){
    arc(c,0,0,r-.84,-2.58,-.86,'#fff9d1cf',.95);
    orb(c,-r*.34,-r*.32,1,'#fffeed');
  }
  return c.canvas;
}
function wing(c,s){
  c.save();
  c.rotate(-.19+sin(s*.98)*.132);
  // Articulated gold-tipped primary and secondary flight feathers.
  for(let j=6;j>=0;j--){
    c.save();c.rotate(.155*j-.31+sin(s-j*.34)*.05);
    let tip=62-j*3;
    shape(c,'#381b35',6,2,17,-9,tip-8,-5,tip+3,-9,tip-4,2,21,10);
    shape(c,j%2?'#fbc597':'#fff1c8',7,2,18,-8,tip-7,-4,tip+2,-8,tip-6,1,21,9);
    shape(c,'#b24732',tip-9,-3,tip+2,-8,tip-6,1,tip-17,5);
    shape(c,'#ef7a21',tip-9,-3,tip+2,-8,tip-13,0);
    shape(c,'#b28469',18,2,tip-12,0,21,8);
    c.restore();
  }
  shape(c,'#fbe4b6',0,-2,21,-12,40,-13,28,2,13,10,4,8);
  shape(c,'#b53620',2,2,20,-7,34,-9,23,1,15,3,21,2,11,8);
  line(c,'#ffbc47',1.3,7,1,17,-6,35,-10);
  orb(c,17,-3,3.3,'#702437');orb(c,17,-3,2.3,'#e89b43');orb(c,17,-3,1.4,'#fff2ae');
  c.restore();
}
function bird(c,t){
  const [x,y]=crane(t),s=t/HZ;
  c.save();c.translate(x,y);c.scale(.92,.92);
  aura(c,0,0,74,'#ffba46a5','#ee381a1c');
  for(let j=0;j<2;j++){
    let a=s*(j?-.5:.5);
    for(let k=0;k<8;k++){
      arc(c,0,0,30+j*5,a+k*T/8,a+(k+.82)*T/8,'#ffdd81a4',.8);
      orb(c,cos(a+k*T/8)*35,sin(a+k*T/8)*35,1.1,'#ffe2a7ca');
    }
  }
  for(let side of [1,-1]){
    c.save();c.scale(side,1);
    for(let j=0;j<2;j++){
      const m=sin(2.9*s+j)*5+20+12*j;
      line(c,'#622039',4,4,1,10,12,m,20,m+7,33-j*8,m+13,34-j*12);
      line(c,j?'#ed5524':'#ffd47f',2,4,1,10,12,m,20,m+7,33-j*8,m+13,34-j*12);
    }
    wing(c,s*3.36);
    shape(c,'#441931',1,-12,12,-17,10,-7,14,1,8,12,2,24,-1,15);
    shape(c,'#e18138',0,-4,11,-14,7,-6,11,1,5,12,1,20,-1,14);
    shape(c,'#fff9d3',0,-10,6,-5,9,-6,7,3,0,15);
    shape(c,'#101428',1,0,9,-5,7,1,3,2);
    line(c,'#f24227',1.6,3,1,7,-2);
    c.restore();
  }
  shape(c,'#8d182c',-3,-5,-4,-16,0,-23,4,-16,3,-5,0,0);
  shape(c,'#ff6425',-2,-8,0,-19,2,-8,0,-3);
  shape(c,'#b04320',-2,4,2,4,0,17);
  orb(c,0,-6,1.6,'#fffeb6');c.restore();
}
function heroMark(c,p,t,blink,face,moving,frames,focus,won){
  const s=t/60;
  c.save();c.translate(round(p.x*2)/2,round(p.y*2)/2);
  const color=blink?'#ffa26b':'#61fff2';
  aura(c,0,0,32,blink?'#ff5021ab':'#01d6f352');
  const tex=frames[face<0?0:1];
  if(tex.naturalWidth){
    c.save();
    if(blink&&floor(t/5)%2)c.globalAlpha=.41;
    c.imageSmoothingEnabled=false;
    const frame=won?12+floor(t/7)%4:moving?[0,1,0,2][floor(t/6)%4]:0;
    c.drawImage(tex,frame*16,0,16,24,-16,-27+(!moving?round(sin(s*4)):0),32,48);
    c.restore();
  }
  for(let i=0;i<4;i++){
    let a=s*.86+T*i/4;
    arc(c,0,0,focus?10:15,a,a+1.03,color,1.05);
    if(focus)orb(c,cos(a)*11,sin(a)*11,1,'#f7fffc');
  }
  if(blink)arc(c,0,0,19,-PI/2,-PI/2+T*blink/90,'#ffe5ac',1.3);
  orb(c,0,0,5.1,'#061122');orb(c,0,0,4.1,'#0adfcf');orb(c,0,0,3,'white');
  c.restore();
}
function showPath(c,score,t,end){
  const last=min(t+67,end), route=score.path;
  c.save();
  c.beginPath();c.moveTo(route[t].x,route[t].y);
  for(let i=t+1;i<=last;i++)c.lineTo(route[i].x,route[i].y);
  c.strokeStyle='#052634ce';c.lineWidth=4.2;c.stroke();
  c.setLineDash([2.8,3.6]);c.lineDashOffset=t*.45;c.lineWidth=1.65;c.strokeStyle='#83fff4';c.stroke();
  c.setLineDash([]);
  const a=route[t];
  const b=route[last];c.globalAlpha=.68;c.translate(b.x,b.y);
  aura(c,0,0,16,'#20ffc689');
  shape(c,'#071b2f',0,-8,6,0,0,8,-6,0);
  shape(c,'#63ffe8',0,-6,4.5,0,0,6,-4.5,0);
  shape(c,'#104b55',0,-3,2,0,0,3,-2,0);
  c.restore();
  arc(c,a.x,a.y,10,0,T,'#062e3e',4.2);
  arc(c,a.x,a.y,10,0,T,'#55ffda',2.4);
  for(const j of [-1,1])line(c,'#8dffdf',1.8,a.x+j*12,a.y,a.x+j*16,a.y);
}
export function painter(canvas,scene){
  const c=canvas.getContext('2d',{alpha:false});
  canvas.width=W*2;canvas.height=H*2;
  const atlas=new Map(), bg=field(),frames=['left','right'].map(s=>{
    const a=new Image();a.src=parent.RoggeLantern.config.sprites[s];return a;
  });
  c.scale(2,2);
  return (g,now,f)=>{
    const t=min(END-1,g.tick),s=t+f, n=floor(t/ACT),rows=scene.frames[t]||[];
    const ghost=g.demo||g.guide;
    bg(c,now);
    bird(c,s);
    for(const mark of scene.cues){
      const left=mark.at-t;
      if(left>42||left<0)continue;
      const d=mark.dir, edge=d===1?0:W;
      c.globalAlpha=.36+.46*(1-left/42);
      line(c,d===1?'#ffb046':'#ff5ea1',2,edge,0,edge,H);
      for(let j=21;j<H;j+=48){
        let x=edge+d*(2+3*sin(left*.22));
        line(c,d===1?'#ffd96e':'#ffc9e2',1.4,x,j-4,x+d*4,j,x,j+4);
      }
      c.globalAlpha=1;
    }
    for(const b of rows){
      const a=b.xy,i=(t-b.start)*2,dx=a[i+2]-a[i],dy=a[i+3]-a[i+1];
      const x=a[i]+dx*f,y=a[i+1]+dy*f;
      const roundShot=b.group!=='petal', k=b.kind*100+b.r;
      if(!atlas.has(k))atlas.set(k,spark(b.kind,b.r,roundShot));
      const img=atlas.get(k);
      if(t<b.hot) c.globalAlpha=.24+.47*(1-(b.hot-t)/16);
      if(roundShot)c.drawImage(img,x-20,y-20,40,40);
      else {
        const l=Math.sqrt(dx*dx+dy*dy)||1;
        c.setTransform(2*dy/l,-2*dx/l,2*dx/l,2*dy/l,2*x,2*y);
        c.drawImage(img,-20,-20,40,40);c.setTransform(2,0,0,2,0,0);
      }
      if(t<b.hot)c.globalAlpha=1;
    }
    if((g.status!=='home'&&ghost)&&t<g.last) showPath(c,scene,t,g.last);
    for(const q of g.trails){
      const a=clamp(1-(s-q.t)/q.life,0,1);if(!a)continue;
      c.globalAlpha=a;
      if(q.ring)arc(c,q.x,q.y,5+q.r*(1-a),0,T,q.tint,1.5*a+.2);
      else orb(c,q.x+q.dx*(1-a),q.y+q.dy*(1-a),q.r*a,q.tint);
    }
    c.globalAlpha=1;
    heroMark(c,g.p,s,max(0,g.immune-t),g.face,Math.hypot(g.p.vx,g.p.vy)>2,frames,g.focus,g.status==='won');
    if(g.strike>t){
      const a=(g.strike-t)/16;
      c.strokeStyle='rgba(255,68,53,'+a+')';c.lineWidth=a*13;c.strokeRect(0,0,W,H);
    }
    if(g.status==='won'){
      for(let i=0;i<70;i++){
        const a=i*22.878+now*.03;
        const x=W*(.5+.47*sin(a)),y=H*(1-((now*.17+i*.37)%1));
        aura(c,x,y,10,'#f6932378');orb(c,x,y,1.5,'#ffea98');
      }
    }
  };
}
