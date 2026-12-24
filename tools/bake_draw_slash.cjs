// Offline source for ROGGE's Frost Moon draw. No Node dependency at runtime.
// Run with Node, @napi-rs/canvas 0.1.100 and sharp 0.35.6 from a development environment.
// node tools/bake_draw_slash.cjs [output.png]
'use strict';
const {createCanvas} = require('@napi-rs/canvas');
const sharp = require('sharp');
const {resolve} = require('node:path');
const target = process.argv[2] || resolve(__dirname, '../rogge_art/combat-fx/draw-slash/edge.png');
const sheet=createCanvas(2048,2048), out=sheet.getContext('2d');
const ages=[0,8,16,24,35,50,67,84,101,122,144,180]; // ms since the one combat hit
const col=['#1243c5','#187aff','#39e9ff','#b7ffff','#fffffa'];
let g,w,fade=1,u;
 const PI=Math.PI,T=2*PI,{sin,cos,pow,sqrt,abs,max,min}=Math;
 const clamp=x=>min(1,max(0,x)),mix=(a,b,t)=>a+(b-a)*t,S=(a,b,x)=>{let t=clamp((x-a)/(b-a));return t*t*(3-2*t)};
 const rnd=i=>{let v=sin(i*231.324+4.4773)*5541.4893;return v-Math.floor(v)};
 const banks=new Map();
 function haze(x,y,rx,ry,tone,a,angle=0) {
  if(a<.009||rx<.1||ry<.1)return;
  let img=banks.get(tone);
  if(!img){
   img=createCanvas(132,132);
   const b=img.getContext('2d'),c=b.createRadialGradient(66,66,0,66,66,66);
   for(let [d,q] of [[0,'ff'],[.12,'cc'],[.31,'72'],[.55,'28'],[.77,'0a'],[1,'00']])c.addColorStop(d,tone+q);
   b.fillStyle=c;b.fillRect(0,0,132,132);banks.set(tone,img)
  }
  g.save();g.translate(x,y);g.rotate(angle);g.globalAlpha=clamp(a*fade);
  g.globalCompositeOperation='lighter';g.drawImage(img,-rx,-ry,2*rx,2*ry);g.restore()
 }
 function polygon(points,tone,alpha) {
  if(alpha<.008)return;
  g.fillStyle=tone;g.globalAlpha=clamp(alpha*fade);g.beginPath();g.moveTo(points[0],points[1]);
  for(let i=2;i<points.length;i+=2)g.lineTo(points[i],points[i+1]);
  g.closePath();g.fill()
 }
 // A four sided glint with a sharp leading point.
 function shard(x,y,a,len,b,tone,opacity,pivot=.28) {
  if(opacity<.008||len<.25)return;
  const c=cos(a),s=sin(a),dx=c*len,dy=s*len,q=b*.5;
  polygon([x-dx*pivot,y-dy*pivot,x-s*q,y+c*q,x+dx*(1-pivot),y+dy*(1-pivot),x+s*q,y-c*q],tone,opacity)
 }
 function glint(x,y,a,size,k,c=col){
  if(k<.02)return;
  haze(x,y,size*.86,size*.73,c[1],.54*k);
  haze(x,y,size*1.4,size*.21,c[2],.85*k,a);
  shard(x,y,a,size*1.85,size*.091,c[3],k,.48);
  shard(x,y,a+PI/2,size*1.11,size*.074,c[3],k,.47);
  shard(x,y,a+.69,size*.67,size*.032,c[4],k*.95,.51);
  shard(x,y,a-.76,size*.61,size*.033,c[4],k*.9,.51);
  shard(x,y,a,size*.66,size*.29,c[4],k,.5);
  shard(x,y,a+PI/2,size*.59,size*.23,c[4],k,.5)
 }
 // Reuse a sampled path for all bands. Edge crests and small flecks use a bounded vertex count.
 const X=new Float32Array(129),Y=new Float32Array(129),NX=new Float32Array(129),NY=new Float32Array(129),W=new Float32Array(129);let n=0;
 function path(count,point,pattern) {
  n=min(128,max(3,Math.ceil(count)));
  for(let i=0;i<=n;i++){
   let t=i/n;const [x,y]=point(t);X[i]=x;Y[i]=y;
   W[i]=(i===0||i===n)?0:pattern(t)
  }
  for(let i=0;i<=n;i++){
   let a=max(0,i-1),b=min(n,i+1),dx=X[b]-X[a],dy=Y[b]-Y[a],len=sqrt(dx*dx+dy*dy)||1;
   NX[i]=-dy/len;NY[i]=dx/len
  }
 }
 function band(lo,hi,tone,alpha){
  if(alpha<.008)return;
  g.globalAlpha=clamp(alpha*fade);g.fillStyle=tone;g.beginPath();
  for(let i=0;i<=n;i++)g.lineTo(X[i]+NX[i]*W[i]*lo,Y[i]+NY[i]*W[i]*lo);
  for(let i=n;i>=0;i--)g.lineTo(X[i]+NX[i]*W[i]*hi,Y[i]+NY[i]*W[i]*hi);
  g.closePath();g.fill()
 }
 const taper=t=>pow(sin(PI*t),.83);
 function trail(fn,size,tone,k=1,count=32,shape=taper){
  if(k<.015)return;
  path(count,fn,shape);band(-size*.5*w,size*.5*w,tone,k)
 }
 const envelope=t=>pow(sin(PI*t),.62)*(.27+1.19*t);
 function arc(a,b,r0,r1,curve=0,x=0,y=0){
  return t=>{const theta=mix(a,b,t),r=mix(r0,r1,t)+curve*sin(t*PI);return [x+r*cos(theta),y+r*sin(theta)]}
 }
 // A2. One edge in world space. Every part of the wake is concentric with it.
 // Angles advance only during the draw. The tail then clears behind the fixed tip.
 function moon(){
  if(u>=215)return;
  const pitch=-.145, edge=300, thick=min(1.56,w);
  const t=clamp((u-4)/29), wrap=1-pow(1-t,1.53), stop=1-S(44,149,u);
  const reach=wrap,spent=S(45,159,u),last=pitch+T*(reach-1);
  const first=pitch-T+.014+spent*(T-.11);
  const span=last-first;
  const [ink,blue,ice,pale,white]=col;
  const flash=1-S(35,119,u),light=1-S(44,160,u);
  const h=clamp((u+1)/7);
  // A brief strip of light grows straight out of the guard, ending on the same edge.
  if(flash>0){
   const tip=106+194*(1-(1-h)**3),heel=-86-191*(1-(1-clamp((u+2)/24))**2);
   const b=thick*(1-.74*S(29,111,u)),accent=1-S(55,117,u);
   g.save();g.rotate(pitch);
   haze(54,0,324,89*b,blue,.77*flash);
   haze(107,0,222,24*b,ice,.9*flash);
   // A single long wedge, with a hard leading edge and a blue trailing bevel.
   // Both the blade and its speed lines terminate at the same point.
   const crest=tip*.53, trailX=heel*.62;
   polygon([heel,0,trailX,-9*b,crest,-25*b,tip,0,crest,18*b,trailX,7*b],ink,.46*accent);
   polygon([heel,0,crest,-16*b,tip,0,crest,9*b,trailX,4*b],blue,.94*accent);
   polygon([heel,0,crest,-10*b,tip,0,crest,6*b],ice,.96*accent);
   polygon([heel,0,crest,-7*b,tip,0,crest,1.5*b],pale,.96*accent);
   polygon([heel,0,crest,-5*b,tip,0,crest,-.2*b],white,accent);
   const slide=S(-4,88,u);
   for(let i=0;i<7;i++){
    const sign=i%2===0?-1:1,y=sign*b*(11+17*rnd(i+21));
    const x=heel*(.84-.48*slide)+rnd(i+8)*116,ex=tip*(.29+.68*rnd(i+2));
    const oy=y*(.24+.54*rnd(i+13));
    polygon([x,y,x+.56*(ex-x),.44*y+.56*oy-b*(i===1?3.2:1.8),ex,oy],i<3?pale:ice,(.97-i*.07)*flash)
   }
   const knot=tip*.77;
   haze(knot,-1,95,18*b,ice,.93*accent);
   shard(knot,0,0,154,6.5*b,white,accent,.6);
   if(u<32)glint(20*w,0,0,46*thick,1-S(4,32,u));
   g.restore()
  }
  if(span>.012 && light>.004){
   g.save();g.rotate(first);
   // A continuous radial falloff joins the ribbons, keeping the floor readable.
   const fill=g.createRadialGradient(0,0,0,0,0,edge);
   for(const [d,c] of [[0,'#249bff0c'],[.53,'#0d61f305'],[.80,'#0d61f307'],[.94,'#147ef718'],[1,'#49deff29']])fill.addColorStop(d,c);
   g.beginPath();g.moveTo(0,0);g.arc(0,0,edge,0,span);g.closePath();
   g.globalAlpha=light*(1-spent);g.fillStyle=fill;g.fill();
   // All outlines use circular arcs with a fixed radius. Only the exposure changes.
   const stroke=(r,b,from,to,color,k)=>{
    if(k<.004 || to<=from || b<.1)return;
    g.lineWidth=b;g.strokeStyle=color;g.globalAlpha=clamp(k*fade);
    // This Skia binding starts its sweep gradient at twelve o'clock. Shift the
    // gradient's axis to three o'clock and leave the world-space edge in place.
    g.save();g.rotate(PI/2);
    g.beginPath();g.arc(0,0,r,from-PI/2,to-PI/2);g.stroke();g.restore()
   };
   const brush=(color,floor,focus)=>{
    const ramp=g.createConicGradient(0,0,0);
    const z=span/T,tail=.18+.82*reach;
    for(const [d,a] of [[0,0],[.045,0],[.14,.17],[.225,.45],[.32,.74],[.45,.27],[.53,.10],[.64,.37],[.78,.94],[.88,1],[.956,.76],[.99,.3],[1,0]]){
     let m=a**focus;
     if(d>0&&d<1)m=max(m,floor);
     const amount=clamp(m*(.91+tail*.09));
     ramp.addColorStop(d*z,color+Math.round(amount*255).toString(16).padStart(2,'0'))
    }
    ramp.addColorStop(1,color+'00');return ramp
   };
   const b=thick*(1-.72*spent),mid=brush(blue,0,1.35),mist=brush(ice,0,1.81);
   const steel=brush(pale,0,1.45),cut=brush(white,.13,.96);
   stroke(edge-11*b,54*b,0,span,mid,.24*light);
   stroke(edge-12*b,39*b,0,span,mid,.39*light);
   stroke(edge-8*b,24*b,0,span,mid,.56*light);
   stroke(edge-4*b,15*b,0,span,mist,.81*light);
   stroke(edge-2*b,8*b,0,span,steel,.92*stop);
   stroke(edge-1*b,3*b,0,span,cut,stop);
   // Glints break up the edge. Their centre lines share the exact same pole.
   // Shape just the width of each glint, with a limited number of samples.
   if(stop>.018){
    const fleck=(l,r,delta,weight,c,alpha)=>{
     let d=edge-delta*b;
     trail(arc(l*span,r*span,d,d),weight*(1-.74*spent)*thick/w,c,alpha*stop,Math.ceil(16*(r-l)*span),envelope)
    };
    fleck(.029,.249,1,2.2,pale,.81);
    fleck(.245,.427,5,2.2,ice,.84);
    fleck(.337,.568,-1,1.8,white,.77);
    fleck(.509,.771,0,1.5,ice,.96);
    fleck(.62,.952,15,2.1,pale,.88);
    fleck(.812,.994,24,1.7,ice,.88);
    fleck(.791,.99,1.2,5,white,.95);
    {
     fleck(.238,.348,16,1.3,ice,.74);
     fleck(.325,.391,12,1.8,white,.80);
     fleck(.671,.748,22,1.5,pale,.98);
     fleck(.762,.904,-5,1.6,pale,.85)
    }
   }
   g.restore();
   const x=edge*cos(last),y=edge*sin(last),bright=1-S(41,110,u);
   haze(x,y,87*thick,36*thick,ice,.86*bright,last+1.42);
   glint(x,y,pitch,55*thick,.98*bright);
  }
  // A few chips skim off the passing blade. No particles appear ahead of its tip.
  const count=34;
  for(let i=0;i<count;i++){
   const seed=i*19+39,p=(i+rnd(seed))/count,a=pitch+T*p;
   if(p>reach)continue;
   const age=clamp((u-4-29*(1-(1-p)**(1/1.53)))/(85+131*rnd(seed+1)));
   if(age<=0||age===1)continue;
   const d=edge+6-rnd(seed+2)*63+age*(22+23*rnd(seed+3)),q=age*(62+53*rnd(seed+4));
   const px=cos(a)*d-sin(a)*q,py=sin(a)*d+cos(a)*q+13*age**2;
   const opacity=S(0,.085,age)*(1-S(.24,1,age))*(1-S(160,215,u));
   if(i%4===0)haze(px,py,19,9,ice,.84*opacity,a+1.35);
   shard(px,py,a+1.28+.42*rnd(seed+7),4+(6+32*rnd(seed+5))*(1-age),thick*(1.8+2.8*rnd(seed+6)),i%3?pale:white,opacity,.76)
  }
 }
function sword(g,x,y,theta,f,c){
 g.save();g.translate(x,y);g.rotate(theta);
 let len=f*54;
 if(f>.01){
  haze(len*.54,0,len*.75,12,c[2],.53);
  g.fillStyle='#102038';g.beginPath();g.moveTo(-1,-4);g.quadraticCurveTo(len*.54,-2,len+3,-8);g.lineTo(len-4,0);g.quadraticCurveTo(len*.62,4,0,4);g.fill();
  g.fillStyle=c[2];g.beginPath();g.moveTo(0,-2.2);g.quadraticCurveTo(len*.49,-.4,len,-6);g.lineTo(len-6,0);g.quadraticCurveTo(len*.52,2.7,0,2.8);g.fill();
  g.strokeStyle='#ffffff';g.lineWidth=2;g.beginPath();g.moveTo(0,1.8);g.quadraticCurveTo(len*.62,2,len-2,-4);g.stroke()
 }
 g.fillStyle='#160f1d';g.fillRect(-16,-3,17,7);g.fillStyle='#c55032';g.fillRect(-13,-2,10,3);
 g.fillStyle='#ffda74';g.fillRect(-2,-7,4,15);g.fillRect(-15,-2,3,5);g.fillRect(-9,-2,2,4);
 g.restore()
}
// Local overlays have fixed art scale. They never inherit the combat radius.
function hand(){
 const wind=S(-60,-4,u)*(1-S(0,14,u)),snap=S(-2,18,u),returning=S(114,211,u);
 const free=snap*(1-returning);
 g.save();g.translate(-5,8);g.rotate(-.25-.28*wind);
 g.fillStyle='#0a0b1d';g.fillRect(-45,-4,45,8);g.fillStyle='#384d68';g.fillRect(-39,-2,32,3);
 g.fillStyle='#ffbb65';g.fillRect(-45,-3,4,6);g.fillRect(-8,-4,3,8);g.fillRect(-3,-4,3,8);g.restore();
 sword(g,-2+24*free,8-9*free,-.53+.51*snap-.91*returning+.67*S(207,258,u),free,col);
 if(u<0){
  haze(0,7,70,38,col[1],wind*.57);
  glint(0,7,-.29,wind*41,wind);
  for(let i=0;i<7;i++){
   const a=i*T/7-.4;
   shard(cos(a)*(60-44*wind),7+sin(a)*(60-44*wind),a,15,2,col[3],.86*wind,.75)
  }
 }else if(u<94)glint(19+47*free,-8,-.145,23,1-S(5,83,u));
 else if(u>162)glint(-4,8,-.25,16,S(162,216,u)*(1-S(216,260,u)));
}
function hit(){
 glint(0,0,-.145,29,.96*(1-S(16,112,u)));
 for(let i=0;i<3;i++){
  const a=-.84+i*.63,t=clamp(u/(104+i*27)),d=4+(2*t-t*t)*(25+4*i);
  shard(cos(a)*d,sin(a)*d+12*t*t,a,17-13*t,2.5,col[2+i],1-t*t,.75)
 }
}
// Each cell is rendered separately with transparent padding. The normal and
// forged series share timing and both have their mass centred at half a cell.
function cell(x,y,width,height,originX,originY,k,age,fn){
 const tile=createCanvas(width,height);
 g=tile.getContext('2d');g.translate(originX,originY);g.scale(k,k);u=age;fade=1;
 fn();
 out.drawImage(tile,x,y)
}
for(const [size,tip,radius,offset] of [[512,220,292.292,0],[256,103,132,1536]]){
 w=min(2.1,pow(300/radius,.64));
 const cols=2048/size;
 ages.forEach((age,i)=>cell(i%cols*size,offset+Math.floor(i/cols)*size,size,size,
  size/2,size/2,tip/300,age,moon))
}
[-22,-5,...ages].forEach((age,i)=>cell(1024+i%7*144,1792+Math.floor(i/7)*80,144,80,54,36,1,age,hand));
for(let i=0;i<7;i++)cell(1024+i*96,1952,96,96,48,48,1,i*24,hit);
sharp(sheet.toBuffer('image/png')).png({palette:true,colours:256,dither:0,effort:8,compressionLevel:9})
 .toFile(target).then(info=>console.log(info.width,info.height,info.size,target))
 .catch(err=>{console.error(err);process.exitCode=1});
