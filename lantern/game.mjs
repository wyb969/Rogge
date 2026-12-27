import {compile,ACT,END,HZ,W,H,NAMES as chineseNames,clamp} from './score.mjs';
import {start,step,clearedTrial} from './trial.mjs';
import {surround} from './night.mjs';
import {painter} from './dance.mjs';
import {cue,music,sound} from './bells.mjs';
const $=id=>document.getElementById(id), arena=$('arena');
const host = parent.RoggeLantern;
const zh = host.config.lang === 'zh_CN';
const ui = (cn,en) => zh ? cn : en;
const NAMES = zh ? chineseNames : ['Moonbloom','Twin Tides','Lantern Sea'];
const glyphs = zh ? ['壹','贰','叁'] : ['I','II','III'];
const actName = i => (zh ? '第'+['一','二','三'][i]+'幕' : 'Act '+(i+1))+' · '+NAMES[i];
const scene=compile(),paint=painter(arena,scene);
let sky=surround($('sky')),g,enabled=true,guide=false,record=0,recordGrazes=-1;
let last=0,bank=0,toastUntil=0,drag=null,fadeIn=0,held=new Set(),lastBest=false;
const acts=[...$('acts').children],pad=n=>String(n).padStart(2,'0');

if(!zh){
  document.documentElement.lang='en';
  document.title='Lanterns · ROGGE';
  document.querySelector('h1').textContent='Lanterns';
  $('arena').setAttribute('aria-label','Move with WASD, arrows or drag. Hold Shift to slow down. Protect the white dot.');
  document.querySelector('.frame').setAttribute('aria-label','Lanterns arena');
  $('acts').setAttribute('aria-label','Practice an act');
  acts.forEach((b,i)=>{
    b.querySelector('b').textContent=glyphs[i];
    b.querySelector('span').textContent=NAMES[i];
  });
  for(const id of ['guide','hint'])$(id).childNodes[1].textContent='Guide';
  for(const [id,label] of [['audio','Mute'],['full','Fullscreen'],['mobilePause','Pause']]){
    $(id).title=label;$(id).setAttribute('aria-label',label);
  }
  $('graze').previousSibling.textContent='Graze ';
  $('best').previousSibling.textContent='Best ';
  $('manual').innerHTML='<div><kbd>WASD</kbd> Move  <kbd>Shift</kbd> Slow</div><div>Or drag to move</div>';
  $('notation').lastElementChild.textContent='Lit keys show movement';
}

function title(label,icon,el){
  const btn=$(el);btn.querySelector('span').textContent=label;btn.querySelector('use').setAttribute('href','#'+icon);
}
function clear(){held.clear();drag=null;bank=0;last=0;}
function setFlag(){
  for(let k of ['guide','hint']){
    $(k).setAttribute('aria-checked',String(guide));
    $(k).title=guide?ui('关闭引路灯','Hide route'):ui('显示未来一秒的无伤路线','Preview the next second of the safe route');
  }
}
function notify(msg,ms=1700){
  $('toast').textContent=msg;$('toast').classList.add('show');toastUntil=performance.now()+ms;
}
function controls(){
  const home=g.status==='home',modal=!$('shade').hidden;
  document.body.dataset.status=g.status;
  for(let id of ['identity','scores','touch'])$(id).inert=modal;
  $('mobilePause').hidden=home||modal;
  $('more').textContent=home?ui('分幕练习','Practice'):ui('返回标题','Title');
  $('guide').hidden=$('hint').hidden=g.demo&&!home;
  $('touch').classList.toggle('practice',!home);
  $('actLabel').textContent=home?ui('分幕练习','Practice'):g.chapter===-1?ui('试炼进度','Progress'):ui('分幕练习','Practice');
  if(home){
    title(ui('开始挑战','Start'),'play','start');title(ui('无伤演示','Watch'),'eye','watch');
    $('go').textContent=ui('开始挑战','Start');$('demo').textContent=ui('无伤演示','Watch');
    $('tagline').textContent=ui('护住白色光点，撑过六十秒','Keep the white dot safe for 60s');
  }else{
    title(ui('暂停','Pause'),'halt','start');title(ui('返回标题','Title'),'home','watch');
    $('go').textContent=ui('暂停','Pause');$('demo').textContent=ui('重新开始','Restart');
    $('tagline').textContent=g.demo?ui('无伤演示 · 白点是判定范围','Watch the white hitbox'):g.chapter>=0?ui('分幕练习 · ','Practice · ')+NAMES[g.chapter]:g.assisted?ui('引路练习 · 跟随青环','Follow the turquoise ring'):ui('保护白色光点，避开弹幕','Keep the white dot safe');
  }
  acts.forEach((b,n)=>{
    b.disabled=!home;
    b.setAttribute('aria-label',ui('练习','Practice ') + actName(n));
  });
  setFlag();
}
function stats(){
  const home=g.status==='home',t=home?0:g.tick, remain=home?END:Math.max(0,g.last-t);
  const ms=Math.ceil(remain*100/HZ),n=Math.min(2,Math.floor(t/ACT)),lives=home?3:g.lights;
  const text=(key,value)=>{let node=$(key);if(node.textContent!==value)node.textContent=value;};
  text('mode',home?ui('倒计时','Time'):g.demo?ui('无伤演示','Watch'):g.chapter>=0?ui('分幕练习','Practice'):g.assisted?ui('引路练习','Guided'):ui('剩余时间','Time left'));
  text('sec',pad(Math.floor(ms/100)));text('fraction','.'+pad(ms%100));
  [...$('fire').children].forEach((img,i)=>img.classList.toggle('out',i>=lives));
  if($('fire').dataset.count!==String(lives)){
    $('fire').setAttribute('aria-label',zh ? '剩余 '+lives+' 盏心灯' : lives+' lights left');$('fire').dataset.count=lives;
  }
  const watching=g.demo&&!home;
  $('notation').hidden=!watching;
  $('manual').hidden=watching;
  if(watching){
    const [x,y]=scene.keys[t]||[0,0];
    const keys=[y<0,x<0,y>0,x>0];
    [...$('notes').children].forEach((e,i)=>e.classList.toggle('on',keys[i]));
  }
  text('graze',String(home?0:g.graze).padStart(3,'0'));
  text('best',record===END?ui('通关','Clear'):record>0?(record/HZ).toFixed(1)+ui(' 秒',' s'):'—');
  acts.forEach((b,i)=>{
    b.classList.toggle('current',!home&&n===i);
    const visible=home||g.chapter===-1||g.chapter===i;
    const fill=clamp(((i+1)*ACT-t)/ACT,0,1);
    let label=home?ui('20 秒','20 s'):visible?(fill===0?ui('已过','Clear'):Math.ceil(fill*20)+ui(' 秒',' s')):'';
    if(b.lastElementChild.textContent!==label)b.lastElementChild.textContent=label;
    $('meter').children[i].style.setProperty('--filled',(visible?fill*100:0)+'%');
  });
}
function hide(){
  $('shade').hidden=true;$('toast').classList.remove('show');
  if(document.activeElement instanceof HTMLElement)document.activeElement.blur();
}
function modal(caption,headline,detail,items){
  clear();$('caption').textContent=caption;$('verdict').textContent=headline;$('detail').textContent=detail;
  $('choices').replaceChildren();$('shade').hidden=false;$('toast').classList.remove('show');
  for(let [label,handler] of items){
    const b=document.createElement('button');b.className='action'+(!$('choices').children.length?' primary':'');
    b.textContent=label;b.onclick=handler;$('choices').append(b);
  }
  controls();stats();
  $('choices').firstElementChild.focus({preventScroll:true});
}
function home(){
  clear();hide();fadeIn=0;
  g=start(scene,-1,true);g.status='home';g.tick=405;
  g.p={...scene.path[g.tick]};g.face=1;
  controls();stats();
}
function begin(chapter=-1,demo=false){
  clear();hide();fadeIn=0;sound(enabled);cue('start');g=start(scene,chapter,demo,!demo&&guide);lastBest=false;
  controls();stats();
  notify(demo?ui('无伤演示 · 青线预示下一步','Follow the blue path'):chapter>=0?actName(chapter):guide?ui('跟随青环 · 虚线预告下一步','Follow the ring and path'):ui('保护白点 · 按住拖动或用方向键','Drag or use arrow keys'),1400);
}
function restart(){begin(g.chapter,g.demo)}
function resume(){
  clear();hide();g.status='live';controls();stats();
  fadeIn=performance.now()+800;
}
function pause(reason=''){
  if(g.status!=='live')return;
  g.status='paused';fadeIn=0;
  modal(typeof reason==='string'&&reason ? reason : (g.demo?ui('无伤演示','Watch'):NAMES[Math.floor(g.tick/ACT)]),ui('已暂停','Paused'),g.demo?ui('虚线预告下一秒的走位。','The trail previews the next second.'):ui('按 Shift 慢走，拖动可微调。','Hold Shift to slow down or drag to adjust.'),[
    [ui('继续','Resume'),resume],[ui('重新开始','Restart'),restart],[ui('返回标题','Title'),home]]);
}
function choose(){
  if(g.status!=='home'){home();return}
  modal(ui('分幕练习','Practice'),ui('选择一幕','Select act'),ui('每幕 20 秒，可单独重试。','Each act lasts 20 seconds.'),[
    ...NAMES.map((s,i)=>[glyphs[i]+'  '+s,()=>begin(i)]),[ui('返回标题','Title'),home]]);
}
function finish(){
  const act=Math.min(2,Math.floor((g.tick-1)/ACT)),won=g.status==='won';
  const sec=((g.tick-g.first)/HZ).toFixed(2);
  if(g.chapter===-1&&!g.demo&&!g.assisted&&(g.tick>record||g.tick===END&&g.graze>recordGrazes)){
    record=g.tick;recordGrazes=g.graze;lastBest=true;
    try{localStorage.setItem('lantern-best',JSON.stringify([record,recordGrazes]));}catch{}
  }
  if(!won)cue('lost');
  const cap=g.demo?ui('路线演示','Demo'):lastBest?ui('新的最佳记录','New record'):actName(act);
  const verdict=!won?ui('心灯已熄','Lights out'):g.lights===3?ui('无伤渡过','Untouched'):g.chapter===-1?ui('千灯渡尽','All clear'):ui('此幕已过','Act clear');
  const detail=zh ? sec+' 秒  ·  擦弹 '+g.graze+' 次  ·  受击 '+(3-g.lights)+' 次' : sec+' s  ·  Grazes '+g.graze+'  ·  Hits '+(3-g.lights);
  const list=g.demo?[[g.chapter<0?ui('亲自挑战','Play now'):ui('练习这一幕','Practice act'),()=>begin(g.chapter)],[ui('再看一次','Replay'),restart]]:[];
  if(host.config.afterDemon && clearedTrial(g)){
    host.clearTrial(window);
    list.push([ui('返回结算','Back to results'),()=>host.leave(window)]);
  }
  if(!g.demo){
    if(won&&g.chapter>=0&&act<2)list.push([ui('练习下一幕','Next act'),()=>begin(act+1)]);
    list.push([won?ui('再来一次','Play again'):ui('重新挑战','Retry'),restart]);
    if(!won&&g.chapter<0)list.push([ui('练习这一幕','Practice act'),()=>begin(act)]);
    if(!won)list.push([ui('看本幕走法','Watch act'),()=>begin(act,true)]);
    if(won&&g.chapter>=0)list.push([ui('完整挑战','Full run'),()=>begin()]);
  }
  list.push([ui('返回标题','Title'),home]);modal(cap,verdict,detail,list);
}
function guideFlip(){
  if(g.status!=='home'&&(g.demo||g.status!=='live'))return;
  guide=!guide;g.guide=guide;g.assisted||=guide;controls();
  notify(guide?ui('青灯指路 · 练习不计入最佳','Guided runs are unranked'):ui('引路灯已关闭','Guide off'));
}
function audioSwitch(){
  enabled=!enabled;sound(enabled);if(enabled)cue('start');
  $('audio').querySelector('use').setAttribute('href',enabled?'#volume':'#muted');
  const text=enabled?ui('关闭声音','Mute'):ui('开启声音','Unmute');
  $('audio').setAttribute('aria-label',text);$('audio').title=text;
}
function first(){if(g.status==='home')begin();else pause()}
function second(){if(g.status==='home')begin(-1,true);else home()}
$('guide').onclick=$('hint').onclick=guideFlip;
$('start').onclick=$('go').onclick=first;
$('watch').onclick=second;
$('demo').onclick=()=>g.status==='home'?second():restart();
$('more').onclick=choose;$('mobilePause').onclick=pause;
$('audio').onclick=audioSwitch;
acts.forEach((b,i)=>b.onclick=()=>{if(g.status==='home')begin(i);});
if(!document.fullscreenEnabled)$('full').hidden=true;
$('full').onclick=async()=>{
  try{if(document.fullscreenElement)await document.exitFullscreen();else await document.documentElement.requestFullscreen();}
  catch{notify(ui('当前浏览器未开放全屏','Fullscreen unavailable'));}
};
document.addEventListener('fullscreenchange',()=>{
  const on=!!document.fullscreenElement;
  $('full').querySelector('use').setAttribute('href',on?'#shrink':'#expand');
  $('full').title=on?ui('退出全屏','Exit fullscreen'):ui('全屏','Fullscreen');$('full').setAttribute('aria-label',$('full').title);
});
const movement=['ArrowUp','ArrowDown','ArrowLeft','ArrowRight','KeyW','KeyA','KeyD','KeyS','ShiftLeft','ShiftRight'];
window.addEventListener('keydown',e=>{
  if(e.altKey||e.ctrlKey||e.metaKey)return;
  const k=e.code;
  if(k==='Escape'||k==='KeyP'){
    e.preventDefault();if(e.repeat)return;
    if(g.status==='paused')resume();else if(g.status==='live')pause();else if(!$('shade').hidden)home();else if(k==='Escape')host.leave(window);
    return;
  }
  if(!$('shade').hidden)return;
  if(k==='Enter'||k==='Space'){
    if(e.target instanceof HTMLButtonElement)return;
    e.preventDefault();if(!e.repeat)first();return;
  }
  if(k==='KeyL'&&!e.repeat)guideFlip();
  if(k==='KeyM'&&!e.repeat)audioSwitch();
  if(k==='KeyR'&&!e.repeat&&g.status==='live')restart();
  if(movement.includes(k)){
    e.preventDefault();
    if(g.status==='home'&&!e.repeat&&!k.startsWith('Shift'))begin();
    if(g.status==='live')held.add(k);
  }
});
window.addEventListener('keyup',e=>held.delete(e.code));
const loc=e=>{
  const r=arena.getBoundingClientRect();
  return [(e.clientX-r.left)*W/r.width,(e.clientY-r.top)*H/r.height];
};
arena.addEventListener('pointerdown',e=>{
  if(drag||e.button!==0)return;
  e.preventDefault();
  if(g.status==='home')begin();
  if(g.status!=='live'||g.demo)return;
  arena.setPointerCapture(e.pointerId);
  const [x,y]=loc(e);drag={id:e.pointerId,x,y,targetX:g.p.x,targetY:g.p.y};
});
arena.addEventListener('pointermove',e=>{
  if(!drag||e.pointerId!==drag.id)return;
  const [x,y]=loc(e);
  drag.targetX=clamp(drag.targetX+(x-drag.x)*1.12,7,W-7);
  drag.targetY=clamp(drag.targetY+(y-drag.y)*1.12,7,H-7);
  drag.x=x;drag.y=y;
});
for(let type of ['pointerup','pointercancel','lostpointercapture']){
  arena.addEventListener(type,e=>{if(drag&&e.pointerId===drag.id)drag=null;});
}
arena.oncontextmenu=e=>e.preventDefault();
function loseFocus(){
  if(g.status==='live')pause(ui('切换页面','Tab hidden'));
  clear();
}
// Release stuck keys on browser chrome focus. Pause when the document is hidden.
window.addEventListener('blur',()=>{held.clear();drag=null;});
document.addEventListener('visibilitychange',()=>{if(document.hidden)loseFocus()});
let resizeJob;
window.addEventListener('resize',()=>{
  drag=null;clearTimeout(resizeJob);resizeJob=setTimeout(()=>{sky=surround($('sky'))},140);
});
function inputs(){
  let dx=Number(held.has('KeyD')||held.has('ArrowRight'))-Number(held.has('KeyA')||held.has('ArrowLeft')),
      dy=Number(held.has('KeyS')||held.has('ArrowDown'))-Number(held.has('KeyW')||held.has('ArrowUp')),
      slow=held.has('ShiftLeft')||held.has('ShiftRight');
  if(drag&&dx===0&&dy===0){
    dx=drag.targetX-g.p.x;dy=drag.targetY-g.p.y;
    const d=Math.hypot(dx,dy), v=Math.hypot(g.p.vx,g.p.vy);
    slow=d<14;
    if(d<Math.max(.88,v*v/1200))dx=dy=0;
  }
  return [dx,dy,slow];
}
function burst(big){
  let n=big?21:5,tint=big?'#ffae67':'#8ffff2',x=g.p.x,y=g.p.y;
  g.trails.push({t:g.tick,x,y,ring:true,r:big?41:16,tint,life:big?28:14});
  for(let j=0;j<n;j++){
    const a=j*2.4+g.tick,r=(big?37:17)*(1+.36*Math.sin(a*7));
    g.trails.push({t:g.tick,x,y,dx:r*Math.cos(a),dy:r*Math.sin(a),r:big?2.7:1.5,tint,life:big?24:13});
  }
}
function update(){
  if(g.status==='home'){
    // The home scene only showcases the first spell. A new run always starts at zero.
    g.tick++;if(g.tick>=1102)g.tick=103;
    const t=g.tick;
    g.p=scene.path[t];if(g.p.vx)g.face=Math.sign(g.p.vx);return;
  }
  if(g.status!=='live')return;
  music(g.tick);
  const event=step(scene,g,...inputs());
  if(event){
    if(event==='graze'||event==='hit')burst(event==='hit');
    if(event==='act')notify(NAMES[g.tick/ACT],900);
    cue(event);
  }
  if(g.trails.length)g.trails=g.trails.filter(v=>g.tick-v.t<v.life);
  if(g.status!=='live')finish();
  else if(g.tick%3===0||event)stats();
}
function loop(now){
  let elapsed=last?(now-last)/1000:0;last=now;sky(now/1000);
  if(elapsed>2&&g.status==='live')pause(ui('画面中断','Interrupted'));
  if(now>=toastUntil)$('toast').classList.remove('show');
  if(now<fadeIn&&g.status==='live'){
    if(!$('toast').classList.contains('show'))notify(ui('准备继续','Get ready'),Math.max(0,fadeIn-now));elapsed=0;
  }
  if(g.status==='live'||g.status==='home'){
    bank+=Math.min(elapsed,.12)*HZ*(g.status==='home'?.65:1);
    while(bank>=1){bank-=1;update();}
  }
  paint(g,now/1000,0);
  requestAnimationFrame(loop);
}
try{
  const best=JSON.parse(localStorage.getItem('lantern-best'));
  if(Array.isArray(best)&&Number.isInteger(best[0])&&best[0]>=0&&best[0]<=END){record=best[0];recordGrazes=Number(best[1])||0;}
}catch{}
$('leave').textContent = host.config.afterDemon ? ui('← 返回结算','← Results') : ui('← 返回 ROGGE','← ROGGE');
$('leave').onclick = () => host.leave(window);
home();
requestAnimationFrame(loop);
host.ready(window);
