// Native 32×32 cels. The face, gloves, feet, and whole-body motion are shared.
module.exports = [
  {
    name:'汉堡', eye:[14,10], arm:'Y',
    draw({part,form,bar,stamp,rect},s) {
      // Bun, beef, folded cheese. The lettuce ruffles as the bun lifts.
      const lift = s.wind ? 1 : -s.bob;
      part(()=>{
        form(5,19,'f',[[1,20],[0,21],[0,21],[1,20],[3,18]]);
        bar(6,25,21,'Y'); bar(8,23,22,'Y');
        rect(6,17,20,3,'F'); bar(7,24,20,'F');
        stamp(7,18,'fff......ff....fff');
        bar(5,26,17,'y'); bar(9,15,18,'y'); bar(11,13,19,'y');
        bar(15,24,16,'R'); bar(7,16,16,'S');
        form(4,14,'g',[[2,21],[0,23],[1+s.sway,4],[2,3]]);
        bar(6,26,14,'a'); bar(5,13,15,'a'); bar(20,24,15,'a');
        bar(11,15,16,'g'); bar(18,19,16,'g'); bar(24,26,16,'g');
      });
      part(()=>{
        form(5,6+lift,'f',[[6,15],[4,17],[2,19],[1,20],[1,20],[0,21],[0,21],[0,21],[1,20]]);
        form(6,6+lift,'Y',[[5,14],[3,16],[1,18],[0,19],[0,19],[0,19],[0,19],[1,18]]);
        stamp(8,7+lift,'..yywwyy..ww/.wwy....ww.....w/wy');
      });
    }
  },
  {
    name:'薯条',behind:true,eye:[14,15], arm:'R',
    draw({part,line,bar,form,stamp},s) {
      const wave = s.sway, h=s.bob;
      // Five sticks fan out at different angles. Darker fries at the back.
      function fry(x,y,u,c){
        part(()=>{
          line(x,y,u,11,'o',3);
          line(x,y,u,11,c,2);
          bar(x,x+1,y,'w');
        });
      }
      fry(5+wave,6+h,9,'Y'); fry(15+wave,5,14,'Y'); fry(23+wave,6-h,20,'Y');
      fry(10+wave,3+h,11,'y'); fry(19+wave,4-h,17,'y');
      part(()=>{
        form(6,10,'S',[[0,2],[0,5],[0,19],[0,19],[1,18],[1,18],[1,18],[1,18],
          [2,17],[2,17],[2,17],[2,17],[3,16],[5,14]]);
        bar(23,25,10,'S'); bar(20,25,11,'S');
        form(7,11,'R',[[0,2],[0,18],[0,18],[1,17],[1,17],[1,17],[1,17],[2,16],[2,16],[2,16],[3,15]]);
        bar(23,25,11,'R');
        bar(7,24,14,'W'); for(let y=15;y<=17;y++)bar(7,24,y,'w');
        bar(8,23,18,'W');
        stamp(8,14,'BBP/BBP/BBP/BBP/.BP');
        stamp(9,19,'PP/.P');
      });
    }
  },
  {
    name:'披萨', eye:[13,13], arm:'y',
    draw({part,form,stamp,bar},s) {
      const drip = s.bob + Number(s.impact);
      part(()=>{
        form(5,9,'f',[[0,21],[0,21],[1,21],[1,21],[2,20],[2,20],[3,19],[4,19],[5,18],[6,17],[7,16],[8,16],[9,15],[10,14],[11,13]]);
        form(6,9,'y',[[0,20],[0,20],[1,20],[1,20],[2,19],[2,19],[3,18],[4,18],[5,17],[6,16],[7,15],[8,15],[9,14],[10,13],[11,12]]);
        bar(9,11,18+drip,'o');bar(9,11,17+drip,'y');
        bar(9,11,16+drip,'y');bar(9,11,16,'y');
        stamp(8,10,'.RRR......RRR/RRRRR....RRRRR/RRRS/.SSS');
        stamp(14,17,'.RRR/RRRR/RRRS/.SS');
        stamp(20,17,'aa/g');
        stamp(14,10,'gg/.a');
      });
      part(()=>{
        form(5,5,'f',[[5,16],[2,19],[1,20],[0,21],[0,21],[0,3],[1,2]]);
        bar(23,26,10,'f');bar(24,25,11,'f');
        form(5,5,'Y',[[5,16],[2,19],[1,20],[0,21],[0,4],[1,2]]);
        bar(22,26,9,'Y');bar(24,25,10,'Y');
        stamp(7,6,'..wwwwy..yy/wwy');
      });
    }
  },
  {
    name:'汽水杯',behind:true,eye:[14,14], arm:'C',
    draw({part,stamp,line,form,bar,rect},s) {
      part(()=>{
        const lean = s.sway;
        line(14+lean,4,14,8,'R',2);
        line(14+lean,4,20+lean,3,'R',2);
        line(17+lean,4,17+lean,5,'h');
        bar(14,15,7,'h');
      });
      part(()=>{
        form(7,10,'C',[[0,17],[0,17],[0,17],[1,16],[1,16],[1,16],[1,16],[1,16],[2,15],[2,15],[2,15],[2,15],[2,15],[3,14]]);
        rect(10,11,14,2,'c');rect(11,13,13,5,'c');rect(12,18,11,4,'c');
        stamp(8,12,'ii/.i/.i/.i');
        // Two sharp opposing diagonals on the paper sleeve.
        stamp(9,17,'............ww/.........wwwww/.....wwwwwwRRR/..wwwwwRRRRSSS/..wRRRRRSSSSSS/...SSSSSSSSSS');
      });
      part(()=>{
        form(6,8,'s',[[2,17],[1,18],[0,19],[0,19]]);
        bar(9,23,8,'h');bar(8,24,9,'i');bar(6,25,10,'h');
      });
    }
  },
  {
    name:'煎蛋锅',behind:true,eye:[14,13], arm:'s',
    draw({part,form,stamp,line,bar,disk},s) {
      part(()=>{
        const y=5+s.sway;
        line(4,y,10,11,'n',3);
        line(4,y,9,10,'b',2);
        line(3,y,7,8,'d',3);
        line(3,y,7,8,'b');
        line(8,8,10,10,'s',2);
      });
      part(()=>{
        disk(17,15,10,9,'n');disk(17,14,10,8,'s');
        disk(17,14,9,7,'k');
        bar(14,20,6,'i');
      });
      part(()=>{
        form(9,8,'i',[[6,9],[3,13],[3,15],[1,15],[0,16],[0,16],[0,16],[0,16],[1,15],[1,14],[2,14],[4,12],[6,9]]);
        form(10,8,'h',[[5,8],[2,12],[2,14],[0,14],[0,14],[0,15],[0,15],[0,14],[1,13],[2,12],[4,11]]);
        disk(18,14,6,4,'o');disk(18,13,6,4,'y');
        stamp(13+s.sway,10,'..ww/.ww/w');
      },false);
    }
  },
  {
    name:'水壶',behind:true,eye:[13,14], arm:'m',
    draw({part,stamp,bar,form},s) {
      part(()=>{
        // Bent bail and the upturned lip are behind the enamel body.
        form(3,5,'n',[[7,11],[4,11],[2,6],[1,4],[0,3],[0,2],[0,2],[0,2],[1,3],[2,4],[3,6],[5,8]]);
        stamp(4,6,'....iiii/..ii/.i/i/i');
        form(20,8,'m',[[5,8],[5,8],[5,8],[4,7],[3,7],[2,6],[1,6],[0,5],[0,4],[0,3]]);
        stamp(22,9,'....cc/....cc/...cc/..cc/.cc/cc');
      });
      part(()=>{
        form(7,10,'m',[[5,12],[3,14],[2,15],[1,16],[1,16],[0,17],[0,17],[0,17],[0,17],[0,17],[1,16],[1,16],[2,15],[4,13]]);
        form(8,10,'c',[[4,11],[2,13],[1,14],[0,15],[0,15],[0,15],[0,15],[0,15],[0,15],[1,14],[3,12]]);
        stamp(9,12,'..hh/.h/h/h');
        bar(11,20,23,'n');
      });
      part(()=>{
        const lid=s.hurt ? 1 : s.bob;
        stamp(9,5-lid,'.....fff/....fYYYf/.....FFF/...mmmmmmm/.llccccccll/mmmmmmmmmmmmm');
      });
    }
  },
  {
    name:'菜刀',behind:true,eye:[15,14], arm:'n',
    draw({part,stamp,rect,line,bar},s) {
      part(()=>{
        const y=5+s.sway;
        line(3,y,10,10,'F',4);
        line(3,y,10,10,'f',2);
        stamp(4,y+1,'yy/yy');
        line(9,9,11,10,'n',3);
        line(9,9,11,10,'s',2);
      });
      part(()=>{
        rect(9,9,18,13,'s');
        bar(9,25,22,'s');bar(10,24,23,'s');
        rect(11,10,16,11,'i');
        bar(10,25,21,'i');bar(11,24,22,'i');
        bar(10,25,9,'h');
        stamp(21,10,'.ssss./.skks./.skkh./.ihhh.');
        for(let i=0;i<8;i++)bar(Math.max(9,15+s.sway-i),17+s.sway-i,10+i,'h');
        bar(9,25,20,'s');bar(10,24,21,'h');bar(11,23,22,'h');
      });
    }
  },
  {
    name:'火锅',behind:true,eye:[14,15], arm:'R',
    draw({part,stamp,rect,line,form,bar},s) {
      part(()=>{
        rect(3,13,26,3,'F');bar(3,28,13,'Y');
        rect(5,11,22,3,'S');
        bar(7,24,10,'f');bar(6,25,11,'o');
        bar(8,23,12,'y');
      });
      part(()=>{
        const a=s.sway;
        line(7+a,5+s.bob,11,10,'g',3);
        line(7+a,5+s.bob,11,10,'a',2);
        line(12+a,4,13,10,'g',3);
        line(12+a,4,13,10,'a',2);
        stamp(17,6-s.bob,'...fff/.ffYfff/fYffFfff/FFFFFFFF/..www/...ww/...ww');
      });
      part(()=>{
        form(6,12,'S',[[0,19],[0,19],[0,19],[0,19],[0,19],[0,19],[0,19],[1,18],[2,17],[3,16],[4,15],[5,14]]);
        form(7,13,'R',[[0,17],[0,17],[0,17],[0,17],[0,17],[0,17],[1,16],[3,14]]);
        bar(6,25,12,'Y');bar(9,22,12,'w');
        stamp(8,14,'PPP/PP/P/P');
        bar(10,21,22,'F');bar(11,20,23,'Y');
      });
    }
  }
];
