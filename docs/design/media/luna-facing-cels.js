const fs=require('node:fs'), {execFileSync}=require('node:child_process');
const root=process.argv[2]||'/workspace/scratch/462daf25c83f/luna-final-cycle/game/assets/meadows_slice/characters/luna';
const outDir=process.argv[3]||'/tmp/luna-8';
process.chdir(outDir);
const run=(bin,args,o={})=>execFileSync(bin,args,{maxBuffer:6e6,stdio:['pipe','pipe','ignore'],...o});
const read=(path)=>run('convert',[path,'-alpha','on','-depth','8','rgba:-']);
const width=280,height=280,ox=64;
const s16='#341143', fabric='#9344c3', dark='#7634a2', seam='#663087', hot='#facdb7';
const P=(d,fill='none',stroke='none',sw=2)=>`<path d="${d}" fill="${fill}" stroke="${stroke}" stroke-width="${sw}"/>`;
const L=(x,y)=>`${x.toFixed(2)} ${y.toFixed(2)}`;
const configs={
 // Absolute painted coordinates in each original idle cel. Only a near right sleeve needs repair.
 south:{w:145, reach:47,p:[57,131], cut:'M46 135 Q48 127 61 125 L73 141 L76 173 L69 176 L53 172 L43 163Z',
  fill:P('M45.5 145 Q47 133 58 128 Q67 127 76 140 L78.4 174 Q60 176 50 171 L45 163Z',fabric)+P('M49 148 Q49 156 53 164 Q55 169 62 173 L55 173 Q47 171 45 163Z',dark)+P('M44 145 Q42 156 47 164 Q51 171 57 173', 'none',s16),
  frames:[[50,170,75,.80],[54,163,74,.88],[52,174,79,.78],[53,166,73,.83]]},
 south_east:{w:153, reach:68,p:[70,132],cut:'M56 126 Q69 123 78 132 L79 170 L76 186 L68 195 L62 202 L51 201 L50 188 L52 171Z',
  fill:P('M54 143 Q66 134 77 131 L83 160 L81 173 L82 180 Q65 182 54 175Z',fabric)+P('M57 145 Q59 146 60 146 L59 173 L55 172Z',dark)+P('M54 149 L54 173 Q55 177 63 179 Q69 180 81 179','none',s16,1.9)+P('M60 187 L75 188 L72 195 Q70 200 67 204 L58.8 204 Q59.2 196 60 187Z',hot)+P('M59.7 190 Q60 197 58.6 204.7','none','#49203c',1.8)+P('M56 178 L80 179 L79 188.5 Q70 191 58 189 L56 187Z','#ea55a3',s16,1.75),
  frames:[[91,163,48,.85],[111,145,18,1],[84,168,57,.83],[101,154,33,.93]]},
 south_west:{w:152, reach:68,p:[47,133],far:true,cut:'M22 138 L46 136 L45 156 L44 174 L42 186 Q44 192 41 202 L24 203 L22 192 L22 171Z',
  fill:P('M44 140 Q43 152 39 166 L39 175 L49 181 L53 178 L54 142Z','#903fbf')+P('M43 149 Q42 160 40 170 L45 174 Q45 161 46 155Z',dark)+P('M43 149 Q42 158 39 166 L39 175 Q42 177 48 180','none',s16,1.9),
  frames:[null,[17,144,167,1],[-1,172,140,.82],[25,155,145,.9]]},
 west:{w:150,reach:0,p:[65,133],far:true, frames:[null,[11,132,180,1],[9,172,140,.82],[23,152,152,.9]]},
 north_east:{w:146,reach:66,p:[91,128],cut:'M84 124 L96 120 Q110 123 117 139 L125 164 L125 195 L108 202 L91 198 L89 182 L88 164Z',
  fill:P('M88 134 L94 130 L100 139 Q103 151 102 161 Q104 171 99 177 Q97 181 87 181 L88 169Z',fabric,s16,1.65)+P('M91 141 L93 167 Q94 177 89 179 L87 176 L89 156Z',dark)+P('M87 178 Q93 181 100 177','none',s16)+P('M88 181 Q95 181 99 179 L98 189 Q94 192 88 190Z','#ea54a0',s16,1.8)+P('M89 191 L97 190 L94 198 L88 197Z',hot),
  frames:[[107,152,26,.84],[135,119,-26,1],[106,163,39,.8],[123,134,0,.91]]},
 north_west:{w:146,reach:66,p:[94,134],far:true,cut:'M97 147 L104 145 Q111 151 110 162 L112 176 L108 187 L99 190 L96 181 L99 169Z',
  fill:P('M96 148 Q102 154 102 166 L101 179 L94 181 L95 168Z',fabric,s16,1.7),
  frames:[null,[16,128,203,.88],null,[25,148,185,.82]]},
 north:{w:140, reach:39,p:[93,132],cut:'M96 132 L105 131 L115 145 L115 163 L118 176 L113 190 L101 190 L100 177 L95 162Z',
  fill:P('M98 140 Q101 148 102 160 L104 172 Q100 176 94 174 L94 152Z',fabric,s16,1.65),
  frames:[[116,151,1,.76],[126,119,-55,.86],[110,160,20,.75],[118,135,-23,.82]]}
};
const svg=(body)=>`<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}"><g transform="translate(${ox} 0)" stroke-linejoin="round" stroke-linecap="round">${body}</g></svg>`;
function render(name,body){
 if(!body)return Buffer.alloc(width*height*4);
 fs.writeFileSync(name+'.svg',svg(body));
 run('inkscape',[name+'.svg','--export-filename='+name+'.png']);
 return read(name+'.png');
}
function over(dest,src){
 for(let j=0;j<src.length;j+=4){
  const a=src[j+3]/255;
  if(!a)continue;
  const old=dest[j+3]/255,n=a+old*(1-a);
  for(let i=0;i<3;i++)dest[j+i]=Math.round((a*src[j+i]+old*(1-a)*dest[j+i])/n);
  dest[j+3]=Math.round(n*255);
 }
}
function arm(c,f){
 const [gx,gy,angle,z]=f,[px,py]=c.p;
 const a=angle*Math.PI/180,u=[Math.cos(a),Math.sin(a)],v=[-u[1],u[0]];
 const grip=(l=0,n=0)=>L(gx+u[0]*l+v[0]*n,gy+u[1]*l+v[1]*n);
 const end=[gx-u[0]*7,gy-u[1]*7], dv=[end[0]-px,end[1]-py],len=Math.hypot(...dv)||1;
 const normal=[-dv[1]/len,dv[0]/len];
 const tail=(l,n)=>L(end[0]+u[0]*l+v[0]*n,end[1]+u[1]*l+v[1]*n);
 const shoulder=(x,n)=>L(px+normal[0]*n+dv[0]*x,py+normal[1]*n+dv[1]*x);
 const bend=angle>0&&angle<155?1:-1;
 const shape=`M ${shoulder(-.08,8)} C ${shoulder(.18,8)} ${shoulder(.53,10*bend)} ${tail(-4,6.6)} L ${tail(1.7,6)} L ${tail(2,-6.5)} Q ${shoulder(.5,-8)} ${shoulder(.2,-9)} C ${shoulder(-.23,-10)} ${shoulder(-.35,6)} ${shoulder(-.08,8)} Z`;
 const wand=`<g transform="translate(${gx} ${gy}) rotate(${angle}) scale(${z})">`+
 P('M2 -1.6 L33 -1.65 L33 2.45 L2 2.8Z','#bf78d6','#371343',1.8)+P('M8 0 L31 -.1','none','#ed99da',.8)+
 P('M30 -3.1 Q29 -4 31 -4.5 L35 -4.5 L35 4.65 L31 4.45Z','#e990ba','#3d1545',1.7)+
 P('M58 -10.4 C53.5 -17 44 -16.3 37.5 -9.8 C32.3 -4 32.7 5.3 38.9 11.6 C44.9 17 53.5 16.7 59 10.1 C52 12.3 46 7.3 45.3 1.4 C44.3 -5.3 50 -11.9 58 -10.4Z','#bd79da','#321139',2.2)+
 P('M54 -12 C47 -14 40 -9.9 37 -4','none','#e1aaef',1.2)+
 P('M55 -6.9 L57.9 -2.95 L62.15 -2.55 L59 1.3 L60 5.65 L55.2 4.05 L51.15 5.95 L51.7 1.35 L48.6 -2.1 L53.1 -3Z','#f19ac6','#451740',1.5)+'</g>';
 const fore=P(shape,fabric,s16,2.1)+P(`M ${shoulder(.18,6)} Q ${shoulder(.45,6)} ${tail(-3,4.5)}`,'none',dark,1.5)+
 P(`M ${tail(-4,-6)} L ${tail(1.5,-5.7)} L ${tail(1.5,5.6)} L ${tail(-4.1,6.2)} Z`,'#8e48b6',s16,1.4)+
 P(`M ${grip(-5,-4.7)} C ${grip(-4.5,-6)} ${grip(1,-6.2)} ${grip(4.5,-4.1)} Q ${grip(7,-2.5)} ${grip(5.5,0)} Q ${grip(6.5,2)} ${grip(4.2,3.8)} Q ${grip(2.6,6)} ${grip(-3,4.8)} L ${grip(-6,3.9)} Z`,hot,'#482034',1.65)+
 P(`M ${grip(2,-2.5)} L ${grip(5,-1.7)} M ${grip(2,1)} L ${grip(5,1.5)}`,'none','#b87468',.72);
 return {paint:wand+fore, tip:[ox+gx+u[0]*55*z,gy+u[1]*55*z],grip:[ox+gx,gy]};
}
let entries={};
for(const [dir,c] of Object.entries(configs)){
 let frames=[];
 let base0=read(root+'/empty/idle/'+dir+'.webp');
 if(base0.length!==c.w*height*4)throw Error(dir+' idle source dimensions changed');
 let base=Buffer.alloc(width*height*4);
 for(let y=0;y<height;y++)base0.copy(base,(y*width+ox)*4,y*c.w*4,(y+1)*c.w*4);
 const cut=render(dir+'-cut',c.cut?P(c.cut,'white'):null);
 const fill=render(dir+'-repair',c.fill);
 let cells=[];
 for(let k=0;k<4;k++){
  const f=c.frames[k]; let img=Buffer.from(base), tip=[ox+c.p[0],c.p[1]],grip=tip;
  if(f){
   for(let j=3;j<img.length;j+=4){
    const y=Math.floor((j>>2)/width);
    if(y>=120&&y<205&&cut[j])img[j]=Math.round(img[j]*(1-cut[j]/255));
   }
   over(img,fill);
   const p=arm(c,f), drawing=render(dir+'-'+k,p.paint);
   tip=p.tip;grip=p.grip;
   if(c.far){over(drawing,img);img=drawing;}else over(img,drawing);
  }
  const name=dir+'-cel'+k+'.png';
  run('convert',['-size',width+'x'+height,'-depth','8','rgba:-','-define','png:color-type=6',name],{input:img});
  cells.push(name);
  if(k===1){
   const pixel=(Math.round(tip[1])*width+Math.round(tip[0]))*4;
   if(img[pixel+3]<180 || img[pixel]<155)throw Error(dir+' release tip hidden: '+tip+' color '+img.subarray(pixel,pixel+4));
  }
  frames.push({phase:['ready','aim','lower','middle'][k],rect:[k%2*width,Math.floor(k/2)*height,width,height],foot:[c.w/2+ox,height],tip:tip.map(x=>+x.toFixed(2)),grip:grip.map(x=>+x.toFixed(2)),wand_visible:!!f});
 }
 run('convert',['(',cells[0],cells[1],'+append',')','(',cells[2],cells[3],'+append',')','-append','-define','webp:lossless=true','-define','webp:method=6',dir+'.webp']);
 entries['wand/aim/'+dir]={status:'active_f6',source:'empty/idle/'+dir+'.webp',hand:'anatomical_right',allow_mirror:false,drawn_height:height,palette_key:'empty/idle/'+dir,depth_reach:c.reach,sheet:'wand/facings/'+dir+'.webp',frames};
}
fs.writeFileSync('cast-banks.json',JSON.stringify(entries,null,2));
