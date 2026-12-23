// Mock-ups of the opening screen (loading, then the title and menu), in three looks, 16:9.
// node opening.js <folder with corner.png: the street by the shop, no HUD, 1152x648> <output folder>
const L=require('./lib.js'),{Canvas,width,rng,readPng,writePng,over,rgb}=L;
const [,,SHOTS,OUT]=process.argv,W=576,H=324;
const mix=(a,b,t)=>{const p=rgb(a),q=rgb(b);return p.map((v,i)=>Math.round(v*(1-t)+q[i]*t));};
const PAGE=mix('cream','silver',.08),LIP=mix(PAGE,'grey',.45),LAMP=mix(PAGE,'tan',.5),ROSE=mix('red','black',.2),INK='black',FADED=mix('black',PAGE,.35);
const BAY=[[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]],bay=(x,y)=>(BAY[y&3][x&3]+.5)/16;
const corner=readPng(SHOTS+'/corner.png');

// ---- the big lettering: a slab-serif, built to any height so it's never scaled ----
function glyph(ch,h){const T=Math.round(h*.2),B=Math.round(h*.155),s=Math.max(1,Math.round(h*.075)),q=Math.max(2,Math.round(h*.12)),cut=Math.round(h*.17),ic=Math.round(h*.09);
  const wd={D:.74,U:.8,L:.66,S:.64,V:.84,I:.2+s*2/h,E:.68,C:.7,A:.86,F:.66}[ch],w=Math.round(wd*h),g=Array.from({length:h},()=>Array(w).fill(0));
  const R=(x,y,a,b,v=1)=>{for(let j=Math.max(0,y);j<Math.min(h,y+b);j++)for(let i=Math.max(0,x);i<Math.min(w,x+a);i++)g[j][i]=v;};
  const ins=(x,y,b,c,k)=>{const l=x-b[0],r=b[2]-1-x,t=y-b[1],d=b[3]-1-y;return l>=0&&r>=0&&t>=0&&d>=0&&(!c.includes('a')||l+t>=k)&&(!c.includes('b')||r+t>=k)&&(!c.includes('c')||l+d>=k)&&(!c.includes('d')||r+d>=k);};
  const ring=(o,n,c)=>{for(let y=0;y<h;y++)for(let x=0;x<w;x++)if(ins(x,y,o,c,cut)&&!ins(x,y,n,c,ic))g[y][x]=1;};
  const foot=(x,y)=>R(x,y,T+s*2,q),end=Math.max(2,Math.round(T*.62)),arm=Math.round(h*.3);
  if(ch==='I'){R(s,0,T,h);foot(0,0);foot(0,h-q);}
  if(ch==='L'){R(s,0,T,h);foot(0,0);R(0,h-B,w,B);R(w-end,h-arm,end,arm);}
  if(ch==='E'||ch==='F'){R(s,0,T,h);R(0,0,w,B);R(w-end,0,end,arm);const m=Math.round(h*.5-B*.45),b=Math.round(B*.9);R(s,m,Math.round(w*.72)-s,b);R(Math.round(w*.72)-end+1,m-Math.round(h*.07),end-1,b+Math.round(h*.07)*2);if(ch==='E'){R(0,h-B,w,B);R(w-end,h-arm,end,arm);}else foot(0,h-q);}
  if(ch==='D'){ring([s,0,w,h],[s+T,B,w-T,h-B],'bd');R(0,0,s+T,q);R(0,h-q,s+T,q);}
  if(ch==='U'){ring([s,-9,w-s,h],[s+T,-9,w-s-T,h-B],'cd');foot(0,0);foot(w-T-s*2,0);}
  if(ch==='C'){ring([0,0,w,h],[T,B,w-T,h-B],'abcd');R(T,Math.round(h*.36),w,Math.round(h*.3),0);}
  if(ch==='S'){const m=h>>1,b=B>>1,t=Math.round(T*.95),tip=B+Math.max(1,Math.round(h*.07)),o=[0,0,w,m+B-b],n=[t,B,w-t,m-b],o2=[0,m-b,w,h],n2=[t,m+B-b,w-t,h-B];
    for(let y=0;y<h;y++)for(let x=0;x<w;x++){if(ins(x,y,o,'abc',cut)&&!ins(x,y,n,'abc',ic)&&!(x>=t&&y>=tip&&y<m-b))g[y][x]=1;if(ins(x,y,o2,'bcd',cut)&&!ins(x,y,n2,'bcd',ic)&&!(x<w-t&&y<h-tip&&y>=m+B-b))g[y][x]=1;}}
  if(ch==='V'||ch==='A'){const k=T*1.12;for(let y=0;y<h;y++){const v=ch==='V'?y:h-1-y,x=s+(v/(h-1))*(w/2-k/2-s);R(Math.round(x),y,Math.round(k),1);R(w-Math.round(x)-Math.round(k),y,Math.round(k),1);}
    const y=ch==='V'?0:h-q;foot(0,y);foot(w-T-s*2,y);if(ch==='A'){const m=Math.round(h*.58);for(let j=m;j<m+Math.round(B*.8);j++){const x=Math.round(s+((h-1-j)/(h-1))*(w/2-k/2-s));R(x,j,w-x*2,1);}}}
  return g;}
const gap=h=>Math.max(1,Math.round(h*.065));
const fits=(s,w)=>{let h=12;while(wide_of(s,h+1)<=w)h++;return h;};
const wide_of=(s,h)=>[...s].reduce((a,ch)=>a+glyph(ch,h)[0].length+gap(h),-gap(h));
// paint(x,y,n) puts one pixel; n = which letter. tilt = drop a pixel every so many, like a stamp put down crooked.
function letters(s,x,y,h,paint,tilt=0){let X=x;[...s].forEach((ch,n)=>{const g=glyph(ch,h);g.forEach((r,j)=>r.forEach((v,i)=>{if(v)paint(X+i,y+j-(tilt?Math.floor((X+i-x)/tilt):0),n);}));X+=g[0].length+gap(h);});return X-gap(h);}
const noise=(seed,cell)=>{const r=rng(seed),m={};const at=(i,j)=>m[i+','+j]??=r();return(x,y)=>{const a=Math.floor(x/cell),b=Math.floor(y/cell),u=x/cell-a,v=y/cell-b;return (at(a,b)*(1-u)+at(a+1,b)*u)*(1-v)+(at(a,b+1)*(1-u)+at(a+1,b+1)*u)*v;};};
const stamp=(c,col,seed)=>{const n=noise(seed,5),r=rng(seed+1);return(x,y)=>{const v=n(x,y);if(v>.9||r()<.04+Math.max(0,v-.6)*.5)return;c.set(x,y,col,.9);};};

// ---- paper, wood and lamplight ----
const fall=(x,y,cx,cy,r)=>{const d=Math.hypot(x-cx,(y-cy)*1.25)/r;return Math.max(0,1-d*d);};
const steps=(v,n,x,y)=>Math.min(1,Math.floor(v*n+bay(x,y))/n);
function desk(c,cx,cy,r,strong=1){const n=noise(3,9),g=rng(11),woods=[mix('brown','night',.36),mix('brown','night',.5),mix('brown','plum_deep',.5)];
  for(let y=0;y<H;y++)for(let x=0;x<W;x++){const p=Math.floor((y+30)/58),edge=(y+30)%58,grain=Math.sin(y*1.15+Math.sin(x*.013+p*5)*4+n(x*.25,y)*5);
    let k=grain>.55?1:0;if(edge===0)k=3;const base=k===3?mix('brown','night',.86):woods[k===1?1:p%2?2:0];c.set(x,y,mix('night',base,steps(.1+.72*strong*fall(x,y,cx,cy,r),9,x,y)));}}
function paper(c,x,y,w,h,{seed=5,rule=0,fold=0,lx=.35,fill=PAGE,deep=.26,shadow=[4,5],tear=0}={}){const r=rng(seed),D=[0,1,2,1,1,2,3,2,1,0,1,1],b=[];for(let i=0;i<w;i++)b.push(tear?D[(i+Math.floor(r()*3))%12]:0);
  const off=(i,j)=>fold&&i-(w-fold)>j;for(let i=0;i<w;i++)for(let j=0;j<h-b[i];j++)if(!off(i,j))c.set(x+i+shadow[0],y+j+shadow[1],'night',.6);
  for(let i=0;i<w;i++){const e=h-1-b[i];for(let j=0;j<=e;j++){if(off(i,j))continue;const line=i===0||i===w-1||j===0||j===e||(fold&&i-(w-fold)===j),d=Math.hypot((i-w*lx)/w,(j-h*.25)/h*.9);
      let p=r()<.025?mix(fill,'grey',.09):fill;if(rule&&j>rule&&(j-rule)%13===0)p=mix(fill,'blue',.12);if(j===1||(tear&&j===e-1))p=LIP;c.set(x+i,y+j,line?'night':mix(p,'night',deep*steps(Math.max(0,d-.25)*1.25,8,x+i,y+j)));}}
  if(fold)for(let j=0;j<=fold;j++)for(let i=w-fold;i<=w-fold+j&&i<w;i++)c.set(x+i,y+j,i===w-fold||j===fold||i-(w-fold)===j?'night':mix(PAGE,'grey',.4));}
const word=(c,t,x,y,ink=INK,f='type',a=1)=>c.text(f,t,x,y,ink,a),mid=(t,f='type')=>width(f,t);
function ring(c,cx,cy,r,seed,a=.4){const g=rng(seed);for(let y=-r;y<=r;y++)for(let x=-r;x<=r;x++){const d=Math.hypot(x,y),an=Math.atan2(y,x);if(d<=r&&d>r-1.7&&an>-2.2&&g()<.85)c.set(cx+x,cy+y,mix('brown','red',.3),a);}}
function pointer(c,x,y,ink=ROSE){for(let i=0;i<4;i++)for(let j=-3+i;j<=3-i;j++)c.set(x+i,y+j,ink);}
function row(c,t,x,y,w,on){if(on){for(let j=-3;j<11;j++)for(let i=0;i<w;i++)if(1-Math.max(0,i/w-.25)*1.33>bay(x+i,y+j)*.98)c.set(x-12+i,y+j,LAMP);pointer(c,x-9,y+4);}word(c,t,x,y,on?INK:FADED);}
const FOLD=mix('brown','black',.42),FOLD_D=mix('brown','black',.62),FOLD_L=mix('brown','tan',.18);
function cover(c,x,y,w,h,cx,cy,r,seed=2){const g=rng(seed);for(let j=0;j<h;j++)for(let i=0;i<w;i++){const e=i===0||j===0||i===w-1||j===h-1,l=steps(.45+.6*fall(x+i,y+j,cx,cy,r),8,x+i,y+j);let p=j===1||i===1?FOLD_L:g()<.03?FOLD_D:FOLD;c.set(x+i,y+j,e?'night':mix('night',p,l));}}
const dark=(c,x,y,w,h,a=.6)=>c.rect(x,y,w,h,'night',a);
// A bit of the street as a faded print, at 1x.
function photo(c,im,sx,sy,w,h,x,y){c.rect(x-5+3,y-5+4,w+10,h+17,'night',.55);c.rect(x-5,y-5,w+10,h+17,'night');c.rect(x-4,y-4,w+8,h+15,mix(PAGE,'sand',.25));
  for(let j=0;j<h;j++)for(let i=0;i<w;i++){const k=((sy+j)*2*im.w+(sx+i)*2)*4,p=[im.d[k],im.d[k+1],im.d[k+2]],l=Math.min(1,(p[0]*.35+p[1]*.45+p[2]*.2)/205),v=Math.pow(l,.72),n=Math.floor(v*12+bay(i,j))/12;c.set(x+i,y+j,mix(mix([30,26,34],[238,222,190],Math.min(1,n)),p,.3));}
  c.frame(x-1,y-1,w+2,h+2,mix('night','brown',.3));}
function clip(c,x,y){const s=['..#####..','.#.....#.','#..###..#','#.#...#.#','#.#...#.#','#.#...#.#','#.#...#.#','#.#...#.#','#.#...#.#','#.#...#.#','#.#...#.#','#.#...#..','#.#...#..','#..#.#...','#...#....','.#.......','..##.....'];c.stamp(s.map(r=>r.replace(/#/g,'n')),x+1,y+2,{n:'night'});c.stamp(s,x,y,{'#':'silver'});}
function pencil(c,x,y,len){for(let i=0;i<len;i++){const X=x+i,Y=y+Math.floor(i/6);for(let j=0;j<5;j++)c.set(X+2,Y+j+4,'night',.5);const col=i<8?['night',mix('blush','red',.35),mix('blush','red',.5),mix('red','black',.3),'night']:i<12?['night','silver','grey','grey_dark','night']:i<len-9?['night',mix('butter','tan',.55),mix('tan','brown',.2),mix('brown','tan',.3),'night']:null;
    if(col)col.forEach((q,j)=>c.set(X,Y+j,q));else{const k=i-(len-9),t=Math.floor(k/3.2);for(let j=t;j<5-t;j++)c.set(X,Y+j,k>6?'night':j===t||j===4-t?'night':'sand');}}}
const dots=(c,t,x,y,ink,k)=>{const e=word(c,t,x,y,ink);for(let i=0;i<3;i++)c.rect(e+3+i*5,y+6,2,2,ink,i<k?1:.25);};

// ---- 1. The case file ----
function fileClosed(){const c=new Canvas(W,H),cx=250,cy=140;desk(c,cx,cy,330);ring(c,84,250,21,8,.5);pencil(c,466,226,84);
  const x=128,y=60,w=320,h=214;dark(c,x+7,y+9,w,h,.62);dark(c,x+7+18,y-15+9,112,16,.5);cover(c,x+18,y-17,112,22,cx,cy,300);cover(c,x,y,w,h,cx,cy,300);c.rect(x+19,y,110,2,mix('night',FOLD,.95));
  word(c,'CASE 1',x+18+Math.round((112-mid('CASE 1'))/2),y-12,'sand');
  paper(c,x+40,y+28,w-80,62,{seed:9,shadow:[2,3],deep:.3});c.rect(x+44,y+32,w-88,1,ROSE);c.rect(x+44,y+85,w-88,1,ROSE);c.rect(x+44,y+34,w-88,1,ROSE,.5);
  const b=wide_of('CASEFILES',30);letters('CASEFILES',x+Math.round((w-b)/2),y+44,30,(X,Y)=>c.set(X,Y,INK));
  const s=wide_of('DULLSVILLE',30),sx=x+Math.round((w-s)/2)+2,sy=y+140,red=mix('red','blush',.12),p=stamp(c,red,31);letters('DULLSVILLE',sx,sy,30,p,26);
  for(let i=-10;i<s+10;i++)for(const [o,t] of [[-9,2],[37,2]])for(let k=0;k<t;k++)p(sx+i,sy+o+k-Math.floor(i/26));for(let j=-9;j<39;j++)for(const i of [-10,-9,s+8,s+9])p(sx+i,sy+j-Math.floor(i/26));
  dots(c,'Loading',x+w-86,y+h+17,'silver',2);return over('night',c);}
function fileOpen(){const c=new Canvas(W,H),cx=270,cy=120;desk(c,cx,cy,350);const x=36,y=34,w=504,h=262,m=x+250;
  dark(c,x+7,y+9,w,h,.62);cover(c,x+18,y-17,112,22,cx,cy,330);cover(c,x,y,w,h,cx,cy,330);c.rect(x+19,y,110,2,mix('night',FOLD,.95));word(c,'CASE 1',x+18+Math.round((112-mid('CASE 1'))/2),y-12,'sand');
  for(let j=1;j<h-1;j++)for(let i=-7;i<8;i++)c.set(m+i,y+j,'night',.5-Math.abs(i)*.06);
  paper(c,x+22,y+22,206,222,{seed:14,rule:0,deep:.36,lx:.6});photo(c,corner,82,0,170,132,x+41,y+38);clip(c,x+58,y+17);
  ring(c,x+186,y+222,15,4,.4);for(const [k,q] of [[196,150],[206,118],[216,134]])c.rect(x+37,y+k,q,1,mix(PAGE,'grey',.4));
  paper(c,m+14,y+14,226,234,{seed:22,fold:16,deep:.26,lx:.2});const px=m+30;
  const big=fits('DULLSVILLE',196);letters('CASEFILES',px,y+36,20,(X,Y)=>c.set(X,Y,ROSE));letters('DULLSVILLE',px,y+94-big,big,(X,Y)=>c.set(X,Y,INK));c.rect(m+15,y+106,224,1,ROSE,.7);c.rect(m+15,y+108,224,1,ROSE,.25);
  row(c,'New game',px+12,y+128,170,true);row(c,'Controls',px+12,y+152,170,false);row(c,'Quit',px+12,y+176,170,false);
  return over('night',c);}

// ---- 2. The street at night ----
function light(im,f){const o={w:im.w,h:im.h,d:Buffer.alloc(im.w*im.h*4,255)};for(let y=0;y<im.h;y++)for(let x=0;x<im.w;x++){const i=(y*im.w+x)*4,p=[im.d[i],im.d[i+1],im.d[i+2]],q=f(p,x/2,y/2);for(let n=0;n<3;n++)o.d[i+n]=q[n];}return o;}
const cut_out=(c,seed)=>{const r=rng(seed);return(X,Y)=>c.set(X,Y,r()<.03?mix(PAGE,'grey',.12):PAGE);};
function strip(c,x,y,h){const w=wide_of('CASEFILES',h)+20;paper(c,x,y,w,h+15,{seed:12,tear:1,shadow:[2,3],deep:.12});letters('CASEFILES',x+10,y+6,h,(X,Y)=>c.set(X,Y,ROSE));}
function note(c,x,y,t,on){const w=mid(t)+24;if(on){x+=1;y+=2;}paper(c,x,y,w,25,{seed:w,tear:1,shadow:on?[0,0]:[2,3],deep:.14,fill:on?LAMP:PAGE});word(c,t,x+12,y+7,on?ROSE:INK);return w;}
function streetTitle(){const bg=light(corner,(p,x,y)=>{const v=Math.min(1,Math.max(0,(y-120)/150)*.75+Math.max(0,(150-x)/150)*.2);return p.map((q,n)=>q*(1-v*.8)*(n===2?.96:.92));}),c=new Canvas(W,H),x=30,y=196,h=52;
  letters('DULLSVILLE',x+3,y+4,h,(X,Y)=>c.set(X,Y,'night',.8));const r=letters('DULLSVILLE',x,y,h,cut_out(c,4));strip(c,x-4,y-39,18);
  let nx=x;['New game','Controls','Quit'].forEach((t,i)=>nx+=note(c,nx,y+h+21,t,i===0)+8);return over(bg,c);}
function streetLoading(){const bg=light(corner,(p,x,y)=>{const l=Math.max(...p)/255,on=x>40&&x<292&&y<140&&!(y<16&&x>190),k=on?Math.min(1,Math.max(0,(l-.5)/.3)):0,near=Math.max(0,1-Math.hypot((x-190)/210,(y-100)/95));return p.map(q=>q*Math.min(1,.06+steps(near,14,x,y)*.62+k*.95));}),c=new Canvas(W,H);
  strip(c,26,H-62,18);dots(c,'Loading',W-92,H-40,'silver',2);return over(bg,c);}

// ---- 3. The ticket ----
const TK=mix(PAGE,'sand',.35),TK_R=mix('red','black',.12);
function ticket(c,x,y,w,h,{punched=0,menu=false}={}){const st=w-78,r=rng(6),n=noise(8,14);
  const inside=(i,j)=>{for(const [a,b] of [[0,0],[w,0],[0,h],[w,h]])if(Math.hypot(i-a+.5,j-b+.5)<7)return false;for(const b of [0,h])if(Math.hypot(i-st+.5,j-b+.5)<6)return false;return i>=0&&j>=0&&i<w&&j<h;};
  for(let j=0;j<h;j++)for(let i=0;i<w;i++)if(inside(i,j))c.set(x+i+6,y+j+8,'night',.65);
  for(let j=0;j<h;j++)for(let i=0;i<w;i++){if(!inside(i,j))continue;const e=!inside(i-1,j)||!inside(i+1,j)||!inside(i,j-1)||!inside(i,j+1);let p=r()<.03?mix(TK,'grey',.14):TK;if(j>=42&&j<h-34&&((i+j)%8===0||(i-j+800)%8===0))p=mix(TK,'red',.09);if(j>=8&&j<36)p=TK_R;
      const d=Math.hypot((i-w*.35)/w,(j-h*.3)/h*.9);c.set(x+i,y+j,e?'night':mix(p,'night',.3*steps(Math.max(0,d-.22)*1.3+(n(i,j)>.72?.08:0),8,x+i,y+j)));}
  for(let j=10;j<h-6;j+=5)c.rect(x+st,y+j,1,3,mix('night','brown',.3),.8);
  letters('CASEFILES',x+18,y+13,18,(X,Y)=>c.set(X,Y,PAGE));word(c,'RAIL TICKET',x+st-16-mid('RAIL TICKET'),y+17,PAGE);
  word(c,'One way to',x+18,y+48,mix('black',TK,.2));const big=fits('DULLSVILLE',st-34);letters('DULLSVILLE',x+18,y+107-big,big,(X,Y)=>c.set(X,Y,INK));
  word(c,'06:10',x+st+39-Math.round(mid('06:10')/2),y+48,INK);for(let i=0,X=x+st+16,q=rng(3);X<x+w-16;i++){const b=1+Math.floor(q()*3);c.rect(X,y+66,b,h-86,'black',.85);X+=b+1+Math.floor(q()*2);}
  if(menu){const names=['New game','Controls','Quit'],bw=[108,96,72];let X=x+18;names.forEach((t,i)=>{const Y=y+h-36,on=i===0;if(on)c.rect(X,Y,bw[i],22,LAMP);c.frame(X,Y,bw[i],22,ROSE,on?1:.6);const hx=X+11,hy=Y+10.5;if(on){c.disc(hx,hy,4.6,'night');c.disc(hx+.5,hy+.8,3.6,mix('night','brown',.25));}else{for(let j=-5;j<=5;j++)for(let k=-5;k<=5;k++){const d=Math.hypot(k,j);if(d<4.8&&d>3.7)c.set(Math.round(hx)+k,Math.round(hy)+j,ROSE,.55);}}word(c,t,X+22,Y+6,on?INK:FADED);X+=bw[i]+8;});}
  else{word(c,'Loading',x+18,y+h-29,FADED);const n0=10;for(let i=0;i<n0;i++){const hx=x+78+i*21,hy=y+h-25;if(i<punched){c.disc(hx,hy,5.2,'night');c.disc(hx+.6,hy+.9,4.1,mix('night','brown',.25));}else for(let j=-6;j<=6;j++)for(let k=-6;k<=6;k++){const d=Math.hypot(k,j);if(d<5.4&&d>4.4)c.set(hx+k,hy+j,ROSE,.5);}}}}
function ticketScreen(menu){const c=new Canvas(W,H);desk(c,250,150,menu?330:270,menu?.8:.62);ring(c,500,262,20,8,.45);ticket(c,82,76,412,164,{punched:6,menu});return over('night',c);}

// ---- the boards ----
const PAD=24,CAPH=44;
function board(rows,file){const iw=W*2,ih=H*2,cols=rows[0].ims.length,w=PAD+cols*(iw+PAD),h=PAD+rows.length*(CAPH+ih+PAD),o={w,h,d:Buffer.alloc(w*h*4,255)},bg=mix('black','night',.4);for(let i=0;i<w*h;i++)for(let n=0;n<3;n++)o.d[i*4+n]=bg[n];
  const put=(m,X,Y)=>{for(let y=0;y<m.h;y++)m.d.copy(o.d,((Y+y)*w+X)*4,y*m.w*4,(y+1)*m.w*4);};let y=PAD;for(const r of rows){r.caps.forEach((t,i)=>{const k=new Canvas(560,CAPH/2);k.text('type',t,2,5,'cream');put(over(bg,k),PAD+i*(iw+PAD),y);});y+=CAPH;r.ims.forEach((m,i)=>put(m,PAD+i*(iw+PAD),y));y+=ih+PAD;}
  writePng(OUT+'/'+file,o);console.log(file,w+'x'+h);}
const rows=[['1  THE CASE FILE',fileClosed(),fileOpen(),'h1_case_file.png'],['2  THE STREET AT NIGHT',streetLoading(),streetTitle(),'h2_night_street.png'],['3  THE TICKET',ticketScreen(false),ticketScreen(true),'h3_ticket.png']].map(([n,a,b,f])=>({f,caps:[n+'   while it loads',n+'   the menu'],ims:[a,b]}));
rows.forEach(r=>board([r],r.f));board(rows,'h_opening_side_by_side.png');
