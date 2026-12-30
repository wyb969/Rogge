// node tools/bake_sky_bolts.cjs   (pngjs)
// Three distinct whipping return strokes, two palettes, four time samples per stroke.
// Each 128x240 tile has anchor pixels at (64,16), (64,80), (64,144), (64,208).
// The right side of the sheet holds narrow independent side discharges.
const { PNG } = require('pngjs'), fs=require('node:fs'),path=require('node:path'),assert=require('node:assert');
const {sin,cos,PI,abs,max,min,hypot,round,exp,pow} = Math;
const sheet=new PNG({width:768,height:1440});
const clamp=x=>min(max(x,0),1);
const palettes=[
 [[250,85,16],[255,155,21],[255,223,65],[255,250,164],[255,255,244]],
 [[78,42,217],[129,77,255],[182,134,255],[225,217,255],[253,255,255]]
];
function render(palette,pose,tick,small){
 const colors=palettes[palette],w=small?64:128,h=small?96:240,
   ax=small?512+64*tick:w*tick,ay=(palette*3+pose)*240;
 const pixels=new Float32Array(w*h*5);
 // Accumulate coverage at each energy level. No dark seams at crossing filaments.
 function paint(x,y,r,index,amount){
  if(amount<=0.008)return;
  for(let j=max(0,Math.floor(y-r));j<=min(h-1,Math.ceil(y+r));j++){
   for(let i=max(0,Math.floor(x-r));i<=min(w-1,Math.ceil(x+r));i++){
    const d=hypot(x-i,y-j),k=(j*w+i)*5+index;
    const a=amount*(index<=1?clamp(1-(d/r)**2)**3:clamp(r+.5-d));
    if(a>pixels[k])pixels[k]=a;
   }
  }
 }
 const phase=pose*1.91+tick*.39;
 const a0=small?32:64,y0=small?6:16,n=small?80:192,focus=y0+n;
 const amp=[[1,.98,.82,.5],[.78,.7,.53,.35],[.63,.53,.39,.26]][pose][tick];
 const tip=[.83,1,.94,.72][tick];
 const drift=(s)=>sin(s*PI*5+phase)+.35*sin(s*PI*12+tick*.3);
 const bends=[[11,-16,9],[-16,12,-12],[6,-11,15]][pose];
 function lineX(s){
  const u=s*3,b=sin(PI*u)**2;
  // The three lobes share their end points, not their tangents or width.
  const x=b*(bends[min(2,Math.floor(u))]+3.1*drift(s))+sin(PI*6*s)*6*cos(phase);
  const jitter=sin(PI*3*s)*(1.54*sin(47*s+phase)+1.2*sin(98*s-phase)+.8*sin(142*s+phase));
  return a0+(x+jitter)*(small?.43:1);
 }
 function fork(x,y,sx,sy,f,tone,scale){
  const len=hypot(sx,sy);
  for(let i=0;i<=len*1.5;i++){
   const t=i/(len*1.5), fade=clamp(1-t*t), twist=scale*sin(PI*t)*(4*sin(t*6+f)+1.2*sin(t*23+f));
   const px=x+t*sx+twist,py=y+t*sy+scale*sin(t*8)*2;
   paint(px,py,2.4*scale,1,.6*tone*fade);paint(px,py,.78*scale,2,.95*tone*fade);
   paint(px,py,.42*scale,4,tone*fade*.96);
  }
 }
 for(let i=0;i<5;i++){
  const s=.12+i*.151+sin(phase+i)*.021,side=(pose+i)%2?1:-1;
  const k=small?.34:1;
  fork(lineX(s),y0+n*s,side*(18+6*sin(i*3+phase))*k,(15+11*cos(i+phase))*k,i,amp,k);
 }
 for(let j=0;j<=n*2;j++){
  const s=j/(n*2),y=y0+s*n,x=lineX(s);
  const surge=exp(-(((s-tick*.27-.18)*7)**2));
  const power=clamp(amp*(.85+.15*sin(s*25+phase)+surge*.39));
  const taper=(.72+.3*sin(s*PI)+.26*surge)*(small?.45:1);
  // Two loose filaments open behind the hot core then wrap back around it.
  for(const side of [-1,1]){
   const diff=sin(PI*s)*(sin(9*s+phase+side)*10+side*(7+tick*1.8));
   const echo=a0+(x-a0)*.73+diff*(small?.32:1);
   paint(echo,y,3.5*taper,1,.25*power);
   paint(echo,y,.82*taper,2,.68*power);
   paint(echo,y,.37*taper,3,.85*power);
  }
  if(pose===2 && tick>1 && sin(s*26+phase)<-.45)continue;
  paint(x,y,14*taper,0,.51*power);
  paint(x,y,8*taper,1,.86*power);
  paint(x,y,(2.55+power*.85)*taper,2,clamp(power*1.5));
  paint(x,y,(1.3+power*.93)*taper,3,clamp(power*1.6));
  paint(x,y,(.72+power*.62)*taper,4,clamp(power*2));
 }
 if(!small){
  const strength=tip*[1,.93,.68][pose],r=24*strength;
  paint(a0,focus,r*1.2,0,.68*strength);paint(a0,focus,r,1,.88*strength);paint(a0,focus,4+3*strength,3,strength);
  // Crossed, tapered diamond and little kicked-up showers. No screen wash.
  for(let k=0;k<8;k++){
   const a=k*PI/4,dx=cos(a),dy=sin(a),length=(k%2?10:k%4?18:29)*strength;
   for(let i=0;i<length;i+=.5){
    let s=i/length,thick=(k%2?1:3)*(1-s)**3+.35;
    paint(a0+dx*i,focus+dy*i,thick*1.7,2,strength*(1-s*.8));
    paint(a0+dx*i,focus+dy*i,thick,4,strength*(1-s*.46));
   }
  }
  for(let i=0;i<11;i++){
   const sign=i%2?1:-1, f=(tick+pose*1.08+.7)/6.65;
   const dx=sign*(11+31*abs(sin(i*17+.7))),dy=-10-36*abs(cos(i*7.73));
   for(let j=0;j<6;j++){
    const t=f-j*.012, x=a0+dx*t,y=focus+dy*t+17*t*t;
    paint(x,y,2.5,1,.42*amp);
    paint(x,y,(i%3===0?1.16:.74)*(1-j/8),j<2?4:2,clamp(1.9*amp)*(1-j/7));
   }
  }
 }
 for(let y=0;y<h;y++)for(let x=0;x<w;x++){
  const k=(y*w+x)*5;let a=0,r=0,g=0,b=0;
  for(let i=0;i<5;i++){
   const q=clamp(pixels[k+i]);if(q<.045)continue;
   a=a*(1-q)+q;r=r*(1-q)+q*colors[i][0];g=g*(1-q)+q*colors[i][1];b=b*(1-q)+q*colors[i][2];
  }
  if(a<.055)continue;
  assert(x>0 && x<w-1 && y>0 && y<h-1,'atlas bleed '+[small,x,y]);
  sheet.data.set([round(r/a),round(g/a),round(b/a),round(clamp(a)*15)*17],4*((ay+y)*sheet.width+ax+x));
 }
}
for(let i=0;i<2;i++)for(let j=0;j<3;j++)for(let k=0;k<4;k++)for(let small of [false,true])render(i,j,k,small);
fs.writeFileSync(path.join(__dirname,'../assest/effect/sky_bolts.png'),PNG.sync.write(sheet,{deflateStrategy:0}));
