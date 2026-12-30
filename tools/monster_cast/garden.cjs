// Native vegetable silhouettes, with a reserved facial layer.
const {colors:color,painter,eye}=require('./engine.cjs');
let cells,layer;
function px(x,y,c){if(!color[c])throw Error('bad '+c);layer.set((y+40)*128+x+40,c)}
function stamp(x,y,s){s.split('/').forEach((row,i)=>[...row].forEach((c,j)=>{if(c!='.'&&c!=' ')px(x+j,y+i,c)}))}
function bar(x1,x2,y,c){for(let x=x1;x<=x2;x++)px(x,y,c)}
function form(x,y,c,rows){rows.forEach(([l,r],i)=>bar(x+l,x+r,y+i,c))}
function line(x,y,u,v,c,size=1){
 const n=Math.max(Math.abs(u-x),Math.abs(v-y),1);
 for(let i=0;i<=n;i++)for(let a=0;a<size;a++)for(let b=0;b<size;b++)
  px(x+Math.round((u-x)*i/n)+a,y+Math.round((v-y)*i/n)+b,c);
}
function part(fn,edge=true){
 layer=new Map;fn();
 if(edge)for(const [i] of layer)for (const n of [-1,1,-128,128]) cells.set(i+n,'k');
 for (const [i,c] of layer)cells.set(i,c);
}
function boot(x,y,cx,cy,near,raised,back){
 part(()=>{
 const dark=near?'d':'k',shine=near?'b':'d';
 line(cx,cy,x-1,y-2,dark,2);
 if(raised&&back)stamp(x-2,y-3,'.dd./ddd./ddkd/.dd.');
 else stamp(x-2,y-2,near?'.dd.../dddbb./dddddd':'.dk.../kddd../kkkkkk');
 if(!raised&&near)bar(x-1,x,y-1,shine);
 })
}
function hand(x,y,ex,ey,type,near,punch){
 const c=['o','R','a','v'][type],shade=['r','S','g','u'][type];
 part(()=>{
 line(x,y,ex-1,ey-1,near?c:shade,2);
 if(type===2) stamp(ex-2,ey-2,punch?'.aaaa./aaaaaa/aakaaa/gakkkg/.gggg.':'.aaa./aaaaa/akaaa/gakkg/.ggg.');
 else if(type===1&&near)stamp(ex-2,ey-2,'.PPP./PRRRR/RkRRR/SSkkS/.SSS.');
 else stamp(ex-1,ey-1,near?'.bb./bddk/dddd/.dd.':'.dd./dddk/kddd/.kk.');
 });
}
function carrot(x,y,s,fold){
 const spring=s.leaf,tail=s.sway;
 part(()=>{
 stamp(x+Math.max(0,tail),y+spring,'.........aaaa.../...........aaa../.....aaaaaaagaa./...aaaaaajggggaa/..aagggggjjgggga/.agggjjjjjjjggga/.jjjjj...jjjjggg/.........jjjjjg./.......jjj...jj.');
 line(x+14+tail,y+6+spring,x+16,y+9,'g',2);
 stamp(x+15,y+5,'.gg/agg/gg./j..');
 });
 part(()=>{
 form(x,y+8,'o',[[13,17],[10,19],[9,20],[8,21],[7,21],[7,22],[7,22],[7,21],[7,20],[7,19],[7,17],[7,15],[7,14],[6,12],[6,10],[6,9],[6,7]]);
 stamp(x+9,y+8,'....yyyyy/...yyy...../..yy......./rrr........');
 stamp(x+7,y+15,'rrr/..rr/.....rrr/.......rr/rrr....../..rr...../.......r./...rrr.../..rr..../.rr.....');

 if(!fold){
 stamp(x+17,y+11,'.........y/........yo/......yoo./.....yooo./....oooo./..ooooo./ooooorr./ooorr.../orr.....');
 }else stamp(x+17,y+13,'......y/.....oo/...ooo./.ooooo./ooorr./orr...');
 });
}
function radish(x,y,s){
 part(()=>{
 const a=x+s.sway,b=y+s.leaf;
 stamp(a+2,b+1,'.aaaaa/aaaaaaa/aggggaaa/.jjggggaa/...jjjjggg/.......jggg');
 stamp(a+10,b,'..aaa./.aaaaa/.ggaaaa/..gjaaag/...gjggg/....ggg./....jg..');
 line(a+12,b+5,x+13,y+9,'g',2);
 });
 part(()=>{
 form(x,y+8,'R',[[10,15],[7,18],[6,20],[5,21],[4,21],[4,22],[3,22],[3,22],[3,22],[3,22],[4,21],[4,21],[5,20],[6,19],[7,18],[9,16],[12,14]]);
 stamp(x+5,y+9,'....PPP/..PPPP./.PWWP../.PPP.../PP.....');
 stamp(x+3,y+14,'S/S/SS/SSS/..SS......SSSSSSSS/..SSSS...SSSSSSSS');
 stamp(x+4,y+17,'....WWWW........WW/..WWWWWWWWW..WWWWW/.BWWWWWWWWWWWWWWW/..BBWWWWWWWWWWWW/...BBWWWWWWWWWW./.....BBBBBWWW../........BBB....');

 });
}
function broccoli(x,y,s){
 part(()=>{
 form(x,y+10,'a',[[4,21],[5,20],[6,19],[7,19],[7,19],[7,20],[7,20],[7,20],[7,20],[7,20],[7,20],[7,19],[7,18],[7,17],[8,11],[8,10]]);
 stamp(x+7,y+12,'ggggg.agg/ggg...gg/gg....g/gg/gg/g/g/gg/ggg...g...gggg/ggggggg..gggg/..aggggggggg/..aagggggggg');

 });
 function crown(a,b,large){
 part(()=>stamp(a,b,large?'....llllmmm.../..llllmmmmmm../.lllmmmmmmmmm./.lmmmmmmmmmmm/mmmmmmmmmmmmmm/mmmmmmmmmmmmmm/mmjjjmmmmmmmmm/jjjjjjjjmmmjjj/jjjjjjjjjjjjjj/.jjjttjjjjjjj./..ttt..ttttt..': '...llmmm../..llmmmmm./.llmmmmmmm/lmmmmmmmmm/mmmmmmmjmm/mjjmmjjjjj/jjjjjjjjjj/.ttjjjjjt./..tttttt..'));
 }
 crown(Math.max(2,x),y+5+s.leaf,false);crown(x+17,y+4+s.leaf,false);crown(x+6+s.sway,y,true);
}
function eggplant(x,y,s){
 part(()=>{
 form(x,y+7,'v',[[13,19],[11,21],[10,22],[10,22],[10,22],[10,22],[10,22],[10,22],[9,22],[8,21],[6,21],[4,20],[3,20],[2,19],[2,18],[2,17],[3,16],[5,14]]);
 stamp(x+2,y+10,'........uu/........uu/........uu/........uu/.......uu/......uu/.....u/...upp/..upp/..pp.............u/............ ..uuu/u............uuu/uu.........uuuu/.uuuuuuuuuuuuu/...uuuuuuuuuu');
 stamp(x+4,y+17,'..ppp/.ppp/pp');

 });
 part(()=>{
 const a=x+s.sway,b=y+s.leaf;
 stamp(a+4,b,'..ggaaa/..a...aaaa/gg......gga/j.........gg');
 line(a+14,b+3,x+15,y+6,'g',2);
 stamp(x+6,y+5,'........aaaa/......aaaaaaaa/.....aaaaaagaaaa/...aaaaaggggggaaaaaa/..aaaag....jggggggg/.aagg........jjjj/agg');
 });
}
const bodies=[carrot,radish,broccoli,eggplant];
function pose(type,f){
 cells=new Map;
 const i=f%4,action=f>>2,walk=action===1,idle=action===0,attack=action===2,hurt=action===3,death=action===4;
 const impact=attack&&(i===1||i===2), wind=attack&&i===0;
 let x=2,y=3;
 const bob=idle?[0,-1,-1,0]:walk?[0,-1,0,-1]:attack?[1,0,0,1]:hurt?[-1,0,1,0]:[0,2,1,2];
 y+=bob[i]; if(attack)x+=[-1,1,1,0][i];
 const s={leaf:(idle?[0,0,1,1]:walk?[0,1,0,1]:attack?[1,0,-1,1]:[0,1,0,0])[i],sway:walk?[0,-1,0,0][i]:wind?1:impact?-1:0,blink:(hurt&&i<2)||death,squint:wind||impact};
 // Each side has a support and a recovery, with a shared contact line at row 28.
 const step=[6,0,-6,-1][i], stride=walk?step:wind?4:impact?6:4;
 const hp=type===0?15:16;
 function foot(near){
 let x0=hp+(near?-2:2),lift=walk&&((i===1&&!near)||(i===3&&near));
 const dx=(near?1:-1)*(death?[4,6,6,7][i]:stride);
 let tx=hp+dx+(lift?-3:0),ty=lift?25:28;
 if(impact&&type===0&&!near){ty=26;tx=7}
 if(wind&&type===1&&near){ty=26;tx=19}
 boot(tx,ty,x0,y+18,near,lift,dx<1)
 }
 foot(false);foot(true);
 let swing=walk?[2,0,-2,0][i]:0;
 let frontX=[23,25,25,25][type]-Math.sign(swing), frontY=[20,20,21,20][type]+(idle&&i===2?-1:0);
 let backX=Math.max(4,[6,5,5,5][type]+swing),backY=[21,22,21,21][type];
 if(wind){frontX-=1;frontY-=2;backY+=2}
 if(type===3&&(walk||idle))frontY++;
 if(type===3&&wind){frontX=22;frontY=11;backX=5;backY=19}
 if(impact){frontX=type===0?24:(i===1?26:25);frontY=[21,16,18,16][type];backX=Math.max(4,backX-1);backY-=2}
 if(hurt){frontY-=i<2?4:1;backY-=i<2?4:1}
 if(type===3&&impact){frontY=i===1?13:17}
 if(death){frontY=[21,24,23,24][i];backY=[22,25,24,25][i]}
 function torso(){
 const temp=cells;cells=new Map;
 bodies[type](x,y,s,wind);
 // Omit selected whole rows of the belly. The feet need room for the passing pose.
 const remove=[[9,18,20],[10,19,21],[11,20,23],[8,18,22]][type];
 for(const [key,c] of cells){
 const sy=Math.floor(key/128)-40-y;
 if(!remove.includes(sy))temp.set(key-128*remove.filter(n=>n<sy).length,c);
 }
 cells=temp;
 }
 if(type===0){
 hand(x+16,y+14,frontX,frontY,type,false,impact)
 torso();
 hand(x+8,y+15,backX,backY-2,type,true,false)
 }else{
 hand(x+7,y+14,backX,backY-2,type,false,false);
 const behind=attack||hurt||type===2;
 if(!behind)torso();
 hand(x+19,y+17,frontX,frontY,type,true,impact);
 if(behind)torso();
 }
 if(type===3&&wind)part(()=>{stamp(20,6,'.yy.../yyww../..yyw./....yy/.....y')});
 const packed=new Map;
 // A two-pixel transparent gutter survives the elite outline. Preserve ink on the outer rim.
 for(const [key,c] of cells){
  const a=key%128-40,b=Math.floor(key/128)-40;
  const u=Math.max(2,Math.min(29,a)),v=Math.max(2,Math.min(29,b));
  const p=v*32+u;
  if(a!==u||b!==v)packed.set(p,'k');else if(packed.get(p)!=='k')packed.set(p,c);
 }
 return [...packed].map(([key,c])=>[key%32,key>>5,c])
}

module.exports = ['胡萝卜','樱桃萝卜','西兰花','茄子'].map((name,r)=>({
 name, raw(s){
  const {i,attack,idle,walk,hurt}=s;
  const dy=(idle?[0,-1,-1,0]:walk?[0,-1,0,-1]:attack?[1,0,0,1]:hurt?[-1,0,1,0]:[0,2,1,2])[i];
  const dx=attack?[-1,1,1,0][i]:0;
  const q=painter(); q.fill(pose(r,s.f));
  q.part(()=>q.stamp(2+[11,11,10,12][r]+dx,3+[11,11,15,12][r]+dy,eye(s)),false);
  return q.pixels();
 }
}));
