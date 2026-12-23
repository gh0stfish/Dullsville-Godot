// White Paper trail in a dark room: white pages under one lamp, black ink, faded photos.
const L=require('./lib.js'),{Canvas,width,wrap,rng,readPng,writePng,over,sheet,rgb}=L,{T,FACE,BG}=require('./styles.js');
const mix=(a,b,t)=>{const p=rgb(a),q=rgb(b);return p.map((v,i)=>Math.round(v*(1-t)+q[i]*t));};
const W=576,H=324,KETTLE=readPng('../shots/kettle.png');
const PAGE=mix('cream','silver',.08),DUSK=mix(mix('cream','silver',.5),'navy',.05),LIP=mix(PAGE,'grey',.45);
const INK='black',FADED=mix('grey_dark','black',.12),ROSE=mix('red','black',.2),COLD=mix('navy','black',.35),KRAFT=mix('brown','black',.5),TAG=mix('tan','brown',.28),LAMP=mix(PAGE,'tan',.5);
const lum=c=>{const f=rgb(c).map(v=>{v/=255;return v<=.03928?v/12.92:((v+.055)/1.055)**2.4;});return .2126*f[0]+.7152*f[1]+.0722*f[2];};
const con=(a,b)=>{const [x,y]=[lum(a),lum(b)].sort((p,q)=>q-p);return ((x+.05)/(y+.05)).toFixed(1);};
// The game behind: colour drained, dimmed, darker at the edges.
function grade(bg,{sat=1,dim=1,tint='indigo',ta=0,vig=0}={}){const o={w:bg.w,h:bg.h,d:Buffer.from(bg.d)},t=rgb(tint);
  for(let y=0;y<o.h;y++)for(let x=0;x<o.w;x++){const i=(y*o.w+x)*4,g=.3*o.d[i]+.59*o.d[i+1]+.11*o.d[i+2],dx=(x/o.w-.5)*2,dy=(y/o.h-.45)*2,v=1-vig*Math.min(1,Math.max(0,(dx*dx+dy*dy)*.62-.12));
    for(let n=0;n<3;n++){let c=g+(o.d[i+n]-g)*sat;c=c*(1-ta)+(t[n]*g/120)*ta;o.d[i+n]=Math.max(0,Math.min(255,Math.round(c*dim*v)));}}return o;}
const BAY=[[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]];
function falloff(c,x,y,w,h,[cx,cy,rx,ry],deep=.36){const keep=c.d;for(let j=y;j<y+h;j++)for(let i=x;i<x+w;i++){if(i<0||j<0||i>=W||j>=H)continue;const k=(j*W+i)*4;if(keep[k+3]<.99||keep[k]<60)continue;const d=Math.hypot((i-cx)/rx,(j-cy)/ry),v=Math.min(1,Math.max(0,(d-.5)/.9)),q=Math.min(1,Math.floor(v*14+BAY[j&3][i&3]/16)/14),m=1-deep*q;keep[k]*=m;keep[k+1]*=m;keep[k+2]*=m*(1+.05*q);}}
const LINES=(()=>{const f=require('fs'),d='C:/Users/obiuw/Documents/dullsville/data/dialogue/',out=[];const go=o=>{if(Array.isArray(o)){if(o.length>=2&&o.length<=3&&o.every(v=>typeof v==='string')&&/^[a-z_]+$/.test(o[0]))out.push({who:o[0],t:o[1]});else o.forEach(go);}else if(o&&typeof o==='object')Object.values(o).forEach(go);};f.readdirSync(d).filter(n=>n.endsWith('.json')).forEach(n=>go(JSON.parse(f.readFileSync(d+n,'utf8'))));return out;})();
const LONG=LINES.filter(l=>l.who!=='thought').sort((a,b)=>b.t.length-a.t.length)[0],LTH=LINES.filter(l=>l.who==='thought').sort((a,b)=>b.t.length-a.t.length)[0];
const D={
  // a page: worn edge, paper fibres, a fold, faint rules
  page(c,x,y,w,h,{fill=PAGE,seed=1,torn='',rules=0,ear=0,ring=null,lit=null,deep=.36}={}){const r=rng(seed),top=[],bot=[];for(let i=0;i<w;i++){top.push(torn.includes('t')?[0,1,1,2,1,0,1,2,3,2,1,1][(i+Math.floor(r()*3))%12]:0);bot.push(torn.includes('b')?[0,1,2,1,1,2,3,2,1,0,1,1][(i+Math.floor(r()*3))%12]:0);}
    for(let i=0;i<w;i++)c.rect(x+i+2,y+top[i]+3,1,h-top[i]-bot[i],'night',.6);
    for(let i=0;i<w;i++){const a=y+top[i],b=y+h-1-bot[i];for(let j=a;j<=b;j++)c.set(x+i,j,fill);
      if(torn.includes('t')){c.set(x+i,a,LIP);if(r()<.5)c.set(x+i,a+1,mix(fill,'grey',.18));}else c.set(x+i,a+1,r()<.8?mix(fill,'grey',.22):fill);c.set(x+i,a-(torn.includes('t')?1:0),'night');c.set(x+i,b,'night');if(torn.includes('b'))c.set(x+i,b-1,LIP);}
    for(let q=0;q<w*h/420;q++){const L0=2+Math.floor(r()*4),i=4+Math.floor(r()*(w-12-L0)),j=5+Math.floor(r()*(h-11)),k=mix(fill,r()<.6?'grey':'night',r()*.04+.03);for(let z=0;z<L0;z++)c.set(x+i+z,y+j+(z>2&&q%3===0?1:0),k);}
    c.rect(x,y+3,1,h-6,'night');c.rect(x+w-1,y+3,1,h-6,'night');
    if(rules)for(let q=rules;q<h-4;q+=13)c.rect(x+1,y+q,w-2,1,mix(fill,'grey',.16));
    if(ear){for(let j=0;j<=ear;j++)for(let i=0;i<=ear;i++){const px=x+w-1-ear+i,py=y+j;if(i>j){const k=((py)*W+px)*4;[c.d[k],c.d[k+1],c.d[k+2]]=rgb('night');c.d[k+3]=.86;}else c.set(px,py,i===j||i===0||j===ear?(i===j?'night':mix(fill,'night',.5)):mix(fill,'grey',.3));}}
    if(ring){const [cx,cy,R]=ring;for(let j=cy-R;j<=cy+R;j++)for(let i=cx-R;i<=cx+R;i++){const d=Math.hypot(i-cx,j-cy);if(d<=R&&d>R-1.9&&i>x&&i<x+w-1&&j>y+1&&j<y+h-1&&Math.abs(Math.atan2(j-cy,i-cx)+1.9)>.55&&r()<.88)c.set(i,j,'brown',.4);}}
    falloff(c,x,y,w,h,lit||[x+w*.4,y+h*.45,w*.62,h*1.1],lit?deep:.2);},
  // a faded photo held by album corners, dusk behind the face
  photo(c,face,x,y,back='black'){c.rect(x+2,y+3,72,78,'night',.55);c.rect(x,y,72,78,'white');c.frame(x,y,72,78,'night');c.rect(x+1,y+76,70,1,'silver');c.rect(x+70,y+1,1,76,'silver');
    const B=[[0,0],[2,0]],bay=[[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]],ramp=[mix('navy','black',.55),mix('navy','plum_dark',.4),mix('plum_deep','plum',.25),mix('plum','red',.28),mix('wood','red',.35)];
    for(let j=0;j<64;j++)for(let i=0;i<64;i++){const v=(j/63)**1.25*(ramp.length-1),k=Math.min(ramp.length-2,Math.floor(v));c.set(x+4+i,y+4+j,(v-k)*16>bay[j&3][i&3]+.5?ramp[k+1]:ramp[k]);}
    const f={w:64,h:64,d:Buffer.from(face.d)},t=rgb('plum_deep');for(let i=0;i<4096;i++){const g=.3*f.d[i*4]+.59*f.d[i*4+1]+.11*f.d[i*4+2];for(let n=0;n<3;n++)f.d[i*4+n]=Math.round(((g+(f.d[i*4+n]-g)*.66)*.88)*.9+t[n]*.1);}c.img(f,x+4,y+4);
    const e=mix(back,'night',.35),l=mix(back,'grey',.3);for(let k=0;k<11;k++){c.rect(x-2,y-2+k,11-k,1,e);c.rect(x+63+k,y-2+k,11-k,1,e);c.rect(x-2,y+79-k,11-k,1,e);c.rect(x+63+k,y+79-k,11-k,1,e);c.set(x+8-k,y-2+k,l);c.set(x+63+k,y-2+k,l);c.set(x+8-k,y+79-k,l);c.set(x+63+k,y+79-k,l);}},
  lamp(c,x,y,w,h){const bay=[[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]];for(let j=0;j<h;j++)for(let i=0;i<w;i++){const v=(1-i/w)*1.7;if(v*16>bay[(y+j)&3][(x+i)&3]+.5)c.set(x+i,y+j,LAMP);}},
  mark(c,x,y){c.stamp(['#...','##..','###.','####','###.','##..','#...'],x,y,{'#':ROSE});},
  next(c,x,y,k=ROSE){c.stamp(['#######','.#####.','..###..','...#...'],x,y,{'#':k});},
  key(c,k,x,y){const w=width('small',k)+6;c.rect(x+1,y,w-2,11,'black');c.rect(x,y+1,w,9,'black');c.text('small',k,x+3,y+3,'cream');return x+w;},
  desk(c,top=206){for(let y=top;y<H;y++)for(let x=0;x<W;x++){const v=Math.min(1,(y-top)/46);c.set(x,y,'night',v*.93);}},
  list(c,title,items,right=568,y=8,wmax=190,seed=5){const rows=items.map(i=>({...i,l:wrap('type',i.t,wmax-26)})),w=Math.max(width('type',title)+16,...rows.flatMap(r=>r.l.map(s=>width('type',s)+28))),h=20+rows.reduce((a,r)=>a+r.l.length*11+3,0)+5,x=right-w;D.page(c,x,y,w,h,{torn:'b',seed});c.text('type',title,x+8,y+6,ROSE);let yy=y+20;
    for(const i of rows){c.frame(x+8,yy,8,8,i.done?mix(PAGE,'grey',.6):FADED);if(i.done){c.line(x+9,yy+4,x+11,yy+6,ROSE);c.line(x+11,yy+6,x+16,yy-1,ROSE);}i.l.forEach((s,k)=>{c.text('type',s,x+21,yy+k*11,i.done?mix(PAGE,'grey',.8):INK);if(i.done)c.rect(x+20,yy+k*11+4,width('type',s)+2,1,mix(PAGE,'grey',.8));});yy+=i.l.length*11+3;}},
  label(c,k,t,cx,y){const w=width('type',t)+width('small',k)+6+18,x=Math.round(cx-w/2);c.rect(x+1,y+2,w,17,'night',.5);c.rect(x+1,y,w-2,17,PAGE);c.rect(x,y+1,w,15,PAGE);c.rect(x+1,y,w-2,1,'night');c.rect(x+1,y+16,w-2,1,'night');c.rect(x,y+1,1,15,'night');c.rect(x+w-1,y+1,1,15,'night');c.rect(x+1,y+1,w-2,1,LIP);const n=D.key(c,k,x+5,y+4);c.text('type',t,n+5,y+6,INK);},
  tag(c,t,cx,y){const w=width('type',t)+44,x=Math.round(cx-w/2),h=24,cut=j=>Math.max(0,6-j,6-(h-1-j));for(let j=0;j<h;j++)c.rect(x+cut(j)+2,y+j+3,w-cut(j),1,'night',.55);const r=rng(9);for(let j=0;j<h;j++){for(let i=cut(j);i<w;i++){const n=r();c.set(x+i,y+j,j===0||j===h-1||i===w-1||i===cut(j)?'night':n<.03?mix(TAG,'sand',.3):n>.98?mix(TAG,'brown',.4):j===1?mix(TAG,'sand',.5):TAG);}}
    c.disc(x+12,y+11.5,3.4,mix('red','brown',.4));c.disc(x+12,y+11.5,1.6,'night');c.line(x+11,y+11,x-8,y+4,'cream');c.line(x-8,y+4,x-17,y+7,'cream');c.text('small','EVIDENCE',x+24,y+4,mix('brown','black',.75));c.text('type',t,x+24,y+12,INK);},
  card(c,name){D.page(c,14,238,548,78,{rules:30,ear:13,ring:[506,293,17],seed:3,lit:[215,268,350,84],deep:.34});c.rect(15,254,546,1,mix(PAGE,'red',.5));c.text('type',name.toUpperCase(),102,243,ROSE);},
  talk(){const c=new Canvas(W,H);D.list(c,'TO DO',[{t:T.obj}]);D.desk(c);D.card(c,'Todd');D.photo(c,FACE.u_normal,20,229);wrap('type',T.line,440).forEach((s,i)=>c.text('type',s,102,259+i*13,INK));D.next(c,546,305);return over(grade(BG.store,{sat:.6,dim:.52,ta:.24,vig:.7}),c);},
  long(){const c=new Canvas(W,H);D.desk(c);D.card(c,LONG.who);wrap('type',LONG.t,440).forEach((s,i)=>c.text('type',s,102,259+i*13,INK));D.next(c,546,305);return over(grade(BG.store,{sat:.6,dim:.52,ta:.24,vig:.7}),c);},
  longthink(){const c=new Canvas(W,H);D.desk(c,196);D.page(c,14,238,548,78,{fill:DUSK,torn:'t',seed:11,lit:[205,268,330,80],deep:.36});D.photo(c,FACE.c_tired,20,229);wrap('typeital',LTH.t,440).forEach((s,i)=>c.text('typeital',s,104,259+i*13,COLD));D.next(c,546,305,COLD);return over(grade(BG.flat,{sat:.42,dim:.66,ta:.3,vig:.6}),c);},
  choice(){const c=new Canvas(W,H);D.list(c,'TO DO',[{t:T.obj}]);D.desk(c);D.card(c,'Todd');D.lamp(c,97,269,440,12);D.photo(c,FACE.u_normal,20,229);T.opts.forEach((s,i)=>{const y=259+i*13;if(i===1)D.mark(c,103,y);c.text('type',s,112,y,i===1?'night':FADED);});return over(grade(BG.store,{sat:.6,dim:.52,ta:.24,vig:.7}),c);},
  think(){const c=new Canvas(W,H);D.tag(c,T.note,W/2,24);D.desk(c,196);D.page(c,14,238,548,78,{fill:DUSK,torn:'t',seed:11,lit:[205,268,330,80],deep:.36});D.photo(c,FACE.c_tired,20,229);wrap('typeital',T.think,440).forEach((s,i)=>c.text('typeital',s,104,259+i*13,COLD));D.next(c,546,305,COLD);return over(grade(BG.flat,{sat:.42,dim:.66,ta:.3,vig:.6}),c);},
  walk(){const c=new Canvas(W,H);D.list(c,'TO DO',[{t:T.go}]);D.label(c,'E',T.prompt,288,206);return over(BG.street,c);},
  strip(c,items,cy){const gap=14,ws=items.map(([k,t])=>width('small',k)+6+5+width('type',t)),w=ws.reduce((a,b)=>a+b,0)+gap*(items.length-1)+20,x=Math.round((W-w)/2);D.page(c,x,cy,w,21,{seed:21});let xx=x+10;items.forEach(([k,t])=>{xx=D.key(c,k,xx,cy+5);c.text('type',t,xx+5,cy+7,INK);xx+=5+width('type',t)+gap;});},
  inspect(){const c=new Canvas(W,H);for(let y=0;y<H;y++)for(let x=0;x<W;x++){const d=Math.hypot((x-235)/250,(y-140)/165),b=[[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]][y&3][x&3]/16,q=Math.floor((1-d)*5+b)/5;if(d<1.05&&q>0)c.set(x,y,'wood',q*.3);}c.img(KETTLE,0,-14);D.label(c,'E','Price sticker',330,210);D.strip(c,[['DRAG','turn'],['WHEEL','closer'],['CLICK','look'],['ESC','put it down']],288);return over(grade(BG.store,{sat:.3,dim:.2,ta:.4,vig:.6}),c);},
  pause(){const c=new Canvas(W,H),x=182,y=86,w=212,h=152;c.rect(x+4,y+5,w,h,'night',.6);c.rect(x+10,y-13,84,16,KRAFT);c.frame(x+10,y-13,84,16,'night');c.rect(x,y,w,h,KRAFT);c.frame(x,y,w,h,'night');c.rect(x+11,y,82,1,KRAFT);c.rect(x+1,y+1,w-2,1,mix(KRAFT,'tan',.35));c.text('type','PAUSED',x+30,y-8,'sand');D.page(c,x+13,y+15,w-26,h-29,{seed:8,ear:11});c.text('type','Dullsville',x+26,y+26,ROSE);c.rect(x+14,y+39,w-28,1,mix(PAGE,'red',.5));
    ['Resume','Controls','Quit game'].forEach((s,i)=>{const yy=y+55+i*24;if(i===0){D.lamp(c,x+14,yy-4,w-30,14);D.mark(c,x+27,yy);}c.text('type',s,x+38,yy,i===0?'night':FADED);});return over(grade(BG.store,{sat:.22,dim:.42,ta:.45,vig:.7}),c);},
  change(){const c=new Canvas(W,H);const t='That evening. Closing time.',w=width('type',t)+48,x=Math.round((W-w)/2);D.page(c,x,144,w,34,{torn:'tb',seed:31,lit:[288,160,130,34],deep:.4});c.text('type',t,x+24,157,INK);return over('night',c);},
  kit(){const c=new Canvas(W,H),o=(x,y,s)=>c.text('small',s,x,y,'grey');o(16,12,'TYPE');c.text('type','ABCDEFGHIJKLMNOPQRSTUVWXYZ',16,24,'cream');c.text('type','abcdefghijklmnopqrstuvwxyz 0123456789 ?!.,:',16,38,'cream');c.text('typeital','Italic for what Todd is thinking',16,52,'silver');
    o(16,76,'COLOURS');['white',PAGE,DUSK,LAMP,TAG,ROSE,KRAFT,COLD,INK].forEach((k,i)=>{c.rect(16+i*28,86,26,18,k);c.frame(16+i*28,86,26,18,'slate');});
    o(16,120,'LONGER LISTS TICK OFF');D.list(c,'CLOSING UP',[{t:'Count the till',done:1},{t:'Mop up the spill by the fridges'},{t:'Pull the blinds down'}],206,130,190,6);
    o(230,120,'FINDING A CLUE');D.tag(c,T.note,328,134);o(230,176,'PROMPTS');D.label(c,'E','Talk',254,188);D.label(c,'F','Inspect',317,188);D.label(c,'E','Take the mop',400,188);
    o(16,222,'SPEECH: INDEX CARD');D.page(c,16,232,190,46,{rules:30,seed:14});c.rect(17,248,188,1,mix(PAGE,'red',.5));c.text('type','WOMAN',26,237,ROSE);c.text('type','I bought it here. Last week.',26,253,INK);
    o(230,222,'THOUGHTS: TORN SCRAP');D.page(c,230,232,206,46,{fill:DUSK,torn:'t',seed:15});c.text('typeital','Look first. Talk second.',242,251,COLD);
    D.photo(c,FACE.u_surprised,476,24);o(476,110,'FADED PHOTOS');D.photo(c,FACE.c_angry,476,136);return over(mix('black','night',.4),c);},
};
const ims=['talk','choice','think','walk','inspect','pause','change','kit'].map(k=>{const m=D[k]();writePng(`out/white_${k}.png`,m);return m;});
writePng('out/white_sheet.png',sheet(ims,2,24,'black'));
console.log('contrast  speech',con(INK,PAGE),' name',con(ROSE,PAGE),' unpicked',con(FADED,PAGE),' picked',con('night',LAMP),' thought',con(COLD,DUSK),' tag',con(INK,TAG),' tag small',con(mix('brown','black',.75),TAG));

writePng('out/white_long.png',D.long());writePng('out/white_longthink.png',D.longthink());
// contrast where each real line lands: shade of the page at every text column and row
const shade=([cx,cy,rx,ry],deep,x,y)=>1-deep*Math.min(1,Math.max(0,(Math.hypot((x-cx)/rx,(y-cy)/ry)-.5)/.9));
const worst=(list,font,x0,lit,deep,ink,paper)=>{let w=99,at='',rows=0;for(const l of list)wrap(font,l.t,440).forEach((r,i)=>{rows=Math.max(rows,i+1);const x=x0+width(font,r),y=259+i*13+4,k=con(ink,rgb(paper).map(v=>v*shade(lit,deep,x,y)));if(+k<w){w=+k;at=l.t.slice(0,40);}});return w+' (max rows '+rows+', "'+at+'...")';};
console.log(LINES.length,'lines; longest',LONG.t.length,LONG.who,'/ thought',LTH.t.length);
const C=[215,268,350,84],Q=[205,268,330,80],sp=LINES.filter(l=>l.who!=='thought'),th=LINES.filter(l=>l.who==='thought');
console.log('speech worst',worst(sp,'type',102,C,.34,INK,PAGE));console.log('thought worst',worst(th,'typeital',104,Q,.36,COLD,DUSK));console.log('unpicked, if as long as speech',worst(sp,'type',112,C,.34,FADED,PAGE));
const OP=[];(function go(x){if(Array.isArray(x))x.forEach(go);else if(x&&typeof x==='object'){if(typeof x.text==='string')OP.push({t:x.text});Object.values(x).forEach(go);}})(JSON.parse(require('fs').readFileSync('C:/Users/obiuw/Documents/dullsville/data/dialogue/prologue_store.json','utf8')));console.log('unpicked, real answers',worst(OP.concat(T.opts.map(t=>({t}))),'type',112,C,.34,FADED,PAGE));
