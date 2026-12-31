// node tools/bake_horizon.cjs (pngjs). Offline pixel art, no fragment shader or
// combat RNG. All sheets have six columns and a transparent gutter per tile.
const {PNG} = require('pngjs');
const fs = require('node:fs'), path = require('node:path');
const {sin, cos, atan2, hypot, PI, min, max, abs, round, floor, exp} = Math;
const tau = 2*PI, clamp = v => min(1,max(0,v));
const ramp = s => s.split(' ').map(c=>c.match(/../g).map(a=>parseInt(a,16)));
const voids = ramp('171238 272054 40278b 6641bf a576f7 d6b4ff fff8ff');
const ice = ramp('172261 3443a5 5476ec 49c3fa 82f5ff dcfeff fffff7');
const sun = ramp('42216a 8b3ea3 e064a0 ff936c ffd572 fff4bb fffff7');
const haze = ramp('251849 4e237a 963cc3 d063de f0a7fc fde5ff fffff7');
function sheet(name,size,count,paint) {
  const img=new PNG({width:size*6,height:size*count/6});
  for(let f=0;f<count;f++){
    const ox=f%6*size,oy=floor(f/6)*size;
    for(let i=1;i<size-1;i++)for(let j=1;j<size-1;j++){
      let r=0,g=0,b=0,a=0;
      function add(p,k,q){
        if(q<.04)return;
        q=clamp(q);
        const c=p[round(6*clamp(k))];
        r=r*(1-q)+c[0]*q;g=g*(1-q)+c[1]*q;b=b*(1-q)+c[2]*q;
        a=a*(1-q)+q;
      }
      const x=i-size/2+.5, y=j-size/2+.5;
      const d=hypot(x,y),u=atan2(y,x);
      paint(x,y,d,u,f/count,add);
      if(a<.04)continue;
      const alpha=clamp((size/2-max(abs(x),abs(y))-1)*.4);
      img.data.set([round(r/a),round(g/a),round(b/a),17*round(15*a*alpha)],4*((oy+j)*img.width+ox+i));
    }
  }
  const filename=path.join(__dirname,'../rogge_art/combat-fx/'+name+'.png');
  fs.writeFileSync(filename,PNG.sync.write(img,{deflateStrategy:0}));
}
// Curved inner photon orbit, lensed back half and a striped, inclined front disk.
sheet('horizon',160,42,(x,y,d,u,t,add)=>{
  const w=t*tau, X=.973*x-.23*y,Y=.23*x+.973*y;
  const arm=3*u-.105*d-w+.4*sin(5*u-w);
  const s=sin(arm), dust=sin(2*arm+.18*d-w)+.46*sin(7*u-.74*d-w*3);
  const rim=18.1+.55*sin(3*u-w)+.46*sin(6*u+w);
  const skirt=clamp((76-d)/24);
  add(voids,.07,.56*skirt);
  add(voids,.36+.21*dust,skirt*(.23+.23*s));
  add(ice,.34+.32*s,skirt*clamp((dust-.85)*1.7)*(.55+.35*s));
  const band=abs(d-60+6*s+2*sin(6*u-w)-3*cos(2*u-w));
  add(voids,.73,.70*clamp(1-band/1.1)*clamp(s+.32));
  // Light lensed over the upper rim.
  const lens=hypot(X,Y*.86);
  const plasma=cos(lens*1.88-w*2+2*sin(u*4+w))*.15+cos(4*u-w*3)*.16;
  add(voids,.46+plasma,.91*clamp((39-lens)/15));
  add(sun,.55+plasma+(30-lens)*.04,clamp((34-lens)/10)*clamp(-Y/10));
  add(ice,.89+plasma,clamp(1-abs(lens-27+sin(u*5-w))/1.26)*clamp(-Y/12));
  add(voids,.02,.98*clamp((25-d)/3));
  add(ice,.4+.28*sin(4*u-w)+clamp(1-abs(d-rim)/4),clamp(1-(d-rim)/5));
  if(d<rim-1) add([[8,6,25],[11,9,33],[17,13,44],[25,17,55],[33,22,64],[44,32,85],[62,46,96]],.33*(d/rim)**5,1);
  // The front disk passes in front of the lower third of the silhouette.
  const bent=Y-9*exp(-X*X/400);
  const rad=hypot(X,bent*4.5);
  const az=atan2(bent*4.5,X);
  const spiral=az*3-w*3-.34*rad;
  const streak=.19*cos(spiral)+.12*sin(spiral*2-.38*rad)+.11*cos(1.5*rad+3*az-w*2);
  if(abs(X)>21 || bent>0 || d>22){
    const beam=clamp((73-rad+3*cos(spiral))/22)*clamp((rad-12)/8);
    add(voids,.37+streak,beam*.94);
    add(X<17?sun:ice,1.22-rad*.016+streak,beam*clamp(1.2+streak*1.4));
    add(sun,1,clamp(1.35-abs(rad-25-sin(w+az)*2)/3)*beam);
  }
});
// Winding outward crests split into foam and cool into drifting cinders.
// The same local wave field drives a smaller, quieter rune pulse.
function wave(name,size,count,storm){
  sheet(name,size,count,(x,y,d,u,t,add)=>{
    const r=d*176/size;
    const time=1-(1-t)**3.6;
    const rim=9+time*63;
    const taper=clamp(1.42-1.48*t);
    const curl=sin(7*u-6*t+.9*sin(4*u+t*4))+sin(11*u+9*t)*.6+.33*sin(27*u-4*t);
    const lace=sin(3*u+t*8+sin(u*6))+sin(u*15-t*11+.35*curl)+.48*sin(34*u);
    const delta=r-rim-curl*(storm?4.2:1.25)*time;
    const flow=sin(.4*delta-3*u+curl+6*t);
    if(storm){
      add(voids,.36,clamp((rim-r)/9)*.52*taper);
      add(ice,1-.023*r,clamp(1.1-r/44-t*3));
      const shock=abs(y+sin(x*.2)*1.2)*(1+abs(x)*.031);
      add(sun,.98,clamp(1.45-shock/5-t*4)*clamp((72-abs(x))/16));
      add(voids,.49+.22*flow+.13*lace,clamp(1+delta/35)*clamp(1-delta/8)*taper);
      add(ice,.8+.13*flow,clamp(1-abs(delta+13+3*lace)/2)*taper*clamp(flow+.2));
    }
    const foam=clamp(1.14-abs(delta)/((storm?13:8)*(1-t*.63)));
    add(ice,.56+.17*flow+.08*lace,foam*taper);
    add(ice,1,clamp(1.55-abs(delta)/2.2)*taper*clamp(1.65+lace-2*t));
    const second=r-.77*rim+(storm?curl*3:0);
    add(storm?sun:ice,.92,clamp(1.2-abs(second)/1.6)*taper*clamp(lace-.25));
  });
}
wave('storm',176,24,true);
wave('pulse',96,12,false);
sheet('miasma',72,18,(x,y,d,u,t,add)=>{
  const spread=1-(1-t)**3;
  const alpha=clamp(1.58-1.75*t);
  const swirl=u*4-t*3+d*.16;
  const rim=spread*(24+3*sin(swirl)+1.2*cos(7*u+t*8));
  add(haze,.28,clamp((rim-d)/6)*alpha*.62);
  for(let i=0;i<6;i++){
    const a=i*tau/6+1.45*spread;
    const k=(15+3*sin(11*i))*spread;
    const X=x-k*cos(a),Y=y-k*sin(a)+t*t*9;
    const v=hypot(X,Y)/(1+11*spread+sin(i*7)*2*spread);
    const edge=v+.11*sin(atan2(Y,X)*4-t*5);
    add(haze,.3+.33*edge-.15*Y/10,clamp(6-5*edge)*alpha*.74);
    add(haze,.91,clamp(1.2-abs(edge-.84)*9)*clamp(-Y/4)*alpha);
  }
  add(haze,1,clamp((17-d)/9-3*t));
});
// A short after-image even without the lightning pair. No outward damage cue.
sheet('remnant',96,18,(x,y,d,u,t,add)=>{
  const v=1-t;
  const bloom=sin(PI*Math.min(1,t*1.75));
  const roll=3*u+.27*d-t*7;
  const arc=sin(roll)+.32*cos(7*u+t*4);
  const zone=clamp((37-d)/24);
  const star=(abs(x)*abs(y)*.21+.15*d)/(1+1.2*bloom);
  add(voids,.2+.24*arc,zone*v*.84);
  add(ice,.62+.15*arc,zone*clamp(arc+.2)*v);
  const sparks=abs(d-11-t*21-3*sin(roll));
  add(sun,.8,clamp(2-sparks)*clamp(arc+.12)*v);
  add(ice,.87+.13*cos(d*.4),clamp(2.9-star)*v*zone);
  add(sun,1,clamp(1.8-d/(4+5*bloom))*v);
});
