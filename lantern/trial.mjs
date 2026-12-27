import {ACT,END,hero,move,contacts} from './score.mjs';

// A manual attempt and the visible demonstration go through the same tick.
// Rehearsals start at a rest between movements, just like the continuous playthrough.
export function start(scene,chapter=-1,demo=false,guide=false){
  const first=Math.max(chapter,0)*ACT,last=chapter<0?END:first+ACT;
  const {x,y}=scene.path[first];
  return {chapter,first,last,tick:first,status:'live',p:hero(x,y),face:1,focus:false,demo,
    guide,assisted:guide,lights:3,graze:0,immune:0,strike:0,trails:[],seen:new Set(),lastGraze:-30};
}
// A rehearsal or demonstration cannot finish the campaign.
export function clearedTrial(g) {
  return g.chapter === -1 && g.status === 'won' && g.tick === END && !g.demo && !g.assisted;
}

export function step(scene,g,dx=0,dy=0,slow=false){
  if(g.status!=='live')return;
  const p=g.p,t=g.tick, x=p.x,y=p.y;
  if(g.demo){[dx,dy]=scene.keys[t];slow=false;}
  if(dx)g.face=Math.sign(dx);
  g.focus=slow;
  move(p,dx,dy,slow);
  let hit=null,graze=0;
  contacts(scene,t,x,y,p.x,p.y,(b,h)=>{
    if(h)hit=b;
    else if(!g.seen.has(b)&&g.immune<=t)graze++;
    g.seen.add(b);
  });
  g.tick++;
  if(hit&&g.immune<=t){
    g.lights--;g.immune=t+90;g.strike=t+16;
    if(!g.lights)g.status='lost';
    return 'hit';
  }
  if(g.tick===g.last){g.status='won';return 'win';}
  if(graze>0){
    g.graze+=graze;
    if(t-g.lastGraze>=7){g.lastGraze=t;return 'graze';}
  }
  if(g.tick%ACT===0)return 'act';
}
