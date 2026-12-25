import assert from 'node:assert/strict';
import {compile,CORE,H,W} from '../../lantern/score.mjs';
const scene=compile();
let waves = new Map();
for(let b of scene.shots){
  if(b.wave<0)continue;
  const id=b.group+'-'+b.wave;
  if(!waves.has(id))waves.set(id,[]);
  waves.get(id).push(b);
}
let data=[];
for(const [k,b] of waves){
  const t=b[0].wave,col=b[0].group==='cross',size=col?H:W;
  const list=b.filter(o=>o.hot<=t&&o.end>t).map(o=>{
    let i=(t-o.start)*2;
    const x=o.xy[i],y=o.xy[i+1];
    return [col?y:x,col?x:y,CORE+o.r];
  }).sort((a,b)=>a[0]-b[0]);
  const gaps=[];
  const [first,,fr]=list[0], [last,,lr]=list.at(-1);
  if(first-fr>7)gaps.push(first-fr-7);
  for(let i=1;i<list.length;i++){
    const [a,h,r]=list[i-1],[c,j,s]=list[i];
    if(a>size-7||c<7)continue;
    const d=Math.hypot(c-a,j-h)-s-r;
    if(d>0)gaps.push(+d.toFixed(1));
  }
  if(last+lr<size-7)gaps.push(size-7-last-lr);
  data.push({tick:t,wall:b[0].group,openings:gaps});
}
assert.equal(waves.size,53);
assert(data.every(g=>g.openings.length===1));
console.log(JSON.stringify(data.sort((a,b)=>a.tick-b.tick)));
