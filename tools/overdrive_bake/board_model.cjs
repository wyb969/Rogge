// Atlas boarding rig from the game model, with inverse-kinematic legs and a sliding cockpit.
const document = {createElement: () => require('@napi-rs/canvas').createCanvas(1,1)};
// Orthographic pixel renderer. Every panel is an extruded solid in a joint's local frame.
const M3=(()=>{
 const pi=Math.PI,cos=Math.cos,sin=Math.sin, min=Math.min,max=Math.max,abs=Math.abs,round=Math.round;
 const UNIT=['#ffad41','#45d7ff','#5cebbb','#ccfa50'];
 const colors=new Map();
 function rgb(s){if(!colors.has(s))colors.set(s,parseInt(s.slice(1),16));return colors.get(s)}
 const I=[1,0,0, 0,1,0, 0,0,1, 0,0,0];
 function at(m,x,y,z){return [m[0]*x+m[3]*y+m[6]*z+m[9],m[1]*x+m[4]*y+m[7]*z+m[10],m[2]*x+m[5]*y+m[8]*z+m[11]]}
 function joint(m,x,y,z,rx=0,ry=0,rz=0){
  const d=m.slice();[d[9],d[10],d[11]]=at(m,x,y,z);
  function rot(a,b,r){if(r===0)return;const C=cos(r),S=sin(r);for(let j=0;j<3;j++){let u=d[a+j],v=d[b+j];d[a+j]=u*C+v*S;d[b+j]=v*C-u*S}}
  rot(6,0,ry);rot(3,6,rx);rot(0,3,rz);return d;
 }
 let w,h,scale,foot,depth,pix,view,anchors,materialID,ids,gloss,frame,phase,act,walk,fly,flash,t,id;
 let grade,grip,launched;
 let cache=new Map();
 const dk='#202e41',jet='#0e1726',gun='#37485e',edge='#566f85',rib='#778fa3',steel='#96acbb',pearl='#e7efef',mist='#bdcdd6',white='#f6fbf6',gold='#ffb12c',red='#f34f35',lime='#c5eb42',sea='#52e2ff',mint='#48f7b3';
 const tau=2*pi;
 // Scan-convert convex surfaces, including bevels, at native sprite resolution.
 function face(v,c,g){
  let a=v[0],b=v[1],d=v[2],ax=b[0]-a[0],ay=b[1]-a[1],az=b[2]-a[2],bx=d[0]-a[0],by=d[1]-a[1],bz=d[2]-a[2];
  let nz=ax*by-ay*bx;if(nz>=-.0001)return;
  let nx=ay*bz-az*by,ny=az*bx-ax*bz,q=-1/Math.hypot(nx,ny,nz),N=-ny*q;
  const dx=-nx/nz,dy=-ny/nz;
  let key=max(0,-nx*q*.49+N*.75+nz*q*.43),rim=max(0,nx*q*.91+N*.20-nz*q*.12);
  let light=g?1.04:.47+.65*key+.12*N+.24*rim;
  let R=min(255,max(0,(c>>16)*light+rim*12-(1-key)*5)),G=min(255,max(0,((c>>8)&255)*light+rim*22)),B=min(255,max(0,(c&255)*light+(1-key)*13+rim*32));
  if(id===3&&pose&&c===rgb(lime)){
   const q=pose.power,shine=pose.flare;
   R=min(255,R*(.57+.43*q)+shine*32);G=min(255,G*(.65+.35*q)+shine*44);B=min(255,B+shine*90);
 }
 const color=0xff000000|((B|0)<<16)|((G|0)<<8)|(R|0);
  let yMin=h,yMax=0;for(let p of v){yMin=min(yMin,p[1]);yMax=max(yMax,p[1])}
  let Y=max(0,Math.ceil(yMin)),end=min(h,Math.ceil(yMax));
  for(;Y<end;Y++){
   let lo=w,hi=-1,o=v[v.length-1];
   for(let j=0;j<v.length;j++){
    let n=v[j];if((n[1]>Y)!==(o[1]>Y)){let X=n[0]+(Y-n[1])*(o[0]-n[0])/(o[1]-n[1]);if(X<lo)lo=X;if(X>hi)hi=X}o=n;
   }
   let x=max(0,Math.ceil(lo)),last=min(w,Math.ceil(hi)),p=Y*w+x,Z=a[2]+dx*(x-a[0])+dy*(Y-a[1]);
   for(;x<last;x++,p++,Z+=dx){if(Z>=depth[p]-.0005){pix[p]=color;depth[p]=Z;ids[p]=materialID;gloss[p]=g?1:0}}
  }
 }
 function prism(m,outline,z0,z1,col,g=false){
  materialID++;let a=[],b=[],C=rgb(col);
  for(let xy of outline){a.push(at(m,xy[0],xy[1],z1));b.push(at(m,xy[0],xy[1],z0))}
  face(a,C,g);
  for(let k=0;k<a.length;k++){let l=(k+1)%a.length;face([a[k],b[k],b[l],a[l]],C,g)}
  face(b.reverse(),C,g)
 }
 function box(m,x,y,z,W,H,D,c,cut=0,g=false){
  let a=x-W/2,b=x+W/2,l=y-H/2,u=y+H/2,f=min(cut,W*.48,H*.48);
  prism(m,f>0?[[a+f,l],[b-f,l],[b,l+f],[b,u-f],[b-f,u],[a+f,u],[a,u-f],[a,l+f]]:[[a,l],[b,l],[b,u],[a,u]],z-D/2,z+D/2,c,g)
 }
 function pipe(m,x,y,z,r,len,c,num=10,g=false){
  let pts=[];for(let j=0;j<num;j++){let k=tau*(j+.5)/num;pts.push([x+cos(k)*r,y+sin(k)*r])}
  prism(m,pts,z-len/2,z+len/2,c,g)
 }
 function port(m,x,y,z,r,c,glow=true){
  pipe(m,x,y,z,r,2,jet);pipe(m,x,y,z+1,r*.8,1,edge);pipe(m,x,y,z+1.5,r*.59,1,c,10,glow);if(glow)pipe(m,x,y,z+2,r*.27,1,white,8,true)
 }
 function slot(m,x,y,z,W,H,c){box(m,x,y,z,W,H,1.1,c,.2,true)}
 function pin(m,x,y,z){box(m,x,y,z,1.2,1.2,1,gun)}
 function grille(m,x,y,z,n,W,stride=2.1){
  box(m,x,y,z,W+1.5,n*stride+.6,1.2,jet,1);
  for(let k=0;k<n;k++)box(m,x,y+((n-1)/2-k)*stride,z+.8,W,1,1,edge)
 }
 function label(m,x,y,z,wid,side=1,c=gold){
  box(m,x,y,z,wid,2.7,1,jet);for(let j=0;j<Math.floor(wid/3.3);j++){let p=joint(m,x-wid*.5+1.8+j*3.3,y,z+.6,0,0,-side*.42);box(p,0,0,0,1.65,2.7,.5,c)}
 }
 function beacon(m,x,y,z,name){let p=at(m,x,y,z);anchors[name]=[p[0]-w/2,p[1]-foot,p[2]]}
 function side(m,s,x,y,z){return joint(m,x*s,y,z,0,s*pi*.5)}
 function horn(m,x,y,z,H,c){
  box(m,x,y,z,2.8,6,2.8,gun,.5);box(m,x,y+H/2,z,1,H,1,steel);box(m,x,y+H,z,1.8,2,1.8,c,0,true)
 }
 function thruster(m,x,y,z,r,c,name){
  let p=joint(m,x,y,z,pi/2);
  pipe(p,0,0,0,r,5,dk);pipe(p,0,0,2.5,r*.92,2,edge);pipe(p,0,0,3.6,r*.68,1,jet);pipe(p,0,0,4.2,r*.53,1,c,8,true);beacon(p,0,0,4.7,name)
 }
 function gear(m,s,x,y,z,r,col=gun){
  let k=side(m,s,x,y,z);pipe(k,0,0,0,r,3,dk);pipe(k,0,0,1.5,r*.73,2,col);pipe(k,0,0,2.5,r*.37,2,jet,6)
 }
 // Additional foundry ranks illuminate one more notch on the finished frame.
 function rankLights(m,x,y,z){
  if(grade<8)return;
  box(m,x,y,z,11.5,3,1,dk,.6);
  for(let j=0;j<5;j++)slot(m,x+(j-2)*2.1,y,z+.7,1.35,1.65,
    j<grade-7?(grade===12?white:gold):gun)
 }
 let pose;
 // Boarding pose layers. Actuation curves are shared by the projected socket locators.
const smooth=(a,b,t)=>{let x=Math.max(0,Math.min(1,(t-a)/(b-a)));return x*x*(3-2*x)}
function curve(t,keys){
 for(let i=2;i<keys.length;i+=2) if(t<=keys[i])return keys[i-1]+(keys[i+1]-keys[i-1])*smooth(keys[i-2],keys[i],t)
 return keys[keys.length-1]
}
function rig(t){
 const pulse=(a,b,c)=>smooth(a,b,t)*(1-smooth(b,c,t));
 const s=(...keys)=>curve(t,keys);
 const fall=s(.58,1,.86,.92,1.1,0);
 const bend=s(.55,.24,.84,.4,1.08,.02,1.21,1,1.38,.23,1.51,.41,1.68,.36,2.43,.36,2.55,.48,2.66,.4,2.78,.54,2.98,-.03,3.1,.055,3.2,.01);
 const recoil=s(.55,0,1.1,0,1.25,1,1.42,-.12,1.59,.12,1.78,0);
 const open=s(1.44,0,1.5,.06,1.55,.03,1.74,1,2.52,1,2.745,0);
 const shelf=s(1.50,0,1.76,1,1.8,.96,2.51,.96,2.72,0);
 const power=s(2.755,0,2.86,1),fist=s(2.75,0,2.84,.04,3.04,1,3.2,.78);
 const tip=s(.58,-.14,1.03,-.08,1.18,.3,1.41,-.035,1.55,.045,1.84,-.07,2.43,-.07,2.51,.04,2.64,-.025,2.78,.08,3.04,-.135,3.2,-.025);
 const angle=s(.58,.15,1.09,-.04,1.2,-.17,1.4,-.08,1.69,-.18,2.54,-.18,2.78,-.08,3.06,.24,3.2,.11);
 const nod=s(.58,.1,1.09,.05,1.26,.25,1.38,-.05,1.9,.19,2.05,.13,2.29,-.08,2.5,.13,2.72,.12,2.85,-.14,3.07,-.09,3.2,.018);
 const look=s(.58,0,1.12,0,1.3,-.1,1.52,-.32,2.16,-.32,2.52,0,2.87,.02,3.19,.07);
 const lift=s(.58,.9,.89,1,1.11,.7,1.275,.04,1.51,.34,1.67,.12,1.92,.07,2.73,.07,2.84,.18,3.02,.84,3.2,.27);
 const wing=s(.58,.46,1.06,.83,1.27,.11,1.43,.35,1.76,.05,2.7,.05,2.84,.11,3.035,.78,3.2,.34);
 const arms=s(.58,.65,.84,.77,1.11,.66,1.26,.22,1.44,.43,1.68,.28,2.66,.28,2.8,.13,3.05,.54,3.2,.29);
 const shut=pulse(2.70,2.77,2.86);
 const flare=pulse(2.795,2.91,3.14);
 return {fall,bend,recoil,open,shelf,power,fist,tip,angle,nod,look,lift,wing,arms,shut,flare}
}
function basis(m,p,d,s){
 const norm=a=>a.map(x=>x/Math.hypot(...a)),cross=([x,y,z],[i,j,k])=>[y*k-z*j,z*i-x*k,x*j-y*i]
 const y=norm(p.map((v,i)=>v-d[i])),x=norm(cross(y,[s*.42,0,1])),z=cross(x,y);
 const dir=l=>[0,1,2].map(i=>m[i]*l[0]+m[i+3]*l[1]+m[i+6]*l[2]);
 return [...dir(x),...dir(y),...dir(z),...at(m,...p)];
}
function pistonLeg(m,hipY,hipZ,s) {
 // Two-link IK constrained by planted ankle. Lift the nearer foot until just before contact.
 const a=[s*11.8,hipY,hipZ+s*3.3],b=[s*17.5,5+pose.fall*(s===1?6:.5),s*3.3+pose.fall*(s===1?10:-6)];
 const d=b.map((x,i)=>x-a[i]),L=Math.hypot(...d),n=d.map(x=>x/L),v=[s*.47,0,1],proj=n.reduce((t,x,i)=>t+x*v[i],0);
 let axis=v.map((x,i)=>x-proj*n[i]);const len=Math.hypot(...axis);
 const arm=(L*L+12.6**2-16.3**2)/(2*L),height=Math.sqrt(Math.max(0,12.6**2-arm**2));
 const k=a.map((x,i)=>x+arm*n[i]+axis[i]*height/len)
 return [basis(m,a,k,s),basis(m,k,b,s),joint(m,...b,pose.fall*(s===1?-.15:.35),s*.24,0)]
}
function socket(b){
 const {open,shelf,power,flare}=pose;
 const glow=power>.45?lime:sea;
 // Recessed capsule and the two illuminated access rails.
 if(open>.01){
   box(b,0,-2,11,23,21,3,jet,4);
   box(b,0,-2,12.6,20.6,18,1.3,edge,3.1);
   box(b,0,-2,13.4,19,16.4,1.25,'#0b172f',3);
   box(b,0,-2,14,15,13.7,1.2,'#133354',2.7);
   box(b,0,-2,14.9,12,11,1.4,'#101f36',2);
   box(b,0,-1.9,15.5,6,6.9,1.3,'#295477',1);
   box(b,0,2,16,5,2.4,2,steel,1);
   slot(b,0,3.8,15.4,6,1,sea);
   for(const s of [-1,1]){
    slot(b,s*8.2,-2,14.55,1.7,9,sea);
    slot(b,s*5.4,-3,16.4,1,5.8,'#4394bb');
    let strip=joint(b,s*7,3.3,14.5,0,0,s*.8);
    slot(strip,0,0,0,1.5,4.8,sea);
    const stick=joint(b,s*5.7,-6,16,.24,.13*s,0);
    box(stick,0,0,0,4.6,3.2,3,dk,.7);
    slot(stick,0,1.4,1,2.5,1.2,gold);
    slot(b,s*3.8,-8,16.2,5,1,sea);
   }
 }
 // Ventral hatch hinges forward to become a step.
 let door=joint(b,0,-9.2,17,shelf*1.56);
 box(door,0,6.9,0,12.8,14.7,3.0,gun,2);
 box(door,0,7.5,1.2,11,12,2.8,steel,2);
 box(door,0,8.5,2.5,9,9,2,jet,2.4);
 port(door,0,8.5,3.7,3.85,flare>.6?white:lime);
 for(const s of [-1,1])slot(door,s*4.2,2.3,2.5,2.1,1.2,gold);
 box(door,0,7.2,-1.8,11.4,13,1.3,dk,1);
 box(door,0,7,-2.4,8.7,9,1.3,edge,1);
 for(let j=0;j<3;j++)box(door,0,4+j*2.65,-2.95,6.6,1,1,jet);
 slot(joint(door,0,14,0,-1.57),0,0,0,9,1.5,gold);
 for(const s of [-1,1]){
  const rail=joint(b,s*open*8.1,open*.8,6*open,0,s*open*.52,s*open*.07);
  const breast=joint(rail,10.9*s,3.5,11,-.1*open,s*.06,s*.2);
  box(breast,0,0,0,15,10,9,pearl,2);box(breast,0,2.4,4.7,13,2.7,1.4,lime);
  box(breast,1*s,-2,4.7,7,1,1,gun);pin(breast,6*s,0,4.7);
  box(rail,s*12.3,-6,11.5,10,10,6,mist,2);
  grille(rail,s*12.3,-6,14.6,3,6);
  slot(rail,s*7.4,-5,15,1.4,6,power>.6?lime:gold);
  box(rail,s*5.3,0,11,5.2,18,3.3,dk,1);
  if(open>.5)slot(rail,s*4.4,-1,13,1.4,12,sea);
 }
 beacon(b,0,open>.5?-2:0,open>.5?16:22,'core')
}

 function atlas(m){
 pose=rig(t);
  const {fall,bend,open,fist,lift,recoil,wing,arms,shut,power,flare}=pose; const hipY=32.5-12*bend,hipZ=-6*bend; let hip=joint(m,0,hipY,hipZ);
  box(hip,0,0,0,27,10,15,dk,3);box(hip,0,1,7,15,9,6,gun,2);box(hip,0,0,11,10,6,3,mist,1.2);
  slot(hip,0,1,13,5,1.4,lime);
  for(let s of [-1,1]){
   let [leg,shin,footm]=pistonLeg(m,hipY,hipZ,s);
   box(leg,0,-6,0,10,14,10,gun,2);box(leg,0,-6,4,11,10,6,mist,2);box(leg,0,-6,7,6,6,2,pearl,1.1);
   let sk=joint(hip,s*13,1,0,-.16,0,s*.26);box(sk,0,-3,0,7,11,18,edge,1);box(sk,1*s,-2,1,7,11,18,pearl,1.5);
   box(sk,1*s,-5,10,6,3,1.2,lime);gear(leg,s,5.6,-12,0,4.5);

   box(shin,0,-7,0,10,17,10,dk,1);box(shin,0,-11,-4,13,12,12,gun,1.5);
   box(shin,0,-8,3,13,13,10,mist,2);box(shin,0,-13,4,15,6,12,pearl,1.2);
   box(shin,0,-12,10,9,2,1.4,gun);box(shin,0,-5,8,9,6,3,edge,1);
   box(shin,0,0,7,12,9,7,pearl,2.3);box(shin,0,.1,11,6,2,1,lime);
   if(grade>=2){
    box(shin,0,-5,10,10,5,2,gun,.9);label(shin,0,-5,11,8,s,lime);
   }
   if(grade>=6){
    box(shin,s*7,-6,3,4,13,13,gun,1);
    box(shin,s*8,-7,4,4,9,13,mist,1);
    box(shin,s*8,-5,5,4.5,3,13,lime,.6)
   }
   let out=side(shin,s,7,-9,0);box(out,0,0,0,11,13,4,pearl,2);grille(out,0,-2,2,3,7);pin(out,-3,4,2.4);pin(out,3,4,2.4);
   beacon(footm,0,-4,5,"foot"+s);
   box(footm,0,-3,3,16,4,22,jet,1.1);box(footm,0,-.8,4,15,4,20,edge,1);box(footm,0,0,9,15,5,12,pearl,1.2);
   box(footm,0,-1,15,14,3,2,gun);box(footm,0,1,13,6,2,5,lime);
   for(let j of [-1,1])box(footm,j*4,-3,14,2,2,4,dk);
   thruster(shin,0,-13,-8,3.6,sea,'leg'+s);
  }
  let b=joint(hip,-2*bend,22-2.5*recoil-1.25*shut+2.4*fist,3*bend,pose.tip,pose.angle,-.065*bend+.06*fist);
  for(let j=0;j<3;j++)box(b,0,-16+j*3,0,17+j*2,3.5,15+j*1.5,j%2?edge:dk,1);
  box(b,0,-15,8,8,5,3,gun,1);box(b,0,-2,0,34,21,21,dk,5);
  box(b,0,1,-12,29,21,10,gun,2);
  for(let s of [-1,1]){
   // Split booster vanes hinge out during flight.
   let vane=joint(b,s*12,1,-13,-.32-.18*wing,0,-s*(.31+.67*wing));
   box(vane,0,4,0,9,32,10,dk,1);box(vane,0,10,0,11,23,11,mist,1.7);
   box(vane,0,17,0,11.5,4,11.5,lime);box(vane,0,25,0,8,9,8,gun,1);
   box(vane,0,28,0,5,11,6,jet,.6);box(vane,0,32,0,6,4,7,edge,.6);
   box(vane,0,8,-6,6,20,2,gun);slot(vane,0,9,-7,2,14,sea);
   grille(vane,0,10,5.5,3,7);
   let fin=side(vane,s,5.5,4,0);box(fin,0,0,0,9,22,2,pearl,1);box(fin,0,4,1,3,14,2,gun);slot(fin,0,2,2,1.4,9,lime);
   thruster(vane,0,-12,0,5.3,sea,'wing'+s);
   if(grade>=7){
    const fin2=joint(vane,8*s,17,0,0,0,-s*(.34+.32*fly));
    box(fin2,0,-4,0,6,22,7,gun,1.25);
    box(fin2,0,4,0,7,14,8,mist,1.6);box(fin2,0,10,0,6,8,6,lime,1);
    box(fin2,0,14,0,4,6,4,dk,.7);slot(fin2,0,3,4,3,8,sea);
    thruster(fin2,0,-14,0,3.7,sea,'wingAux'+s)
   }
   box(b,s*13,-6,2,9,14,18,edge,2);
  } socket(b);
  // Recessed helmet with rangefinder, asymmetric comms mast and segmented visor.
  let head=joint(b,0,13.4+1.3*fist,2,pose.nod,pose.look,.03*recoil);
  box(head,0,-3,0,12,9,10,jet,2);box(head,0,1,-1,16,12,13,mist,3);
  box(head,0,3,1,16,8,14,pearl,2.4);box(head,0,5,1,6,5,15,gun,1);
  box(head,0,1,7,16.8,6,5,dk,1.6);box(head,0,.5,9.7,14,4,2,jet,.9);slot(head,0,.5,10.8,11,1.8+flare,flare>.5?white:power>.4?lime:"#37475d");
  slot(head,-2+2*power,.5,11.2,2+6*flare,1.1,power>.4?white:"#78b5ae");beacon(head,0,.5,11,'eye');
  box(head,0,-3.8,7,7,5,5,pearl,1.4);grille(head,0,-4,9.5,2,3,1.4);
  for(let s of [-1,1]){gear(head,s,8,0,.5,3.7);box(head,s*6,-2,5,3.4,7,6,steel,.6)}
  horn(head,8,2,-2,11,lime);
  for(let s of [-1,1]){
   let arm=joint(b,(23+3.8*open)*s,1+lift*3.5,0,s<0?-.26+.74*fall-.18*fist+.31*recoil:-.11+.42*fall-.62*fist-.07*open,0,s*(.12+arms*.62+open*.01));
   let cap=joint(b,(23.5+3.8*open)*s,4+lift*3.5,-1,.04,.08*s*open,-s*(.13-.31*lift));
   box(cap,0,0,0,17,14,22,gun,2.5);box(cap,s,3,0,19,13,23,pearl,3.2);
   box(cap,s,7,-1,14,6,19,mist,1);box(cap,s,8,1,11,4,17,pearl,1.2);
   box(cap,s*2,4,11,13,5,2,gun,1);box(cap,s*2,4,12,9,2,1.2,lime);
   box(cap,s*1,-2,10,15,4,3,edge,1);
   rankLights(cap,s,-2,12);
   let sidep=side(cap,s,10,2,0);box(sidep,0,0,0,18,11,3,steel,1.5);box(sidep,0,1,1,16,9,3,pearl,1.25);
   label(sidep,0,-1,2.5,12,s,lime);pin(sidep,5,4,2.5);pin(sidep,-5,4,2.5);
   if(grade>=4){
    box(cap,s*7,9,0,6,5,21,gun,1);box(cap,s*7,10,0,5,4,20,lime,1);
    box(cap,s*7,11,-4,5.3,4,4,dk,.6)
   }
   if(grade>=9){
    const pivot=joint(cap,s*8,12,-5,0,0,-s*.42);
    box(pivot,0,4,0,5,11,7,dk,1);box(pivot,0,7,1,3,10,6,gold,1);
    slot(pivot,0,7,4,1,6,white)
   }
   gear(arm,s,4,0,0,6);box(arm,0,-7,0,10,17,10,dk,1.8);
   box(arm,0,-7,5,11,11,5,steel,1);gear(arm,s,5,-14,0,4.7);
   let hand=joint(arm,0,-14,.5,s<0?.6-.77*lift+.18*open:-.55-.58*fist-.07*recoil,s<0?-.22*lift:0,-s*(.19-.18*fall+.4*fist));
   box(hand,0,-8,0,12,17,14,gun,2);box(hand,0,-17,1,11,8,11,dk,1.4);
   for(let j=-1;j<=1;j++)box(hand,3*j,-17,7,2.4,6,3,edge,.5);
   if(s<0){
    let cannon=joint(hand,-4,-9,6,-.14, -.06*lift+.19*open);
    pipe(cannon,0,0,0,9.6,21,dk);pipe(cannon,0,0,5,10.2,11,steel);
    pipe(cannon,0,0,7,10.6,4,lime);pipe(cannon,0,0,13,9,6,jet);
    if(grade>=5){
     pipe(cannon,0,0,19,9.4,4,steel,12);pipe(cannon,0,0,19,9.9,2,lime,12);
     pipe(cannon,0,0,21,8.9,2,dk,12)
    }
    for(let j=0;j<6;j++){let a=j*pi/3+fall*.6+power*1.8+fist*1.2;let x=cos(a)*5.4,y=sin(a)*5.4;pipe(cannon,x,y,20,2.7,13,gun,8);pipe(cannon,x,y,27,2.1,2,edge,8);pipe(cannon,x,y,28,1.55,1,flash?gold:jet,8,flash)}
    port(cannon,0,0,25,2.4,flash?white:gold);beacon(cannon,0,0,29,'muzzle')
   }else{
    if(grade>=3){
     for(let p of [-1,1]){
      let fingers=joint(hand,0,-14,3,-.46*fist,0,-p*fist*.085);box(fingers,p*5,-4,0,4,11,9,steel,1);box(fingers,p*5,-8,1,4,5,9,gun,1);
      box(fingers,p*4,-11,2,6,3,10,lime,.6)
     }
    }
    let sh=joint(hand,5,-7,3,.16+.39*fist,.42+.19*fist,-.1);box(sh,0,0,0,16,24,12,dk,2.5);box(sh,0,1,5,17,24,8,mist,3);
    box(sh,0,4,8,15,16,5,pearl,2);box(sh,0,6,11,11,4,1,gun,1);
    slot(sh,0,6,11.5,8,1.6,lime);box(sh,0,-5,9,16,5,4,lime,1);box(sh,0,-9,9,12,3,2,edge,.75);
    let panel=side(sh,s,8,.5,2);box(panel,0,0,0,13,16,3,pearl,1.5);grille(panel,0,0,1.6,4,8);
   }
  }
 }
 function render(kind,yaw,time,opts={}){
  let pitch=opts.pitch??.235;
  grade=min(12,max(1,opts.level|0));grip=opts.grip||null;launched=opts.launched||0;
  id=kind; t=time; act=opts.act||0;walk=opts.walk||0;phase=opts.phase??t*6;fly=opts.fly||0;flash=!!opts.flash;
  scale=opts.scale||[3.06,2.95,2.91,2.19][kind];
  w=Math.ceil((grip?.look?103:grip?92:64)*scale)*2;foot=round((grip?144:kind===3?102:87)*scale);h=foot+Math.ceil(30*scale);
  let entry=cache.get(w+'x'+h);
  if(!entry){
   let canvas=document.createElement('canvas');canvas.width=w;canvas.height=h;
   let ctx=canvas.getContext('2d'),image=ctx.createImageData(w,h);
   entry={canvas,ctx,image,pix:new Uint32Array(image.data.buffer),depth:new Float32Array(w*h),ids:new Uint16Array(w*h),gloss:new Uint8Array(w*h)};
   cache.set(w+'x'+h,entry)
  }
  ;({pix,depth,ids,gloss}=entry);
  depth.fill(-10000);pix.fill(0);ids.fill(0);gloss.fill(0);materialID=0;anchors={};
  let S=sin(pitch)*scale,C=cos(pitch)*scale;
  view=joint([scale,0,0, 0,-C,S, 0,S,C, w/2,foot,0],0,0,0,0,yaw);
  atlas(view);
  const n=w*h-w-1,stroke=0xff1b1008,ab=scale*1.9;
  for(let j=w+1;j<n;j++){
    let z=depth[j];
    if(z< -9999){
     if(depth[j+1]>-9999||depth[j-1]>-9999||depth[j+w]>-9999||depth[j-w]>-9999)pix[j]=stroke;
     continue
    }
    if(gloss[j])continue;
    let top=depth[j-w]-z,left=depth[j-1]-z,right=depth[j+1]-z,bottom=depth[j+w]-z;
    let occlude=max(top,left,right,bottom);
    let c=pix[j],f=1,hi=0;
    if(occlude>ab)f=.42;
    else if(occlude>scale*.85)f=.8;
    if(scale>1.3){
     if(ids[j-w]!==ids[j]&&top<-.2)hi=32;
     else if(ids[j-1]!==ids[j]&&left<0)hi=15;
     if(bottom<-ab||right<-ab)f*=.85;
     let shadow=(depth[j-3*w]>z+3?1:0)+(depth[j-3]>z+4?1:0)+(depth[j+3]>z+4?1:0);
     f*=1-.072*shadow;
    }
    pix[j]=0xff000000|((min(255,(c&255)*f+hi)|0))|((min(255,((c>>8)&255)*f+hi)|0)<<8)|((min(255,((c>>16)&255)*f+hi)|0)<<16)
  }
  entry.ctx.putImageData(entry.image,0,0);
  return {canvas:entry.canvas,foot,w,h,anchors,scale,pose}
 }
 return {render,colors:UNIT};
})();

module.exports = M3;
