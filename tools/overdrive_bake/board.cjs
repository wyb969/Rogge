// Run node tools/overdrive_bake/board.cjs with @napi-rs/canvas and sharp.
// Everything except the active hero and the adaptive fall height is rendered
// offline. A second, airborne strip lets the feet start above tall viewports.
const {createCanvas:surface}=require('@napi-rs/canvas')
const {render}=require('./board_model.cjs')
const sharp=require('sharp'),path=require('node:path')
let c
const PI=Math.PI,T=PI*2,{sin,cos,abs,max,min,floor,round,sqrt,exp,pow}=Math
const sat=x=>max(0,min(1,x)),rr=(x,a,b)=>sat((x-a)/(b-a)),mix=(a,b,u)=>a+(b-a)*u,sm=(x,a=0,b=1)=>{let q=rr(x,a,b);return q*q*(3-2*q)},bell=(x,a,b)=>exp(-((x-a)**2)/(b*b)),win=(x,a,b,d)=>sm(x,a,a+d)*sm(x,b,b-d)
function rnd(n){return ()=>{n=(Math.imul(n,1664525)+1013904223)>>>0;return n/4294967296}}
const rand=(i)=>{let q=sin(i*932.71+772.51)*42865.23;return q-floor(q)}
const ink='#06162a',lemon='#ffdc5b',ice='#86f9ff',bone='#fffdea',cold='#569fcb'
function group(fn,x=0,y=0,ang=0,sx=1,sy=sx){c.save();c.translate(x,y);c.rotate(ang);c.scale(sx,sy);fn();c.restore()}
function alpha(v,fn){if(v<=0)return;let b=c.globalAlpha;c.globalAlpha=b*sat(v);fn();c.globalAlpha=b}
function rect(x,y,w,h,fill){c.fillStyle=fill;c.fillRect(round(x),round(y),round(w),round(h))}
function line(pts,color,w=1,cap='round'){c.beginPath();c.moveTo(pts[0],pts[1]);for(let i=2;i<pts.length;i+=2)c.lineTo(pts[i],pts[i+1]);c.lineWidth=w*1.3;c.lineJoin='round';c.lineCap=cap;c.strokeStyle=color;c.stroke()}
function poly(p,f){c.beginPath();for(let j=0;j<p.length;j+=2)c.lineTo(p[j],p[j+1]);c.closePath();c.fillStyle=f;c.fill()}
function oval(x,y,rx,ry,col,ang=0){if(rx<=0||ry<=0)return;c.beginPath();c.ellipse(x,y,rx,ry,ang,0,T);c.fillStyle=col;c.fill()}
function ring(x,y,rx,ry,color,w=1,start=0,end=T){if(rx<=0||ry<=0)return;c.beginPath();c.ellipse(x,y,rx,ry,0,start,end);c.strokeStyle=color;c.lineWidth=w*1.3;c.lineCap='butt';c.stroke()}
const bloom={}
function glow(x,y,rx,ry,col,str=.6){if(str<=0||rx<=0||ry<=0)return;let m=bloom[col];if(!m){m=bloom[col]=surface(128,128);let k=m.getContext('2d'),g=k.createRadialGradient(64,64,0,64,64,64);g.addColorStop(0,col);g.addColorStop(.3,col+'93');g.addColorStop(.68,col+'32');g.addColorStop(1,col+'00');k.fillStyle=g;k.fillRect(0,0,128,128)}
c.save();c.globalAlpha*=sat(str);c.globalCompositeOperation='lighter';c.drawImage(m,x-rx,y-ry,rx*2,ry*2);c.restore()}
function star(x,y,r,tone,ax=1){if(r<=0)return;glow(x,y,r*1.8,r*1.8,tone,.34);group(()=>{poly([0,-r,.17*r,-.17*r,r,0,.17*r,.17*r,0,r,-.17*r,.17*r,-r,0,-.17*r,-.17*r],tone);rect(-1,-1,2,2,'#ffffff')},x,y,0,ax,1)}
function burst(x,y,t,seed,scale=1,color=lemon,num=14,range=57){
 if(t<0||t>.75)return
 let R=rnd(842+seed*27)
 for(let i=0;i<num;i++){
 let life=t/(.24+R()*.38);let a=T*(i+R())/num,d=(.54+R()*.7)*range*scale
 if(life>1)continue
 let r=d*(.45+.76*life*(2-life)),lx=x+r*cos(a),ly=y+r*sin(a)+life*life*12*scale
 let size=(1-life)*10*scale
 alpha(min(1,(1-life)*2.2),()=>{
 if(i%4===0)star(lx,ly,min(4,size*.74),color)
 else if(i%3===0)rect(lx,ly,2,2,color)
 else line([lx,ly,lx+size*cos(a),ly+size*sin(a)],i%2?color:bone,1.6)
 })
 }
}
const lime='#c5ff56',cyan='#4cfcff'
function gate(x,y,t){
 let k=win(t,.025,1.74,.22),size=sm(t,.035,.40)
 let r=118*size*(.38+.62*sm(t,.31,.69))*(1+.15*bell(t,.31,.1)+.09*bell(t,1.12,.09))
 if(r<1||k<=0)return
 alpha(k,()=>{
 glow(x,y,r*1.55,r*.7,'#08ebf5',.51)
 group(()=>{
 for(let j of [0,1]){
 let d=r*(1+j*.067)
 ring(0,0,d,d,'#18b9cd58',7);ring(0,0,d,d,j?'#5aeff2':'#d9fff8',j?1.4:2.5)
 }
 for(let j=0;j<8;j++){
 let a=j*PI/4+t*1.9
 ring(0,0,r*.86,r*.86,j%2?lemon:'#78fff8',4,a,a+.58)
 let d=r*.72,aa=j*PI/4-t*2.6
 group(()=>{poly([d,0,d-5,-3,d-4,0,d-5,3],j%2?bone:lemon)},0,0,aa)
 }
 for(let j=0;j<56;j++){
 let a=j*T/56-t*.9,len=j%7===0?9:3.2,u=cos(a),v=sin(a)
 line([u*(r+10),v*(r+10),u*(r+10+len),v*(r+10+len)],j%7===0?lemon:ice,1.6)
 }
 for(let j=0;j<3;j++){
 let u=t*1.2+j*T/3
 line([cos(u)*r*.67,sin(u)*r*.67,cos(u+T/3)*r*.67,sin(u+T/3)*r*.67],'#8ff9e97e',1.4)
 }
 },x,y,0,1,.341)
 for(let i=0;i<18;i++){
 let a=T*i/18-.9*t,u=x+cos(a)*r,y0=y+sin(a)*r*.34,q=(t*1.37+rand(i))%1
 let h=(12+rand(i+12)*56)*win(t,.1,1.11,.25)
 if(h>0){let h1=y0-q*h;alpha((1-q)*.7,()=>{rect(u,h1,2,h*q,'#70ffff73');rect(u-1,h1-2,3,3,i%2?lemon:'#e0ffff')})}
 }
 for(let i=0;i<4;i++){
 let angle=t*3+i*PI/2;let u=x+r*cos(angle),v=y+r*sin(angle)*.34
 glow(u,v,27,13,'#40ffff',.35)
 star(u,v,5,ice,1.35)
 }
 })
}
function ringWave(x,y,t,R,co,width,life=.42){
 let u=rr(t,0,life)
 if(u<=0||u>=1)return
 let h=R*(1-(1-u)**2.9)
 alpha((1-u)**1.4,()=>{
 ring(x,y,h,h*.28,co,width*(1-u)+.8)
 for(let i=0;i<8;i++){let a=i*PI/4+t*1.2
 ring(x,y,h+6,h*.28+3,bone,2*(1-u)+.3,a,a+.11+rand(i)*.57)}
 })
}
function eject(x,y,dt,scale,seed,front){
 if(dt<=0||dt>1.22)return

 for(let j=0;j<19;j++){
 let R=rnd(seed+front*9181+9215*j),side=j%2?1:-1
 let off=R()*.116,v=rr(dt-off,0,.44+R()*.61),distance=(55+R()*116)*(1-(1-v)**2.75),r=(5+R()*19)*scale
 if(v<=0||v>=1)continue
 let px=x+(28+distance)*scale*side,py=y+(front?11:-11)*scale-14*v*scale+scale*R()*12
 let h=(1-v)*r*(.91+.6*sin(v*PI))
 alpha(.8*(1-v**2),()=>{
 let a=front?'#556675':'#3c5262',b=front?'#849191':'#63898d'
 oval(px,py,h*2.4,h*.34,a)
 for(let i=0;i<3;i++){
 let u=round(px+i*side*h*.69),w=h*(.74+sin(v*3+i*2)*.21)
 oval(u,py-h*.28,w,w*.67,a)
 oval(u-2,py-h*.43,w*.86,w*.55,b)
 ring(u-1,py-h*.39,w*.92,w*.72,'#c2ddc8',1.4,3.57,5.16)
 }
 rect(px-r,py-1,h*2,1,'#a4bcc0')
 })
 }
}
function crash(x,y,t){
 if(t<0)return
 let R=rnd(18381)
 alpha(1-sm(t,2,3.07),()=>{for(let i=0;i<14;i++){
 let a=i*T/14+(R()-.5)*.23,r=(75+R()*85)*sm(t,0,.12)
 if(r<1)continue
 let pts=[x+cos(a)*27,y+sin(a)*8]
 for(let j=0;j<5;j++){let b=a+(R()-.5)*.23,q=26+(r-26)*(j+1)/5;pts.push(x+q*cos(b),y+sin(b)*q*.36)}
 line(pts,'#889886',2.6);line(pts.map((a,j)=>a-(j%2)*1.2),'#091526',2.7)
 line(pts.slice(-4),'#0a1a25',1.5)
 alpha(sm(t,.7,.06),()=>line(pts,lemon,1.28))
 }})
 ringWave(x,y,t,270,'#a1fffb',9,.45)
 ringWave(x,y,t-.047,170,'#ffffc9',6,.54)
 glow(x,y,260,80,'#ffb25b',bell(t,.078,.116)*.66)
}
function scatter(x,y,t){
 if(t<=0||t>=1.16)return

 for(let j=0;j<62;j++){
 let R=rnd(5913*j+8169),side=j%2?1:-1,r=R(),d=R()*165+45,h=R()**2*86+10,v=rr(t-R()*.04,0,.49+R()*.65)
 let q=side*(d*(2*v-v*v)+37),z=y+R()*32-7
 let air=v<.68?sin(v/.68*PI):.24*sin(PI*(v-.68)/.32),py=z-air*h,px=x+q
 if(v===1||v===0)continue
 alpha(sm(v,1,.74),()=>{
 if(j%3===0){
 oval(px,z,4,1.4,'#10213199')
 group(()=>{poly([-4,0,-3,-4,3,-2,3,2,-1,3],'#0c1f31');poly([-4,0,-3,-4,2,-2,0,0],'#7e9390')},px,py,j+v*10,.34+r)
 }else{
 let u=9*(1-v)
 line([px-u*side,py+u*cos(v*PI*1.5),px,py],j%5?lemon:'#fbffe1',1+r)
 if(j%6===1)star(px,py,3*(1-v),lemon)
 }
 })
 }
}
function jet(x,y,t,f,side){
 if(f<=0)return
 let h=(57+sin(t*87)*9+cos(t*127)*6)*f,w=10+6*f
 glow(x,y+2,44,68,'#23edff',.65*f)
 alpha(.88*f,()=>{
 poly([x-w,y-10,x+w,y-9,x+8,y+h*.6,x+5,y+.4*h,x-3+side*6,y+h,x-6,y+.43*h,x-8,y+.7*h],'#268aff')
 poly([x-w*.82,y,x+w*.82,y,x+side*4,y+h*.78],'#63fbff')
 poly([x-w*.54,y,x+w*.54,y,x+side*2,y+h*.51],bone)
 })
}
function floorShadow(x,y,r,s=.24){oval(x,y,r*1.17,r*s*1.22,'#00142652');oval(x,y,r,r*s,'#00112383');oval(x,y,r*.7,r*s*.62,'#031320b0')}

// Match summon_art.gd's 1.36× pixel size. Ground and mech are composited in
// separate strip cells during free fall, sharing a fixed foot anchor afterwards.
const scale=1/1.36, ratio=scale/(1.2*2.1)
const cellW=160,cellH=128,cols=12,anchorX=80,anchorY=96
const sheet=surface(cellW*cols,cellH*10)
const atlas=sheet.getContext('2d')
function frame(n){
 const airborne=n>=100, t=airborne?(n-100+18)/30:n/30
 const canvas=surface(cellW,cellH)
 c=canvas.getContext('2d');c.imageSmoothingEnabled=false
 c.translate(anchorX,anchorY);c.scale(ratio,ratio)
 const x=0,y=0,mx=0,my=0,ms=1/ratio,D=t-1.1,g=sm(t,.79,1.1),boot=bell(t,3.087,.088)
 const model=(airborne||t>=1.1)?render(3,-.267+.267*sm(t,2.82,3.22),t,
      {pitch:.276+.144*sm(t,2.82,3.22),level:7,scale}):null
 const f=model&&{core:model.anchors.core,eye:model.anchors.eye,footL:model.anchors['foot-1'],footR:model.anchors.foot1,open:model.pose.open}
 if(!airborne){
 gate(x,12,t);ringWave(x,12,t-.09,151,cyan,3,.71)

 if(t>.25&&t<1.22){
 let b=win(t,.25,1.22,.22)
 for(let k=0;k<34;k++){
 let q=rand(51+k)
 let px=x+(q-.5)*258,py=16-((t*(270+q*170)+rand(17+k)*297)%310)
 let h=(k%3?12:48)*(1+g)
 alpha(b*(.1+q*.39),()=>rect(px,py-h,1+k%2,h,k%5?ice:lemon))
 }
 alpha(.08*b,()=>{poly([x-76,-339,x+75,-339,x+110,12,x-110,12],ice)})
 }
 if(t>.57){
 floorShadow(x,8,35+62*g,.235)
 crash(x,12,D)
 eject(x,12,D,1,51,0)
 }
 }
 if(model){
 const jetF=win(t,.58,1.154,.08)
 if(jetF>0){
 for(let k=0;k<19;k++){
 let u=rand(k*83),px=mx+(u-.52)*215,py=my-59-rand(k+161)*130
 let h=111+u*91
 alpha(jetF*.58,()=>poly([px-1,py-h,px+2,py-3,px-2,py],k%3?'#6affe8':'#d9fea1'))}
 for(let side of [-1,1]){
 let foot=side<0?f.footL:f.footR
 jet(mx+foot[0]*ms,my+foot[1]*ms+9,t,jetF,side)
 glow(mx+side*78,my-128,60,110,'#2adaff',.43*jetF)
 }
 }
 glow(x,my-103,126,123,'#8cfa85',.06+.43*boot)
 c.save();c.setTransform(1,0,0,1,0,0);c.drawImage(model.canvas,anchorX-model.w/2,anchorY-model.foot);c.restore()
 eject(x,12,D,1,55,1)
 scatter(x,12,D)
 }
 if(t>1.05&&t<1.38){
 let k=bell(t,1.123,.042)
 glow(x,12,263,38,'#ffaa42',k*.87)
 for(let side of [-1,1])star(x+side*62,12,14*k,lemon,3.5)
 }
 if(t>1.5){
 let [ux,uy]=f.core;ux=x+ux*ms;uy=y+uy*ms
 glow(ux,uy,50,55,'#23dfff',f.open*(.23+.11*sin(t*11)))
 let lock=bell(t,2.759,.064)
 glow(ux,uy,57,57,'#b7fe4e',lock*.68);star(ux,uy,9*lock,bone,2.1)
 let ex=x+f.eye[0]*ms,ey=y+f.eye[1]*ms
 if(t>=2.78){
 let alt=sm(t,2.84,3.1)
 glow(ex,ey,50,19,'#abff42',.77*alt)
 glow(ex,ey,151,7,'#97ff3a',boot)
 star(ex,ey,14*boot,'#dbff8c',5.9)
 glow(ux,uy,45,45,'#7cea2b',.33*alt)
 ringWave(x,12,t-3,241,lime,4,.51)
 burst(ux,uy,t-2.967,213,1.34,lime,22,77)
 }
 }


 if(t>2.36&&t<2.59)glow(x+f.core[0]*ms,y+f.core[1]*ms,40,39,'#54e7ff',.5*bell(t,2.48,.05))
 // Feather the ends of launch columns and fading shock waves before packing.
 c.setTransform(1,0,0,1,0,0)
 const data=c.getImageData(0,0,cellW,cellH)
 for(let y=0;y<cellH;y++)for(let x=0;x<cellW;x++){
  let k=(y*cellW+x)*4+3
  data.data[k]*=sm(min(x,cellW-1-x),1,7)*sm(y,1,20)*sm(cellH-y,2,8)
  if(data.data[k]<6)data.data[k]=0
 }
 atlas.putImageData(data,n%cols*cellW,floor(n/cols)*cellH)
}
for(let i=0;i<115;i++)frame(i)
sharp(sheet.toBuffer('image/png')).png({palette:true,colours:256,dither:0,effort:6})
 .toFile(path.resolve(__dirname,'../../assest/overdrive/board.png'))
 .then(info=>console.log(info)).catch(e=>{console.error(e);process.exitCode=1})
