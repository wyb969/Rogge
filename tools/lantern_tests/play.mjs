import {start,step,clearedTrial} from '../../lantern/trial.mjs';
import {ACT,END,compile,swept} from '../../lantern/score.mjs';
import assert from 'node:assert/strict';
const a=compile(),b=compile();
assert.deepEqual(a.shots,b.shots);
assert.equal(swept(-9,0,9,0),0);
for(let i=-1;i<3;i++){
  const auto=start(a,i,true),guided=start(a,i,false,true),manual=start(b,i),still=start(a,i);
  for(let t=auto.first;t<auto.last;t++){
    const keys=a.keys[t];
    step(a,auto);step(a,guided,...keys);step(b,manual,...keys);step(a,still);
    assert.deepEqual(auto.p,a.path[t+1]);assert.deepEqual(auto.p,manual.p);
    assert.deepEqual(manual.p,guided.p);
    assert.equal(auto.lights,3);assert.equal(guided.lights,3);assert.equal(manual.lights,3);
    assert.equal(manual.immune,0);assert.equal(guided.immune,0);
  }
  assert.equal(auto.status,'won');assert.equal(manual.status,'won');assert.equal(still.status,'lost');
  assert.equal(clearedTrial(manual), i === -1);
  for (const attempt of [auto, guided, still]) assert.equal(clearedTrial(attempt), false);
  assert.equal(auto.tick-auto.first,i<0?END:ACT);
  console.log('OK',i, 'play & watch',auto.tick-auto.first,'ticks,',manual.graze,'grazes. Still lost at',((still.tick-still.first)/60).toFixed(2));
}
let m=start(a);
for(let t=0;t<48;t++)step(a,m,1,-1,true);
assert(Math.abs(Math.hypot(m.p.vx,m.p.vy)-46)<.0001);
const state=JSON.stringify(m);
m.status='paused';step(a,m,1,0);m.status='live';assert.equal(JSON.stringify(m),state);
console.log('OK: fixed input, deterministic restart, slow speed and paused clock');
