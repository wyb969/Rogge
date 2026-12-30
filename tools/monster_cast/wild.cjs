// G · animals
const fox = {
  name:'狐狸', eye:[14,12], arm:'o', behind:true,
  draw({part,stamp,form},s) {
    // The white brush tip rises as the ears fall.
    part(()=>stamp(3+Math.max(0,s.sway),9-s.bob,
      'ww/wwww/wwwww/wwwwwwo/wwowwwoo/yoowooyo/rooooooo/roooooooo/.roooooooo/.rooooooor/..rroooorr/...rrrrrr'));
    part(()=>{
      const ear=s.bob+(s.hurt?1:0);
      stamp(8+s.sway,3+ear,
        'kk/kkk/kyoo/oyroo/owwroo/owwwroo/orwwrooo/orrrrooo');
      stamp(19+s.sway,3+ear,
        '.....kk/....kkk/...ookk/..oorro/.oorWro/oorWWro/orrWWro/oorrrro');
      form(0,8,'o',[[14,21],[12,22],[10,23],[10,24],[10,24],[9,24],[9,24],[8,25],[9,25],[10,24],[9,23],[11,22],[11,21],[11,21],[11,20],[12,19],[13,18]]);
      stamp(10,9,'..yyy/.yy/y');
      stamp(8,15,
        'wwwww...........ww/.wwwwwww...kkkwww/.wwwwwwwwwwwkwwww/.rwwwwwwwwwwwwww/...rrwwwwwwwwww/...rrooyywwww/...rroowwwwww/...rroowwwww/....rroowww/.....rrooy');
    });
  }
};

const elephant = {
  name:'小象', eye:[14,12], arm:'C', front:false,
  draw({part,stamp,form},s) {
    part(()=>stamp(21+s.sway,7+s.bob,'..CCC/.CcccC/CccccC/CccccCC/CccccCC/CccccCC/CCCCCC/CCCCC/..CC'));
    part(()=>{
      form(0,6,'c',[[14,20],[12,22],[11,23],[10,24],[9,24],[9,24],[8,24],[8,24],[8,24],[8,24],[8,24],[8,23],[8,22],[8,22],[9,22],[9,21],[10,20],[11,19],[13,18]]);
      stamp(8,7,'......hhh/.....hh/....h');
      stamp(8,15,'C/C/CC/CC/CCC/.CC/.CCC/..CCC/...CCCCCC/.....CCCCCC');
      stamp(15,17,'wwww/.www/.iwwww/..iii');
      // The trunk curls up and partially straightens when lunging.
      stamp(20,16,'Ccccc/Ccccc/nCCcc/nCccc/.Cccc');
      stamp(20,18-s.bob,
        s.impact?'.......cc/......Ccc/..ccccccc/.CcccCCC/..CCCCn':
        '.......c/......Ccc/.Cccccccc/.CCccccC/..nCCCC');
    });
    part(()=>stamp(3,7+s.bob,
      '..ccccc/.chhcccc/chccccccc/cccBBBccc/ccBPPPPcc/ccBPPPPcc/CcBPPPPcC/CccBPPccC/.CccBBccC/.CcccccC/..CCCCC'));
  }
};

const rhino = {
  name:'犀牛', eye:[12,12], arm:'s', front:false,
  draw({part,stamp,form},s) {
    part(()=>{
      stamp(8+s.sway,5+s.bob,'ss/siis/snnss/.snns/.ssss');
      stamp(16+s.sway,5+s.bob,'...ss/..sis/.snns/snns/sss');
      form(0,8,'s',[[12,20],[10,22],[9,22],[8,23],[7,23],[6,24],[6,24],[6,24],[6,26],[6,27],[6,27],[7,27],[7,26],[8,22],[9,21],[10,20],[12,18]]);
      stamp(8,9,'....iiii/..iii/.ii/i');
      stamp(6,14,'n/n/nn/nn/nnn/.nn/.nnn/..nnn/...nnnn/....nnnnnn/......nnnnnnn');
      stamp(17,16,'....iiiiii/..iiiiiiiii/.iiiiiiinik/.iiiiiiinii/.ssiiiiiiis/...nnnnnn');
    });
    part(()=>stamp(23,9+(s.impact?1:0),'.....h/....wh/....ww/...www/..wwww/.wwwii/wwwii/.iii'));
  }
};

const penguin = {
  name:'企鹅', eye:[14,12], arm:'n', behind:true,
  draw({part,stamp,form},s) {
    part(()=>{
      stamp(10+s.sway,4+s.bob,'nnn...nn/.nnn.nn/..nnnn/..nnnnn');
      form(0,7,'n',[[13,20],[11,22],[10,23],[9,24],[9,24],[8,24],[8,25],[8,25],[8,25],[8,25],[7,25],[7,25],[7,24],[8,24],[8,23],[9,22],[10,21],[12,20]]);
      stamp(9,8,'...sss/..ss/.s');
      form(0,10,'h',[[14,16],[13,23],[13,23],[13,23],[13,23],[13,24],[12,24],[12,24],[11,24],[11,24],[11,23],[11,23],[11,22],[12,21],[14,19]]);
      stamp(20,10,'hhh');
      stamp(11,19,'i/i/i/ii/.ii/...iiiii');
      stamp(18,16,'.yyyy/yooooo/.roo');
    });
  }
};

// H · dinosaurs
const trex = {
  name:'霸王龙', eye:[14,11], arm:'R', behind:true,
  draw({part,stamp,form},s) {
    part(()=>{
      stamp(8,7+s.bob,'..SSS/..SPSS/..SSSS/...SS/SSSS/SPS/SSS');
      stamp(3,14+s.bob,'R/RR/RRR/RRRRRRRRR/.RRRRRRRR/.SRRRRRRRR/..SSRRRRRR/...SSSSSS');
      form(0,6,'R',[[15,22],[13,24],[12,24],[11,25],[11,25],[11,25],[10,26],[10,27],[10,28],[9,28],[9,28],[8,28],[8,26],[8,22],[9,21],[9,21],[10,20],[11,19],[13,18]]);
      stamp(11,7,'....PPPPP/..PPP/.PP/.P');
      stamp(8,11,'..S/..S/..S/..S/.SS/.SS/.S/SS/SS/.SS/.SS/..SS/...SS/.....S');
      stamp(15,18,'...yyyyyy/..wwwww/.wwwww/.wwwww/wwwww/ywww/yyy');
      stamp(18,14,'........PP/........kk/.........../SSkkkkkkkkk');
      stamp(19,18,'kwwkkkwwk/kkwkkkwk/SRRRRRR');
    });
  }
};

const triceratops = {
  name:'三角龙', eye:[14,12], arm:'y', behind:true,
  draw({part,stamp,form},s) {
    part(()=>{
      stamp(4+s.sway,4+s.bob,
        '.......ooooo/..ooooooyyyooo/.ooyyyoyyyyoyooo/.oyyyyyoooooyyyoo/..oooooooooooyyoo/.ooooooooooooooo/ooyyooooooorrrrr/oyyyyooooorrrrrr/ooyyooooorrrrrrr/.ooooooorrrrrrrr/..oooorrrrrrrrr/.oooorrrrrrrrr/ooyyorrrrrrrr/ooyyorrrrrr/.ooorrrrrr/..orrrrr');
    });
    part(()=>{
      form(0,8,'y',[[14,20],[12,22],[11,23],[10,24],[10,24],[9,24],[9,24],[9,25],[9,25],[9,25],[9,25],[9,24],[10,22],[10,21],[11,20],[12,19],[14,18]]);
      stamp(9,12,'.o/o/o/o/oo/oo/ooo/ooo/.oo/.ooo/..ooo/...ooooo/.....ooooo');
      stamp(18,17,'....oooo/..oooooo/.ooooor/..rrrr');
    });
    const y=3;
    part(()=>{
      stamp(10+(s.impact?1:0),y,'w/ww/www/wwww/.wwww/.iwww/..iii');
      stamp(20+(s.impact?1:0),y,'.....w/....ww/...www/..wwww/.wwww/.wwii/..ii');
      stamp(24,12,'....w/...ww/..www/.www/iii');
    });
  }
};

const stego = {
  name:'剑龙', eye:[15,13], arm:'l', behind:true,
  draw({part,stamp,form},s) {
    part(()=>{
      const y=4+s.bob;
      stamp(4,11+s.bob,'.oo/oyoo/oooo/.oor/.rrr');
      stamp(7,y+2,'..o/.oyo/oyyoo/ooooo/ooooo/.ooor/.rrr');
      stamp(12,y,'...o/..oyo/.oyyoo/oyyyooo/ooooooo/oooooor/.ooorr/..rrr');
      stamp(19,y+2,'..oo/.oyoo/.oyoo/ooooo/oooor/.rrr');
    });
    part(()=>{
      stamp(3,15+s.bob,'ll/lll/lllll/mllllll/.mmllll/..mmmm');
      form(0,10,'l',[[14,22],[11,23],[9,24],[8,25],[7,25],[7,25],[7,25],[7,26],[7,26],[7,26],[8,25],[9,23],[10,22],[11,20],[13,19]]);
      stamp(8,11,'.......aaa/....aa/..aaa');
      stamp(7,15,'m/m/mm/mm/mmm/.mm/..mm/...mmm/....mmmmm/......mmmmmm');
      stamp(15,17,'.....aaaaaj/...awwwwwwww/..awwwwwwwww/.awwwwwwww/.awwwwwww/awwwwwww/awwwww/aaaaa');
    });
  }
};

const pterosaur = {
  name:'翼龙', eye:[15,11], arm:'v', hands:false, front:false,
  draw({part,stamp,form},s) {
    const up=s.impact||s.bob;
    part(()=>stamp(19,up?13:16, up?
      '........pp/.......ppv/......ppvv/.....ppvvv/....ppvvvu/...ppvvvuu/..ppvvvuu./.ppvvuu../ppvuuu':
      '...pppp/...vvvppp/..vvvvvppp/.uuuvvvvvv/.uuuuu'));
    part(()=>{
      stamp(6+s.sway,4+s.bob,
        'ppp/vpppppp/.vvpppppppp/..vvvvvvvvvv/....vvvvvvvv/......vvvvvvv/........vvvvv');
      form(0,8,'v',[[15,21],[14,23],[13,24],[12,24],[12,24],[12,24],[12,24],[12,24],[12,23],[11,22],[10,21],[9,21],[9,20],[9,20],[10,19],[11,19],[13,18]]);
      form(0,9,'p',[[17,22],[14,24],[14,24],[14,24],[14,24],[14,24],[16,24],[17,23]]);
      stamp(14,17,'....ppp/...pppp/..ppppp/.pppppp/.ppppp/..pppp/..ppp/..pp');
      stamp(9,20,'u/u/uu/.uuu/..uuu');
    });
    part(()=>stamp(18,16,'..yyyyyy/.yyyyyyyyy/ooooooooooo/.rrrrr'));
    part(()=>stamp(3,up?11:15,up?
      'pp/vpp/vvpp/vvvppp/vvvvpppp/uvvvvvvppp/uvvvvvvvvppp/.uvvuuuvvvvp/.uu...uuvvvv/.......uuvvv/.........uu':
      '.......pppp/....ppppvvvp/..pppvvvvvvv/.ppvvvvvvvvv/ppvvvvuuuvvv/vvuuuu..uuvv/uu.......uu'));
  }
};

module.exports = [fox,elephant,rhino,penguin,trex,triceratops,stego,pterosaur];
