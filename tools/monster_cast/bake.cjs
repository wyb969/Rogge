// node bake.cjs [output-directory]   (requires pngjs)
const fs=require('fs'),path=require('path'),assert=require('assert/strict'),{PNG}=require('pngjs');
const {colors,state,eye,frame}=require('./engine.cjs');
const crew=['garden','kitchen','things','furniture','wild'].flatMap(k=>require('./'+k+'.cjs'));
const files=['vegetables','fastfood','kitchen','stationery','appliances','furniture','zoo','dino'];
const bake=(out)=>{
 const atlas=new PNG({width:640,height:crew.length*32});
 assert.equal(crew.length,32);
 fs.mkdirSync(out,{recursive:true});
 for(const [r,obj] of crew.entries()){
  for(let f=0;f<20;f++){
   const arr=frame(obj,f),s=state(f),{i,walk,idle,attack,hurt,death}=s;
   for(const [x,y,c] of arr){
    assert(x>=1&&x<=30&&y>=1&&y<=30,obj.name+' touches edge '+f);
    const k=((r*32+y)*640+f*32+x)*4;
    assert(!atlas.data[k+3]);
    atlas.data.writeUInt32BE(parseInt(colors[c].slice(1)+'ff',16),k);
   }
   if(idle||walk)assert.equal(Math.max(...arr.map(x=>x[1])),29);
   const dx=attack?[-1,1,1,0][i]:hurt&&r>=4?[-1,-1,0,0][i]:0;
   const dy=death?[0,2,1,2][i]:hurt?[-1,0,1,0][i]:idle?[0,-1,-1,0][i]:walk?[0,-1,0,-1][i]:[1,0,0,1][i];
   let [ax,ay]=obj.eye||[[13,14],[13,14],[12,18],[14,15]][r];
   let grid=eye(s).split('/');
   for(let y=-1;y<=3;y++)for(let x=-1;x<=9;x++){
     const off=((32*r+ay+dy+y)*640+32*f+ax+dx+x)*4;
     const val=atlas.data.readUInt32BE(off);
     assert((val&255)===255);
     assert.equal(val===0x1a132bff,grid[y]?.[x]==='k',obj.name+' f'+f+' invalid mask at '+[x,y])
   }
  }
 }
 for(const [i,name] of files.entries()){
  const sheet=new PNG({width:640,height:128});
  PNG.bitblt(atlas,sheet,0,i*128,640,128,0,0);
  const swatches=new Set();
  for(let k=0;k<sheet.data.length;k+=4)if(sheet.data[k+3])swatches.add(sheet.data.readUInt32BE(k));
  assert(swatches.size<=24,name+' exceeds the palette limit');
  fs.writeFileSync(path.join(out,name+'.png'),PNG.sync.write(sheet,{deflateStrategy:0}));
 }
 console.log('OK',crew.length*20,'cels, face masks + margins + baseline');
};
bake(process.argv[2]||path.resolve(__dirname,'../../rogge_art/pixel-monsters'));
