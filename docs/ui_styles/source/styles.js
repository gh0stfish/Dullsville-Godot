const L = require('./lib.js'); const { Canvas, width, wrap, rng, readPng, writePng, over, sheet, GAME } = L;
const SH = 'C:/Users/obiuw/AppData/Local/Temp/claude/s/724073865200/scratchpad/shots/';
const W = 576, H = 324;
const BG = { store: readPng(SH+'a_02_store_clean.png'), flat: readPng(SH+'flat.png'), street: readPng(SH+'street.png') };
const FACE = {}; for (const m of ['normal','tired','angry','surprised']) { FACE['u_'+m]=readPng(GAME+`assets/characters/todd/todd_portrait_uniform_${m}.png`); FACE['c_'+m]=readPng(GAME+`assets/characters/todd/todd_portrait_${m}.png`); }
const T = { line: "That price sticker isn't ours. You bought it somewhere else.", obj: 'Deal with the woman at the counter',
  opts: ["Of course. Let's sort that out.", "That price sticker isn't ours. You bought it somewhere else.", "You stole it, didn't you?"],
  think: 'A strand of hair? Ginger, could mean something.', note: 'Hair strand collected', go: 'Walk home: your door is at the end of the street', prompt: 'Look' };
const shadow = (c,x,y,w,h,a=.38) => c.rect(x,y,w,h,'black',a);
const outlined = (c,f,s,x,y,col) => { for (const [i,j] of [[-1,0],[1,0],[0,-1],[0,1],[-1,-1],[1,1],[1,-1],[-1,1]]) c.text(f,s,x+i,y+j,'black'); return c.text(f,s,x,y,col); };

// ==== A. Paper trail =============================================================================
const A = {
  sheet(c,x,y,w,h,fill='cream',edge='sand') { shadow(c,x+2,y+3,w,h); c.rect(x,y,w,h,fill); c.rect(x+1,y+h-2,w-2,1,edge); c.rect(x+w-2,y+1,1,h-2,edge); c.frame(x,y,w,h,'black'); },
  clip(c,x,y) { c.stamp(['.####.','#ssss#','#s##s#','#s##s#','#s##s#','#s##s#','#s##s#','#s##s#','#s#.s#','#s#.s#','#ss#s#','.#sss#','..###.'],x,y,{'#':'black',s:'silver'}); },
  photo(c,face,x,y,bg='teal') { shadow(c,x+2,y+3,72,78); c.rect(x,y,72,78,'white'); c.frame(x,y,72,78,'black'); c.rect(x+1,y+76,70,1,'silver'); c.rect(x+70,y+1,1,76,'silver'); c.rect(x+4,y+4,64,64,bg); c.img(face,x+4,y+4); A.clip(c,x+8,y-5); },
  card(c,name) { const x=14,y=238,w=548,h=78; A.sheet(c,x,y,w,h); c.rect(x+1,y+16,w-3,1,'red'); for(let r=y+30;r<y+h-4;r+=13) c.rect(x+1,r,w-3,1,'silver',.55); if(name) c.text('type',name.toUpperCase(),102,y+5,'red'); },
  next(c,x,y,k='red') { c.stamp(['#######','.#####.','..###..','...#...'],x,y,{'#':k}); },
  key(c,k,x,y) { const w=width('small',k)+6; c.rect(x,y,w,11,'black'); c.set(x,y,'cream');c.set(x+w-1,y,'cream');c.set(x,y+10,'cream');c.set(x+w-1,y+10,'cream'); c.text('small',k,x+3,y+3,'cream'); return x+w; },
  list(c,title,items,right=570,y=6,wmax=190) { // a torn-off list, top right
    const rows=items.map(i=>({...i,l:wrap('type',i.t,wmax-26)})), w=Math.max(width('type',title)+16,...rows.flatMap(r=>r.l.map(s=>width('type',s)+26))), n=rows.reduce((a,r)=>a+r.l.length*11+3,0), h=18+n+4, x=right-w, r=rng(7);
    for(let i=0;i<w;i++){const t=h+[0,1,2,1,2,3,2,1][(i+Math.floor(r()*2))%8]; c.rect(x+i+2,y+3,1,t,'black',.38);} const r2=rng(7);
    for(let i=0;i<w;i++){const t=h+[0,1,2,1,2,3,2,1][(i+Math.floor(r2()*2))%8]; c.rect(x+i,y,1,t,'cream'); c.set(x+i,y+t,'black'); c.set(x+i,y+t-1,'sand'); c.set(x+i,y,'black');} c.rect(x,y,1,h+1,'black'); c.rect(x+w-1,y,1,h+1,'black');
    c.text('type',title,x+8,y+5,'red'); c.rect(x+1,y+15,w-2,1,'red'); let yy=y+20;
    for(const i of rows){ c.frame(x+7,yy,8,8,'slate'); if(i.done){c.line(x+8,yy+4,x+10,yy+6,'red');c.line(x+10,yy+6,x+15,yy-1,'red');c.line(x+8,yy+3,x+10,yy+5,'red');} i.l.forEach((s,k)=>{c.text('type',s,x+20,yy+k*11,i.done?'grey':'black'); if(i.done)c.rect(x+19,yy+k*11+4,width('type',s)+2,1,'grey');}); yy+=i.l.length*11+3; } },
  carbon(c,x,y,w,h){c.rect(x,y,w,h,'navy');c.rect(x+1,y+1,w-2,9,'indigo');for(let i=x+5;i<x+w-6;i+=8)c.rect(i,y+4,3,3,'black');for(let i=x+2;i<x+w-2;i+=4)c.rect(i,y+11,2,1,'mauve');for(let r=y+30;r<y+h-3;r+=13)c.rect(x+1,r,w-2,1,'indigo');c.frame(x,y,w,h,'black');c.rect(x+1,y+h-2,w-2,1,'plum_dark');c.rect(x+w-2,y+1,1,h-2,'plum_dark');},
  sticker(c,k,t,cx,y) { const w=width('type',t)+width('small',k)+6+18, x=Math.round(cx-w/2); shadow(c,x+1,y+2,w,17); c.rect(x,y,w,17,'butter'); c.rect(x,y,w,3,'red'); c.frame(x,y,w,17,'black'); [[0,0],[w-1,0],[0,16],[w-1,16]].forEach(p=>c.d[((y+p[1])*W+x+p[0])*4+3]=0); const n=A.key(c,k,x+5,y+4); c.text('type',t,n+5,y+6,'black'); },
  tag(c,t,cx,y) { const w=width('type',t)+44,x=Math.round(cx-w/2),h=24; for(let j=0;j<h;j++){const cut=Math.max(0,6-j,6-(h-1-j)); c.rect(x+cut+2,y+j+3,w-cut,1,'black',.38);} for(let j=0;j<h;j++){const cut=Math.max(0,6-j,6-(h-1-j)); c.rect(x+cut,y+j,w-cut,1,j===0||j===h-1?'black':'tan'); c.set(x+cut,y+j,'black'); if(cut&&j)c.set(x+cut+1,y+j,j<8?'sand':'tan'); c.set(x+w-1,y+j,'black');}
    c.disc(x+12,y+11.5,3.4,'red');c.disc(x+12,y+11.5,1.6,'black'); c.line(x+11,y+11,x-8,y+3,'cream'); c.line(x-8,y+3,x-16,y+5,'cream'); c.text('small','EVIDENCE',x+24,y+4,'brown'); c.text('type',t,x+24,y+12,'black'); },
  talk(){const c=new Canvas(W,H);A.list(c,'TO DO',[{t:T.obj}]);A.card(c,'Todd');A.photo(c,FACE.u_normal,20,229);wrap('type',T.line,440).forEach((s,i)=>c.text('type',s,102,259+i*13,'black'));A.next(c,548,305);return over(BG.store,c);},
  choice(){const c=new Canvas(W,H);A.list(c,'TO DO',[{t:T.obj}]);A.card(c,'Todd');A.photo(c,FACE.u_normal,20,229);T.opts.forEach((s,i)=>{const y=259+i*13+(i?0:0);if(i===1){const w=width('type',s);const r=rng(3);for(let j=-2;j<9;j++)c.rect(110-Math.floor(r()*3)-2,y+j,w+6+Math.floor(r()*5),1,'butter');c.stamp(['..#...','..##..','#####.','######','#####.','..##..','..#...'],99,y,{'#':'red'});}c.text('type',s,110,y,i===1?'black':'grey_dark');});return over(BG.store,c);},
  think(){const c=new Canvas(W,H);A.tag(c,T.note,W/2,26);const x=14,y=238,w=548,h=78;shadow(c,x+2,y+3,w,h);A.carbon(c,x,y,w,h);A.photo(c,FACE.c_tired,20,229,'indigo');wrap('typeital',T.think,440).forEach((s,i)=>c.text('typeital',s,102,259+i*13,'mint'));A.next(c,548,305,'butter');return over(BG.flat,c);},
  walk(){const c=new Canvas(W,H);A.list(c,'TO DO',[{t:T.go}]);A.sticker(c,'E',T.prompt,288,206);return over(BG.street,c);},
  pause(){const c=new Canvas(W,H);c.rect(0,0,W,H,'night',.62);const x=182,y=84,w=212,h=156;shadow(c,x+4,y+5,w,h,.5);c.rect(x+10,y-13,84,16,'tan');c.frame(x+10,y-13,84,16,'black');c.rect(x,y,w,h,'tan');c.frame(x,y,w,h,'black');c.rect(x+11,y,82,1,'tan');c.rect(x+1,y+1,w-2,1,'sand');c.rect(x+1,y+h-3,w-2,2,'wood');c.text('type','PAUSED',x+30,y-8,'black');
    A.sheet(c,x+14,y+16,w-28,h-32);A.clip(c,x+w-40,y+9);c.text('type','Dullsville',x+26,y+27,'red');c.rect(x+15,y+40,w-31,1,'red');['Resume','Controls','Quit game'].forEach((s,i)=>{const yy=y+56+i*24;if(i===0){const r=rng(5);for(let j=-3;j<11;j++)c.rect(x+37-Math.floor(r()*3),yy+j,96+Math.floor(r()*5),1,'butter');c.stamp(['..#...','..##..','#####.','######','#####.','..##..','..#...'],x+26,yy,{'#':'red'});}c.text('type',s,x+42,yy,i===0?'black':'slate');c.rect(x+15,yy+14,w-31,1,'silver',.55);});return over(BG.store,c);},
  kit(){const c=new Canvas(W,H);const o=(x,y,s)=>c.text('small',s,x,y,'silver');
    o(16,12,'TYPE');c.text('type','ABCDEFGHIJKLMNOPQRSTUVWXYZ',16,24,'cream');c.text('type','abcdefghijklmnopqrstuvwxyz 0123456789 ?!.,:',16,38,'cream');c.text('typeital','Italic for what Todd is thinking',16,52,'butter');
    o(16,76,'COLOURS');['cream','sand','butter','tan','red','brown','navy','black'].forEach((k,i)=>{c.rect(16+i*28,86,26,18,k);c.frame(16+i*28,86,26,18,'slate');});
    o(16,120,'LONGER LISTS TICK OFF');c.rect(16,130,1,1,'black');A.list(c,'CLOSING UP',[{t:'Count the till',done:1},{t:'Mop up the spill by the fridges'},{t:'Pull the blinds down'}],206,130,190);
    o(230,120,'FINDING A CLUE');A.tag(c,T.note,326,134);o(230,176,'PROMPTS');A.sticker(c,'E','Talk',254,188);A.sticker(c,'F','Inspect',317,188);A.sticker(c,'E','Take the mop',400,188);
    o(230,222,'THOUGHTS: CARBON COPY');A.carbon(c,230,232,200,46);c.text('typeital','Look first. Talk second.',240,253,'mint');o(16,222,'SPEECH: INDEX CARD');A.sheet(c,16,232,190,46);c.rect(17,248,187,1,'red');c.rect(17,262,187,1,'silver',.55);c.text('type','WOMAN',26,237,'red');c.text('type','I bought it here. Last week.',26,253,'black');
    A.photo(c,FACE.u_surprised,476,24);o(476,110,'SPEAKER PHOTO');A.photo(c,FACE.c_angry,476,140,'indigo');return over('plum_dark',c);},
};

// ==== B. Town signs ==============================================================================
const B = {
  plate(c,x,y,w,h,fill='navy',line='cream',bolts=true) { shadow(c,x+1,y+3,w,h); const cut=j=>j===0||j===h-1?3:j===1||j===h-2?1:(j===2||j===h-3)?1:0; for(let j=0;j<h;j++){const k=cut(j);c.rect(x+k,y+j,w-2*k,1,fill);} // outline
    c.rect(x+3,y,w-6,1,'black');c.rect(x+3,y+h-1,w-6,1,'black');c.rect(x,y+3,1,h-6,'black');c.rect(x+w-1,y+3,1,h-6,'black');[[1,1],[2,1],[1,2]].forEach(([a,b])=>{c.set(x+a,y+b,'black');c.set(x+w-1-a,y+b,'black');c.set(x+a,y+h-1-b,'black');c.set(x+w-1-a,y+h-1-b,'black');});
    if(line){c.rect(x+5,y+3,w-10,1,line);c.rect(x+5,y+h-4,w-10,1,line);c.rect(x+3,y+5,1,h-10,line);c.rect(x+w-4,y+5,1,h-10,line);c.set(x+4,y+4,line);c.set(x+w-5,y+4,line);c.set(x+4,y+h-5,line);c.set(x+w-5,y+h-5,line);}
    if(bolts&&w>60&&h>40)[[8,8],[w-9,8],[8,h-9],[w-9,h-9]].forEach(([a,b])=>{c.disc(x+a,y+b,2,'black');c.disc(x+a,y+b,1.2,'silver');}); },
  small(c,x,y,w,h,fill,edge='black'){shadow(c,x+1,y+2,w,h);c.rect(x+1,y,w-2,h,fill);c.rect(x,y+1,w,h-2,fill);c.rect(x+1,y,w-2,1,edge);c.rect(x+1,y+h-1,w-2,1,edge);c.rect(x,y+1,1,h-2,edge);c.rect(x+w-1,y+1,1,h-2,edge);},
  nameplate(c,s,x,y){const w=width('bold',s)+18;B.small(c,x,y,w,19,'cream');c.frame(x+2,y+2,w-4,15,'black');c.text('bold',s,x+9,y+6,'black');return w;},
  face(c,f,x,y,bg='teal'){c.rect(x+1,y,66,68,'cream');c.rect(x,y+1,68,66,'cream');c.rect(x+2,y+2,64,64,bg);c.img(f,x+2,y+2);},
  key(c,k,x,y){const w=width('small',k)+8;c.rect(x+1,y,w-2,11,'cream');c.rect(x,y+1,w,9,'cream');c.text('small',k,x+4,y+3,'black');return x+w;},
  finger(c,s,x,y,on,w){const h=17;const f=on?'cream':'navy',e='black';for(let j=0;j<h;j++){const p=Math.min(j,h-1-j);c.rect(x+1,y+j+2,w+p,1,'black',.38);}for(let j=0;j<h;j++){const p=Math.min(j,h-1-j);c.rect(x,y+j,w+p,1,f);c.set(x,y+j,e);c.set(x+w+p,y+j,e);if(j>1&&j<h-2)c.set(x+w+p-2,y+j,on?'red':'grey');}c.rect(x,y,w,1,e);c.rect(x,y+h-1,w,1,e);c.rect(x+2,y+2,w-1,1,on?'red':'grey');c.rect(x+2,y+h-3,w-1,1,on?'red':'grey');c.text('reg',s,x+8,y+5,on?'black':'cream');},
  objective(c,t,right=570,y=6){const l=wrap('reg',t,190),w=Math.max(...l.map(s=>width('reg',s)))+36,h=Math.max(25,l.length*11+12),x=right-w;B.small(c,x,y,w,h,'navy');c.frame(x+2,y+2,w-4,h-4,'grey');for(let j=-8;j<=8;j++)c.rect(x+15-(8-Math.abs(j)),y+Math.floor(h/2)+j,2*(8-Math.abs(j))+1,1,'black');for(let j=-7;j<=7;j++)c.rect(x+15-(7-Math.abs(j)),y+Math.floor(h/2)+j,2*(7-Math.abs(j))+1,1,'butter');c.rect(x+14,y+Math.floor(h/2)-4,2,5,'black');c.rect(x+14,y+Math.floor(h/2)+3,2,2,'black');l.forEach((s,i)=>c.text('reg',s,x+28,y+Math.floor((h-l.length*11)/2)+2+i*11,'cream'));},
  prompt(c,k,t,cx,y){const w=width('reg',t)+width('small',k)+8+18,x=Math.round(cx-w/2);B.small(c,x,y,w,19,'navy');c.frame(x+2,y+2,w-4,15,'grey');const n=B.key(c,k,x+5,y+4);c.text('reg',t,n+5,y+6,'cream');},
  notice(c,t,cx,y){const w=width('bold',t)+34,x=Math.round(cx-w/2);B.small(c,x,y,w,21,'moss');c.frame(x+2,y+2,w-4,17,'mint');c.line(x+9,y+10,x+12,y+13,'cream');c.line(x+12,y+13,x+18,y+7,'cream');c.line(x+9,y+11,x+12,y+14,'cream');c.line(x+12,y+14,x+18,y+8,'cream');c.text('bold',t,x+25,y+7,'cream');},
  next(c,x,y){c.stamp(['##.....','.##....','..##...','...##..','..##...','.##....','##.....'],x,y,{'#':'butter'});},
  talk(){const c=new Canvas(W,H);B.objective(c,T.obj);B.plate(c,14,236,548,80);B.face(c,FACE.u_normal,28,242);wrap('reg',T.line,420).forEach((s,i)=>c.text('reg',s,110,257+i*12,'cream'));B.nameplate(c,'Todd',104,226);B.next(c,542,298);return over(BG.store,c);},
  choice(){const c=new Canvas(W,H);B.objective(c,T.obj);B.plate(c,14,236,88,80,'navy','cream',false);B.face(c,FACE.u_normal,24,242);c.rect(116,232,7,92,'black');c.rect(117,232,5,92,'grey');c.rect(118,232,1,92,'silver');c.rect(115,229,9,4,'black');c.rect(116,230,7,2,'silver');T.opts.forEach((s,i)=>B.finger(c,s,i===1?112:108,240+i*25,i===1,width('reg',s)+20));return over(BG.store,c);},
  think(){const c=new Canvas(W,H);B.notice(c,T.note,W/2,28);B.plate(c,14,236,548,80,'black',null,false);for(let i=20;i<556;i+=8){c.rect(i,239,4,1,'mint');c.rect(i,312,4,1,'mint');}for(let j=242;j<310;j+=8){c.rect(17,j,1,4,'mint');c.rect(558,j,1,4,'mint');}B.face(c,FACE.c_tired,28,242,'indigo');wrap('ital',T.think,420).forEach((s,i)=>c.text('ital',s,110,250+i*12,'mint'));B.next(c,542,298);return over(BG.flat,c);},
  walk(){const c=new Canvas(W,H);B.objective(c,T.go);B.prompt(c,'E',T.prompt,288,206);return over(BG.street,c);},
  pause(){const c=new Canvas(W,H);c.rect(0,0,W,H,'night',.62);c.rect(214,150,7,174,'black');c.rect(215,150,5,174,'grey');c.rect(216,150,1,174,'silver');c.rect(355,150,7,174,'black');c.rect(356,150,5,174,'grey');c.rect(357,150,1,174,'silver');B.plate(c,178,70,220,152);c.rect(186,78,204,30,'cream');c.text('bold','Dullsville',198,84,'black');c.text('small','PAUSED',198,97,'red');
    ['Resume','Controls','Quit game'].forEach((s,i)=>{const y=122+i*29;B.finger(c,s,198,y,i===0,142);});return over(BG.store,c);},
  kit(){const c=new Canvas(W,H);const o=(x,y,s)=>c.text('small',s,x,y,'silver');o(16,12,'TYPE');c.text('bold','ABCDEFGHIJKLMNOPQRSTUVWXYZ',16,24,'cream');c.text('reg','abcdefghijklmnopqrstuvwxyz 0123456789 ?!.,:',16,38,'cream');c.text('ital','Italic for what Todd is thinking',16,52,'mint');
    o(16,76,'COLOURS');['navy','cream','grey','butter','red','moss','mint','black'].forEach((k,i)=>{c.rect(16+i*28,86,26,18,k);c.frame(16+i*28,86,26,18,'slate');});
    o(16,120,'LONGER LISTS');B.small(c,16,130,190,66,'navy');c.frame(18,132,186,62,'grey');c.text('bold','CLOSING UP',26,138,'butter');[['Count the till',1],['Mop up the spill',0],['Pull the blinds down',0]].forEach(([s,d],i)=>{c.text('reg',s,40,152+i*13,d?'grey':'cream');c.frame(26,152+i*13,8,8,d?'grey':'cream');if(d)c.rect(28,154+i*13,4,4,'grey');});
    o(230,120,'FINDING A CLUE');B.notice(c,T.note,326,132);o(230,176,'PROMPTS');B.prompt(c,'E','Talk',256,188);B.prompt(c,'F','Inspect',324,188);B.prompt(c,'E','Take the mop',414,188);o(230,222,'CHOICES');B.finger(c,'This way',230,234,true,80);B.finger(c,'Not this way',230,258,false,90);
    B.face(c,FACE.u_surprised,480,24);o(480,98,'SPEAKER');B.nameplate(c,'Rookie',470,124);B.nameplate(c,'Woman',470,150);return over('plum_dark',c);},
};

// ==== C. Blinds ==================================================================================
const C = {
  // black slats closing towards the bottom; the game shows through the gaps
  slats(c,x,y,w,h){let yy=y;for(const [s,g] of [[2,7],[4,5],[6,3],[8,2]]){c.rect(x,yy,w,s,'night',.95);yy+=s+g;}c.rect(x,yy,w,y+h-yy,'night',.95);},
  light(c,x,y,w,h,col,p=6){for(let j=0;j<h;j+=p){const s=Math.floor(j/3);c.rect(x+Math.floor((h-j)/4),y+j,w,p-2,col);}},
  face(c,f,x,y,col='butter'){C.light(c,x-6,y+6,58,56,col);c.img(f,x,y);},
  key(c,k,x,y,lit){const w=width('small',k)+6;c.rect(x,y,w,11,lit?'black':'butter');c.text('small',k,x+3,y+3,lit?'butter':'black');return x+w;},
  objective(c,t,right=576,y=8){const l=wrap('reg',t,200);const w=Math.max(...l.map(s=>width('reg',s)))+30;l.forEach((s,i)=>{const yy=y+i*15;c.rect(right-w,yy,w,13,'night',.93);c.text('reg',s,right-w+18,yy+3,'cream');});c.rect(right-w+7,y+4,4,5,'red');},
  prompt(c,k,t,cx,y){const w=width('reg',t)+width('small',k)+6+18,x=Math.round(cx-w/2);c.rect(x,y,w,17,'night',.95);const n=C.key(c,k,x+4,y+3);c.text('reg',t,n+6,y+5,'cream');},
  notice(c,t,y){c.rect(0,y,W,17,'night',.95);c.rect(0,y+19,W,2,'night',.95);c.rect(0,y-4,W,2,'night',.95);const w=width('reg',t),x=Math.round((W-w)/2);c.rect(x-14,y,w+28,17,'butter');c.text('reg',t,x,y+5,'black');},
  next(c,x,y){c.rect(x,y,7,2,'butter');c.rect(x+1,y+3,5,1,'butter');c.rect(x+2,y+5,3,1,'butter');},
  talk(){const c=new Canvas(W,H);C.objective(c,T.obj);C.slats(c,0,206,W,118);C.face(c,FACE.u_normal,30,260);c.text('tall','Todd',116,250,'butter');wrap('reg',T.line,410).forEach((s,i)=>c.text('reg',s,116,270+i*13,'cream'));C.next(c,552,306);return over(BG.store,c);},
  choice(){const c=new Canvas(W,H);C.objective(c,T.obj);C.slats(c,0,206,W,118);C.face(c,FACE.u_normal,30,260);T.opts.forEach((s,i)=>{const y=258+i*19;if(i===1){c.rect(108,y-4,W-108,17,'butter');}c.text('reg',s,116,y+1,i===1?'black':'silver');});return over(BG.store,c);},
  think(){const c=new Canvas(W,H);C.notice(c,T.note,30);C.slats(c,0,206,W,118);C.face(c,FACE.c_tired,30,260,'indigo');wrap('ital',T.think,410).forEach((s,i)=>c.text('ital',s,116,266+i*13,'mint'));C.next(c,552,306);return over(BG.flat,c);},
  walk(){const c=new Canvas(W,H);C.objective(c,T.go);C.prompt(c,'E',T.prompt,288,206);return over(BG.street,c);},
  pause(){const c=new Canvas(W,H);for(let y=0;y<H;y+=18)c.rect(0,y,W,15,'night',.96);for(let y=15;y<H;y+=18)c.rect(0,y,W,3,'night',.45);c.text('tall','Paused',64,110,'butter');['Resume','Controls','Quit game'].forEach((s,i)=>{const y=144+i*18;if(i===0)c.rect(0,y,W,15,'butter');c.text('reg',s,64,y+4,i===0?'black':'silver');});return over(BG.store,c);},
  kit(){const c=new Canvas(W,H);const o=(x,y,s)=>c.text('small',s,x,y,'silver');o(16,12,'TYPE');c.text('tall','ABCDEFGHIJKLMNOPQRSTUVWXYZ',16,22,'butter');c.text('reg','abcdefghijklmnopqrstuvwxyz 0123456789 ?!.,:',16,38,'cream');c.text('ital','Italic for what Todd is thinking',16,52,'mint');
    o(16,76,'COLOURS');['night','butter','cream','silver','mint','red'].forEach((k,i)=>{c.rect(16+i*28,86,26,18,k);c.frame(16+i*28,86,26,18,'slate');});
    o(16,120,'LONGER LISTS');[['CLOSING UP','butter'],['Count the till','grey'],['Mop up the spill','cream'],['Pull the blinds down','cream']].forEach(([s,k],i)=>{c.rect(16,130+i*15,170,13,'night');c.text(i?'reg':'small',s,34,(i?133:134)+i*15,k);if(i===1)c.rect(33,137+15,width('reg',s)+2,1,'grey');if(i>1)c.rect(23,134+i*15,4,5,'red');});
    o(230,120,'FINDING A CLUE');c.rect(230,132,210,17,'night');c.rect(230,151,210,2,'night');c.rect(230,128,210,2,'night');c.rect(262,132,width('reg',T.note)+28,17,'butter');c.text('reg',T.note,276,137,'black');o(230,176,'PROMPTS');C.prompt(c,'E','Talk',254,188);C.prompt(c,'F','Inspect',318,188);C.prompt(c,'E','Take the mop',404,188);
    o(230,222,'FADES: THE BLINDS CLOSE');[4,8,12,14].forEach((s,i)=>{for(let y=0;y<56;y+=14){c.rect(230+i*54,234+y,48,14,'teal');c.rect(230+i*54,234+y+14-s,48,s,'night');}});
    C.face(c,FACE.u_surprised,488,24);C.face(c,FACE.c_angry,488,120,'indigo');return over('plum_dark',c);},
};
module.exports = { A, B, C, T, FACE, BG };
if (require.main !== module) return;
const pick = process.argv[2]; const all = { paper: A, signs: B, blinds: C }; const S = all[pick];
const ims = ['talk','choice','think','walk','pause','kit'].map(k => { const m = S[k](); writePng(`out/${pick}_${k}.png`, m); return m; });
writePng(`out/${pick}_sheet.png`, sheet(ims, 2, 24, 'black')); console.log(pick, 'ok');
