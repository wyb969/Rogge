// Regenerate from the project root with: node tools/summon_bake/bake.cjs
// Node 24, @napi-rs/canvas 0.1.100. Source files here are excluded by .gdignore.
const {createCanvas}=require('@napi-rs/canvas');
const fs=require('node:fs'), path=require('node:path'), assert=require('node:assert/strict');
const M3=require('./model.cjs');
const out=path.resolve(__dirname,'../../assest/summon');
fs.mkdirSync(out,{recursive:true});
const grades=12, scale=[.86,.8,.62,1], magnify=1.36;
// The planted claw reaches the ground beside the pilot. Leave the rest of the
// frame budget to the overhead sweep, sampled by the live physics clock.
const arc=16, wind=2, reach=72, lift=116, grip=[];
for(let p=0;p<wind;p++){
  const k=p/wind;
  grip.push({x:37+(reach-37)*k,y:29-19*k,reach});
}
for(let p=0;p<=arc;p++) grip.push({x:reach*Math.cos(Math.PI*p/arc),y:10+lift*Math.sin(Math.PI*p/arc),reach});
// Lift the captive to eye level. The other right-facing cels lead into this hold.
const look=grip.length;
grip.push({x:82,y:64,reach,look:true});
let visor;
const table=[], unique=new Map(), muzzle=[], thrusters=[], dirCounts=[8,16,8,8], start=[], stride=[];
function crop(raw){
  const ctx=raw.canvas.getContext('2d');
  const bytes=ctx.getImageData(0,0,raw.w,raw.h).data;
  let x0=raw.w,y0=raw.h,x1=0,y1=0;
  for(let y=0;y<raw.h;y++) for(let x=0;x<raw.w;x++){
    if(!bytes[(y*raw.w+x)*4+3])continue;
    x0=Math.min(x0,x);x1=Math.max(x1,x);y0=Math.min(y0,y);y1=Math.max(y1,y);
  }
  assert(x0>0&&y0>0&&x1<raw.w-1&&y1<raw.h-1,'clipped geometry');
  let w=x1+1-x0,h=y1+1-y0,pixels=ctx.getImageData(x0,y0,w,h);
  return {w,h,pixels,dx:x0-raw.w/2,dy:y0-raw.foot};
}
for(let i=0;i<4;i++){
  start.push(table.length);
  const dirs=dirCounts[i], poses=[3,1,1,4][i], entries=dirs*poses+(i===3?grip.length:0);
  stride.push(entries);
  for(let level=1;level<=grades;level++) for(let j=0;j<entries;j++){
    const special=j>=dirs*poses, pose=Math.floor(j/dirs);
    const angle=special?0:j%dirs*Math.PI*2/dirs;
    const hand=special?grip[j-dirs*poses]:null;
    const model=M3.render(i,angle,.5,{
      level, grip:hand, pitch:special ? .28 : .42, scale:scale[i]/magnify,
      walk:(pose===1||pose===2) ? .78 : 0, phase:pose===1?Math.PI*.5:-Math.PI*.5,fly:pose===3?1:0
    });
    if(i===1)muzzle.push(model.anchors.muzzle);
    if(i===3&&pose===3)thrusters.push(model.anchors['leg-1'],model.anchors.leg1);
    if(hand){
      const [x,y]=model.anchors.grip;
      if(hand.look) visor=model.anchors.eye;
      assert(Math.abs(x*magnify-hand.x)<.01 && Math.abs(y*magnify+hand.y)<.01);
      const px=model.canvas.getContext('2d').getImageData(Math.round(model.w/2+x),Math.round(model.foot+y),1,1).data;
      assert.equal(px[3],255,'unconnected wrist');
    }
    const rect=crop(model);
    // Successive ranks may differ only on front-facing panels. Reuse identical views.
    const key=rect.w+':'+Buffer.from(rect.pixels.data).toString('base64');
    if(!unique.has(key)) unique.set(key,rect);
    table.push({tile:unique.get(key),dx:rect.dx,dy:rect.dy});
  }
}
// Pack shelves tallest first; keep a transparent gutter even though UVs are clamped.
// Keep ground contacts and propulsion on the same texture for canvas batching.
function shape(w,h,color) {
  const ctx=createCanvas(w,h).getContext('2d'),pixels=ctx.createImageData(w,h);
  for(let y=0;y<h;y++)for(let x=0;x<w;x++)pixels.data.set(color((2*x+1)/w-1,(y+.5)/h),4*(y*w+x));
  return {w,h,pixels};
}
const shadow=shape(48,20,(x,y)=>{
  let d=x*x+(2*y-1)**2;
  return [3,9,18,d<.46?133:d<.73?88:d<=1?45:0];
});
const flame=shape(16,38,(x,y)=>{
  let d=Math.abs(x)+Math.pow(y,.8);
  return d<=.43?[255,255,255,255]:d<=.64?[162,250,255,246]:d<=1?[64,216,255,210]:[31,120,210,0];
});
const tiles=[...unique.values(),shadow,flame].sort((a,b)=>b.h-a.h||b.w-a.w);
function pack(width){
  let x=1,y=1,h=0;
  for(const tile of tiles){
    if(x+tile.w+1>width){x=1;y+=h+1;h=0}
    tile.x=x;tile.y=y;h=Math.max(h,tile.h);x+=tile.w+1;
  }
  return {width,height:y+h+1};
}
let best=pack(2048);
for(let w=2044;w>=1024;w-=4){
 const choice=pack(w);
 if(choice.height<=2048&&choice.height*w<best.width*best.height)best=choice;
}
const {width,height}=pack(best.width);
console.log('frames',table.length,'unique',unique.size,'size',width,height,'MiB',width*height/262144);
assert(width<=2048&&height<=2048&&width*height<=3840000,'texture budget exceeded');
const atlas=createCanvas(width,height), c=atlas.getContext('2d');
for(const tile of tiles)c.putImageData(tile.pixels,tile.x,tile.y);
fs.writeFileSync(path.join(out,'units.png'),atlas.toBuffer('image/png'));
// Fully cut-out icons for Codex, slot-machine and quality-dependent card frames.
for(const [i,name] of ['bastion','lance','halo','atlas'].entries()){
  const angle=[-.55,-.91,-.34,-.55][i];
  const model=M3.render(i,angle,.5,{level:7,pitch:.245,scale:[1.10,1.16,1.05,1.04][i]});
  const {w,h,pixels}=crop(model);
  console.log(name,w,h); assert(Math.max(w,h)<=108);
  const icon=createCanvas(108,108);
  icon.getContext('2d').putImageData(pixels,Math.round((108-w)/2),Math.round((108-h)/2));
  fs.writeFileSync(path.join(out,name+'.png'),icon.toBuffer('image/png'));
}
function vec(x,y){return 'Vector2('+Number(x.toFixed(3))+', '+Number(y.toFixed(3))+')'}
function series(name, list, cols=4){
  let s='const '+name+' := [\n';
  for(let j=0;j<list.length;j+=cols)s+='\t'+list.slice(j,j+cols).join(', ')+',\n';
  return s+']\n';
}
let frames='extends RefCounted\n# Generated by tools/summon_bake/bake.cjs. All offsets are relative to the feet.\n';
frames+='const TEXTURE := preload("res://assest/summon/units.png")\n';
frames+='const SCALE := '+magnify+'\nconst ARC := '+arc+'\nconst WIND := '+wind+'\n';
for(const [name,values] of Object.entries({START:start, STRIDE:stride, DIRS:dirCounts}))frames+='const '+name+' := ['+values.join(', ')+']\n';
for(const [name,tile] of Object.entries({SHADOW:shadow,FLAME:flame}))frames+='const '+name+' := Rect2('+[tile.x,tile.y,tile.w,tile.h].join(', ')+')\n';
frames+='const LOOK := '+look+'\nconst VISOR := '+vec(visor[0]*magnify,visor[1]*magnify)+'\n';
frames+=series('GRIP',grip.map(p=>vec(p.x,-p.y)));
frames+=series('MUZZLE',muzzle.map(([x,y])=>vec(x*magnify,y*magnify)));
frames+=series('JETS',thrusters.map(([x,y])=>vec(x*magnify,y*magnify)));
frames+=series('REGION',table.map(({tile:r})=>'Rect2('+[r.x,r.y,r.w,r.h].join(', ')+')'));
frames+=series('OFFSET',table.map(f=>vec(f.dx*magnify,f.dy*magnify)));
fs.writeFileSync(path.join(out,'frames.gd'),frames);
require('./effects.cjs');
