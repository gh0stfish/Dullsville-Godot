// Mock-ups of the on-screen touch buttons, in three looks, over phone-shaped (20:9) game pictures.
// node touch.js <folder with the game pictures> <output folder>
const L=require('./lib.js'),{Canvas,width,rng,readPng,writePng,over,rgb}=L;
const [,,SHOTS,OUT]=process.argv,W=720,H=324;
const mix=(a,b,t)=>{const p=rgb(a),q=rgb(b);return p.map((v,i)=>Math.round(v*(1-t)+q[i]*t));};
const PAGE=mix('cream','silver',.08),LIP=mix(PAGE,'grey',.45),LAMP=mix(PAGE,'tan',.5),ROSE=mix('red','black',.2),INK='black',CAP='black',MINT=[209,255,224];
const BAY=[[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]];
const BG={};for(const s of ['store','street','inspect','cctv'])for(const k of ['now','clean'])BG[s+'_'+k]=readPng(`${SHOTS}/${s}_${k}.png`);

// ---- icons: # = outline, c = inside ----
const HAND=['....##.......','...#cc#......','...#cc#......','...#cc#......','...#cc###....','...#cc#cc##..','...#cc#cc#c#.','.###cc#cc#cc#','#cc#cccccccc#','#ccccccccccc#','.#cccccccccc#','.#cccccccccc#','..#cccccccc#.','...#ccccccc#.','...#ccccccc#.','...#########.'];
const PAUSE=['###..###','###..###','###..###','###..###','###..###','###..###','###..###','###..###','###..###','###..###'];
const BACK=['...#.......','..##.......','.########..','##########.','.##########','..##.....##','...#.....##','.........##','....######.','....#####..'];
const PLAY=['##......','####....','######..','########','######..','####....','##......'],REW=['...#...#','..##..##','.###.###','########','.###.###','..##..##','...#...#'],FWD=REW.map(r=>[...r].reverse().join(''));
function glass(c,x,y,line,fill){const cx=x+5.5,cy=y+5.5;for(let i=0;i<4;i++)for(const [a,b] of [[0,0],[1,0],[0,1]])c.set(x+9+i+a,y+9+i+b,line);for(let j=-6;j<=6;j++)for(let i=-6;i<=6;i++){const d=Math.hypot(i-.5,j-.5);if(d<=5.6)c.set(cx+.5+i-.5,cy+.5+j-.5,d>4.1?line:fill||line,d>4.1||fill?1:0);}c.line(x+3,y+5,x+5,y+3,fill?mix(fill,'cyan',.75):line);}
const stamp=(c,rows,cx,cy,key)=>c.stamp(rows,Math.round(cx-Math.max(...rows.map(r=>r.length))/2),Math.round(cy-rows.length/2),key);
function icon(c,k,cx,cy,line,fill){if(k==='look')return glass(c,Math.round(cx-6.5),Math.round(cy-6.5),line,fill);stamp(c,{use:HAND,pause:PAUSE,back:BACK}[k],cx,cy,{'#':line,c:fill});}

// Lamplight: the paper falls off into shadow, in dithered steps.
const lit=(col,x,y,cx,cy,r,deep)=>{const d=((x-cx)*.5+(y-cy)*.85)/r,v=Math.min(1,Math.max(0,d-.1)),q=Math.min(1,Math.floor(v*10+BAY[y&3][x&3]/16)/10);return rgb(col).map((k,i)=>k*(1-deep*q*(i===2?.95:1)));};

// ---- 1. White paper: discs cut out by hand, ink drawings ----
function disc(c,cx,cy,r,seed,{fill=PAGE,down=false,shadow=true}={}){const n=rng(seed),w=[];for(let i=0;i<24;i++)w.push(n()*1.3);
  if(down){cx+=1;cy+=2;}
  const R=(x,y)=>{const a=(Math.atan2(y-cy,x-cx)/Math.PI/2+1)*24,i=Math.floor(a),t=a-i;return r-(w[i%24]*(1-t)+w[(i+1)%24]*t);};
  if(shadow&&!down)for(let y=Math.floor(cy-r);y<=cy+r;y++)for(let x=Math.floor(cx-r);x<=cx+r;x++)if(Math.hypot(x-cx,y-cy)<=R(x,y))c.set(x+2,y+3,'night',.6);
  for(let y=Math.floor(cy-r);y<=cy+r;y++)for(let x=Math.floor(cx-r);x<=cx+r;x++){const d=Math.hypot(x-cx,y-cy),e=R(x,y);if(d>e)continue;c.set(x,y,d>e-1?'night':d>e-2&&y<cy?mix(fill,'grey',.4):lit(n()<.03?mix(fill,'grey',.09):fill,x,y,cx,cy,r,.2));}}
const A={name:'1  WHITE PAPER',
  button(c,k,cx,cy,r,down){disc(c,cx,cy,r,r*7+(k==='back'?3:0),{fill:down?LAMP:PAGE,down});const o=down?[1,2]:[0,0];icon(c,k,cx+o[0],cy+o[1],INK,k==='use'||k==='look'?'white':null);},
  stick(c,cx,cy,r,k,dx=0,dy=0){const n=rng(7);c.disc(cx,cy,r-1,'night',.42);   // the ring a cup left
    for(let y=-r;y<=r;y++)for(let x=-r;x<=r;x++){const d=Math.hypot(x,y);if(d<=r-.5&&d>r-2.5&&n()<.93)c.set(cx+x,cy+y,PAGE,.85);else if(d<=r-3.4&&d>r-4.4&&n()<.35)c.set(cx+x,cy+y,PAGE,.5);}
    disc(c,cx+dx,cy+dy,k,21);c.disc(cx+dx,cy+dy,1.5,ROSE);},
  cctv(c,x,y,w,h,t,ic){c.rect(x+2,y+3,w,h,'night',.6);c.rect(x,y,w,h,PAGE);c.frame(x,y,w,h,'night');c.rect(x+1,y+1,w-2,1,LIP);if(ic)stamp(c,ic,x+w/2,y+h/2,{'#':INK});else c.text('type',t,x+Math.round((w-width('type',t))/2),y+Math.round(h/2)-4,t==='Mark'?ROSE:INK);}};

// ---- 2. Dark keys: the caps from the prompt labels, grown up ----
function cap(c,x,y,w,h,{down=false,rim=PAGE,face=CAP,a=.62}={}){const cut=[3,2,1];const row=j=>{const q=Math.min(j,h-1-j);return q<3?cut[q]:0;};
  if(down)y+=2;else for(let j=0;j<h;j++)c.rect(x+row(j),y+j+3,w-row(j)*2,1,'night',.75);
  for(let j=0;j<h;j++){const k=row(j);c.rect(x+k,y+j,w-k*2,1,face);}
  for(let j=0;j<h;j++){const k=row(j),p=j===0||j===h-1?w-k*2:0;if(p)c.rect(x+k,y+j,p,1,rim,a);else{const n=j<h/2?row(j-1)-k:row(j+1)-k;for(let i=0;i<Math.max(1,n);i++){c.set(x+k+i,y+j,rim,a);c.set(x+w-1-k-i,y+j,rim,a);}}}
  if(!down)c.rect(x+3,y+h-3,w-6,1,rim,.16);return y;}
const B={name:'2  DARK KEYS',
  button(c,k,cx,cy,r,down){const s=r*2,y=cap(c,cx-r,cy-r,s,s-2,{down,face:down?LAMP:CAP});icon(c,k,cx,y+r-1,down?INK:k==='use'?CAP:PAGE,k==='use'?(down?'white':PAGE):null);},
  stick(c,cx,cy,r,k,dx=0,dy=0){c.disc(cx,cy,r,'night',.62);for(let y=-r;y<=r;y++)for(let x=-r;x<=r;x++){const d=Math.hypot(x,y);if(d<=r-.4&&d>r-1.5)c.set(cx+x,cy+y,PAGE,.55);}
    const t=[[0,-1],[0,1],[-1,0],[1,0]];for(const [a,b] of t)for(let i=0;i<3;i++)for(let j=-i;j<=i;j++)c.set(cx+a*(r-5-i)+(a?0:j),cy+b*(r-5-i)+(b?0:j),PAGE,.8);
    cap(c,cx+dx-k,cy+dy-k,k*2,k*2-1);c.disc(cx+dx,cy+dy-1,2,PAGE,.8);},
  cctv(c,x,y,w,h,t,ic){cap(c,x,y,w,h,{rim:MINT,face:[14,20,18]});if(ic)stamp(c,ic,x+w/2,y+h/2,{'#':MINT});else c.text('type',t,x+Math.round((w-width('type',t))/2),y+Math.round(h/2)-4,t==='Mark'?[255,120,110]:MINT);}};

// ---- 3. Typed notes: torn scraps that say what they do ----
function note(c,x,y,w,h,seed,t,{down=false,ink=INK,torn=true}={}){const r=rng(seed),D=[0,1,2,1,1,2,3,2,1,0,1,1],b=[];for(let i=0;i<w;i++)b.push(torn?D[(i+Math.floor(r()*3))%12]:0);if(down){x+=1;y+=2;}
  else for(let i=0;i<w;i++)c.rect(x+i+2,y+3,1,h-b[i],'night',.6);
  const fill=down?LAMP:PAGE;for(let i=0;i<w;i++){const e=h-1-b[i];for(let j=0;j<=e;j++)c.set(x+i,y+j,i===0||i===w-1||j===0||j===e?'night':j===1||(torn&&j===e-1)?LIP:lit(r()<.03?mix(fill,'grey',.09):fill,x+i,y+j,x+w/2,y+h/2,w*.6,.22));}
  c.text('type',t,x+Math.round((w-width('type',t))/2),y+Math.round(h/2)-5,ink);}
const C={name:'3  TYPED NOTES',word:'Use',
  button(c,k,cx,cy,r,down){const t={use:this.word,look:'Inspect',pause:'Pause',back:'Back'}[k],w=k==='use'?62:k==='look'?56:42,h=k==='use'?36:24;
    note(c,k==='use'?cx+r-w:k==='look'?W-16-w:k==='pause'?cx-r:cx-r+14,k==='use'?H-16-h:k==='look'?H-16-36-6-h:cy-r,w,h,w+t.length,t,{down,ink:k==='use'?ROSE:INK});},
  stick:A.stick,
  cctv(c,x,y,w,h,t,ic){A.cctv(c,x,y,w,h,t,t==='Play'?null:ic);}};

// ---- the screens. Sizes in 1x pixels; the window is 324 tall. ----
const SIZE={stick:30,knob:14,use:22,look:17,small:13};
function screen(o,s){const c=new Canvas(W,H);C.word={store:'Talk',street:'Look',inspect:'Look',cctv:'Mark'}[s];
  o.button(c,'pause',12+SIZE.small,10+SIZE.small,SIZE.small);o.button(c,'back',12+SIZE.small*3+10,10+SIZE.small,SIZE.small);
  if(s!=='cctv'){o.stick(c,16+SIZE.stick,H-16-SIZE.stick,SIZE.stick,SIZE.knob,...(s==='street'?[9,6]:[0,0]));
    o.button(c,'look',W-16-SIZE.use-45,H-16-SIZE.use-14,SIZE.look);o.button(c,'use',W-16-SIZE.use,H-16-SIZE.use,SIZE.use,s==='street');}
  else{const row=[[REW,34,'<<'],[PLAY,44,'Play'],[FWD,34,'>>'],[null,62,'Camera 1'],[null,62,'Camera 2'],[null,48,'Mark']];let x=Math.round((W-row.reduce((a,b)=>a+b[1]+6,-6))/2);for(const [ic,w,t] of row){o.cctv(c,x,283,w,30,t,ic);x+=w+6;}}
  return over(BG[s+'_clean'],c);}
const PAD=24,CAPH=44;
function board(rows,file){const cols=rows[0].ims.length,iw=W*2,ih=H*2,w=PAD+cols*(iw+PAD),h=PAD+rows.reduce((a,r)=>a+(r.name?CAPH:0)+ih+PAD,0),o={w,h,d:Buffer.alloc(w*h*4,255)},bg=mix('black','night',.4);for(let i=0;i<w*h;i++)for(let n=0;n<3;n++)o.d[i*4+n]=bg[n];
  const put=(m,X,Y)=>{for(let y=0;y<m.h;y++)m.d.copy(o.d,((Y+y)*w+X)*4,y*m.w*4,(y+1)*m.w*4);};let y=PAD;
  for(const r of rows){if(r.name){const t=new Canvas(360,CAPH/2);t.text('type',r.name,2,5,'cream');put(over(bg,t),PAD,y);y+=CAPH;}r.ims.forEach((m,i)=>put(m,PAD+i*(iw+PAD),y));y+=ih+PAD;}writePng(`${OUT}/${file}`,o);console.log(file,w+'x'+h);}
const S4=['store','street','inspect','cctv'],all={};for(const o of [A,B,C])all[o.name]=Object.fromEntries(S4.map(s=>[s,screen(o,s)]));
board([{name:'NOW',ims:[BG.store_now,BG.street_now]},...[A,B,C].map(o=>({name:o.name,ims:[all[o.name].store,all[o.name].street]}))],'g_touch_side_by_side.png');
[[A,'g1_touch_white_paper.png'],[B,'g2_touch_dark_keys.png'],[C,'g3_touch_typed_notes.png']].forEach(([o,f])=>board([{name:o.name,ims:[all[o.name].store,all[o.name].street]},{ims:[all[o.name].inspect,all[o.name].cctv]}],f));
function crop(m,x,y,w,h,k){const o={w:w*2*k,h:h*2*k,d:Buffer.alloc(w*h*16*k*k,255)};for(let j=0;j<o.h;j++)for(let i=0;i<o.w;i++)m.d.copy(o.d,(j*o.w+i)*4,((y*2+Math.floor(j/k))*m.w+x*2+Math.floor(i/k))*4,((y*2+Math.floor(j/k))*m.w+x*2+Math.floor(i/k))*4+4);return o;}
{const parts=[['street',4,232,92],['street',604,232,116],['store',604,232,116],['store',4,0,92]],rows=[['NOW',s=>BG[s+'_now']],...[A,B,C].map(o=>[o.name,s=>all[o.name][s]])],g=12,cap=44,ph=92*4,w=g+parts.reduce((a,p)=>a+p[3]*4+g,0),h=g+rows.length*(cap+ph+g),o={w,h,d:Buffer.alloc(w*h*4,255)},bg=mix('black','night',.4);for(let i=0;i<w*h;i++)for(let n=0;n<3;n++)o.d[i*4+n]=bg[n];
  const put=(m,X,Y)=>{for(let y=0;y<m.h;y++)m.d.copy(o.d,((Y+y)*w+X)*4,y*m.w*4,(y+1)*m.w*4);};let y=g;for(const [n,get] of rows){const t=new Canvas(300,22);t.text('type',n,2,6,'cream');put(over(bg,t),g,y);y+=cap;let x=g;for(const [s,cx,cy,cw] of parts){put(crop(get(s),cx,cy,cw,92,2),x,y);x+=cw*4+g;}y+=ph+g;}
  writePng(OUT+'/g_touch_close_up.png',o);console.log('close-up',w+'x'+h);}
module.exports={A,B,C,screen};
