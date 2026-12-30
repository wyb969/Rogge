// Native 32px props. Each material is continuous across all twenty poses.
module.exports = [
  {name:'铅笔',eye:[13,13],arm:'o',draw({part,stamp,bar,form,rect},s){
    part(()=>{
      // Sharpened cedar, with a triangular graphite core.
      form(8,3,'w',[[7,8],[6,9],[5,10],[4,11],[3,12],[2,13],[1,14],[0,15]]);
      stamp(13,3,'..nn./.nkkk/nkkkkk');
      stamp(8,6,'....y/...yy/..yy/.yy/yy');
      rect(8,11,16,8,'y');
      rect(8,11,4,8,'o');
      rect(8,11,1,8,'r');
      rect(23,11,1,8,'o');
      stamp(8,9,'.oo...yyyy...o../roooyyyyyyyyyooo');
      stamp(12,11,'www/w');
      bar(8,23,18,'r');
      rect(8,19,16,3,'i');
      rect(8,19,4,3,'s');
      bar(8,23,21,'n');
      rect(9,22,14,2,'P');
      bar(9,12,22,'R');
      bar(9,12,23,'R');
      bar(10,21,24,'R');
    });
  }},
  {name:'橡皮',eye:[14,12],arm:'C',draw({part,stamp,bar,form,rect},s){
    part(()=>{
      // Slanted pink rubber under a paper sleeve.
      form(5,6,'P',[[6,20],[5,21],[5,21],[4,20],[4,20],[3,19],[3,19],[2,18],[2,18],[1,18]]);
      stamp(9,6,'..WWWWWWWWWWWWW/.WWWWWWWWWWWWWWW/.RPPWWWWWWWWWWWW/.RRRR');
      for(let j=0;j<7;j++){
        const x=9-(j>>1);
        bar(x,x+3,9+j,'R');
      }
      form(3,16,'C',[[3,20],[3,19],[2,19],[2,18],[1,18],[1,17],[1,17],[2,16]]);
      for(let j=0;j<7;j++){
        const x=6-(j>>1);
        bar(x,x+3,16+j,'n');
      }
      bar(5,19,23,'n');
      stamp(9,17,'.....iiiiiiiii/....iiiiiiiiii');
      stamp(12,20,'.cc/cc');
      if(s.impact)stamp(3,13,'P/PP');
    });
  }},
  {name:'剪刀',eye:[12,12],arm:'R',draw({part,stamp,bar,form,rect},s){
    const gap=s.impact?1:s.wind?11:(s.bob?5:8);
    part(()=>{
      // Two independent, tapered steel blades. A snap closes the V.
      for(let j=0;j<9;j++){
        const separation=Math.round(gap*(8-j)/8);
        const width=1+Math.min(4,Math.ceil(j*.72));
        const l=15-separation, r=16+separation;
        bar(l-width+1,l,3+j,'s');
        bar(r,r+width-1,3+j,'i');
        if(j>0)bar(l-Math.min(j,2)+1,l,3+j,'h');
        if(j>1)bar(r,r,3+j,'s');
      }
      form(8,10,'i',[[3,12],[2,13],[1,14],[1,14],[0,15],[0,15],[1,14],[3,12]]);
      stamp(8,11,'..s/.ss/.ss/sss/sss/.ss');
      bar(11,20,17,'s');
    });
    part(()=>{
      const d=s.wind?1:0;
      for(const x of [6-d,16+d]){
        stamp(x,17,'..RRRRR../.RPPPRRR./RPR...RRR/RR.....RR/RR.....RR/SRR...RRS/.SRRRRRS./..SSSSS..');
      }
      stamp(14,17,'.ss./snis/.ns.');
    });
  }},
  {name:'订书机',eye:[14,11],arm:'R',draw({part,stamp,bar,form,rect},s){
    const press=s.impact?2:s.bob;
    part(()=>{
      // Pivot, anvil and base stay planted independently of the upper jaw.
      rect(5,12,6,9,'n');
      rect(6,20,20,3,'R');
      bar(7,24,23,'S');
      bar(11,24,20,'s');bar(19,23,20,'i');
      rect(6,17,5,5,'S');
      stamp(6,17,'.ss./sisn/sssn/.nn.');
    });
    part(()=>{
      const y=15+press;
      form(5,6+press,'R',[[4,17],[2,20],[1,21],[0,21]]);
      rect(5,10,22,5+press,'R');
      bar(6,26,y,'S');
      stamp(5,6+press,'....PPPPPPPPPPPPPP/..PPPPPPPPPPPPPPPPP/.PPWWWW/PP');
      rect(5,11+press,4,4,'S');
      bar(9,25,y+1,'s');
      bar(15,24,y+1,'i');
      bar(23,25,y+2,'s');
    });
  }},
  {name:'电视',eye:[12,13],arm:'v',draw({part,stamp,line,bar,form,rect},s){
    part(()=>{
      const a=9+s.sway,b=22+s.sway;
      line(a,4+s.bob,15,9,'s');
      line(b,4,17,9,'s');
      stamp(a-1,3+s.bob,'ph/vp');
      stamp(b-1,3,'ph/vp');
      bar(13,19,7,'u');
    });
    part(()=>{
      form(4,8,'v',[[2,20],[1,21],[0,22]]);
      rect(4,11,23,11,'v');
      bar(5,25,22,'u');bar(6,24,23,'u');
      rect(4,11,4,11,'u');
      stamp(4,8,'..ppppppppppppppppppp/.pppp/pp');
      stamp(5,13,'kk/../kk/../kk');
      stamp(23,11,'.w./yyy/.y./.../.h./ppp/.p.');
      bar(23,25,19,'u');
    });
    part(()=>{
      rect(9,11,13,8,'c');
      bar(10,20,10,'c');bar(10,20,19,'C');
      stamp(9,10,'.CCCCCCCCCCC/CCCww/Chh/Ch');
      if(s.impact)bar(10,21,17,'w');
    });
  }},
  {name:'洗衣机',behind:true,eye:[13,14],arm:'C',draw({part,stamp,bar,form,rect},s){
    part(()=>{
      form(6,4,'i',[[2,17],[1,18],[0,19]]);
      rect(6,7,20,16,'i');
      rect(6,6,4,17,'s');
      bar(7,24,23,'s');bar(8,23,24,'n');
      bar(8,23,4,'h');
      rect(10,5,15,3,'h');
      rect(11,6,5,1,'s');
      rect(18,6,3,2,'n');
      stamp(22,5,'.R./RRR/.R.');
      bar(6,25,9,'n');
      stamp(8,12,'n/n/n/n/n/n/n/n/n');
    });
    part(()=>{
      form(10,10,'s',[[4,10],[2,12],[1,13],[1,13],[0,14],[0,14],[0,14],[0,14],[1,13],[1,13],[2,12],[4,10]]);
      form(11,11,'c',[[3,9],[1,11],[1,11],[0,12],[0,12],[0,12],[0,12],[1,11],[1,11],[3,9]]);
      stamp(11,11,'...CCCCCCC/.CChhh/.h/h');
      stamp(12,18,s.bob?'.......CCCC/CC...CCCCCC/..CCCCCCC':'CCCCC.....C/CCCCCCCCCCC/..CCCCCCC');
    });
  }},
  {name:'风扇',eye:[13,11],arm:'g',draw({part,stamp,px,bar,rect,disk},s){
    part(()=>{
      rect(14,17,5,7,'g');
      rect(17,20,2,4,'a');
      bar(11,21,22,'a');bar(9,23,23,'a');bar(9,23,24,'j');
    });
    part(()=>{
      disk(16,12,11,9,'m');
      bar(12,20,3,'l');bar(12,20,21,'m');
      disk(16,12,10,8,'t');
      bar(13,19,4,'t');bar(13,19,20,'t');
      // Rotate four curved vanes together. Each pose has a different leading edge.
      const rot=s.death?0:s.i%4;
      const blades=[
        '...aaaa/..aaaaaa/.aaaaaaa/.aaaaaa/..aaaa/...aaa/....aa',
        '......aa/....aaaaaa/...aaaaaaa/...aaaaaa/...aaaaa/....aaa/....aa',
        '/........aa/......aaaaaa/.....aaaaaaa/....aaaaaaa/....aaaaaa/....aaaa',
        '//..........aa/........aaaaa/......aaaaaaa/.....aaaaaaaa/.....aaaaaaa/.....aaaaa'
      ];
      blades[rot].split('/').forEach((row,v)=>[...row].forEach((col,u)=>{
        if(col==='.')return;
        let xx=u-5,yy=v-8;
        for(let i=0;i<4;i++){
          if(xx*xx+yy*yy<74)px(16+xx,12+yy,'a');
          [xx,yy]=[-yy,xx];
        }
      }));
      stamp(7,4,'....llll/..lll/.ll/ll');
    });
    part(()=>{
      rect(12,10,11,5,'w');
      bar(13,21,9,'w');bar(13,21,15,'y');
    });
  }},
  {name:'烤面包机',behind:true,eye:[13,15],arm:'o',draw({part,stamp,bar,form,rect},s){
    const lift=s.impact?0:s.wind?5:s.death?4:1+s.bob;
    part(()=>{
      form(5,9,'s',[[3,16],[1,18],[0,19],[0,19]]);
      rect(8,10,15,2,'k');
      rect(24,14+lift,3,2,'n');
      rect(26,13+lift,3,3,'o');
      bar(26,28,13+lift,'y');
    });
    part(()=>{
      form(8,3+lift,'f',[[3,10],[1,12],[0,13],[0,13],[0,13],[1,12],[2,11],[2,11],[2,11],[2,11]]);
      stamp(9,4+lift,'..yyyyyyyy./.ywwwwwwwwy/ywwwwwwwwwwy/.ywwwwwwwwy/..wwwwwwww/..wwwwwwww/..wwwwwwww/..wwwwwwww');
    });
    part(()=>{
      rect(5,12,20,10,'o');
      bar(6,23,22,'r');bar(7,22,23,'n');
      rect(5,14,4,8,'r');
      bar(6,23,12,'y');
      stamp(5,12,'.yyy/yyyy/y');
      stamp(6,16,'nn/nn/nn/nn/nn');
      bar(11,21,21,'r');
    });
  }}
];
