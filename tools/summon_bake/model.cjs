// Rogge Summon Lab II model, baked offline. No canvas renderer ships in game.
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
 // Build a local frame around a telescoping link in the projected view.
 // The Y axis runs back up the link. Its far end always touches the next pin.
 function linkFrame(a,b){
  let X=b[0]-a[0],Y=b[1]-a[1],Z=b[2]-a[2],r=Math.hypot(X,Y),d=Math.hypot(r,Z);
  let u=r?X/r:0,v=r?Y/r:1,f=scale/d;
  return [v*scale,-u*scale,0,-X*f,-Y*f,-Z*f,-u*Z*f,-v*Z*f,r*f,...a]
 }
 function hydraulic(a,b,H,W){
  const k=linkFrame(a,b),d=Math.hypot(b[0]-a[0],b[1]-a[1],b[2]-a[2])/scale;
  box(k,0,-d/2,0,W*.64,d,6,dk,1.3);
  for(let s of [-1,1])box(k,s*W*.31,-d*.5,2.4,1.9,d,3,steel,.6);
  const L=min(d*.82,H);
  box(k,0,-L*.5,0,W,L,9,gun,1.8);
  box(k,0,-L*.55,4,W-1,L*.8,4,mist,1.3);
  box(k,0,-L*.58,6,W*.53,L*.5,1.6,dk,.8);
  slot(k,0,-L*.58,7,W*.22,L*.38,lime);
  box(k,0,-L+1,0,W+.8,2,10,lime,.4)
 }
 function grabArm(cap){
  // The rest pose has a buckler. During the swing it folds into the
  // telescopic wrist. Both wrist and captive use this exact screen anchor.
  const a=at(cap,1,-2,10),b=[w/2+grip.x*scale,foot-grip.y*scale,max(39*scale,a[2]+16*scale)];
  const high=min(1,max(0,(grip.y-20)/50)),side=min(1,max(-1,grip.x/grip.reach));
  const elbow=[
   .53*a[0]+.47*b[0]+scale*(12+min(0,side)*11),
   .53*a[1]+.47*b[1]+scale*(4-high*13),
   .52*a[2]+.48*b[2]+scale*4];
  hydraulic(a,elbow,21,12);
  hydraulic(elbow,b,24,14);
  const face=[scale,0,0,0,-scale,0,0,0,scale];
  port([...face,...elbow],0,0,5,5.5,grade>=6?gold:lime);
  const k=joint([...face,...b],0,0,0,0,0,Math.atan2((b[0]-elbow[0]),b[1]-elbow[1]));
  box(k,0,3,0,15,10,12,dk,2);box(k,0,4,5,14,7,5,pearl,1.6);
  slot(k,0,4,8,9,1.8,grade>=7?gold:lime);
  for(let s of [-1,1]){
   let finger=joint(k,s*6,1,2,0,0,-s*.27);
   box(finger,0,-2,0,4,9,10,gun,.8);box(finger,0,-2,5,3,6,2,mist,.6);
   box(finger,-s*1.3,-6,1,5,3,10,grade>=3?lime:steel,.5)
  }
  anchors.grip=[grip.x*scale,-grip.y*scale,b[2]+8*scale]
 }
 // Heavy exoskeleton. Hip, knee and ankle pitch independently through each step.
 function atlas(m){
  let gait=sin(phase)*walk, rise=sin(t*2)*.48+abs(gait)*1.7,breath=rise+1.2*act;
  const reach=grip?.look ? .49 : grip?min(1,max(-1,grip.x/grip.reach)):0;
  let hip=joint(m,0,34+rise,0,0,-gait*.06);
  box(hip,0,0,0,27,10,15,dk,3);box(hip,0,1,7,15,9,6,gun,2);box(hip,0,0,11,10,6,3,mist,1.2);
  slot(hip,0,1,13,5,1.4,lime);
  for(let s of [-1,1]){
   let step=s*gait,leg=joint(hip,s*11.8,0,s*3.3,step*.53-.24-.53*fly+.08*act,0,s*.255);
   box(leg,0,-6,0,10,14,10,gun,2);box(leg,0,-6,4,11,10,6,mist,2);box(leg,0,-6,7,6,6,2,pearl,1.1);
   let sk=joint(hip,s*13,1,0,-.16,0,s*.26);box(sk,0,-3,0,7,11,18,edge,1);box(sk,1*s,-2,1,7,11,18,pearl,1.5);
   box(sk,1*s,-5,10,6,3,1.2,lime);gear(leg,s,5.6,-12,0,4.5);
   let shin=joint(leg,0,-12,0,.43+.67*max(0,step)+fly*(.75+s*.22),s*.085,-s*.105);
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
   let footm=joint(shin,0,-16,0,-.19-step*.53-.67*max(0,step)+fly*.24,-s*.02,-s*.075);
   box(footm,0,-3,3,16,4,22,jet,1.1);box(footm,0,-.8,4,15,4,20,edge,1);box(footm,0,0,9,15,5,12,pearl,1.2);
   box(footm,0,-1,15,14,3,2,gun);box(footm,0,1,13,6,2,5,lime);
   for(let j of [-1,1])box(footm,j*4,-3,14,2,2,4,dk);
   thruster(shin,0,-13,-8,3.6,sea,'leg'+s);
  }
  let b=joint(hip,reach*8,22+breath*.45-abs(reach)*7,0,.025-.1*fly+abs(reach)*.18,
    grip?reach*1.08-.17:.12+.12*sin(t*1.27)-.15*act, -.025*gait-reach*.32);
  for(let j=0;j<3;j++)box(b,0,-16+j*3,0,17+j*2,3.5,15+j*1.5,j%2?edge:dk,1);
  box(b,0,-15,8,8,5,3,gun,1);box(b,0,-2,0,34,21,21,dk,5);
  box(b,0,1,-12,29,21,10,gun,2);
  for(let s of [-1,1]){
   // Split booster vanes hinge out during flight.
   let vane=joint(b,s*12,1,-13,-.32-.34*fly,0,-s*(.35+.55*fly));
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
   box(b,s*13,-6,2,9,14,18,edge,2);box(b,s*11,-6,10,10,9,5,mist,2);
   grille(b,s*11,-6,12.6,3,6);
   let breast=joint(b,9*s,3.5,9,0,s*.2,s*.21);
   box(breast,0,0,0,18,10,9,pearl,2);box(breast,0,2.4,4.7,13,2.7,1.4,lime);
   box(breast,1*s,-2,4.7,7,1,1,gun);pin(breast,6*s,0,4.7)
  }
  box(b,0,-1,12,10,13,6,gun,3);box(b,0,0,15,8,8,2,jet,2.2);
  port(b,0,0,16,3.8,lime);beacon(b,0,0,19,'core');
  // Recessed helmet with rangefinder, asymmetric comms mast and segmented visor.
  let head=grip?.look ? joint(b,2,13.4,2,-.07,.93,-.09)
                     : joint(b,0,13.4,2,.04+.08*act,-.11+.13*sin(t*.82));
  box(head,0,-3,0,12,9,10,jet,2);box(head,0,1,-1,16,12,13,mist,3);
  box(head,0,3,1,16,8,14,pearl,2.4);box(head,0,5,1,6,5,15,gun,1);
  box(head,0,1,7,16.8,6,5,dk,1.6);box(head,0,.5,9.7,14,4,2,jet,.9);slot(head,0,.5,10.8,11,1.8,lime);
  slot(head,-2,.5,11.2,3,1.1,white);beacon(head,0,.5,11,'eye');
  box(head,0,-3.8,7,7,5,5,pearl,1.4);grille(head,0,-4,9.5,2,3,1.4);
  for(let s of [-1,1]){gear(head,s,8,0,.5,3.7);box(head,s*6,-2,5,3.4,7,6,steel,.6)}
  horn(head,8,2,-2,11,lime);
  for(let s of [-1,1]){
   let arm=joint(b,23*s,1,0,(s===-1?-.23:-.08)-.3*gait*s+(grip ? .42 : 0),0,s*.13);
   let cap=joint(b,23.5*s,4,-1,.04,0,-.13*s);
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
   if(grip&&s===1){grabArm(cap);continue}
   gear(arm,s,4,0,0,6);box(arm,0,-7,0,10,17,10,dk,1.8);
   box(arm,0,-7,5,11,11,5,steel,1);gear(arm,s,5,-14,0,4.7);
   let hand=joint(arm,0,-14,.5,s<0?.61-.27*act:-.48-.15*act,0,-s*.14);
   box(hand,0,-8,0,12,17,14,gun,2);box(hand,0,-17,1,11,8,11,dk,1.4);
   for(let j=-1;j<=1;j++)box(hand,3*j,-17,7,2.4,6,3,edge,.5);
   if(s<0){
    let cannon=joint(hand,-4,-9,6,-.14);
    pipe(cannon,0,0,0,9.6,21,dk);pipe(cannon,0,0,5,10.2,11,steel);
    pipe(cannon,0,0,7,10.6,4,lime);pipe(cannon,0,0,13,9,6,jet);
    if(grade>=5){
     pipe(cannon,0,0,19,9.4,4,steel,12);pipe(cannon,0,0,19,9.9,2,lime,12);
     pipe(cannon,0,0,21,8.9,2,dk,12)
    }
    for(let j=0;j<6;j++){let a=j*pi/3+t*.48+act*1.6;let x=cos(a)*5.4,y=sin(a)*5.4;pipe(cannon,x,y,20,2.7,13,gun,8);pipe(cannon,x,y,27,2.1,2,edge,8);pipe(cannon,x,y,28,1.55,1,flash?gold:jet,8,flash)}
    port(cannon,0,0,25,2.4,flash?white:gold);beacon(cannon,0,0,29,'muzzle')
   }else{
    if(grade>=3){
     for(let p of [-1,1]){
      box(hand,p*5,-18,3,4,11,9,steel,1);box(hand,p*5,-22,4,4,5,9,gun,1);
      box(hand,p*4,-25,5,6,3,10,lime,.6)
     }
    }
    let sh=joint(hand,5,-7,3,.16,.42,-.1);box(sh,0,0,0,16,24,12,dk,2.5);box(sh,0,1,5,17,24,8,mist,3);
    box(sh,0,4,8,15,16,5,pearl,2);box(sh,0,6,11,11,4,1,gun,1);
    slot(sh,0,6,11.5,8,1.6,lime);box(sh,0,-5,9,16,5,4,lime,1);box(sh,0,-9,9,12,3,2,edge,.75);
    let panel=side(sh,s,8,.5,2);box(panel,0,0,0,13,16,3,pearl,1.5);grille(panel,0,0,1.6,4,8);
   }
  }
 }
 // Bulwark: four load-bearing pistons and split, unarmed shield.
 function bastion(m){
  const a=abs(sin(phase))*.75*walk+sin(t*2)*.54;
  let b=joint(m,0,26+a,0);
  box(b,0,0,0,41,16,28,dk,4);
  box(b,0,-5,0,33,13,32,gun,3);
  for(let s of [-1,1]){
   for(let z of [-1,1]){
    let k=joint(b,17*s,-4,z*9,0,-s*z*.43,s*.15);
    let step=sin(phase)*s*z*walk;
    box(k,3*s,0,0,11,9,11,steel,2);gear(k,s,9,0,0,5);
    let l=joint(k,s*6,-1,step*4,.1*step,0,s*.2);
    box(l,0,-7,0,12,16,13,gun,2);box(l,0,-7,4*z,12,11,9,gold,2);
    let p=side(l,s,7,-7,0);box(p,0,0,0,14,10,4,'#ea7822',1.6);grille(p,0,0,2,3,8);
    let f=joint(l,0,-14+max(0,step*3),0,-.1*step,0,-s*.35);
    box(f,0,-2,0,15,7,18,dk,1.5);box(f,0,-5,0,16,4,20,jet,1);box(f,0,-1,0,16,5,19,steel,1);
    box(f,0,-1,9,13,4,3,gun,1);slot(f,0,-1,11,7,1.3,gold);
    if(grade>=2){
     box(f,s*7,0,0,4,5,21,'#ff8d23',.9);
     box(f,0,-1,10,15,6,3,jet,1);slot(f,0,0,12,10,1.6,gold)
    }
   }
   let stack=joint(b,s*14,7,-14,-.16);
   box(stack,0,0,0,10,25,12,gun,2);box(stack,0,6,0,11,14,13,'#e48624',1);
   let p=side(stack,s,5.5,5,0);grille(p,0,0,0,4,8);
   pipe(joint(stack,0,15,0,pi*.5),0,0,0,4,7,dk);slot(stack,0,10,6.6,6,1.5,red);
   if(grade>=3){
    box(stack,0,13,0,12,6,13,gun,1.5);
    label(stack,0,13,7,10,s);label(p,0,8,.8,10,s);
    box(stack,0,17,0,9,4,9,mist,1);slot(stack,0,17,5,6,1.9,red)
   }
   if(grade>=6){
    const vent=joint(stack,s*7,12,0,0,0,-s*.19);
    box(vent,0,-3,0,5,18,10,gun,1);box(vent,0,3,0,7,11,11,gold,1.5);
    grille(vent,0,3,6,3,4);slot(vent,0,7,6,4,1.4,red)
   }
   let wall=joint(b,s*(15+act*2),-1,17+act*3,.07,s*(.33+act*.22),0);
   box(wall,0,0,0,29,34,10,dk,4);box(wall,0,0,4,28,32,7,'#c45f19',4);box(wall,0,2,7,27,27,5,gold,3.4);
   box(wall,s*12,1,7,4,25,6,gun,1);box(wall,-s*10,0,10,3,28,3,pearl,1);
   box(wall,0,10,10,19,7,4,'#ffcb4a',1.5);grille(wall,s*3,10,12,2,8,2);
   box(wall,s,-10,10,21,6,4,edge,1);label(wall,s,-10,12,18,s);
   rankLights(wall,-s,10,13.5);
   box(wall,0,0,10,13,12,3,'#ec7d15',1);box(wall,0,0,12,10,10,1.8,gun,2);
   if(grade<4){
    for(let k of [-1,1])box(joint(wall,2*k,.5,13.3,0,0,-k*.48),0,0,0,2,5,1,white);
   }else{
    // Twin cleaved armor badges. Fracture paths pulse with the taunt.
    box(wall,0,0,13,16,15,2,steel,3);
    box(wall,0,0,14,14,13,2,jet,2.5);
    for(let k of [-1,1]){
     let shard=joint(wall,k*3.5,0,15,0,0,-k*.16);
     box(shard,0,1,0,3.7,7,1.6,'#e8771a',.7);
     slot(joint(shard,-k*.7,-2,1,0,0,-k*.55),0,0,0,2,5,gold)
    }
    const charge=act>.3||grade>=9?'#fff48a':'#ffb03d';
    slot(joint(wall,.4,2,16,0,0,-.57),0,0,0,1.7,5,charge);
    slot(wall,0,0,16,3.2,1.4,charge);
    slot(joint(wall,-.4,-2,16,0,0,-.57),0,0,0,1.7,5,charge);
    beacon(wall,0,0,17,'crack'+s)
   }
   if(grade>=5){
    const edgeplate=joint(wall,s*12,0,5);
    box(edgeplate,s,0,0,6,32,14,dk,2);box(edgeplate,s*1.5,0,5,5,28,7,'#d87624',1);
    for(let j of [-1,0,1]){box(edgeplate,s,j*9,9,5,7,3,gun,1);slot(edgeplate,s,j*9,11,2.5,5,gold)}
   }
   if(grade>=7){
    const panel=joint(wall,s*8,15,3,0,0,-s*.22);
    box(panel,0,0,0,12,8,12,edge,2);box(panel,0,4,0,10,8,10,gold,1.4);
    box(panel,0,7,0,7,8,9,gun,1);port(panel,0,7,5,3.3,red);
    if(grade>=9){box(panel,0,13,0,4,7,6,steel,1);slot(panel,0,14,3,2.4,5,gold)}
   }
   pin(wall,7,-3,10);pin(wall,-7,-3,10);beacon(wall,0,-11,12,'wing'+s);
  }
  let head=joint(b,0,15,1+act,0,.2*sin(t*1.4));box(head,0,0,-1,24,13,18,gun,3);
  box(head,0,4,-1,22,8,19,gold,2.5);box(head,0,0,8,21,7,6,jet,2);
  box(head,0,4,10,22,3,8,'#ffd456',1);slot(head,0,.3,11.5,15,2.2,gold);
  slot(head,2*sin(t*2),.4,12,5,2,white);beacon(head,0,.5,12,'eye');horn(head,-10,3,-6,10,red);
  box(b,0,5,15,8,14,10,gun,2);box(b,0,6,20,7,9,3,steel,1);
  slot(b,0,7,22,4,2,gold)
 }
 function launcher(m,s,n){
  // One physical round per unlocked missile. The tubes remain after firing.
  const k=joint(m,s*(18+11*(n>>1)),20-3*(n>>1),-8,.23,0,-s*(.15+.16*(n>>1)+act*.1));
  const mount=joint(k,0,0,0,-pi/2);
  box(k,0,-5,0,10,14,11,dk,2);
  box(k,0,-4,1,10.5,7,10,mist,1.1);
  slot(k,0,-4,6.5,7,1.5,sea);
  pipe(mount,0,0,1.6,5.6,4,gun);pipe(mount,0,0,4,5,2,edge);pipe(mount,0,0,5,4.7,1,jet);
  beacon(mount,0,0,5.5,'tube'+n);
  if(n<launched)return;
  const lift=act*2+sin(2*t+n*.61)*.25;
  pipe(mount,0,0,7+lift,4,10,pearl);pipe(mount,0,0,9.7+lift,4.2,1.6,jet);
  // Faceted nose cap and two bright identification bands.
  pipe(mount,0,0,12.8+lift,4.1,4.2,'#e8242b');
  pipe(mount,0,0,15.9+lift,3.2,2.7,'#ff4435');
  pipe(mount,0,0,18+lift,2.1,2,'#ff6c47');
  pipe(mount,0,0,19.5+lift,1.05,1.4,white,8,true);
  beacon(mount,0,0,20+lift,'rocket'+n)
 }
 // Rail platform with a recoiling split barrel and floating stabilizers.
 function lance(m){
  let b=joint(m,0,32+sin(t*2.3)*1.55+act*1.5,-4,.04*sin(t*2.3));
  box(b,0,0,-3,29,16,27,gun,4);
  box(b,0,6,-3,27,13,25,steel,4);
  box(b,0,9,-4,21,12,22,'#27abd9',3);
  box(b,0,14,-4,16,5,15,pearl,2);
  let head=joint(b,0,14,2,.06,.15*sin(t));
  box(head,0,0,0,15,8,16,dk,2);box(head,0,3,0,16,5,16,mist,1.5);
  box(head,0,0,8,14,5,3,jet,1.1);slot(head,0,0,10,11,1.6,sea);beacon(head,0,0,10,'eye');
  horn(head,8,3,-4,9,sea);
  for(let s of [-1,1]){
   let pod=joint(b,s*18,0,-8,-.15,0,-s*(.3+.10*act));
   box(pod,0,0,0,12,23,17,'#1a85b6',3);
   box(pod,0,4,0,13,17,18,pearl,3);box(pod,0,7,9,10,6,3,gun,1.5);
   grille(pod,0,6,11,2,7);box(pod,0,-3,8,13,6,5,'#2dcdf7',1);
   let p=side(pod,s,6,4,0);box(p,0,0,0,17,13,4,'#2bc6ef',1);label(p,0,1,2,14,s,pearl);
   rankLights(pod,0,1.4,10);
   box(pod,0,15,-3,7,10,11,steel,1);box(pod,0,20,-5,4,9,9,gun,1);slot(pod,0,21,0,2,4,sea);
   if(grade>=3){
    const fin=joint(pod,s*7,2,-1,0,0,-s*.43);
    box(fin,0,0,0,5,18,13,dk,1);box(fin,0,3,0,6,14,11,'#25baec',1.2);
    slot(fin,0,4,5.5,2.8,9,sea);
   }
   thruster(pod,0,-12,0,5.6,sea,'wing'+s);
   let mount=joint(b,s*13,-10,1,0,0,s*.3);
   box(mount,0,0,0,9,15,14,gun,1.4);gear(mount,s,5,0,1,5);box(mount,0,-5,5,10,7,11,mist,1.5);
   thruster(mount,0,-8,1,4.6,sea,'leg'+s)
  }
  for(let k=0;k<min(4,grade-3);k++)launcher(b,k%2?-1:1,k);
  let gunm=joint(b,0,1,8-(flash?5:0),-.055);
  pipe(gunm,0,0,4,11,14,dk);pipe(gunm,0,0,7,10,6,edge);pipe(gunm,0,0,12,8,3,jet);
  pipe(gunm,0,0,13,6,4,sea,10,true);
  for(let s of [-1,1]){
   let rail=joint(gunm,s*(6+.9*act),0,24);
   box(rail,0,0,0,6,13,33,gun,1);box(rail,s,1,-3,6,13,21,'#21bcf4',1.2);
   box(rail,0,3,-5,7,9,13,pearl,1);
   let f=side(rail,s,4,0,0);box(f,0,0,0,27,7,2,dk,1);slot(f,-1,.2,1,20,2,sea);
   rankLights(f,0,4.2,1.2);
   for(let j=-1;j<=1;j++)box(f,j*4+4,-1,1.4,1.3,7,1.4,edge);
   box(rail,-s*3,0,3,2,8,29,sea,.6,true);box(rail,0,0,14,7,15,7,mist,1.2);box(rail,0,0,18,6,12,3,dk,1);
   slot(rail,0,0,20,2.4,9,sea);
   if(grade>=2){
    box(rail,0,7,4,5,3,17,gun,.7);box(rail,0,8,4,2.7,2,15,sea,.3,true);
    box(rail,0,-7,0,6,4,19,mist,.7)
   }
   if(grade>=9){
    for(let k of [-1,1]){
     const blade=joint(rail,0,7*k,15,k*.4);
     box(blade,0,0,2,5,4,11,dk,1);box(blade,0,0,5,3.5,4,8,gold,.7)
    }
   }
  }
  if(flash)pipe(gunm,0,0,29,3.2,33,white,8,true);
  beacon(gunm,0,0,44,'muzzle')
 }
 function halo(m){
  let b=joint(m,0,36+sin(t*2.1)*2+act*1.6,0,.08*sin(t*1.2),0,.045*sin(t*1.7));
  let rotor=joint(b,0,0,-6,0,0,t*.33);
  for(let k=0;k<12;k++){
   let ring=joint(rotor,0,0,0,0,0,k*pi/6);box(ring,0,20,0,10.9,2.5,3,dk,.7);box(ring,0,20,1.5,9,1.5,2,k%3?mint:gold,0,true);
   if(grade>=2&&k%3===0){
    box(ring,0,21,0,9,6,6,gun,1);slot(ring,0,22,3,6,2,white)
   }
   if(grade>=4&&k%2===0){
    const glow=joint(ring,0,21,-1,0,0,-.25);
    box(glow,0,3,0,5,9,3,'#119377',1.3);
    slot(glow,0,4,2,3,7,mint)
   }
  }
  pipe(b,0,0,-3,15,15,dk,12);pipe(b,0,0,2,15.8,9,mist,12);pipe(b,0,0,6,14.2,8,pearl,12);
  pipe(b,0,0,9,11.5,5,'#20a889',12);pipe(b,0,0,12,10,3,gun,12);pipe(b,0,0,13,8.5,3,jet,12);
  let eye=joint(b,sin(t)*1.5,cos(t*1.3)*1,15);
  slot(eye,0,0,0,4,11,mint);slot(eye,0,0,.3,11,4,mint);slot(eye,0,0,.6,4,4,white);beacon(eye,0,0,1,'eye');
  thruster(b,0,-15,1,5.8,mint,'core');
  for(let s of [-1,1]){
   let a=joint(b,s*(23+act*5),3+sin(t*2+s)*2,-1,0,s*.25,-s*(.26+.24*act));
   box(a,0,0,0,9,22,12,gun,2.6);box(a,0,1,4,11,19,7,'#26c3a1',2);
   box(a,0,5,5,12,14,9,pearl,2.6);box(a,0,11,1,8,7,11,mist,2);
   let p=side(a,s,5,0,3);box(p,0,0,0,11,17,3,pearl,2);grille(p,0,0,2,3,7);
   slot(a,0,-4,8,6,2,mint);port(a,0,6,9.5,4,mint);thruster(a,0,-10,1,4.5,mint,'wing'+s);
   rankLights(a,0,-.5,9.2);
   let fin=joint(a,s*3,11,-2,0,0,-s*.36);box(fin,0,4,0,4,12,6,dk,1);box(fin,0,9,1,5,8,7,white,1.4);slot(fin,0,10,5,3,2,mint);
   let satellite=joint(b,s*13,-15+sin(t*2+s)*1.6,1,0,-s*.1,s*.73);
   box(satellite,0,0,0,7,14,10,'#2ba38e',2);box(satellite,0,1,4,8,13,5,mist,1.5);
   box(satellite,0,-1,6,6,7,2,pearl,1);slot(satellite,0,3,7,4,2,mint);
   if(grade>=3){
    box(satellite,0,-6,2,9,4,11,gun,1.2);slot(satellite,0,-6,8,6,1.8,mint);
    thruster(satellite,0,-8,2,3.5,mint,'wingLower'+s)
   }
   if(grade>=5){
    const back=joint(a,s*6,4,-1,0,0,-s*(.74+.17*act+.04*sin(t*4)));
    box(back,0,3,0,6,18,7,jet,2);box(back,0,7,0,7,14,7,pearl,1.8);
    box(back,0,10,3,4,13,3,'#19b498',1);slot(back,0,10,5,2.5,9,mint);
    beacon(back,0,14,5,'signal'+s)
   }
   if(grade>=6){
    const filter=joint(a,s*7,-4,-1,0,0,-s*1.98);
    box(filter,0,4,0,6,13,7,steel,1.8);
    box(filter,0,8,0,5,12,8,'#14846e',1.4);slot(filter,0,9,4.4,2,8,mint)
   }
   if(grade>=7){
    const ray=joint(b,s*4,21,-3,0,0,-s*(.45+act*.19+.05*cos(4*t)));
    box(ray,0,2,0,5,12,6,gun,1);
    box(ray,0,7,0,6,11,6,'#19b498',1.5);slot(ray,0,8,3.5,3,8,mint);
    box(ray,0,13,0,4,3,5,grade>=9?gold:pearl,1)
   }
   if(grade>=9){
    const horn=joint(fin,0,12,0,0,0,s*.24);
    box(horn,0,1,0,4,7,6,gun,.75);box(horn,0,5,0,3,6,4,gold,.8)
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
  [bastion,lance,halo,atlas][kind](view);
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
  return {canvas:entry.canvas,foot,w,h,anchors,scale}
 }
 return {render,colors:UNIT};
})();

module.exports = M3;
