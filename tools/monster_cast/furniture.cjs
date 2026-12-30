module.exports=[
 {name:'沙发',arm:'R',eye:[14,8],behind:true,
  draw({part,bar,line,stamp,form,rect},s){
   // Wing chair with rolled arms and a loose seat cushion.
   part(()=>{
    form(6,4,'S',[[5,15],[3,17],[2,18],[1,19],[0,20],[0,20],[0,20],[0,20],[0,20],[1,19],[1,19],[1,19],[1,19],[1,19],[1,19],[1,19],[1,19],[1,19],[1,19],[1,19]]);
    form(7,4,'R',[[4,14],[2,16],[1,17],[0,18],[0,18],[0,18],[0,18],[1,18],[1,18],[2,18],[3,17],[3,17],[3,17]]);
    stamp(8,4,'...PPPPPPP/.PPPW/PPW/P');
    stamp(11,7,'S..../S..../.S../.S../.S../.S../..S./..S.');
    rect(8,21,18,3,'S'); bar(9,24,21,'d');
   });
   for(const x of [22,4]){
    if(x==4)part(()=>{
     rect(8,17-s.bob,16,5,'S');rect(8,17-s.bob,16,3,'R');
     bar(10,22,17-s.bob,'P');bar(10,22,21-s.bob,'d')
    });
    part(()=>{
     rect(x+1,17,5,7,'S');rect(x+2,17,3,6,'R');
     stamp(x,14-s.bob,'.PPPRR./PPRRRRR/PRRSSSR/RRRSRRS/RRRRSSS/.RRRSS./..RSS..');
    })
   }
  }},
 {name:'台灯',eye:[14,8],arm:'j',behind:true,
  draw({part,bar,form,stamp,line,rect},s){
   part(()=>{
    const off=s.sway;
    line(24,12,24+off,17,'Y');
    stamp(23+off,17,'.y./yww/.o.');
    line(17,12,12+off,17,'j',3); line(12+off,17,15,21,'j',3);
    line(16,12,12+off,17,'g',2);line(12+off,17,15,21,'g',2);
    form(9,20,'j',[[4,9],[2,11],[1,12],[0,13],[1,12]]);
    bar(11,20,21,'a');bar(10,21,22,'g');bar(9,22,23,'g');bar(13,16,21,'w');
   });
   part(()=>{
    form(4,3,'o',[[12,16],[8,17],[6,18],[6,18],[5,19],[4,20],[4,20],[3,21],[2,22],[2,23],[1,23],[1,19],[0,14],[0,9],[1,5]]);
    form(4,4,'y',[[10,16],[7,17],[7,18],[6,18],[6,19],[5,20],[5,20],[4,21],[3,21],[3,17],[2,13],[2,8],[1,3]]);
    stamp(10,3,'......www/..wwwwwwwww/.wwwwwwww/wwwww/Y...Y/Y...Y');
    line(11,8,8,14,'Y');line(22,7,24,11,'Y');
    bar(8,12,15,'Y');bar(15,18,13,'Y');
   });
  }},
 {name:'闹钟',eye:[14,13],arm:'m',behind:true,
  draw({part,stamp,bar,disk,rect,line},s){
   part(()=>{
    rect(15,5,2,6,'n');rect(13,4,6,2,'s');bar(14,17,4,'i');
    disk(16,16,10,9,'j');disk(17,15,9,9,'m');
    stamp(8,9,'...lll/..lll/.ll/.l/l');disk(18,15,8,8,'j');disk(18,15,7,7,'w');
    stamp(17,8,'.Y/..');stamp(17,20,'.Y/.Y');bar(11,12,14,'Y');bar(24,25,14,'Y');
    line(9,5,12,8,'o',2);line(22,7,24,5,'o',2);
   });
   const j=s.attack?1-s.i%2:s.bob;
   part(()=>stamp(4,3+j,'....yy../..ywwyy./.ywwyyyy/yyy yyoo./yy yyo.../yyy....../yo......'.replaceAll(' ','y')));
   part(()=>stamp(20,4-j,'..yy..../.ywyyy../ywwwyyy./.yoyyyyy/...oyyyy/.....yyy/......oo'));
  }},
 {name:'抽屉柜',eye:[16,8],arm:'F',behind:true,
  draw({part,stamp,bar,rect,line,form},s){
   part(()=>{
    rect(6,6,19,18,'F');rect(10,6,15,18,'f'); rect(11,8,13,15,'F');
    bar(6,24,23,'F');rect(6,23,3,2,'F');rect(22,23,3,2,'F');
    rect(12,14,11,4,'f');rect(12,19,11,3,'f');
    stamp(16,14,'.F./FyF/.F.');stamp(16,19,'.F./FyF/.F.');
    rect(5,4,21,3,'F');rect(6,4,19,2,'f');bar(7,22,4,'Y');
    rect(11,7,13,5,'d');
   });
   part(()=>{
    rect(12,7,15,6,'F');rect(15,7,13,6,'f');rect(15,7,13,5,'Y');bar(17,26,7,'y');
    rect(12,8,3,3,'f');
   });
   part(()=>{const x=12+s.sway;
    line(13,12,x,15,'l',2);
    stamp(x-2,15,'..ll/.lll/hhl./ww..')
   });
  }}
];
