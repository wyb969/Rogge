import assert from 'node:assert/strict';
import {compile, ACT, HZ, CORE, W, H, CLEAR, hero, move, contacts} from '../../lantern/score.mjs';
const scene=compile(), report=[];
const dist=(x,y,u,v)=>Math.hypot(x-u,y-v);
for (let n=0;n<3;n++) {
  const from=n*ACT, last=from+ACT, path=scene.path;
  const field=scene.shots.filter(b=>b.act===n);
  const p=hero(path[from].x,path[from].y);
  let min=1e4,maxCount=0,near=0;
  const coverage=new Uint8Array((W/2)*(H/2));
  for(let t=from;t<last;t++){
    const x=p.x,y=p.y;
    move(p,...scene.keys[t]);
    assert.deepEqual(p,path[t+1]);
    assert(dist(p.x,p.y,x,y)<=100/HZ+1e-6);
    contacts(scene,t,x,y,p.x,p.y,(b,hit)=>{assert(!hit);});
    maxCount=Math.max(maxCount,scene.frames[t].length);
  }
  // Independent closest approach, using every generated segment even off-screen.
  for(const b of field){
    assert(b.end<=last);
    for(let t=b.hot;t<b.end;t++){
      const i=(t-b.start)*2,x=b.xy[i],y=b.xy[i+1],p=path[t],q=path[t+1];
      const xi=b.xy[i+2],yi=b.xy[i+3],sx=p.x-x,sy=p.y-y,dx=q.x-xi-sx,dy=q.y-yi-sy;
      const f=Math.max(0,Math.min(1,-(dx*sx+dy*sy)/(dx*dx+dy*dy||1)));
      const free=Math.hypot(sx+f*dx,sy+f*dy)-b.r-CORE;
      min=Math.min(min,free); if(free<CLEAR[n]+1)near++;
      // Conservative test of stationary safety at 2px spacing. A marked sample
      // covers the entire 2 x 2 cell via the triangle inequality.
      const r=b.r+CORE-Math.SQRT2;
      for(let j=Math.max(3,Math.floor((y-r)/2));j<=Math.min(H/2-4,(y+r)/2);j++){
        for(let k=Math.max(3,Math.floor((x-r)/2));k<=Math.min(W/2-4,(x+r)/2);k++){
          if((2*k+1-x)**2+(2*j+1-y)**2<=r*r)coverage[j*W/2+k]=1;
        }
      }
    }
  }
  let stationary=0;
  for(let y=3;y<H/2-3;y++)for(let x=3;x<W/2-3;x++) if(!coverage[y*W/2+x])stationary++;
  assert.equal(stationary,0);
  assert(min>=CLEAR[n]-1e-5);
  const tolerated=[];
  for(let delay=-17;delay<=17;delay++){
    const m=hero(path[from].x,path[from].y);
    let failed=false;
    for(let t=from;t<last;t++){
      const x=m.x,y=m.y,k=t-delay;
      move(m,...(k>=from&&k<last?scene.keys[k]:[0,0]));
      contacts(scene,t,x,y,m.x,m.y,(_,hit)=>{if(hit)failed=true});
      if(failed)break;
    }
    if(!failed)tolerated.push(delay);
  }
  let stillHits=0,lock=0;
  for(let t=from;t<last;t++){
    const {x,y}=path[from];
    contacts(scene,t,x,y,x,y,(_,hit)=>{if(hit&&t>=lock){stillHits++;lock=t+90}});
  }
  assert(stillHits>=3);
  report.push({act:n+1,shotCount:field.length,peak:maxCount,minimum_clearance:+min.toFixed(3),near_limit_frames:near,stationary_uncovered_cells:stationary,spawn_hits:stillHits,clean_input_offsets_in_frames:tolerated});
}
console.log(JSON.stringify(report,null,2));
