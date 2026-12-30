// A compact pixel landscape generator for the crossing at the lake.
// Optional asset build dependency: pngjs. The game uses the baked PNG.
const fs = require("fs"), {PNG}=require("pngjs");
const W=480,H=270,scale=2,water=154,up=270,down=80,px=new Array(W*(H+up+down)),Y=y=>y<0?y+H+up+down:y;
let state=748919;
function rnd(){state=(Math.imul(state,1664525)+1013904223)>>>0;return state/4294967296}
function rr(a,b){return a+rnd()*(b-a)}
const {sin,cos,exp,abs,floor,round,min,max,sqrt,pow,hypot,PI}=Math;
const C=x=>Array.isArray(x)?x:[x>>16&255,x>>8&255,x&255], clamp=x=>min(1,max(0,x)), lerp=(a,b,t)=>a+(b-a)*t;
function mix(a,b,t){a=C(a); b=C(b);t=clamp(t);return a.map((n,i)=>lerp(n,b[i],t))}
const smooth=x=>x*x*(3-2*x),bell=x=>exp(-x*x);
function ramp(stops,x){let i=1;while(i<stops.length&&stops[i][0]<x) i++;if(i===stops.length)return C(stops[i-1][1]);let a=stops[i-1],b=stops[i];return mix(a[1],b[1],(x-a[0])/(b[0]-a[0]));}
function h(x,y){let v=Math.imul(x,31457517)^Math.imul(y,76418681)^549822;v=Math.imul(v^(v>>>12),1640531513);return ((v^(v>>>16))>>>0)/2147483648-1}
function N(x,y){let a=floor(x),b=floor(y),u=smooth(x-a),v=smooth(y-b);return lerp(lerp(h(a,b),h(a+1,b),u),lerp(h(a,b+1),h(a+1,b+1),u),v)}
function F(x,y){return N(x,y)*.62+N(x*2.12+34,y*2.12)*.32+N(x*4.1,y*4.1)*.18+N(x*8.27,y*8.27)*.095+N(x*15,y*15)*.06}
function put(x,y,c,a=1){x=round(x);y=round(y);if(x>=0&&y>=-up&&x<W&&y<H+down){let i=x+Y(y)*W;px[i]=a>=1?C(c):mix(px[i],c,a)}}
function line(x,y,X,Y,c,a=1){let r=max(1,Math.ceil(max(abs(X-x),abs(Y-y))));for(let i=0;i<=r;i++)put(lerp(x,X,i/r),lerp(y,Y,i/r),c,a)}
function streak(x,y,w,c,a=1){for(let i=0;i<w;i++)put(x+i,y,c,a)}
function halo(x,y,w,r,c,a=1){for(let v=-r;v<=r;v++)for(let u=-w;u<=w;u++){let d=1-(v*v/r/r+u*u/w/w);if(d>0)put(x+u,y+v,c,d*d*d*a)}}
function star(x,y,r,c){halo(x,y,r*5,r*5,c,.15);line(x-r+1,y,x+r-1,y,c,.55);line(x,y-r,x,y+r,c,.62);put(x,y,0xfffae4)}

// Portrait-only extension. Preserve original random sequence in the entire
// landscape window. The sky and tree silhouettes are painted across the seam.
const originalState=state;
const dome=[[-270,0x050927],[-200,0x090e38],[-136,0x0a1646],[-75,0x10174d],[-40,0x0b123e],[0,0x0b1043]];
function skyAxis(y){
 return 188-1.14*y-.00217*y*y+12*sin(y/28)*smooth(clamp(-y/38));
}
for(let y=-up;y<0;y++)for(let x=0;x<W;x++){
 const t=smooth(clamp(-y/28));
 const d=(x-222)/240,f=F(x/74,y/61);
 let e=y-(.026*(y-38)+8)*d*d+f*3;
 let k=ramp(dome,min(0,e));
 let a=bell((x+1.14*y-188+f*12)/51)*(1-y/105);
 k=mix(k,0x8394ff,a*(.15+.26*F(x/23+4,y/35))*(1-t));
 // Suspended galactic dust with a cool leading edge and violet inner veil.
 const u=x-skyAxis(y)+f*30;
 const p=F(x/53+22,y/68+12),q=F(x/19+12,y/12+71),r=F(x/7,y/5);
 const contour=u+15*p+6*q+2*r;
 const zone=clamp(1.06-.55*bell((y+195)/37)-.35*bell((y+277)/16));
 const curl=bell((contour-22)/18)*.28+bell((contour+8)/27)*.45+bell((contour+41)/55)*.16;
 k=mix(k,0x2549a3,t*clamp(.29+.55*f+.12*q)*bell((contour+45)/122));
 k=mix(k,0x6a4cba,t*zone*clamp(.18+.19*q+.3*p)*bell((contour-5)/60));
 k=mix(k,0x9e89db,t*zone*clamp(.48+.68*q+.17*r+.62*p)*curl);
 k=mix(k,0x57aafc,t*zone*clamp(.48+.61*q+.15*r+.73*p)*bell((contour+23)/17)*.52);
 k=mix(k,0xf6b3e5,t*zone*clamp(.25+.48*q+.27*r+.52*p)*bell(contour/18)*.62);
 k=mix(k,0x0c1540,t*zone*bell((contour+7+5*sin(y/11))/(8+5*f))*clamp(.38+.56*p-.86*q-.18*r));
 k=mix(k,0x4052bc,t*bell((x+y*.48-64-f*30)/74)*(.18+.27*q+.1*r));
 k=mix(k,0x04051f,t*clamp(abs((x-240)/208)**2*.3));
 put(x,y,k);
}
function jewel(x,y,r,c){
 halo(x,y,round(8*r),round(8*r),c,.14);
 halo(x,y,round(3*r),round(3*r),c,.32);
 for(let d=1;d<r*2.75;d++){
  const a=1-clamp(d/(2.75*r));
  for(let z of [-1,1]){
   put(x,y+d*z,c,a*a*.85);put(x+d*z,y,c,a*a*a*.9);
   if(r>2){put(x+d*z,y+d*z,c,a**5*.6);put(x+d*z,y-d*z,c,a**5*.6)}
  }
 }
 put(x,y,0xfffbf4);
}
for(let i=0;i<1740;i++){
 let x=rr(0,W),y=rr(-up,-1),v=rnd();
 let c=rnd()<.75?0xc2efff:0xffcee1;
 put(x,y,c,.16+.76*v**2);
 if(v>.985&&y<-5)star(x,y,rnd()>.5?2:1,0x9dc5ff);
}
for(let i=0;i<2870;i++){
 let y=rr(-up,-1),x=skyAxis(y)+(rnd()+rnd()+rnd()-1.5)*62;
 let v=rnd()**4;
 put(x,y,rnd()<.64?0xbdefff:0xffd5eb,clamp(-y/27)*(.07+.57*v));
 if(v>.991)star(x,y,1,0xb6b8ff);
}
for(let [x,y,r,c] of [[284,-179,3.1,0x82caff],[211,-74,2.7,0xa2ddff],[349,-140,1.75,0xffbfea],[162,-223,1.6,0xffc198],[190,-150,1.45,0x829ff3],[331,-246,1.83,0xf9d2ff],[275,-34,1.42,0xffcfdd],[115,-79,2.1,0x75bfff],[384,-227,2.5,0x9fdcff],[421,-82,2.3,0xffc5df],[93,-192,2.7,0xd4ccff],[148,-29,1.5,0xffbbf9]])jewel(x,y,r,c);
// Moonlit undergrowth behind the original meadow.
for(let y=H;y<H+down;y++)for(let x=0;x<W;x++){
 let f=F(x/42,y/16),a=bell((x-218)/156);
 put(x,y,mix(0x090820,0x261749,(.29+.42*f)*a));
}
state=originalState;
const sky=[[0,0x0b1043],[35,0x192a77],[65,0x414a9e],[90,0x8256a0],[112,0xdc7591],[132,0xff9a78],[150,0xffc481],[160,0xffda8f]];
for(let y=0;y<water;y++)for(let x=0;x<W;x++){
 let d=(x-222)/240,f=F(x/74,y/61);
 let e=y-(.026*(y-38)+8)*d*d+f*3;
 let k=ramp(sky,e);
 // wisps of the milky way
 let a=bell((x+1.14*y-188+f*12)/51)*(1-y/105);
 k=mix(k,0x8394ff,a*(.15+.26*F(x/23+4,y/35)));
 k=mix(k,0xffdf97,.56*bell(d*3.5)*bell((y-136)/29));
 put(x,y,k);
}
for(let i=0;i<535;i++){
 let x=rr(0,W),y=rr(0,97),v=rnd();
 put(x,y,rnd()<.7?0xc2f2ff:0xffcfdd,(.25+.72*v)*(1-y/112));
 if(v>.98&&y<70)star(x,y,rnd()>.6?2:1,0x96d6ff);
}
function cloud(x0,y0,L,width,slope,curvature,col,seed){
 function depth(x,y){
 let t=(x-x0)/L;
 let dx=x*.024+seed, z=(y-y0-(x-x0)*slope-curvature*t*t)/width;
 return .73-z*z-t*t+F(dx*1.4,z*1.35+seed)*1.54+F(dx*.65,z*.48+seed+54)*.85;
 }
 for(let x=0;x<W;x++)for(let y=0;y<water;y++){
 let d=depth(x,y);if(d<0)continue;
 let slope=depth(x+.8,y+1);
 let l=clamp(.8*clamp(.64-d*.52)+(d-slope)*.85+.14*F(x/20,y/2.5));
 let t=l>.74?4:l>.54?3:l>.31?2:l>.15?1:0;
 put(x,y,col[t],.45+.52*clamp(.23+abs((x-x0)/L)*.3+d));
 }
}
const velvet=[0x282563,0x523783,0x894eaa,0xcd569b,0xff989a];
const dusk=[0x573480,0x9a418b,0xe0598b,0xfe8c8a,0xffca8c];
const vermilion=[0xb24979,0xd25475,0xf27079,0xff977c,0xffbb87];
cloud(31,30,162,15,.225,-3,velvet,71);
cloud(408,42,149,15,-.37,-3,velvet,83);
cloud(347,81,93,6,-.215,-2,dusk,95);
cloud(38,70,178,10,.208,-5,dusk,45);
cloud(122,103,83,3,.135,0,vermilion,53);
cloud(458,87,120,22,-.18,-1,dusk,73);
cloud(323,116,132,3,-.096,-1,vermilion,183);
cloud(22,109,98,11,.031,2,dusk,124);
for(let i=0;i<180;i++){
 let x=rr(0,W), y=rr(95,139)-abs(x-224)*.04, w=rr(2,28);
 line(x,y,x+w,y+(227-x)*w*.00059,rnd()<.4?0xffdb98:0xd64f77,rr(.1,.42));
}
halo(222,137,108,54,0xffaa62,.14);
halo(222,137,37,32,0xffdc79,.68);
halo(222,137,15,13,0xfff7a2,.85);
for(let y=131;y<144;y++)for(let x=213;x<231;x++)if(hypot(x-222,y-137)<6.6)put(x,y,0xfff6c3);
// horizontal scarlet cloudlets against the sun
streak(195,138,24,0xffb669,.82);streak(221,140,21,0xffc579,.8);
function fir(x,y,H,C){
 let w=H*rr(.095,.21);
 line(x,y,x,y-H,C);
 for(let t=0;t<H;t++){let width=t/H*w;streak(x-width*rr(.35,1.2),y-H+t,width*rr(1.1,1.75)+1,C)}
}
function mountains(knots,roughness,seed,top,low,glint,trees){
 let heights=[];
 for(let x=0;x<W;x++){
 let k=1;while(k<knots.length-1&&x>knots[k][0])k++;
 let [xx,a]=knots[k-1],[xxx,b]=knots[k];
 let v=lerp(a,b,clamp((x-xx)/(xxx-xx)))+roughness*(F(x/28+seed,seed)+.24*F(x/3,42+seed));
 heights.push(round(v))
 }
 for(let x=0;x<W;x++){
 let y0=heights[x];
 for(let y=y0;y<water;y++){
 let d=y-y0,depth=clamp((y-103)/52),face=(heights[max(0,x-3)]-heights[min(W-1,x+3)])*(x>222?1:-1);
 let n=F((x+(x>222?1:-1)*y*.58)/14,y/17+seed);
 let l=.18*(face*exp(-d*.16)+6*n);
 let c=mix(top,low,pow(depth,1.4));
 c=mix(c,glint,clamp(l)*.215*exp(-d*.044));
 put(x,y,c);
 }
 if(trees&&rnd()<.8&&y0<153)fir(x,y0+3,rr(1,trees)*clamp((160-y0)/14),mix(top,low,pow(clamp((y0-103)/52),1.4)));
 }
}
mountains([[0,110],[48,124],[96,102],[114,106],[147,119],[168,113],[208,140],[225,145],[248,132],[257,136],[285,124],[307,105],[337,117],[386,105],[447,98],[480,112]],8,105,0x9d5984,0xffb184,0xffdb98,0);
mountains([[0,92],[28,100],[76,128],[105,125],[158,136],[183,132],[242,151],[273,143],[315,126],[369,115],[405,119],[473,86],[480,88]],7,402,0x66477e,0xb9768b,0xffc67c,0);
mountains([[0,106],[48,97],[75,112],[98,114],[168,146],[202,150],[242,159],[266,155],[333,136],[363,120],[401,129],[445,110],[480,110]],6,222,0x383270,0x8d5e83,0xe3a294,4);
mountains([[0,101],[55,128],[72,138],[94,136],[125,146],[174,155],[278,160],[323,152],[354,142],[409,134],[433,119],[480,100]],4,346,0x1d2450,0x463967,0xac6f9d,8);
mountains([[0,131],[33,144],[77,149],[111,157],[218,161],[356,158],[401,153],[439,141],[480,144]],3,33,0x0e1d43,0x1b2352,0x784a76,9);
for(let i=0;i<180;i++){
 let x=rnd()<.62?rr(45,203):rr(297,431), y=rr(149,154);
 streak(x,y,rr(.3,1.8),0xffc387,rr(.14,.9));
}
for(let y=water;y<225;y++)for(let x=0;x<W;x++){
 let t=(y-water)/65,n=N(x/(4+11*t),y*10)+.39*N(x/43,y*2);
 let ref=px[min(water-1,(water-1-floor((y-water)*1.2+n*(1+t)*3)))*W+max(0,min(W-1,round(x+12*n)))]||[43,37,76];
 let k=mix(0x9b649b,0x282357,t);
 k=mix(k,ref,.46-.22*t);
 k=mix(k,0x142653,.64*(abs(x-228)/242)**1.4);
 k=mix(k,0xff9881,bell((x-224)/(24+60*t))*(1-t*.9)*.55);
 k=mix(k,0xffc786,bell((x-222+n*11)/(10+31*t))*(1-.8*t)*clamp(1+n*.7));
 if(n>.62)k=mix(k,0xffbab4,.14*(1-t*.6));if(n<-.6)k=mix(k,0x251b63,.16);
 put(x,y,k);
}
for(let i=0;i<1250;i++){
 let y=rr(154,222),t=(y-154)/64,x=rr(-10,W),w=rr(2,7+12*t);
 streak(x,y,w,rnd()<.6?0x1e1c4b:0xe990b7,rr(.1,.32));
}
for(let i=0;i<250;i++){
 let t=rnd()**1.45, x=222+(rnd()+rnd()+rnd()-1.5)*(20+t*84),y=154+t*60;
 streak(x,y,rr(1,5+14*t),mix(0xfff6a6,0xffa686,t+.12),rr(.3,1)*clamp(1.3-t));
}
for(let i=0;i<28;i++){
 let x=rnd()<.5?rr(64,152):rr(320,446);
 for(let j=0;j<6;j++){streak(x+rr(-3,2),154+rr(0,12),rr(.4,3),0xffb472,rr(.06,.52))}
}
// A worn path on the bank.
const edge=x=>round(215 - 15*pow(abs((x-240)/240),4)+F(x/55,6)*5);
for(let x=0;x<W;x++){
 let y0=edge(x),a=bell((x-222)/124);
 for(let y=y0;y<H;y++){
  let k=F(x*.08,y*.41),v=bell((y-225)*.2);
  let c=mix(0x110e2d,0x30224c,k+.18+v*.8);
  c=mix(c,0x7a3764,.28*a*v);
  c=mix(c,0xce6284, .52*a*bell((y-y0)*.4));
  put(x,y,c);
 }
 for(let i=0;i<6;i++){
  let k=max(1,rr(2,7+(215-y0)*.77));
  let t=rr(-4,4);
  line(x,y0+rr(0,5),x+t,y0-k,mix(0x121031,0x673772,rnd()*.85));
  put(x+t,y0-k,0xf7818f,rnd()*.75*a);
 }
}
for(let i=0;i<690;i++){
 let x=rr(0,W),y=rr(220,233);
 streak(x,y,rr(.2,6),rnd()<.65?0x0d0b24:0xd9647e,rr(.03,.24));
}
function blade(x,y,w,h,c,b=1,s=0){
 for(let i=0;i<=h;i++){
  let u=i/h;
  let r=x+w*u**1.65;
  streak(r,y-i,b*(1-u)+.5,c);
  if(s&&u>.59)line(r,y-i,r+rr(-2,2),y-i-rr(0,4),s,.65);
 }
}
function floret(x,y,c){
 line(x,y,x+rr(-4,4),y+rr(4,13),0x27204a);
 streak(x-1,y,rr(2,4),c);put(x,y-1,c);put(x,y+1,0x9c497c);put(x+1,y-1,0xffbd8a);
}
for(let j=0;j<3;j++){
 for(let i=0;i<162;i++){
  let x=rr(-10,W+10);
  let z=pow(abs((x-240)/240),2.5);
  let y=251+15*j+7*F(x/40,j)-16*z;
  let col=mix([0x19123a,0x120e2a,0x09071e][j],[0x904883,0x493378,0x20224f][j],rnd()*.58);
  for(let r=0;r<25;r++){
   let t=rr(3,17+32*z),u=x+rr(-10,10),v=y+rr(-2,9);
   blade(u,v,rr(-.8,.9)*t,t,rnd()<.53?col:[0x120e2c,0x0d0a25,0x090820][j],rr(.3,2.4));
   line(u,v-1,u,270,[0x120e2c,0x0d0a25,0x090820][j]); if(v>262)line(u,270,u,v+9,[0x120e2c,0x0d0a25,0x090820][j]);
  }
  if(rnd()<.23)for(let n=0;n<rr(1,5);n++){
   let c=[0xed708e,0xb467a7,0xeeb78b,0x6c73cb,0xfe9196][floor(rnd()*5)];
   floret(x+rr(-8,8),y-rr(7,18+z*22),c);
  }
 }
}
for(let x0 of [22,62,422,475]){
 let dir=x0>240?-1:1;
 for(let k=0;k<15;k++)blade(x0+rr(-13,13),261,rr(-16,39)*dir,rr(35,94-abs(x0-(x0>240?480:0))*.56),0x0b0922,1.6,mix(0x281846,0xbb648b,rnd()*.46));
 for(let i=0;i<45;i++)blade(x0+rr(-20,20),265,rr(-27,47)*dir,rr(13,62),mix(0x090821,0x322059,rnd()*.66),rr(1,3));
}
// A canopy at the upper corner catches the last light below.
function spray(x,y,w,h){
 for(let i=0;i<w*h*.53;i++){
  let u=rr(-1,1),v=rr(-1,1);if(u*u+v*v>1)continue;
  let a=x+w*u,b=y+h*v;
  let c=mix(0x090920,0x292053, clamp(v*.48+rnd()*.55));
  if(v>.4&&rnd()<.17)c=mix(0x281c46,0x904875,rnd()*.65);
  line(a,b,a+rr(.5,3),b+rr(-2,2),c);
 }
}
function branch(x,y,d,r){
 let a=x,b=y;
 for(let i=0;i<7;i++){
  let X=x+d*(i+1)/7,Y=y+r*(i+1)/7+sin(i*.65)*3+rr(-2,2);
  for(let g=0;g<1+(7-i)*abs(d)*.012;g++)line(a,b+g,X,Y+g,0x0d0b26);
  a=X;b=Y;
  if(i>0&&abs(d)>35&&rnd()<.8)branch(X,Y,d*rr(.19,.36),rr(-21,13));
  if(i>3||abs(d)<30)spray(X,Y,rr(6,14),rr(3,7));
 }
}
branch(-8,46,48,-28);branch(-6,1,84,3);
branch(489,-4,-41,10);




// Position the outer canopy well clear of the protagonists.
branch(28,-283,129,28);branch(-10,-232,83,7);
branch(471,-285,-120,34);branch(495,-229,-77,-2);
branch(-15,-143,94,-10);branch(-11,-121,63,-11);
branch(511,-86,-95,8);branch(486,-62,-57,-5);
const center=px.slice(0,H*W);
for(let j=0;j<4;j++){
 for(let n=0;n<115;n++){
  let x=rr(-4,W+4), y=295+j*21+11*F(x/41,j),s=mix(0x0d0a28,0x05051b,j/3);
  let l=mix(s,[0x262352,0x47316a,0x26235a,0x171846][j],rnd()*.7);
  for(let a=0;a<19;a++){
   let u=x+rr(-11,11),v=y+rr(-3,7),h=min(v-271,rr(9,25+j*3)),c=rnd()<.64?s:l;
   blade(u,v,rr(-.6,.78)*h,h,c,rr(1,2.3));
   line(u,v-4,u,v+15,s);
  }
  if(rnd()<.14&&j<3){
   for(let i=0;i<rr(2,7);i++){
    const b=rr(-9,9),c=mix([0xa468c0,0xb2547d,0x5067c1,0xbe6687][floor(rr(0,4))],0x241845,.3*j);
    let a=x+b, v=y-rr(5,19);
    line(x,y,a,v,0x252047);
    streak(a-1,v,rr(2,5),c);put(a,v-1,c);put(a+1,v-1,c);put(a,v+1,0x63345c);
    put(a+1,v,mix(c,0xffce90,.72-.13*j));
   }
  }
 }
}
function leaf(x,y,w,h,c){
 for(let v=0;v<=h;v++){
  let t=v/h;
  let a=x+w*t**1.4;
  let d=.135*h*pow(sin(t*PI),1.9)+.4;
  streak(a-d*.5,y-v,d,c);
  put(a-d*.5,y-v,0x635291,.11*t);
 }
}
for(let x0 of [15,81,129,158,284,323,353,438,466]){
 for(let a=0;a<17;a++){
  let x=x0+rr(-21,23),y=rr(340,376),t=x0<225?1:-1;
  let c=mix(0x06061b,0x1c1850,rnd()*.52);
  let h=rr(28,60);
  leaf(x,y,t*rr(-.48,.83)*h,h,c);
 }
}
for(let i=0;i<46;i++){
 let x=rr(4,476),y=rr(273,348),r=rnd(),c=rnd()<.48?0xffcc62:0xfba960;
 let w=round(4+10*r);
 halo(x,y,w,w,c,.16*r);
 halo(x,y,round(w*.37),round(w*.37),c,.5*r);
 put(x,y,0xffebb2,.41+.59*r);
 if(r>.86)put(x+1,y,0xffb55e,.56);
}
for(let i=0;i<center.length;i++)px[i]=center[i];
const htot=up+H+down;
const out=new PNG({width:W*scale,height:htot*scale});
for(let y=0;y<htot*scale;y++)for(let x=0;x<W*scale;x++){const a=px[Y(floor(y/scale)-up)*W+floor(x/scale)],o=(x+y*W*scale)*4; for(let i=0;i<3;i++)out.data[o+i]=Math.round(a[i]);out.data[o+3]=255;}
fs.writeFileSync(require('node:path').join(__dirname, '../assest/reversal/dusk.png'),PNG.sync.write(out,{colorType:2}));
