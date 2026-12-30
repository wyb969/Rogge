// node tools/bake_gun_chain.cjs  (pngjs). Render once, never tessellate links in play.
const fs = require('node:fs'), path = require('node:path'), {PNG} = require('pngjs');
const out = new PNG({width: 192 * 8, height: 256});
const {PI, sin, cos, abs, round, max, min, hypot, exp} = Math;
const clamp = x => max(0, min(1, x));
const pulse = x => exp(-x*x);
const hot = [253, 255, 255], ice = [150, 240, 255], sky = [61, 173, 255];
const blue = [29, 98, 250], indigo = [33, 66, 215];
const fly = [0, .27, .64, .93, 1, 1, 1, 1];
const charge = [1, .92, .92, .96, 1, .92, .74, .48];
const wave = [1, 1, 1.05, 1.08, 1.1, 1.03, .92, .83];
// Native span, cell bounds, peak lateral bend. Bottom row is contact only.
const rows = [[144,192,80,12],[76,112,64,7],[38,64,48,3.6],[16,36,32,1.35],[0,32,32,0]];
function cel(top, [span,w,h,bend], k) {
  const cx = (w-span)/2, cy = h/2, scale = min(1, .34+span/160);
  const power = charge[k], travel = fly[k], phase = k*.84;
  // Coordinates are measured from the first contact pixel, including its centre.
  function put(x,y,rgb,a) {
    if (a < .018) return;
    x += cx; y += cy;
    if (x<1 || y<1 || x>=w-1 || y>=h-1) throw Error('broken atlas gutter '+[k,w,x,y]);
    const i = 4*((top+y)*out.width+w*k+x), dst = out.data;
    a = clamp(a);
    const prior = dst[i+3] * (1-a)/255, alpha = a+prior;
    for (let c=0;c<3;c++) dst[i+c] = round((rgb[c]*a+dst[i+c]*prior)/alpha);
    dst[i+3] = round(255*alpha);
  }
  function halo(x,y,r,col,intensity) {
    for(let v=-Math.ceil(r); v<=r; v++) for(let u=-Math.ceil(r);u<=r;u++) {
      const fall = max(0, 1-(u*u+v*v)/(r*r));
      put(round(x)+u,round(y)+v,col,intensity*fall**3);
    }
  }
  // Stamp each covered pixel once per stroke, even at tight reversals.
  function stroke(count,shape,radius,col,intensity) {
    const ink = new Map();
    for(let j=0;j<=count;j++){
      const t=j/count,[x,y]=shape(t),r=radius(t),a=intensity(t);
      for(let v=Math.floor(y-r);v<=y+r+1;v++) for(let u=Math.floor(x-r);u<=x+r+1;u++) {
        const coverage = a*clamp(r+.52-hypot(u-x,v-y)), key=(v+cy)*w+u+cx;
        if (coverage>(ink.get(key)||0)) ink.set(key,coverage);
      }
    }
    for(const [i,a] of ink) put(i%w-cx,Math.floor(i/w)-cy,col,a);
  }
  function star(x,y,r,a) {
    halo(x,y,1.52*r,blue,.68*a);
    halo(x,y,.88*r,sky,.95*a);
    for(let j=0;j<4;j++){
      const vx=round(cos(j*PI/2)),vy=round(sin(j*PI/2));
      const len=r*(j%2?.72:1);
      for(let i=1;i<=len;i++){
        const level=1-i/len;
        put(round(x)+i*vx,round(y)+i*vy,level<.42?ice:hot,(.3+.7*level)*a);
        if(level>.65) for(const sign of [-1,1])
          put(round(x)+i*vx+vy*sign,round(y)+i*vy-vx*sign,ice,(level-.65)*1.98*a);
      }
    }
    put(round(x),round(y),hot, a);
  }
  if(!span) return star(0,0,[4,5,6,6,5,4,3,2][k],power);
  // A broad bent lash carries a shorter, propagating kink. Keep both ends fixed.
  const y = t => bend*sin(PI*t)*(
     -1.06*cos(PI*(t*1.56-.2)) * wave[k] + .21*sin(5*PI*t-phase)
     + .085*sin(13*PI*t+phase) + .045*cos(32*PI*t-2*phase)
     - .29*pulse((t-travel)*8));
  const axis = t => [span*t,y(t)];
  const heat = t => pulse((t-travel)*(3.5+6*scale))*power;
  const n = span*3;
  // A transparent, tapered cobalt wake behind the moving core.
  stroke(n,t=>[t*span,y(t)-bend*.46*sin(PI*t)], t=>scale*(3+3*heat(t)),blue,t=>(.12+.1*heat(t))*power);
  if(span>=38){
    // Return filament loops across the lash and coils back into it.
    const turn=span>38?1.16:.72;
    const strand = t => {
      const u=.09+.81*t, theta=turn*2*PI*t+.47-.25*phase;
      const r = bend*.98*sin(PI*t);
      return [u*span-r*.66*cos(theta), y(u)+r*sin(theta)];
    };
    stroke(n,strand,()=>1.24,blue,t=>.64*sin(PI*t)*power);
    stroke(n,strand,()=>.55,ice,t=>(.55+.42*cos(8*t+phase))*power);
    // Fork tips detach visually as current ebbs. No branches at point blank.
    const forks=span>=76?[[.16,-1,.12],[.43,-1,.18],[.73,1,.13]]:[[.35,1,.27]];
    for(const [u,sign,reach] of forks){
      const fork = t => [
        span*(u+reach*(t+.18*sin(t*PI*3))),
        y(u)+sign*bend*(t*(1.38+.14*cos(phase))+sin(6*PI*t)*.10)
      ];
      const action = (heat(u)*.4+.8)*power;
      stroke(n/2,fork,t=>1.26-.83*t,blue,t=>action*(1-.73*t));
      stroke(n/2,fork,t=>.79-.43*t,ice,t=>action*(1-.65*t));
    }
  }
  stroke(n,axis,t=>(2.8+heat(t)*1.7)*scale,indigo,()=>.64*power);
  stroke(n,axis,t=>(1.94+heat(t))*scale+.27,sky,()=>.94*power);
  stroke(n,axis,t=>.45+(.59+heat(t)*.3)*scale,hot,t=>(.87+.25*heat(t))*power);
  star(span*travel,y(travel),scale*[9,10,10,11,14,11,8,5][k],power);
  if (span>=76 && k>=4 && k<=6) {
    for(const sign of [-1,1]){
      const d=(9+3*(k-4))*scale;
      star(span-d*.71,sign*d*.87,scale*(3-(k-4)*.5),.74*power);
    }
  }
}
let top=0;
for(const row of rows){
  for(let i=0;i<8;i++)cel(top,row,i);
  top+=row[2];
}
if (top!==out.height) throw Error('atlas layout');
fs.writeFileSync(path.join(__dirname,'../assest/effect/gun_chain.png'),PNG.sync.write(out,{deflateLevel:9}));
