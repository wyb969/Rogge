// Night scenery. Draw remote layers on a pixel grid once, then animate lanterns,
// drifting embers and lake reflections independently from the encounter clock.
const {sin,cos,round,min,max,abs,PI,floor}=Math, tau=PI*2;
function rng(n){return ()=>((n=Math.imul(n,1664525)+1013904223>>>0)/4294967296);}
function block(c,color,x,y,w,h){c.fillStyle=color;c.fillRect(round(x),round(y),round(w),round(h))}
export function line(c,color,w,...p){
  c.strokeStyle=color;c.lineWidth=w;c.beginPath();c.moveTo(p[0],p[1]);
  for(let i=2;i<p.length;i+=2)c.lineTo(p[i],p[i+1]);c.stroke();
}
export function shape(c,color,...p){
  c.fillStyle=color;c.beginPath();c.moveTo(p[0],p[1]);
  for(let i=2;i<p.length;i+=2)c.lineTo(p[i],p[i+1]);c.closePath();c.fill();
}
export function orb(c,x,y,r,color){
  c.beginPath();c.arc(x,y,r,0,tau);c.fillStyle=color;c.fill();
}
export function aura(c,x,y,r,color,edge){
  const g=c.createRadialGradient(x,y,0,x,y,r);
  g.addColorStop(0,color);if(edge)g.addColorStop(.5,edge);g.addColorStop(1,'rgba(0,0,0,0)');
  c.fillStyle=g;c.fillRect(x-r,y-r,2*r,2*r);
}
export function layer(w,h){
  const s=document.createElement('canvas');s.width=w;s.height=h;
  return s.getContext('2d',{alpha:true});
}
function gradient(c,y,y2,stops){
  let a=c.createLinearGradient(0,y,0,y2);
  for(let i=0;i<stops.length;i++)a.addColorStop(i/(stops.length-1),stops[i]);
  return a;
}
function mist(c,x,y,r,tint,random){
  for(let i=0;i<9;i++){
    let l=r*(.2+random()),s=round(r*.112*random()+1);
    block(c,tint,x-l/2+r*(random()-.5),y+s*1.3,l,s);
  }
}
function ridge(c,r,w,h,base,bump,tint,accent,tree){
  const maxy=round(h*.98), knots=Array.from({length:60},()=>r());
  let s=0;
  for(let x=0;x<w;x++){
    let f=x*17/w,z=f%1;
    s=s*.86+(r()-.5)*1.65;
    let y=round(base-bump*((1-z)*knots[f|0]+z*knots[(f|0)+1]+.12*sin(.036*x)+.07*sin(.085*x))+s);
    block(c,tint,x,y,1,maxy-y);
    if(r()<.4)block(c,accent,x,y,1,r()*6+1);
    if(tree&&r()<.085){
      const sz=r()*bump*.28;
      block(c,tint,x,y-sz,1,sz+5);
      for(let j=0;j<4;j++){
        const b=j*sz*.08;
        shape(c,tint,x,y-sz+j*sz*.2,x-b,y-sz+j*sz*.2+sz*.4,x+b+1,y-sz+j*sz*.2+sz*.4);
      }
    }
  }
}
function tower(c,x,y,f,n,r,dark){
  c.save();c.translate(round(x),round(y));c.scale(f,f);
  const wall=dark?'#13172b':'#182339',tile=dark?'#111329':'#132338';
  block(c,tile,-31,-6,62,7);
  for(let j=0;j<n;j++){
    const b=28-j*3, ht=-22*j;
    block(c,wall,-b*.8,ht-21,b*1.6,21);
    block(c,'#773e37',-b*.68,ht-16,b*1.36,11);
    for(let m=-b*.66;m<b*.6;m+=6){
      block(c,r()>.2?'#d1713a':'#843632',m,ht-14,4,7);
      block(c,'#ffd27e',m,ht-12,3,4);
      block(c,wall,m+1,ht-14,1,7);
    }
    block(c,tile,-b,ht-6,b*2,5);block(c,'#553141',-b-2,ht-2,b*2+4,2);
    for(let m=-b;m<=b;m+=5)block(c,tile,m,ht-9,1,7);
    for(let side of [-1,1]){
      c.save();c.scale(side,1);c.translate(0,ht);
      shape(c,tile,-1,-34,b*.45,-25,b,-21,b+12,-24,b+7,-18,b,-15,0,-14);
      line(c,'#82515a',1,0,-34,b*.45,-25,b,-21,b+12,-24);
      line(c,'#b0523b',1,0,-16,b,-17,b+8,-20);
      block(c,'#ffa550',b+5,-18,1,4);
      if(r()>.35)aura(c,b+4,-15,7,'#ff822986');
      c.restore();
    }
  }
  block(c,tile,-1,-n*22-30,2,26);
  for(let i=0;i<3;i++)block(c,'#98533a',-2,-n*22-24+4*i,5,1);
  c.restore();
}
function canopy(c,x,y,span,scale,r){
  c.save();c.translate(x,y);c.scale(scale,scale);
  function spray(u,v,w,thick,d){
    let a=r()*1.22-.43;
    const x1=u+w*cos(a),y1=v+w*sin(a);
    line(c,'#0b0a19',thick+1,u,v,(u+x1)/2,(v+y1)/2+5,x1,y1);
    if(d>0){
      spray(x1,y1,w*.55,thick*.53,d-1);
      spray((u+x1)/2,(v+y1)/2+4,w*.64,thick*.48,d-1);
    }
    if(d<3){
      const k=w*.55+5;
      for(let m=0;m<114;m++){
        const q=r()*tau,l=Math.sqrt(r()),X=x1+k*l*cos(q),Y=y1+6+k*l*.55*sin(q);
        const t=(Y-y1)/k+.62*r();
        const shade=t<.13?'#2b132b':t<.45?'#59172c':t<.77?'#8e2230':t<1.03?'#c5392b':'#f66530';
        block(c,shade,X,Y,r()*4+1,r()*2+1);
        if(r()>.7)block(c,shade,X+1,Y-1,1,4);
      }
    }
  }
  spray(-8,-6,span*.51,10,3);spray(-5,-1,span*.35,11,3);
  c.restore();
}
function lamp(c,x,y,r,t){
  c.save();c.translate(x,y);c.scale(r,r);c.rotate(sin(t*.96+x)*.068);
  block(c,'#251321',-1,-130,2,121);
  aura(c,0,0,41,'#ff783568','#e13b231c');
  block(c,'#191022',-6,-13,12,26);
  block(c,'#5b1421',-9,-9,18,18);
  block(c,'#b12921',-10,-7,20,14);
  block(c,'#e83f24',-8,-9,16,18);
  block(c,'#ff8226',-6,-8,12,16);block(c,'#ffce57',-4,-7,8,14);
  block(c,'#fff4a2',-2,-5,4,10);
  for(let n of [-7,-4,3,6])block(c,'#98382099',n,-9,1,18);
  for(let n of [-11,10])block(c,'#cd853c',-6,n,12,1);
  block(c,'#ffba47',0,13,1,4);block(c,'#d73521',-1,17,3,7);block(c,'#ffcc55',-1,17,3,1);c.restore();
}
function panel(c,r,w,h,play){
  const horizon=round(h*(play?.36:.74));
  block(c,gradient(c,0,horizon,play?['#100f27','#162547','#235572','#647685']:['#0b0a20','#11152b','#182847','#2c4360','#af6870']),0,0,w,h);
  for(let i=0;i<w*.95;i++){
    let x=r()*w,y=r()*horizon;
    block(c,['#ffd692a6','#a2dbff57','#ccccff47'][i%3],x,y,1,1);
    if(i%17===0) aura(c,x,y,5,'#f5c18f56');
  }
  if(play){
    const x=w*.5,y=81;
    aura(c,x,y,162,'#ffb452e8','#f3936325');
    orb(c,x,y,51,'#f6ab69');orb(c,x,y,49.8,gradient(c,y-49,y+51,['#fff8bf','#ffe09a','#e07a5c']));
    for(let i=0;i<130;i++){
      let a=r()*tau,z=r()**.5*46;
      block(c,'#fa8f551e',x+cos(a)*z,y+sin(a)*z,r()*5,1+r()*3);
    }
    for(let j=0;j<20;j++){
      let side=j%2?1:-1,u=x+side*(33+r()*77);
      mist(c,u,42+r()*90,54*r()+20,'#341e4519',r);
    }
  }
  for(let i=0;i<w/13;i++)mist(c,r()*w,horizon*(.37+r()*.55),w*(r()*.11+.025),'#ffab9316',r);
  c.save();c.beginPath();c.rect(0,0,w,horizon);c.clip();
  if(play){
    ridge(c,r,w,h,horizon-14,44,'#2e465f','#658198',false);
    tower(c,45,horizon-5,.59,5,r,false);tower(c,w-37,horizon-10,.42,3,r,false);
    ridge(c,r,w,h,horizon+8,29,'#162c44','#274356',true);
    ridge(c,r,w,h,horizon+7,18,'#0f1a34','#183248',true);
  }else{
    for(let i=0;i<3;i++)ridge(c,r,w,h,horizon-h*(.12-i*.04),h*(.21-.034*i),['#29354b','#20283f','#131e35'][i],['#414058','#3a3851','#22334a'][i],i>0);
    for(let i=0;i<32;i++)tower(c,r()*w,horizon+3,.15+r()*.23,1+floor(r()*2),r,false);
    tower(c,w*.067,horizon,.6+h/1850,5,r,true);tower(c,w*.932,horizon,.53+h/2000,4,r,true);
    ridge(c,r,w,h,horizon+6,14,'#0c1225','#0d1429',true);
  }
  for(let i=0;i<w*.32;i++){
    const x=r()*w,y=horizon-r()*8;
    block(c,'#ffb766',x,y,1,1);aura(c,x,y,3,'#ff803779');
  }
  c.restore();
  // A dark lake carries a broken reflection of the skyline.
  block(c,gradient(c,horizon,h,play?['#193355','#0f203c','#0a152f','#080d21']:['#703b4c','#1e213c','#110e24']),0,horizon,w,h-horizon);
  c.globalAlpha=play?.31:.5;
  for(let i=0;i<(h-horizon)*.66;i++){
    const shift=round((r()-.5)*(1+i*.15));
    c.drawImage(c.canvas,0,max(0,round(horizon-1-i*.77)),w,1,shift,horizon+i,w,1);
  }
  c.globalAlpha=1;
  for(let j=0;j<w*(play?8:5);j++){
    let y=r()**2*(h-horizon),x=r()*w;
    let k=play&&abs(x-w/2)<(h-y)*.065&&y<185;
    block(c,k?'#ffd38633':r()<.5?'#bad8de0d':'#0001182b',x,horizon+y,1+r()*(6+y*.063),1);
  }
  if(!play){
    canopy(c,0,5,min(174,w*.26),1,r);
    c.save();c.translate(w,0);c.scale(-1,1);canopy(c,0,-6,min(165,w*.25),1,r);c.restore();
    // Near shore and railings
    for(let side of [1,-1]){
      c.save();if(side<0){c.translate(w,0);c.scale(-1,1);}
      for(let i=0;i<w*.27;i++){
        let q=h-9-h*.12*Math.pow(1-i/(w*.27),2);
        block(c,'#090c18',i,q-r()*6,1,h-q+12);
      }
      for(let i=0;i<8;i++){
        const x=i*30-5,y=h-42+i*4;
        block(c,'#110c1a',x,y-8,6,60);block(c,'#64282b',x,y-7,6,1);
        line(c,'#130919',5,x,y,x+30,y+4);line(c,'#5f282b',1,x,y-3,x+30,y+1);
      }
      c.restore();
    }
  }
  block(c,gradient(c,0,h,play?['#080c241e','#08133248','#05092557','#05072321']:['#07091a0e','#080a1fc0','#080b1bb9','#0f10236b','#09061d03']),0,0,w,h);
  return horizon;
}
export function surround(canvas){
  const c=canvas.getContext('2d'),r=rng(721);
  const w=canvas.width=round(innerWidth/2),h=canvas.height=round(innerHeight/2);
  const bg=layer(w,h), y=panel(bg,r,w,h,false), mobile=innerWidth<790;
  const lights=Array.from({length:68},()=>[r()*w,r()*h,r(),r()*9]);
  let prev=-1;
  return time=>{
    if(time-prev<.045)return;prev=time;
    c.drawImage(bg.canvas,0,0);
    for(const [x,v,k,off] of lights){
      let sy=((v-(time*(3+k*6))%h+h)%h),sx=x+sin(time*.66+off)*13;
      c.globalAlpha=(.45+sin(off+time*1.9)*.27)*k;
      if(k>.65)aura(c,sx,sy,5,'#ff893598');
      block(c,'#ffb54f',sx,sy,k*2,2);
    }
    c.globalAlpha=1;
    if(!mobile){
      for(const side of [1,-1]){
        c.save();
        if(side===-1){c.translate(w,0);c.scale(-1,1);}
        let sc=min(h/445,w/730,1.35);
        lamp(c,round(w*.04),round(h*.155),sc*1.32,time*side);
        lamp(c,round(w*.102),round(h*.089),sc*.77,time*.82);
        for(let i=0;i<4;i++)lamp(c,11+i*60,h-48+i*8,.35,time);
        c.restore();
      }
    }
  };
}
export function field(){
  let c=layer(384,528),random=rng(3848);
  panel(c,random,384,528,true);
  let f=Array.from({length:82},()=>[random()*384,random()*528,random()*6.28]);
  return (ctx,s)=>{
    ctx.drawImage(c.canvas,0,0);
    for(let [x,y,v] of f){
      const z=(y+s*(4+v*1.6))%528;
      if(z>194)block(ctx,'#759fcd30',x+sin(s*1.2+v)*11,z,4+v*1.2,1);
      else block(ctx,'#ffe2ae7a',x+sin(s*1.2+v)*2,z,1,1);
    }
  };
}
