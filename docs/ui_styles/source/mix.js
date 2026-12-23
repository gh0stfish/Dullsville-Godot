// The mix: Paper trail in front, Blinds behind. Paper is what you read; the blinds are the light
// that falls on it and the dark that closes behind it.
const L=require('./lib.js'),{Canvas,width,wrap,rng,readPng,writePng,over,sheet,rgb}=L,{A,T,FACE,BG}=require('./styles.js');
const mixc=(a,b,t)=>rgb(a).map((v,i)=>Math.round(v*(1-t)+rgb(b)[i]*t));
// SHADE: paper out of the light (menus, choices, night).
const SHADE=mixc('cream','silver',.62),EDGE='grey';
const W=576,H=324,KETTLE=readPng('../shots/kettle.png');
const M={
  // blinds over an area: `shut` 0..1, slats `p` tall
  blinds(c,shut,x=0,y=0,w=W,h=H,p=18,a=.96,dim=0){if(dim)c.rect(x,y,w,h,'night',dim);const s=Math.round(p*shut);for(let j=0;j<h;j+=p){c.rect(x,y+j,w,Math.min(s,h-j),'night',a);if(s<p&&s>2)c.rect(x,y+j+s-1,w,1,'plum_dark',.9);}},
  // the slats that close up behind a dialogue card
  desk(c,top=200){let y=top;for(const [s,g] of [[2,7],[4,5],[6,3],[8,2]]){c.rect(0,y,W,s,'night',.95);y+=s+g;}c.rect(0,y,W,H-y,'night',.95);},
  // slatted light: recolours paper between the bands. map {from: to}
  slatted(c,x,y,w,h,map,{p=17,on=10,slope=9,off=0}={}){const m=Object.entries(map).map(([a,b])=>[rgb(a),rgb(b)]);
    for(let j=y;j<y+h;j++)for(let i=x;i<x+w;i++){if(i<0||j<0||i>=W||j>=H)continue;const k=(j*W+i)*4;const v=(((j+Math.floor(i/slope)+off)%p)+p)%p;if(v<on)continue;for(const [f,t] of m)if(Math.abs(c.d[k]-f[0])<2&&Math.abs(c.d[k+1]-f[1])<2&&Math.abs(c.d[k+2]-f[2])<2&&c.d[k+3]>.99){[c.d[k],c.d[k+1],c.d[k+2]]=t;break;}}},
  photo(c,face,x,y,night){const dark=night?'black':'plum_dark',lit=night?'indigo':'butter';c.rect(x+2,y+3,72,78,'black',.5);c.rect(x,y,72,78,'cream');c.frame(x,y,72,78,'black');c.rect(x+1,y+76,70,1,'sand');c.rect(x+70,y+1,1,76,'sand');c.rect(x+4,y+4,64,64,dark);
    for(let j=0;j<64;j++)for(let i=0;i<64;i++){if(j%7<4&&i>=9-Math.floor(j/7)&&i<63-Math.floor(j/7))c.set(x+4+i,y+4+j,lit);}c.img(face,x+4,y+4);A.clip(c,x+8,y-5);},
  card(c,name,shade){const x=14,y=238,w=548,h=78;A.sheet(c,x,y,w,h,shade?SHADE:'cream',shade?EDGE:'sand');c.rect(x+1,y+16,w-3,1,'red');for(let r=y+30;r<y+h-4;r+=13)c.rect(x+1,r,w-3,1,'grey',.35);c.text('type',name.toUpperCase(),102,y+5,'brown');},
  talk(){const c=new Canvas(W,H);A.list(c,'TO DO',[{t:T.obj}]);M.desk(c);M.card(c,'Todd');M.photo(c,FACE.u_normal,20,229);wrap('type',T.line,440).forEach((s,i)=>c.text('type',s,102,259+i*13,'black'));A.next(c,548,305);return over(BG.store,c);},
  choice(){const c=new Canvas(W,H);A.list(c,'TO DO',[{t:T.obj}]);M.desk(c);M.card(c,'Todd',true);const y=259+13;for(let j=-3;j<10;j++){const x0=98-Math.floor((j+3)/3);c.rect(x0,y+j,560-x0,1,'butter');}c.rect(97,y-5,463,1,'butter',.55);c.rect(93,y+11,467,1,'butter',.55);
    M.photo(c,FACE.u_normal,20,229);T.opts.forEach((s,i)=>{const yy=259+i*13;if(i===1)c.stamp(['..#...','..##..','#####.','######','#####.','..##..','..#...'],100,yy,{'#':'red'});c.text('type',s,112,yy,i===1?'black':'slate');});return over(BG.store,c);},
  think(){const c=new Canvas(W,H);A.tag(c,T.note,W/2,26);M.desk(c);const x=14,y=238,w=548,h=78;A.carbon(c,x,y,w,h);for(let r=y+30;r<y+h-3;r+=13)c.rect(x+1,r,w-3,1,'mauve',.6);M.photo(c,FACE.c_tired,20,229,true);wrap('typeital',T.think,440).forEach((s,i)=>c.text('typeital',s,102,259+i*13,'mint'));A.next(c,548,305,'butter');return over(BG.flat,c);},
  walk(){const c=new Canvas(W,H);A.list(c,'TO DO',[{t:T.go}]);M.slatted(c,360,6,212,60,{cream:SHADE,sand:EDGE},{p:1,on:0});A.sticker(c,'E',T.prompt,288,206);return over(BG.street,c);},
  strip(c,items,cy){const gap=14,ws=items.map(([k,t])=>k.reduce((a,q)=>a+width('small',q)+6+2,0)+3+width('type',t)),w=ws.reduce((a,b)=>a+b,0)+gap*(items.length-1)+20,x=Math.round((W-w)/2);A.sheet(c,x,cy,w,21);let xx=x+10;items.forEach(([k,t],i)=>{for(const q of k)xx=A.key(c,q,xx,cy+5)+2;c.text('type',t,xx+3,cy+7,'black');xx+=3+width('type',t)+gap;});},
  inspect(){const c=new Canvas(W,H);M.blinds(c,.78,0,0,W,H,18,.96,.62);c.img(KETTLE,0,-14);A.sticker(c,'E','Price sticker',330,210);M.strip(c,[[['DRAG'],'turn'],[['WHEEL'],'closer'],[['CLICK'],'look'],[['ESC'],'put it down']],288);return over(BG.store,c);},
  pause(){const c=new Canvas(W,H);M.blinds(c,.84,0,0,W,H,18,.96,.5);const x=182,y=84,w=212,h=156;c.rect(x+4,y+5,w,h,'black',.7);c.rect(x+10,y-13,84,16,'tan');c.frame(x+10,y-13,84,16,'black');c.rect(x,y,w,h,'tan');c.frame(x,y,w,h,'black');c.rect(x+11,y,82,1,'tan');c.rect(x+1,y+1,w-2,1,'sand');c.rect(x+1,y+h-3,w-2,2,'wood');c.text('type','PAUSED',x+30,y-8,'black');
    A.sheet(c,x+14,y+16,w-28,h-32,SHADE,EDGE);A.clip(c,x+w-40,y+9);c.text('type','Dullsville',x+26,y+27,'brown');c.rect(x+15,y+40,w-31,1,'red');['Resume','Controls','Quit game'].forEach((s,i)=>{const yy=y+56+i*24;c.rect(x+15,yy+14,w-31,1,'grey',.35);if(i===0){c.rect(x+15,yy-4,w-31,15,'butter');c.rect(x+15,yy-6,w-31,1,'butter',.55);c.rect(x+15,yy+12,w-31,1,'butter',.55);c.stamp(['..#...','..##..','#####.','######','#####.','..##..','..#...'],x+26,yy,{'#':'red'});}c.text('type',s,x+42,yy,i===0?'black':'slate');});return over(BG.store,c);},
  change(){const c=new Canvas(W,H);M.blinds(c,.9,0,0,W,H,18,1);const t='That evening. Closing time.',w=width('type',t)+44,x=Math.round((W-w)/2),y=146;A.sheet(c,x,y,w,31);c.text('type',t,x+22,y+12,'black');return over(BG.store,c);},
  kit(){const c=new Canvas(W,H);const o=(x,y,s)=>c.text('small',s,x,y,'silver');o(16,12,'TYPE');c.text('type','ABCDEFGHIJKLMNOPQRSTUVWXYZ',16,24,'cream');c.text('type','abcdefghijklmnopqrstuvwxyz 0123456789 ?!.,:',16,38,'cream');c.text('typeital','Italic for what Todd is thinking',16,52,'mint');
    o(16,76,'COLOURS');['cream','sand','butter','tan','red','brown','navy','indigo','night'].forEach((k,i)=>{c.rect(16+i*28,86,26,18,k);c.frame(16+i*28,86,26,18,'slate');});
    o(16,120,'LONGER LISTS TICK OFF');A.list(c,'CLOSING UP',[{t:'Count the till',done:1},{t:'Mop up the spill by the fridges'},{t:'Pull the blinds down'}],206,130,190);
    o(230,120,'FINDING A CLUE');A.tag(c,T.note,326,134);o(230,176,'PROMPTS');A.sticker(c,'E','Talk',254,188);A.sticker(c,'F','Inspect',317,188);A.sticker(c,'E','Take the mop',400,188);
    o(16,222,'PICKED ANSWER: THE LIGHT FALLS ON IT');A.sheet(c,16,232,190,46,SHADE,EDGE);c.text('type','Not this one.',34,238,'slate');c.rect(17,248,187,13,'butter');c.rect(17,246,187,1,'butter',.55);c.rect(17,262,187,1,'butter',.55);c.stamp(['..#...','..##..','#####.','######','#####.','..##..','..#...'],23,251,{'#':'red'});c.text('type','This one.',34,251,'black');c.text('type','Or this one.',34,265,'slate');
    o(230,222,'SCENE CHANGE: THE BLINDS CLOSE');[.25,.5,.8,1].forEach((s,i)=>{const x=230+i*56;c.rect(x,232,50,46,'teal');c.rect(x,232+26,50,20,'sand');for(let j=0;j<46;j+=12)c.rect(x,232+j,50,Math.min(Math.round(12*s),46-j),'night');c.frame(x-1,231,52,48,'black');});
    M.photo(c,FACE.u_surprised,476,24);o(476,110,'DAY LIGHT');M.photo(c,FACE.c_angry,476,136,true);o(476,222,'NIGHT LIGHT');return over('plum_dark',c);},
};
const ims=['talk','choice','think','walk','inspect','pause','change','kit'].map(k=>{const m=M[k]();writePng(`out/mix_${k}.png`,m);return m;});
writePng('out/mix_sheet.png',sheet(ims,2,24,'black'));console.log('ok');
