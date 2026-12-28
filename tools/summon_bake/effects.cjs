// Offline-only FX for the Rogge summon squad. Every particle below becomes part
// of a frame. No per-spark objects or RNG are needed in the live simulation.
const {createCanvas}=require('@napi-rs/canvas');
const fs=require('node:fs'),path=require('node:path');
const sheet=createCanvas(480,352), g=sheet.getContext('2d');
const {cos,sin,round,PI,abs,min,max}=Math;
const tau=PI*2, ease=t=>1-(1-min(1,t))**3;
function block(x,y,w,h,c){g.fillStyle=c;g.fillRect(round(x),round(y),round(w),round(h))}
function oval(x,y,r,k,color){
  g.fillStyle=color;
  for(let j=-Math.floor(r*k);j<=r*k;j++){
    const a=round(Math.sqrt(max(0,r*r-j*j/(k*k))));
    g.fillRect(round(x)-a,round(y)+j,2*a+1,1);
  }
}
function line(x1,y1,x2,y2,w,col){
  const n=max(1,Math.ceil(max(abs(x2-x1),abs(y2-y1))));
  for(let j=0;j<=n;j++){
    let x=x1+(x2-x1)*j/n,y=y1+(y2-y1)*j/n;
    block(x-w*.5,y-w*.5,w,w,col);
  }
}
function glow(x,y,r,col){
  const gradient=g.createRadialGradient(x,y,0,x,y,r);
  gradient.addColorStop(0,col);gradient.addColorStop(1,col+'00');
  g.fillStyle=gradient;g.fillRect(x-r,y-r,2*r,2*r);
}
function spark(x,y,w,h){
  block(x-w,y-1,2*w,2,'#ffeb9a');block(x-1,y-h,2,2*h,'#fffabf');
  block(x-w*.48,y-2,w,4,'#ffffe8');block(x-2,y-h*.5,4,h,'#ffffff');
}
function crack(f){
  const u=f/8,q=ease((u+.10)*2.3);
  glow(0,0,42,'#ffffff');
  for(let k=0;k<9;k++){
    let a=k*2.395-.05,l=(35+9*sin(k*7.5))*q,x=cos(a)*l,y=sin(a)*l*.64;
    let bx=x*.52-6*sin(a),by=y*.52+3*cos(a);
    for(const [width,col] of [[3,'#000e23'],[1,'#e5edff']]){
      line(0,0,x*.32,y*.32,width,col);
      line(x*.32,y*.32,bx,by,width,col);
      line(bx,by,x*.69,y*.69,width,col);
      line(x*.69,y*.69,x,y,width,col);
      if(k%2)line(bx,by,x*.7-12*sin(a),y*.7+5*cos(a),width==3?2:1,col);
    }
  }
  for(let k=0;k<14;k++){
    let a=sin(k*7.98+1),b=cos(k*5.7+2),v=4*u*(1-u);
    let x=a*(31+9*b)*ease(u),y=b*14*ease(u)-v*(12+abs(b)*12);
    let n=2+(k%3);
    block(x-1,y-1,n+2,n+2,'#0b1223');block(x,y,n,n,'#9eaec3');block(x,y,n,1,'#ffffff');
  }
  if(f<3)spark(0,-2,30-8*f,16-4*f);
}
function fire(f){
  let u=f/8,q=ease((u+.07)*1.92),fade=1-u;
  glow(0,0,38,'#ff943a');
  for(let i=0;i<7;i++){
    const a=i*2.395, r=17*q, x=cos(a)*r,y=sin(a)*r*.73-10*u;
    let n=(11+4*sin(i*9.1))*q*(.14+fade);
    oval(x,y,n+1,.83,f<4?'#992a27':'#32283b');
    oval(x-.5,y-1,n-1,.83,f<5?'#f45a22':'#694457');
    if(f<6){
      oval(x*.92,y-2,n*.65,.84,'#ffaf34');
      block(x-n*.4,y-n*.61,n*.53,n*.27,'#ffe87f');
    }
  }
  if(f<5){oval(0,0,17*fade,.87,'#ffc73f');oval(0,0,14*fade,.83,'#fff79e')}
  for(let i=0;i<12;i++){
    const a=i*2.39+.76,d=q*(28+9*sin(i*3.5));
    const x=cos(a)*d,y=sin(a)*d*.63-34*u*fade;
    line(x-3*cos(a),y-3*sin(a),x,y,2,i%2?'#ffdb5f':'#ff6d3b');
  }
  if(f<3)spark(0,0,31-8*f,26-7*f);
}
function drawFrames(size,top,fn){
  for(let f=0;f<8;f++){
    g.save();g.translate(size*(.5+f%4),top+size*(.5+Math.floor(f/4)));
    g.beginPath();g.rect(-size/2+1,-size/2+1,size-2,size-2);g.clip();fn(f);g.restore();
  }
}
drawFrames(96,0,crack);
drawFrames(80,192,fire);
// One cool and one hot missile, facing +X. The trailing exhaust is separate.
function missile(y,red){
  g.save();g.translate(405,y);
  block(-11,-6,5,13,'#121c2c');block(-10,-5,3,11,red?'#ec2e34':'#2277ad');
  block(-9,-4,17,9,'#101726');block(8,-3,3,7,'#101726');block(11,-1,2,3,'#101726');
  block(-8,-3,10,7,'#7690aa');block(-8,-3,10,3,'#f7ffff');
  block(-2,-3,2,7,'#101726');block(-6,-1,3,2,red?'#ff5151':'#27f8ff');
  block(2,-3,5,7,red?'#ed2634':'#0b95e3');block(7,-2,2,5,red?'#ff5461':'#26e5ff');
  block(9,-1,2,3,red?'#ff962c':'#cffaff');block(3,-3,4,2,red?'#ff7153':'#5fecff');
  block(4,-2,2,1,'#ffffff');block(-11,-2,3,5,'#ffdb66');g.restore();
}
missile(9,false);missile(27,true);
g.save();g.translate(441,10);
block(-6,-5,13,9,'#261725');block(-4,3,9,3,'#261725');
block(-5,-4,11,7,'#f97a28');block(-3,3,7,2,'#f97a28');
block(-5,-4,11,2,'#ffd269');block(-5,-3,2,4,'#ffd269');
block(0,-5,2,4,'#271a2c');block(-2,-2,4,2,'#271a2c');
block(-2,0,2,2,'#271a2c');block(-1,2,2,4,'#271a2c');g.restore();
block(458,4,6,12,'#241828');block(460,5,2,6,'#ffe36a');block(460,13,2,2,'#ffe36a');
block(435,27,13,3,'#ffffff');block(440,22,3,13,'#ffffff');
glow(432,84,39,'#ffffff');
// Light annulus for expanding shocks. Thin long-range indicators use draw_arc.
const ring=g.createRadialGradient(400,272,0,400,272,78);
for(let [v,a] of [[0,0],[.48,0],[.84,.14],[.91,.28],[.95,1],[.97,.85],[1,0]])ring.addColorStop(v,'rgba(255,255,255,'+a+')');
g.fillStyle=ring;g.fillRect(320,192,160,160);
// Pale muzzle flash and a red sight for the hostile pilot.
g.save();g.translate(412,155);spark(0,0,25,18);g.restore();
g.save();g.translate(458,155);
for(let j=0;j<4;j++){
  block(-12,-12,9,2,'#ffffff');block(-12,-12,2,9,'#ffffff');g.rotate(PI*.5)
}
block(-2,-2,4,4,'#ffffff');g.restore();
fs.writeFileSync(path.resolve(__dirname,'../../assest/summon/effects.png'),sheet.toBuffer('image/png'));
