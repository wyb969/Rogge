const fs=require('fs');
const colors=Object.fromEntries([...fs.readFileSync(__dirname+'/palette.txt','utf8').matchAll(/([a-zA-Z])=([0-9a-f]{6}) /g)].map(m=>[m[1],'#'+m[2]]));
function painter(){
 let paper=new Map(),layer;
 function px(x,y,c){
  if(!colors[c]||!Number.isInteger(x)||!Number.isInteger(y))throw Error('bad point: '+[x,y,c]);
  layer.set((y+64)*256+x+64,c);
 }
 function stamp(x,y,s){s.split('/').forEach((row,i)=>[...row].forEach((c,j)=>{if(c!='.'&&c!=' ')px(x+j,y+i,c)}))}
 function bar(x1,x2,y,c){for(let x=x1;x<=x2;x++)px(x,y,c)}
 function form(x,y,c,rows){rows.forEach(([l,r],i)=>bar(x+l,x+r,y+i,c))}
 function rect(x,y,w,h,c){for(let i=0;i<h;i++)bar(x,x+w-1,y+i,c)}
 function disk(x,y,w,h,c){for(let i=-h;i<=h;i++){const r=Math.round(w*Math.sqrt(1-i*i/(h*h||1)));bar(x-r,x+r,y+i,c)}}
 function line(x,y,u,v,c,size=1){
  const n=Math.max(Math.abs(u-x),Math.abs(v-y),1);
  for(let i=0;i<=n;i++)rect(x+Math.round((u-x)*i/n),y+Math.round((v-y)*i/n),size,size,c);
 }
 function part(fn,edge=true){
  layer=new Map();fn();
  if(edge)for(const [i] of layer)for (const n of [-1,1,-256,256])paper.set(i+n,'k');
  for(const [i,c] of layer)paper.set(i,c);
 }
 function fill(points,dx=0,dy=0){part(()=>{for(let [x,y,c] of points)px(x+dx,y+dy,c)},false)}
 const pixels=()=>[...paper].map(([k,c])=>[(k%256)-64,Math.floor(k/256)-64,c]);
 return {part,stamp,px,line,bar,form,rect,disk,fill,pixels}
}
function state(f){
 const i=f%4,a=f>>2,idle=a==0,walk=a==1,attack=a==2,hurt=a==3,death=a==4,wind=attack&&i===0,impact=attack&&(i===1||i===2);
 return {i,f,idle,walk,attack,hurt,death,wind,impact,bob:walk?[0,1,0,1][i]:[0,0,1,1][i],sway:walk?[-1,0,1,0][i]:wind?1:impact?-1:idle?[0,1,0,-1][i]:0};
}
function eye(s){
 if(s.death)return 'k.k...k.k/.k.....k./k.k...k.k';
 if(s.hurt)return '........./kkk...kkk/.........';
 if(s.attack)return 'kk.....kk/.kk...kk./..k...k..';
 return '.kk...kk./.kk...kk./.kk...kk.';
}
function feet(q,s){
 const {part,line,stamp}=q;
 const {i,walk,wind,impact,hurt,death}=s;
 const step=walk?[6,0,-6,-1][i]:wind?4:impact?6:hurt?5:death?5:4;
 for(const near of [false,true]){
  let raised=walk&&((i===1&&!near)||(i===3&&near));
  let x=16+(near?1:-1)*step-(raised?3:0),y=raised?25:28;
  if(wind&&near){y=26;x=20}
  if(death){x=16+(near?1:-1)*[4,6,6,7][i];y=28}
  part(()=>{
   line(near?17:12,20,x-1,y-2,near?'d':'k',2);
   if(raised)stamp(x-2,y-3,'.dd./ddd./ddkd/.dd.');
   else stamp(x-2,y-2,near?'.dd.../dbbbb./dddddd':'.dk.../kddd../kkkkkk');
  })
 }
}
function arm(q,s,near,c,dx,dy){
 const {part,line,stamp}=q, {i,walk,wind,impact,hurt,death}=s;
 const swing=walk?[2,0,-2,0][i]:0;
 let x=near?25-Math.sign(swing):Math.max(4,5+swing),y=20+dy;
 if(near&&s.idle)y+=[0,-1,0,1][i];
 if(wind){x=near?24:6;y=22}
 if(impact){x=near?(i===1?27:26):4;y=near?18:21}
 if(hurt)y=near?21:17+i;
 if(death)y=[20,23,22,24][i];
 part(()=>{
  line((near?19:8)+dx,19+dy,x-1,y-1,c||'d',2);
  stamp(x-1,y-1,near?'.bb./bddk/dddd/.dd.':'.dd./dddk/kddd/.kk.')
 })
}
function frame(obj,f){
 const s=state(f);
 if(obj.raw)return obj.raw(s);
 const {i,walk,idle,attack,hurt,death,impact,wind}=s;
 const dx=attack?[-1,1,1,0][i]:hurt?[-1,-1,0,0][i]:0;
 const dy=death?[0,2,1,2][i]:hurt?[-1,0,1,0][i]:idle?[0,-1,-1,0][i]:walk?[0,-1,0,-1][i]:[1,0,0,1][i];
 const q=painter(),body=painter();
 feet(q,s);
 if(obj.hands!==false)arm(q,s,false,obj.arm,dx,dy);
 if(obj.behind)arm(q,s,true,obj.arm,dx,dy+1);
 obj.draw(body,s);
 q.fill(body.pixels(),dx,dy);
 if(obj.hands!==false&&obj.front!==false&&!obj.behind)arm(q,s,true,obj.arm,dx,dy);
 const [x,y]=obj.eye;
 q.part(()=>q.stamp(x+dx,y+dy,eye(s)),false);
 return q.pixels()
}
module.exports={colors,frame,eye,state,painter};
