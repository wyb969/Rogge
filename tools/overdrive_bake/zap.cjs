// node tools/overdrive_bake/zap.cjs (Node 24, @napi-rs/canvas 0.1.100, sharp 0.35).
// One texture region includes the ground, displaced silhouette, joint pose and arcs.
// A held zap cycles back to its first cel without a blank frame.
const {createCanvas:surface, loadImage}=require('@napi-rs/canvas');
const sharp=require('sharp');
const fs=require('node:fs');
const assert=require('node:assert/strict');
const path=require('node:path');
const root=path.join(__dirname,'../..');
const size=128, frames=16, foot=96;
// Rows correspond to the profile IDs in electric_zap_visual.gd.
// The last three use different silhouettes and headwear from the default hero.
const kinds=['hero','small','runner','heavy','range','knight','lizard','tide','thunder','wind-ranged','aegis','heroB','heroC','heroD'];
let c;
const PI=Math.PI,T=PI*2,{sin,cos,abs,max,min,floor,round,exp,pow}=Math
const sat=x=>max(0,min(1,x)), mix=(a,b,u)=>a+(b-a)*u, bell=(x,a,b)=>exp(-((x-a)**2)/(b*b))
function rnd(n) {
  return ()=> {
    n=(Math.imul(n,1664525)+1013904223)>>>0;
    return n/4294967296;
  }
}
const ink='#06162a',lemon='#ffdc5b',ice='#86f9ff',bone='#fffdea'
function group(fn,x=0,y=0,ang=0,sx=1,sy=sx) {
  c.save();
  c.translate(x,y);
  c.rotate(ang);
  c.scale(sx,sy);
  fn();
  c.restore()
}

function alpha(v,fn) {
  if(v<=0)return;
  let b=c.globalAlpha;
  c.globalAlpha=b*sat(v);
  fn();
  c.globalAlpha=b
}

function rect(x,y,w,h,fill) {
  c.fillStyle=fill;
  c.fillRect(round(x),round(y),round(w),round(h))
}

function line(pts,color,w=1,cap='round') {
  c.beginPath();
  c.moveTo(pts[0],pts[1]);
  for (let i=2;i<pts.length;i+=2)c.lineTo(pts[i],pts[i+1]);
  c.lineWidth=w;
  c.lineJoin='round';
  c.lineCap=cap;
  c.strokeStyle=color;
  c.stroke()
}

function poly(p,f) {
  c.beginPath();
  for (let j=0;j<p.length;j+=2)c.lineTo(p[j],p[j+1]);
  c.closePath();
  c.fillStyle=f;
  c.fill()
}

function oval(x,y,rx,ry,col,ang=0) {
  if(rx<=0||ry<=0)return;
  c.beginPath();
  c.ellipse(x,y,rx,ry,ang,0,T);
  c.fillStyle=col;
  c.fill()
}

function ring(x,y,rx,ry,color,w=1,start=0,end=T) {
  if(rx<=0||ry<=0)return;
  c.beginPath();
  c.ellipse(x,y,rx,ry,0,start,end);
  c.strokeStyle=color;
  c.lineWidth=w;
  c.lineCap='butt';
  c.stroke()
}
const bloom={}

function glow(x,y,rx,ry,col,str=.6) {
  if(str<=0||rx<=0||ry<=0)return;
  let m=bloom[col];
  if(!m) {
    m=bloom[col]=surface(128,128);
    let k=m.getContext('2d'),g=k.createRadialGradient(64,64,0,64,64,64);
    g.addColorStop(0,col);
    g.addColorStop(.3,col+'93');
    g.addColorStop(.68,col+'32');
    g.addColorStop(1,col+'00');
    k.fillStyle=g;
    k.fillRect(0,0,128,128)
  }
  c.save();
  c.globalAlpha*=sat(str);
  c.globalCompositeOperation='lighter';
  c.drawImage(m,x-rx,y-ry,rx*2,ry*2);
  c.restore()
}

function star(x,y,r,tone,ax=1) {
  if(r<=0)return;
  glow(x,y,r*1.8,r*1.8,tone,.34);
  group(()=> {
    poly([0,-r,.17*r,-.17*r,r,0,.17*r,.17*r,0,r,-.17*r,.17*r,-r,0,-.17*r,-.17*r],tone);
    rect(-1,-1,2,2,'#ffffff')},x,y,0,ax,1)
}

function bolt(ax,ay,bx,by,am,w,seed,gold=false,fork=true) {
  let R=rnd((seed+3)*2793),dx=bx-ax,dy=by-ay,len=Math.hypot(dx,dy)||1,n=max(3,round(len/8))
  let pts=[ax,ay]
  for (let i=1;i<n;i++) {
    let v=i/n+(R()-.5)*.76/n,jit=(R()-.5)*am*2*pow(sin(PI*v),.5)
    pts.push(round(ax+dx*v-jit*dy/len),round(ay+dy*v+jit*dx/len))
  }
  pts.push(bx,by)
  if(fork&&len>22) {
    let q=floor(n*(.2+.42*R()))*2,sg=R()<.5 ? -1 : 1
    bolt(pts[q],pts[q+1],pts[q]+dx*.21-dy*.22*sg,pts[q+1]+dy*.21+dx*.22*sg,am*.45,w*.49,seed+431,gold,false)
  }
  line(pts,gold ? '#fe942342' : '#1b88ff43',w*6)
  line(pts,gold ? '#ffb220' : '#39c8ff',w*2.5)
  line(pts,gold ? '#ffffbd' : '#efffff',w*1.13)
}

function burst(x,y,t,seed,scale=1,color=lemon,num=14,range=57) {
  if(t<0||t>.75)return
  let R=rnd(842+seed*27)
  for (let i=0;i<num;i++) {
    let life=t/(.24+R()*.38);
    let a=T*(i+R())/num,d=(.54+R()*.7)*range*scale
    if(life>1)continue
    let r=d*(.45+.76*life*(2-life)),lx=x+r*cos(a),ly=y+r*sin(a)+life*life*12*scale
    let size=(1-life)*10*scale
    alpha(min(1,(1-life)*2.2),()=> {
      if(i%4===0)star(lx,ly,min(4,size*.74),color)
      else if(i%3===0)rect(lx,ly,2,2,color)
      else line([lx,ly,lx+size*cos(a),ly+size*sin(a)],i%2 ? color : bone,1.6)
    })
  }
}

function cage(x,y,rx,ry,t,id,p) {
  let g=floor(t*23),r=rnd(35801+23*id+893*g)
  glow(x,y,rx*1.35,ry*1.34,'#228aff',.20+.08*p)
  for (let j=0;j<5;j++) {
    let start=(j+.11)*T/5+.24*sin(t*12+id)+.25*r()
    let end=start+.44+.56*r()
    let pts=[]
    for (let i=0;i<9;i++) {
      let a=mix(start,end,i/8),h=1.0+(r()-.49)*.20+((i%2)*2-1)*.04
      pts.push(round(x+cos(a)*rx*h),round(y+sin(a)*ry*h))
    }
    let gld=j%3===0
    line(pts,gld ? '#fbbb343b' : '#34c3ff44',5.3)
    line(pts,gld ? '#ffad19' : '#2dcbff',2.5)
    line(pts,gld ? '#fff491' : '#dfffff',1.12)
    if(r()>.3) {
      let u=x+rx*1.19*cos(end+.24),v=y+ry*1.17*sin(end+.24)
      bolt(pts[14],pts[15],u,v,4,1,153*j+g+id,gld,false);
      if(j%2)star(u,v,r()*2+1.5,gld ? lemon : ice)
    }
  }
}

// Alternate heroes keep a fluttering scarf, goggles or an apprentice's cap.
function headwear(k,x,y,f,arm,m) {
  group(()=> {
    if(k==='heroB') {
      const a=sin(arm*3)*3;
      outlined([-6,1,-17,-6+a,-25,-5+a,-18,-2+a,-21,3+a,-13,-1,-6,5],'#33aab0',1.4);
      line([-8,2,-16,-4+a,-20,-4+a],ice,1.7);
      outlined([-10,-3,-8,-8,1,-11,9,-6,5,-4,9,-2,3,-3,0,-2,-1,-4,-5,-4,-8,1],'#e85753');
    } else if(k==='heroC') {
      outlined([-11,-3,-9,-8,-3,-11,5,-10,11,-5,10,-2,3,-4,0,-3,-5,-4,-10,-2],'#ac6b2e');
      line([-10,-5,9,-5],lemon,2);
      for (let j of [-1,1]) {
        joint(4.6*j,-5.3,3,'#4de6ff');
        rect(4.6*j-2,-7,2,2,bone)
      }
    } else if(k==='heroD') {
      outlined([-15,-2,-18,4,-17,-5,-12,-10,-3,-13,9,-5,14,-2,8,1,-9,1,-9,-6],'#8046bd');
      line([-9,-1,10,-1],'#ffc056',2);
      joint(-17,5,2.5,lemon);
      line([-12,-9,-4,-11,3,-8],'#e9c0ff',1.6)
    } else {
      outlined([-16,0,-9,-2,-7,-7,4,-7,7,-2,13,0,7,2,-10,2],'#b38244',1.15);
      poly([-14,0,-6,-2,-6,-6,4,-6,6,-1,11,0],lemon);
      rect(-7,-3,14,2,'#15566c');
      rect(-12,0,22,1,'#fff4a6')
    }
  },x-2.8-3*arm,y-10-f*(k==='heroB'||k==='heroC' ? .3 : .83),-.19-.26*m+.12*sin(arm))
}

// Joint coordinates in the character plane. Delayed extremities overshoot the torso.
function joint(x,y,r=2,co=bone) {
  oval(x,y,r+1.25,r+1.25,ink);
  oval(x,y,r,r,co);
  if(r>=2)oval(x-.35,y+.4,r*.47,r*.47,'#63c4d6')
}

function femur(ax,ay,bx,by,w=3,col=bone) {
  let dx=bx-ax,dy=by-ay,h=Math.hypot(dx,dy);
  group(()=> {
    let s=w*.5;
    let p=[0,0,h,0];
    line(p,ink,w+2.7);
    line(p,col,w);
    line([1,s*.6,h-1,s*.6],'#5ebed3',w*.32);
    for (let x of [0,h]) {
      oval(x,0,s+.1,s*1.37,col);
      oval(x,s*.83,s*.86,s*.46,'#7ed2e2')}},ax,ay,Math.atan2(dy,dx))
}

function spine(p,w) {
  line(p,ink,w+2.8);
  line(p,'#81dce8',w);
  for (let j=0;j<p.length-2;j+=2) {
    let [x,y,u,v]=p.slice(j,j+4),n=max(1,round(Math.hypot(x-u,y-v)/w));
    for (let i=0;i<n;i++) {
      let a=i/n;
      line([mix(x,u,a)-w*.48,mix(y,v,a),mix(x,u,a)+w*.48,mix(y,v,a)],bone,w*.6)}}
}

function outlined(pts,fill,w=1.5) {
  line([...pts,pts[0],pts[1]],ink,w*2);
  poly(pts,fill)
}

function eye(x,y,r,t,ang=0) {
  group(()=> {
    oval(0,0,r,r*1.08,ink);
    group(()=> {
      poly([0,-r*.9,-r*.6,.12*r,-.06*r,.12*r,-.19*r,r*.89,.65*r,-r*.2,.09*r,-r*.2,.32*r,-r*.9],lemon)},0,0,0.12*sin(t*24));
    rect(0,-.54*r,1,1,'#fff')},x,y,ang)
}

function skull(x,y,sc,rot,t,mouth,helm=false) {
  group(()=> {
    let h=3+mouth*4.2
    if(helm)for (let j of [-1,1])group(()=> {
      outlined([7,-4,12,-7,14,-13,16,-5,13,0,9,2],'#86cbdf',1.35);
      line([10,-4,13,-6,14,-10],bone,1.8)},0,0,0,j,1)
    outlined([-8,-8,-4,-10,4,-10,8,-8,10,-4,10,2,7,5,6,7,-4,7,-6,4,-9,3,-10,-3],'#7cc9df')
    poly([-8,-7,-4,-10,4,-10,8,-8,10,-4,10,1,6,4,5,6,-4,6,-5,3,-8,1],bone)
    line([-6,-7,-3,-8,2,-8],'#ffffff',1.3)
    let e=.45*sin(35*t)
    eye(-3.5+e,-1,3.6,t,-.15);
    eye(4.9+e,-1.4,3.5,t,.1)
    poly([1,1,-.5,3.6,2.55,3.6],ink)
    group(()=> {
      outlined([-5,5,6,5,6,h+4,4,h+6,-3,h+6,-5,h+4],ink,.9)
      for (let j=-1;j<=1;j++) {
        rect(.1+j*3.5,4,2.6,2.35,bone);
        rect(.35+j*3.45,h+2,2.4,2,'#b5e7ef')
      }
      line([-4,h+3,-3,h+5,4,h+5,6,h+3],bone,2.2)
    },0,0,.15*mouth)
    if(helm) {
      outlined([-11,-3,-10,-8,-6,-11,1,-13,7,-11,10,-8,11,-5,4,-6,0,-4,-6,-5],'#4781a5',1.2);
      line([-9,-6,-6,-9,2,-11,7,-9],ice,1.3);
      poly([-2,-10,1,-13,4,-10,1,-6],lemon)
    }
  },x,y,rot,sc,sc)
}

function tremor(t,seed=0) {
  return 1.05*bell(t,.085,.052)-.58*bell(t,.205,.06)+.93*bell(t,.338,.041)-.43*bell(t,.48,.057)+1.08*bell(t,.654,.054)-.46*bell(t,.79,.062)+.39*bell(t,.88,.044)+.07*sin(t*75+seed)
}

function hand(x,y,s,side,ang,big=false) {
  group(()=> {
    if(big) {
      outlined([-3,-2,3,-2,4,3,1,5,-3,4],'#86d4de');
      for (let j=-1;j<=1;j++)rect(j*2.2-1,-1,2,3,bone);
      return
    }
    joint(0,0,1.8);
    for (let j=-1;j<=1;j++) {
      let p=[0,0,3+j*.45,j*1.9,5-abs(j)*.55,j*3.6];
      line(p,ink,2.8);
      line(p,bone,1.35)
    }
  },x,y,ang,side*s,s)
}

function ribs(x,y,w,h,a,power) {
  group(()=> {
    let n=h>15 ? 4 : 3
    for (let k=n-1;k>=0;k--)for (let side of [-1,1]) {
      let i=k/(n-1),ry=i*h,rw=(.98-.23*i)*w+.7*power,pts=[0,ry,side*rw*.74,ry-1,side*rw,ry+1,side*rw*.75,ry+3,side*rw*.26,ry+4.2]
      line(pts,ink,4.4);
      line(pts,side===-1 ? '#9fe6f1' : bone,2.05)
    }
    line([.6,-1,1.2,h+1],ink,4.4);
    line([.6,-1,1.2,h+1],bone,2)
  },x,y,a)
}

function person(k,t,id) {
  let kn=k==='knight',p=tremor(t,id),r=tremor(t-.046,id),m=tremor(t-.068,id),sway=cos(t*15+id*.44),arm=sin(t*20+1)
  let hip=sway*3-p*1.6,hy=-18+p*1.6,bx=hip-3-4*p+sin(t*14)*2.3,by=hy-17-p*4,headX=bx-.4-4*r,headY=by-12-2*r,breadth=kn ? 12 : 8
  // separated feet and knee joints
  for (let j of [-1,1]) {
    let kx=hip+j*(8.5+3*p)+2.5*arm,ky=hy+6+2.4*sway*j-m*4
    let fx=hip+j*(11.8-3.4*sway)+1.4*arm,fy=-2-(p+.42)*(4.4+j*3.7)-1.6*cos(22*t+j)
    femur(hip+j*2.7,hy,kx,ky,kn ? 4.3 : 3);
    femur(kx,ky,fx,fy,kn ? 3.5 : 2.7)
    if(kn)line([kx+j*1.6,ky+1,fx+j*1.5,fy-2],'#97d8eb',1.5)
    joint(kx,ky,kn ? 2.5 : 1.9)
    group(()=> {
      outlined([-2,-1,2,-2,4,0,6,1,6,2,-2,2],bone,1.1);
      rect(2,1,1,2,ink);
      rect(4,1,1,2,ink)},fx,fy,-p*.32*j,j,1)
  }
  for (let j of [-1,1]) {
    let sx=bx+j*breadth,sy=by-1+.8*arm*j,
    ex=sx+j*(7+2*sway*j)+.6,ey=sy+3-7*p+j*3.5*arm,
    wx=ex+j*(3+5*r+3.3*arm*j),wy=ey-8+3.8*sway*j-2*r
    if(kn&&j>0) {
      wx+=2;
      wy+=5
      group(()=> {
        line([-5,0,3,0],ink,5);
        line([-5,0,3,0],lemon,2.5);
        outlined([3,-4,20,-2,26,0,20,2,3,4],'#7edbea',1.2);
        poly([4,0,25,0,19,-2,4,-3],bone);
        line([3,-6,3,6],ink,4);
        line([3,-6,3,6],lemon,2.3);
        joint(3,0,1.8)},wx,wy,-.5-.6*r+.2*arm)
    }
    femur(sx,sy,ex,ey,kn ? 3.6 : 2.5);
    femur(ex,ey,wx,wy,kn ? 3.3 : 2.3);
    joint(ex,ey,kn ? 2.5 : 1.7);
    joint(sx,sy,kn ? 3.7 : 2)
    hand(wx,wy,kn ? 1.15 : 1,j,(-.83-.48*m)*j,kn&&j>0)
  }
  spine([hip,hy,bx+.5,by+9,bx,by,headX,headY+6],3.5)
  outlined([hip-6,hy-3,hip,hy-1,hip+6,hy-3,hip+5,hy+1,hip,hy+4,hip-5,hy+1],bone,1.2)
  for (let j of [-1,1])oval(hip+3*j,hy+.5,1.3,1.1,ink)
  ribs(bx,by,breadth-1,kn ? 12 : 10.7,-.12+.16*sway,p)
  skull(headX,headY,kn ? 1.03 : 1.08,.19*sway-.31*m,t,.35+sat(r)*.65,kn)
  if(!kn)headwear(k,headX,headY,6+5*sat(r)+1.2*arm,arm,m)
}

function critter(k,t,id) {
  let p=tremor(t,id),r=tremor(t-.036,id),u=sin(t*17+id),q=cos(19*t),x=-2*p+1.6*u,y=-27-4*p
  if(k==='range') {
    for (let j=-3;j<=3;j++) {
      let sx=j*4,z=sx*.121+sin(t*16+j)*.55,ox=sx,oy=y+6
      for (let a=0;a<4;a++) {
        let an=z*.84+.63*sin(t*19+j*1.2+a*.95)+.43*p* Math.sign(j)
        let ex=ox+7.5*sin(an),ey=oy+7.5*cos(an)
        femur(ox,oy,ex,ey,2.25);
        joint(ex,ey,1.55);
        ox=ex;
        oy=ey
      }
    }
    group(()=> {
      outlined([-18,3,-17,-9,-12,-15,-6,-18,7,-18,13,-15,18,-9,19,4,15,10,8,9,3,13,-8,12,-14,8],'#77dcee',1.8)
      oval(0,-5,17,13,bone);
      eye(1,-5,9.6,t,.2*p);
      for (let z of [-1,1])line([z*11,-2,z*14,2,z*10,4],ink,1.6)
      for (let a=-2;a<=2;a++)rect(a*3.6-1,6,3,4,bone);
      ring(0,9,9,3+p*3,ink,2,0,PI)
    },x,y-7,.2*u);
    return
  }
  if(k==='runner') {
    let h=-17-p*2
    let last=[-4,h];
    for (let j=1;j<=7;j++) {
      let v=j/7,a=[-5-v*31,h+v*8-v*v*(13+p*11)+v*3*u];
      femur(...last,...a,4-2*v);
      last=a
    }
    for (let j of [-1,1]) {
      let knee=[5+j*5,h+1-j*3*u],ankle=[-1+j*(11+4*r),-4-sat(j*q)*7]
      femur(-2,h,...knee,4);
      femur(...knee,...ankle,2.7);
      femur(...ankle,ankle[0]+8,ankle[1]-r*2,2.7)
      joint(...knee,2.5);
      let ax=5+j*4,ay=h-14;
      femur(ax,ay,ax+j*7,ay+3,2.4);
      femur(ax+j*7,ay+3,ax+9*j,ay-5-p*5,2.2);
      hand(ax+9*j,ay-5-p*5,.8,j,-j)
    }
    spine([-3,h,4,h-10,7-4*p,h-25],3.6);
    ribs(3,h-15,5.8,7,.33,p)
    group(()=> {
      for (let j of [-1,1]) {
        let ax=j*4,ex=ax-7+j*(5+3*r);
        femur(ax,-7,ex,-20,3.2);
        joint(ex,-20,1.7)
      }
      skull(0,0,.95,0,t,.65+.32*q);
      outlined([5,0,15,2,14,5,5,5],bone,1);
      rect(12,2,2,2,ink)},7+x,h-26,.14*q-.25*p);
    return
  }
  let fat=k==='heavy',w=fat ? 14 : 8
  for (let j of [-1,1]) {
    let kx=j*(w+1),ky=-8-4*p+u*j*2
    femur(j*3,-15,kx,ky,fat ? 4.6 : 2.6);
    femur(kx,ky,j*w,-3-4*sat(q*j),fat ? 4 : 2.6);
    joint(kx,ky,fat ? 2.6 : 1.6)
    femur(j*w,-3-4*sat(q*j),j*(w+5),-2-5*sat(q*j),fat ? 3.6 : 2.7)
    let ex=j*(w+6)+x,ey=y+1+2*j*u,fx=ex+j*(4+3*q),fy=ey-4-7*r
    femur(j*(w-2)+x,y,ex,ey,fat ? 4.7 : 2.6);
    femur(ex,ey,fx,fy,fat ? 4 : 2.4)
    joint(ex,ey,fat ? 2.5 : 1.5);
    hand(fx,fy,1,j,-1*j,fat)
  }
  spine([0,-13,x,y-5],3.1);
  ribs(x,y,w,9,.06*u,p);
  joint(0,-13,3.1)
  group(()=> {
    if(fat)for (let j=-2;j<=2;j++) {
      let ax=j*7,ay=-15-4*cos(j*1.5)+2*u*j
      femur(0,-5,ax,ay,3);
      joint(ax,ay,5.3,'#a2fbce');
      oval(ax+3,ay-1,2.5,3,bone)
    }
    else for (let j of [-1,1]) {
      let ax=j*7+5*r;
      femur(0,-8,ax,-17,2.7);
      outlined([ax-4,-19,ax-2,-23,ax+3,-22,ax+4,-17,ax,-15],'#77f3a0',1.2)
    }
    skull(0,0,fat ? 1.42 : 1.19,.12*u,t,.5+.4*r)
  },x-3*r,y-11,.16*u-.15*r)
}

function drawBeast(c,kind,t,seed=0) {
  const {sin,cos,PI,min,max}=Math, ink='#06162a',bone='#fffdea',shade='#65ccdf',mid='#b7eff5',light='#fff',gold='#ffe66a',dark='#274865';
  const phase=seed*.37, raw=t*2*PI, u=raw*5+phase, snap=Math.tanh(2*sin(u)), pump=Math.pow(.5+.5*sin(raw*3-.6+phase),2);
  const wave=(d=0)=>Math.tanh(1.7*sin(u-d))*.78+.22*sin(raw*11-d*.6+phase);
  const leg=wave(1.2),head=wave(-1),tail=wave(2), gape=.13+.63*pump+.16*(1+wave(-.25));
  const add=([x,y],a,b)=>[x+a,y+b],at=(a,b,x)=>[a[0]+(b[0]-a[0])*x,a[1]+(b[1]-a[1])*x];
  const rot=([x,y],r,f)=> {
    c.save();
    c.translate(x,y);
    c.rotate(r);
    f();
    c.restore()};
  function path(points) {
    c.beginPath();
    c.moveTo(...points[0]);
    for (let i=1;i<points.length;i++) {
      let p=points[i];
      if(p.length===2)c.lineTo(...p);
      else if(p.length===4)c.quadraticCurveTo(...p);
      else c.bezierCurveTo(...p)
    }
  }
  function line(p,w,col) {
    path(p);
    c.lineWidth=w;
    c.strokeStyle=col;
    c.stroke()
  }
  function poly(p,col=bone,w=1.35) {
    path(p);
    c.closePath();
    if(w) {
      c.lineWidth=2*w;
      c.strokeStyle=ink;
      c.stroke()}c.fillStyle=col;
    c.fill()
  }
  function dot([x,y],r,col=bone,b=.9,ry=r) {
    c.beginPath();
    c.ellipse(x,y,r,ry,0,0,PI*2);
    if(b) {
      c.lineWidth=b*2;
      c.strokeStyle=ink;
      c.stroke()} c.fillStyle=col;
    c.fill()
  }
  function rod(p,w=2.4,far=false) {
    line(p,w+2.45,ink);
    line(p,w,far ? shade : mid);
    c.save();
    c.translate(-.1,-w*.17);
    line(p,w*.67,far ? mid : bone);
    c.restore();
  }
  function joint(a,b,w=3,far=false) {
    let dx=b[0]-a[0],dy=b[1]-a[1],d=Math.sqrt(dx*dx+dy*dy)||1;
    rot(a,Math.atan2(dy,dx),()=> {
      const h=w*.5,k=min(w*.7,d*.25);
      poly([[0,-h*1.4],[k,-h],[d-k,-h],[d,-h*1.5],[d+h,-h],[d+.4,0],[d+h,h],[d,h*1.4],[d-k,h],[k,h],[0,h*1.4],[-h,h],[-h*.4,0],[-h,-h]],far ? shade : mid,1.08);
      line([[0,-h*.48],[d,-h*.48]],w*.55,far ? mid : bone);
    })
  }
  function limb(a,m,b,w,far=false) {
    joint(a,m,w,far);
    joint(m,b,w*.8,far);
    dot(m,w*.62,far ? mid : bone,.8);
    dot(m,w*.24,shade,0);
  }
  function paw(a,flip=1,far=false,scale=1) {
    c.save();
    c.translate(...a);
    c.scale(flip*scale,scale);
    c.rotate(-.12*leg);
    poly([[-2,-2],[1,-1],[4,-1],[6,1],[6,2],[-2,2]],far ? shade : mid);
    for (let i=0;i<3;i++) {
      let x=-1+3.2*i;
      poly([[x,-.8],[x+2,0],[x+2.6,2.9],[x,2]],far ? mid : bone,.66)
    }
    c.restore()
  }
  function claw(a,dir,ang,scale=1) {
    rot(a,ang,()=> {
      c.scale(dir*scale,scale);
      dot([0,0],2,mid,1);
      for (let i=-1;i<2;i++) {
        let x=i*2.3;
        rod([[x,.1],[x+i*1.6,2.8],[x+i*2.4+1.6,5.9-.9*Math.abs(i)]],1.55);
      }
    })
  }
  function chain(p,width=3,fade=.7) {
    for (let i=1;i<p.length;i++) {
      const w=width*(1-fade*(i-1)/p.length);
      line([p[i-1],p[i]],w+2.2,ink);
      line([p[i-1],p[i]],w,shade)
    }
    for (let i=1;i<p.length;i++) {
      let a=p[i-1],b=p[i],w=width*(1-fade*(i-1)/p.length);
      const m=at(a,b,.54);
      dot(m,w*.61,mid,.85);
      dot(add(m,-w*.05,-w*.15),w*.39,bone,0);
    }
  }
  function rack(hip,neck,wide,deep=1) {
    const dx=neck[0]-hip[0],dy=neck[1]-hip[1],l=Math.hypot(dx,dy);
    rot(hip,Math.atan2(dy,dx)+PI/2,()=> {
      // Curved spine under a tapered cage; near and far ribs are separated.
      let v=[];
      for (let i=0;i<=7;i++) {
        let k=i/7;
        v.push([-3*sin(k*PI),-l*k])
      }
      chain(v,3.9,.24);
      poly([[-6,-3],[-2,-2],[0,0],[3,-3],[6,-2],[4,3],[-1,4],[-6,1]],mid);
      dot([-3,0],1.3,ink,0);
      dot([2,1],1.2,ink,0);
      for (let i=2;i>=0;i--) {
        let y=-l*.89+i*min(4.8,l*.2),w=wide*(1-i*i*.055);
        rod([[-1,y],[w*.94,y-1,w,y+5*deep],[w-.5,y+7*deep,w*.62,y+7.6*deep]],2.05,true)
      }
      for (let i=2;i>=0;i--) {
        let y=-l*.89+i*min(4.8,l*.2),w=wide*(1-i*i*.055);
        rod([[-2,y],[-w-3,y-.4,-w-5,y+4*deep,-w*.72,y+6.5*deep],[-w*.37,y+7.5*deep,-1,y+7.8*deep]],2.35)
      }
      rod([[1,-l*.68],[2,-l*.4]],2.5)
    })
  }
  function socket(x,y,r) {
    dot([x,y],r,ink,0,r*1.1);
    c.save();
    c.translate(x,y);
    c.rotate(.16*head);
    poly([[-.02*r,-.91*r],[-.62*r,.18*r],[-.05*r,.18*r],[-.31*r,.92*r],[.74*r,-.16*r],[.18*r,-.16*r],[.47*r,-.91*r]],gold,0);
    line([[-.21*r,0],[.3*r,0]],1,light);
    c.restore()
  }
  function skull(a,r,type='lizard',s=1) {
    const lion=type==='lion',bird=type==='bird',turtle=type==='turtle';
    rot(a,r,()=> {
      c.scale(s,s);
      if(!bird&&!turtle) {
        let spikes=lion ? 7 : 3;
        for (let i=0;i<spikes;i++)rot([-2,-3],i*(lion ? .49 : .48)-(lion ? 1.27 : .06),()=> {
          let h=lion ? 14.5+(i%2)*2+wave(i*.95) : 11;
          poly([[-3,-1],[-h+3,-2],[-h,-1.5-(i%2)*1.7],[-h+3.5,2],[-8,3],[0,2]],i%2===1 ? bone : mid)
        })
        if(lion) {
          dot([-3,-10],4.2,mid,1.1,4.7);
          dot([-3,-10],2.4,ink,0,2.9)
        }
      }
      // Free lower mandible rotates about the ear, opposed canines follow the jaw.
      rot([.5,1],.12+gape*(bird ? .34 : .6),()=> {
        let len=bird ? 16 : lion ? 14 : 19;
        line([[0,0],[4,5],[len-2,6],[len,4]],5,ink);
        if(!bird)for (let i=0;i<3;i++) {
          let x=len-i*4-1;
          poly([[x-2,5],[x+.7,i===0 ? -.9 : 1.6],[x+1,5]],bone,.65)
        }
        rod([[0,0],[4,4.5],[len-2,5.4],[len,4]],2.6)
      });
      if(bird||turtle) {
        poly([[-6,0],[-8,-5],[-4,-11],[4,-12],[10,-9],[13,-5],[20,-2],[22,2],[20,7],[18,3],[10,2],[6,4],[-2,3]],bone);
        poly([[-6,-4],[-3,0],[5,1],[9,-3],[15,-3],[11,-1],[8,3],[2,4],[-5,1]],shade,0);
        socket(3,-5,4.5);
        dot([14,-1],1.25,ink,0,1);
        return
      }
      const nose=lion ? 14 : 20;
      for (let i=0;i<3;i++) {
        let x=nose-i*4;
        poly([[x-3,.2],[x+1,.9],[x-.5,i===1 ? 4.7 : lion&&i===0 ? 9.8 : 7],[x-2,5]],bone,.7)
      }
      poly([[-6,-1],[-7,-6],[-4,-11],[3,-13],[9,-10],[11,-7],[nose,-6],[nose+2,-3],[nose+1,2],[8,2],[6,4],[1,4],[-2,2]],bone);
      poly([[-6,-1],[-6,-5],[-3,-1],[2,1],[6,0],[8,-3],[11,-4],[10,0],[nose+1,0],[nose,2],[8,2],[6,4],[1,4],[-2,2]],shade,0);
      line([[-4,-8],[.6,-11],[6,-10]],1.4,light);
      socket(3,-5,4.6);
      poly([[nose-5,-2],[nose-2,-5],[nose-1,-1],[nose-4,-.5]],ink,0);
      if(lion) {
        poly([[10,-5],[15,-6],[16,-4],[14,-2],[12,-2]],ink,0);
        dot([10,.1],2.5,bone,.55,2);
        dot([10,0],.65,ink,0);
        dot([12.6,.2],2,bone,.45,1.7);
      }
      dot([-.4,2],1.65,bone,.65);
    })
  }
  c.save();
  c.lineCap='round';
  c.lineJoin='round';
  if(kind==='lizard') {
    const hip=[-3+snap,25+1.5*pump],neck=[5+2*head,4-4*pump+snap*1.8];
    // Club tail: curvature wave reaches the tip after the back.
    let v=[hip];
    for (let i=1;i<=7;i++) v.push([hip[0]-i*4+sin(i*.65+u),hip[1]+7*sin(i*.48)+i*1.45*wave(i*.59)+1-.13*i*i]);
    chain(v,5,.51);
    let end=v[7];
    rot(end,tail*.4,()=> {
      poly([[2,-4],[-2,-8],[-3,-5],[-8,-5],[-7,-1],[-10,2],[-6,3],[-4,8],[0,5],[3,5],[6,0]],mid);
      dot([-2,-1],3.6,bone,.4);
      dot([-2,0],1.6,shade,0)
    });
    let farFoot=[19+4*leg,39-4*leg];
    limb(add(hip,4,1),[16+4*leg,28-leg*2],farFoot,4.5,true);
    paw(farFoot,1,true,1.15);
    let farClaw=[30+3*head,20-7*leg];
    limb(add(neck,4,5),[28,10-leg*3],farClaw,3.1,true);
    claw(farClaw,1,.22+.3*head,.85);
    rack(hip,neck,11.5);
    let foot=[-6+3*tail,39+leg*4];
    limb(add(hip,-1,0),[-12-leg*3,32],foot,4.5);
    paw(foot,1,false,1.3);
    let palm=[-22-3*tail,11+7*leg];
    limb(add(neck,-8,2),[-15+snap*2,3-leg*4],palm,3.5);
    claw(palm,1,.22+.65*head);
    const a=add(neck,8,-1+head);
    rod([neck,a],4.9);
    skull(a,-.12-.29*pump+.16*head);
  } else if(kind==='wind-ranged') {
    {
      let wrist=[19+leg*3,10+4*snap];
      limb([7,0],[16,-3],wrist,2.7,true);
      for (let i=0;i<3;i++)rod([add(wrist,i*1.4-1,i),add(wrist,6-i*4,13+4*tail)],1.7,true)
    }
    const hip=[-4,23+snap],neck=[7+head,-3-pump*3];

    for (let i of [1,-1]) {
      let foot=[i*-9+3+leg*3,39-3*i*leg];
      limb(add(hip,-5*i,0),[5-i*10,31+leg*i],foot,2.7,i>0);
      paw(foot,1,i>0,1)
    }
    rack(hip,[5,2-2*pump],9,.9);
    chain([[5,2-2*pump],neck,add(neck,-1,-5),add(neck,1,-9)],3.2,.1);
    rot(add(neck,2,-10),.25+head*.26,()=> {
      poly([[-5,-7],[-13,-14],[-11,-7],[-16,-9],[-9,-2],[-14,-3],[-4,2],[1,-6]],mid);
      poly([[-5,-6],[-2,-14],[-3,-25],[0,-24],[4,-15],[11,-12],[13,-18],[15,-8],[7,-6]],bone);
      rod([[-2,-9],[3,-11],[11,-9]],2.1,true)
    });
    skull(add(neck,2,-10),.3+head*.24,'bird',.92);
    let el=add(neck,-17,-1+leg*3), wrist=add(el,-9,11+tail*6+5);
    limb(add(neck,-2,6),el,wrist,3);
    for (let i=0;i<4;i++) {
      let end=add(wrist,-16+i*5,6+i*3+wave(i*.45)*4+4);
      rod([add(wrist,i*2.6,-i*1.2),end,add(end,-3,2)],1.75)
    }
  } else {
    const turtle=kind==='aegis',ele=kind==='tide';
    const hip=[ele ? -21 : -16,14+2*snap],neck=[10+snap,9+2*head-3*pump];
    if(!ele) {
      let v=[hip];
      for (let i=1;i<=7;i++)v.push([hip[0]-i*(turtle ? 2.7 : 2.9),hip[1]+i*2-i*i*(turtle ? .37 : .58)+4*wave(i*.6)]);
      chain(v,turtle ? 4.6 : 2.8,.62);
      if(!turtle) {
        let end=v[7];
        poly([end,add(end,-2,-4),add(end,-1,-10),add(end,2,-7),add(end,5,-9),add(end,4,-2)],bone)
      }
    }
    function pair(near) {
      for (let j of [-1,1]) {
        let pivot=j<0 ? hip : neck;
        let k=(near ? 1 : -1)*leg*j, wide=(turtle ? 1.3 : 1), gap=near ? -7 : 7;
        let foot=[gap+j*wide*15+3*k,39+3*k];
        let knee=[gap+j*wide*16+k*2,30+3*k];
        limb(add(pivot,gap,3),knee,foot,near ? 4.8 : 4,!near);
        paw(foot,1,!near,near ? 1.2 : .93)
      }
    }
    pair(false);
    rack(hip,add(neck,-4,0),ele ? 12 : 10,1.1);
    if(turtle) {
      rot([-4,6+2*snap],-.12+leg*.09,()=> {
        const rim=[[-23,9],[-18,-4],[-7,-12],[4,-13],[15,-7],[22,4],[19,8]];
        rod(rim,4);
        rod([[-23,9],[-9,13],[4,12],[19,8]],3);
        for (let i=1;i<=4;i++) {
          let p=rim[i];
          rod([p,add(p,2,7),[p[0]-2,11]],2);
          poly([add(p,-2,-1),add(p,2,-6),add(p,3,0)],mid)
        }
      })
    }
    pair(true);
    if(ele) {
      rot(add(neck,-.8,1),-.075+.135*head,()=> {
        // The molars and tusks fan apart; nose joints ripple with a travelling echo.
        poly([[-7,5],[-12,-3],[-11,-11],[-3,-15],[8,-15],[15,-10],[19,-3],[17,7],[13,11],[5,10],[4,4]],bone);
        poly([[-10,-5],[-8,-2],[3,3],[8,9],[13,9],[10,12],[6,10],[1,5],[-6,4]],shade,0);
        socket(9,-4,4.6);
        poly([[13,2],[17,-1],[16,5],[14,5]],ink,0);
        rod([[-5,2],[-11,-10,-20,-10,-19,0],[-18,8,-12,12,-7,9],[-5,2]],2.6);
        let v=[[14,6]];
        for (let i=1;i<=9;i++) {
          const angle=.55-.4*sin(.58*i)-.88*sin(.54*i+raw*3+phase)+1.25*(i/9)**3;
          const a=add(v[i-1],4.1*sin(angle),3.8*cos(angle));
          if(a[0]>25)a[0]=25+3.3*Math.tanh((a[0]-25)/3.3);
          v.push(a)
        }
        chain(v,5.6,.47);
        dot(v[9],2.4,mid,1);
        dot(v[9],1.1,ink,0);
        for (let side of [1,-1])rot([side===1 ? 16 : 5,7],.21*(leg*side)+.12*gape,()=> {
          c.scale(side===1 ? .72 : 1,side===1 ? .64 : 1);
          poly([[-2,0],[1,17,15,17,21,4],[9,14,5,8,3,-2]],bone);
          line([[0,1],[5,14,14,11]],1.5,shade);
        })
      })
    } else if(turtle) {
      chain([neck,[15,10+head],[20,12+2*head],[24,14+head]],4.7,.36);
      skull([23+head,14+2*head],.05+leg*.25,'turtle',.83)
    } else {
      chain([neck,[10,5],[12,1+head],[14,-2+3*head]],4,.2);
      skull([17+head,3+3*head-2*pump],-.07-.3*pump+.13*head,'lion',1.13)
    }
  }
  c.restore();
}

// Alpha masks come from the same facing-right first frames used in the game.
// For the horde the profile represents a role rather than any stage's species.
async function silhouette(kind) {
  const actor=kind.startsWith('hero');
  const enemy={small:['vegetables',1],runner:['zoo',0],heavy:['vegetables',2],range:['kitchen',1]}[kind];
  const file=actor ? 'players/'+(kind[4]||'A')+'/right' : enemy ? 'pixel-monsters/'+enemy[0] : 'pixel-bosses/'+kind+'/poses';
  const image=await loadImage(path.join(root,'rogge_art',file+'.png'));
  const w=enemy ? 32 : actor ? 16 : image.width/4,h=actor ? 24 : w;
  const mask=surface(w,h),ctx=mask.getContext('2d');
  ctx.drawImage(image,0,enemy ? enemy[1]*32 : 0,w,h,0,0,w,h);
  const a=ctx.getImageData(0,0,w,h).data;
  let bottom=h;
  while(bottom&&!a.subarray((bottom-1)*w*4,bottom*w*4).some((v,i)=>i%4===3&&v>65))bottom--;
  assert(bottom>0);
  function colored(col) {
    const s=surface(w,h),m=s.getContext('2d');
    m.drawImage(mask,0,0);
    m.globalCompositeOperation='source-in';
    m.fillStyle=col;
    m.fillRect(0,0,w,h);
    return s;
  }
  const k=actor ? 3.3 : enemy ? 1.95 : 100/w;
  const shade=colored(ink),rim=colored('#70ecff');
  return ()=> {
    const x=-w*k*.5,y=-bottom*k;
    for (const [u,v]of [[-2,0],[2,0],[0,-2],[0,2]]) {
      c.drawImage(rim,x+u,y+v,w*k,h*k);
    }
    c.drawImage(shade,x,y,w*k,h*k);
  }
}

function drawCel(kind,mask,t,id) {
  const power=bell(t,.055,.066)+bell(t,.34,.065)+bell(t,.67,.074);
  const p=tremor(t,id);
  const hero=kind.startsWith('hero'),kn=kind==='knight',beast=!kn&&id>=6&&!hero;
  const scale=kind==='wind-ranged' ? .805 : kind==='aegis' ? .91 : 1;
  const dy=(2+sat(p)*7+1.55*cos(14*t+id))*(hero ? .75 : 1);
  const x=size/2+1.1*sin(44*t+id)+sin(87*t+id);
  const rx=hero ? 33 : kn ? 39 : beast ? 43 : kind==='small' ? 29 : kind==='heavy' ? 37 : 34;
  const ry=kind==='wind-ranged' ? 40 : 38;
  const y=foot-dy,cy=y-(kind==='wind-ranged' ? 35 : 32);
  glow(size/2,foot,rx*1.36,13,'#1987ff',.48);
  for (let i=0;i<2;i++)ring(size/2,foot,rx*.9,7,i ? ice : '#9bcfff',1.4,i*PI+t*T,i*PI+t*T+1.76);
  cage(x,cy,rx,ry,t,id,power);
  if(t<.16||t>.74)bolt(x-.5*rx,cy,x-7,foot,7,1.4,id+floor(t*16),false);
  group(()=> {
    mask();
    if(beast)group(()=>drawBeast(c,kind,t,id),0,-43.6);
    else if(kn||hero)person(kind,t,id);
    else critter(kind,t,id);
  },x,y,.042*sin(30*t+id),scale*(1-.04*p),scale*(1+.034*p));
  for (let j=0;j<3;j++) {
    const u=(j/3+t*1.47+id*.2)%1;
    const sx=x+cos(u*T)*rx,sy=cy+sin(u*T)*ry;
    if(j===0)star(sx,sy,3+power*2.4,lemon);
    else if(j===1&&p>.33)star(sx,sy,3,ice);
    else rect(sx,sy,2,2,bone);
  }
  for (let j=0;j<3;j++)burst(x,cy,t-j*.32,id+j,1,j===1 ? ice : lemon,j ? 7 : 14,34);
}

async function bake() {
  const target=surface(size*frames,size*kinds.length),dst=target.getContext('2d');
  const cell=surface(size,size);
  c=cell.getContext('2d');
  c.imageSmoothingEnabled=false;
  for (const [row,kind]of kinds.entries()) {
    const mask=await silhouette(kind);
    for (let j=0;j<frames;j++) {
      c.clearRect(0,0,size,size);
      drawCel(kind,mask,(j+.43)/frames,row);
      const pixels=c.getImageData(0,0,size,size),data=pixels.data;
      for (let i=0;i<size*size;i++) {
        const x=i%size,y=floor(i/size),a=i*4+3;
        const edge=min(x,y,size-x-1,size-y-1);
        assert(edge||data[a]<=128,kind+' clipped at frame '+j);
        if(data[a]<15||edge<1)data[a]=0;
        else if(data[a]>200)data[a]=255;
        else data[a]=round(data[a]/32)*32;
      }
      dst.putImageData(pixels,j*size,row*size);
    }
  }
  const png=await sharp(target.toBuffer('image/png')).png({palette:true,colours:96,dither:0,compressionLevel:9,effort:5}).toBuffer();
  // Check the encoded atlas. Reusing the canvas without copying its pixels
  // could otherwise produce 224 identical copies of the final pose.
  const raw=await sharp(png).ensureAlpha().raw().toBuffer();
  const stride=target.width*4;
  const seen=new Set();
  for (let i=0;i<kinds.length*frames;i++) {
    let lit=0, fingerprint=0;
    const cellStart=floor(i/frames)*size*stride+i%frames*size*4;
    for (let y=0;y<size;y++)for (let x=0;x<size;x++) {
      const idx=cellStart+y*stride+x*4;
      if(raw[idx+3]>=128&&raw[idx+1]>200)lit++;
      fingerprint=(Math.imul(fingerprint,31)+raw[idx+1])|0;
    }
    assert(lit>120&&!seen.has(fingerprint),'Empty or duplicate zap cel '+i);
    seen.add(fingerprint);
  }
  const out=path.join(root,'assest/overdrive/zap.png');
  fs.mkdirSync(path.dirname(out),{recursive:true});
  fs.writeFileSync(out,png);
  console.log(target.width,target.height,png.length+' bytes');
}

bake().catch(e=> {
  console.error(e);
  process.exitCode=1
});
