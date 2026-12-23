// Pixel toolkit for the style mock-ups: PNG in/out, a 1x canvas, bitmap fonts.
const fs = require('fs'), zlib = require('zlib'), vm = require('vm');
const GAME = 'C:/Users/obiuw/Documents/dullsville/';
const PAL = { black:'212123', slate:'45444f', grey_dark:'646365', grey:'868188', silver:'b8b5b9', cream:'f2f0e5',
  navy:'3a3858', plum_dark:'352b42', indigo:'43436a', blue:'4b80ca', cyan:'68c2d3', mint:'a2dcc7', butter:'ede19e',
  tan:'d3a068', red:'b45252', plum:'6a536e', plum_deep:'4b4158', brown:'80493a', wood:'a77b5b', sand:'e5ceb4',
  lime:'c2d368', green:'8ab060', teal:'567b79', moss:'4e584a', olive:'7b7243', khaki:'b2b47e', blush:'edc8c4', white:'ffffff', mauve:'5f556a', night:'0c0c10' };
const rgb = c => Array.isArray(c) ? c : [0,2,4].map(i => parseInt(PAL[c].substr(i,2),16));

function readPng(file) {
  const b = fs.readFileSync(file); let p = 8, w, h, ct, idat = [], plte, trns;
  while (p < b.length) { const n = b.readUInt32BE(p), t = b.toString('latin1', p+4, p+8), d = b.subarray(p+8, p+8+n);
    if (t==='IHDR') { w=d.readUInt32BE(0); h=d.readUInt32BE(4); ct=d[9]; if (d[8]!==8) throw Error('depth '+file); }
    if (t==='PLTE') plte=d; if (t==='tRNS') trns=d; if (t==='IDAT') idat.push(d); p += 12+n; }
  const ch = {0:1,2:3,3:1,4:2,6:4}[ct], raw = zlib.inflateSync(Buffer.concat(idat)), st = w*ch, px = Buffer.alloc(h*st);
  for (let y=0;y<h;y++) { const f = raw[y*(st+1)]; for (let x=0;x<st;x++) {
    const a = x>=ch?px[y*st+x-ch]:0, u = y?px[(y-1)*st+x]:0, c = x>=ch&&y?px[(y-1)*st+x-ch]:0; let v = raw[y*(st+1)+1+x];
    if (f===1) v+=a; else if (f===2) v+=u; else if (f===3) v+=(a+u)>>1; else if (f===4) { const q=a+u-c,pa=Math.abs(q-a),pb=Math.abs(q-u),pc=Math.abs(q-c); v += pa<=pb&&pa<=pc?a:pb<=pc?u:c; }
    px[y*st+x]=v&255; } }
  const o = Buffer.alloc(w*h*4);
  for (let i=0;i<w*h;i++) { let r,g,bb,al=255; if (ct===6) [r,g,bb,al]=px.subarray(i*4,i*4+4); else if (ct===2) [r,g,bb]=px.subarray(i*3,i*3+3);
    else if (ct===3) { const k=px[i]; r=plte[k*3];g=plte[k*3+1];bb=plte[k*3+2]; al=trns&&k<trns.length?trns[k]:255; } else { r=g=bb=px[i*ch]; if (ct===4) al=px[i*2+1]; }
    o[i*4]=r;o[i*4+1]=g;o[i*4+2]=bb;o[i*4+3]=al; }
  return { w, h, d: o };
}
const crcT = Array.from({length:256},(_, n)=>{let c=n;for(let k=0;k<8;k++)c=c&1?0xedb88320^(c>>>1):c>>>1;return c>>>0;});
const crc = b => { let c=0xffffffff; for (const x of b) c=crcT[(c^x)&255]^(c>>>8); return (c^0xffffffff)>>>0; };
function writePng(file, im) {
  const raw = Buffer.alloc(im.h*(im.w*3+1));
  for (let y=0;y<im.h;y++) for (let x=0;x<im.w;x++) for (let k=0;k<3;k++) raw[y*(im.w*3+1)+1+x*3+k]=im.d[(y*im.w+x)*4+k];
  const ck = (t,d)=>{const h=Buffer.alloc(8);h.writeUInt32BE(d.length);h.write(t,4,'latin1');const c=Buffer.alloc(4);c.writeUInt32BE(crc(Buffer.concat([h.subarray(4),d])));return Buffer.concat([h,d,c]);};
  const ih=Buffer.alloc(13);ih.writeUInt32BE(im.w);ih.writeUInt32BE(im.h,4);ih[8]=8;ih[9]=2;
  fs.writeFileSync(file, Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),ck('IHDR',ih),ck('IDAT',zlib.deflateSync(raw,{level:6})),ck('IEND',Buffer.alloc(0))]));
}

// ---- fonts -------------------------------------------------------------------------------------
const src = fs.readFileSync(GAME+'tools/libresprite/draw_fonts.js','utf8');
const box = {}; vm.createContext(box); vm.runInContext(src.slice(0, src.indexOf('// ---- glyphs')).replace(/app\..*/g,'')+src.slice(src.indexOf('var REG'), src.indexOf('};', src.indexOf('var SMALL'))+2), box);
const mapGlyphs = (f, fn) => Object.fromEntries(Object.entries(f).map(([k,g])=>[k,fn(g,k)]));
const pad = g => { const w=Math.max(...g.map(r=>r.length)); return g.map(r=>r.padEnd(w,'.')); };
const italic = f => mapGlyphs(f, g => pad(pad(g).map((r,y)=>'.'.repeat(y<2?2:y<5?1:0)+r)));
const bold = f => mapGlyphs(f, g => pad(g).map(r=>{let o='';for(let x=0;x<=r.length;x++)o+=(r[x]==='#'||r[x-1]==='#')?'#':'.';return o;}));
const tall = f => mapGlyphs(f, g => { g=pad(g); const e='.'.repeat(g[0].length); while(g.length<7) g=[...g,e]; return [g[0],g[1],g[1],g[2],g[3],g[4],g[4],g[5],g[5],g[6]].concat(g.slice(7)); });
const FONTS = {
  reg:   { g: box.REG, lh: 11, gap: 1 },
  small: { g: box.SMALL, lh: 7, gap: 1, caps: true },
};
FONTS.ital = { g: italic(box.REG), lh: 11, gap: 1, slant: 2 };
const BOLD_FIX = { M:['##...##','###.###','#######','##.#.##','##...##','##...##','##...##'], W:['##...##','##...##','##...##','##.#.##','#######','###.###','##...##'],
  N:['##..##','###.##','######','##.###','##..##','##..##','##..##'], K:['##..##','##.##.','####..','###...','####..','##.##.','##..##'], '?':['.####.','##..##','...##.','..##..','..##..','......','..##..'] };
FONTS.bold = { g: Object.assign(bold(box.REG), BOLD_FIX), lh: 11, gap: 1, caps: true };
FONTS.tall = { g: tall(box.REG), lh: 14, gap: 1, caps: true };
FONTS.type = { g: require('./typefont.js'), lh: 12, gap: 1 };
FONTS.typeital = { g: italic(FONTS.type.g), lh: 12, gap: 1, slant: 2 };

// ---- the 1x canvas -------------------------------------------------------------------------------
class Canvas {
  constructor(w,h){this.w=w;this.h=h;this.d=new Float32Array(w*h*4);}   // premult-free RGBA, a 0..1
  set(x,y,c,a=1){x=Math.round(x);y=Math.round(y);if(x<0||y<0||x>=this.w||y>=this.h)return;const i=(y*this.w+x)*4,[r,g,b]=rgb(c),A=this.d[i+3],o=a+A*(1-a);if(o<=0)return;
    this.d[i]=(r*a+this.d[i]*A*(1-a))/o;this.d[i+1]=(g*a+this.d[i+1]*A*(1-a))/o;this.d[i+2]=(b*a+this.d[i+2]*A*(1-a))/o;this.d[i+3]=o;}
  rect(x,y,w,h,c,a=1){for(let j=0;j<h;j++)for(let i=0;i<w;i++)this.set(x+i,y+j,c,a);}
  frame(x,y,w,h,c,a=1){this.rect(x,y,w,1,c,a);this.rect(x,y+h-1,w,1,c,a);this.rect(x,y+1,1,h-2,c,a);this.rect(x+w-1,y+1,1,h-2,c,a);}
  disc(cx,cy,r,c,a=1){for(let y=Math.floor(cy-r);y<=cy+r;y++)for(let x=Math.floor(cx-r);x<=cx+r;x++)if((x-cx)**2+(y-cy)**2<=r*r)this.set(x,y,c,a);}
  line(x0,y0,x1,y1,c,a=1){const n=Math.max(Math.abs(x1-x0),Math.abs(y1-y0),1);for(let i=0;i<=n;i++)this.set(x0+(x1-x0)*i/n,y0+(y1-y0)*i/n,c,a);}
  stamp(rows,x,y,key){rows.forEach((r,j)=>[...r].forEach((k,i)=>{if(key[k])this.set(x+i,y+j,key[k]);}));}
  img(im,x,y){for(let j=0;j<im.h;j++)for(let i=0;i<im.w;i++){const k=(j*im.w+i)*4;if(im.d[k+3])this.set(x+i,y+j,[im.d[k],im.d[k+1],im.d[k+2]],im.d[k+3]/255);}}
  text(f,s,x,y,c,a=1){const F=FONTS[f];for(let ch of String(s)){if(F.caps&&!F.g[ch])ch=ch.toUpperCase();else if(F.caps)ch=ch.toUpperCase();const g=F.g[ch]||F.g['?'];g.forEach((r,j)=>[...r].forEach((k,i)=>{if(k==='#')this.set(x+i,y+j,c,a);}));x+=Math.max(...g.map(r=>r.length))-(F.slant||0)+F.gap;}return x;}
}
function width(f,s){const F=FONTS[f];let x=0;for(let ch of String(s)){if(F.caps)ch=ch.toUpperCase();const g=F.g[ch]||F.g['?'];x+=Math.max(...g.map(r=>r.length))-(F.slant||0)+F.gap;}return x-F.gap+(F.slant||0);}
function wrap(f,s,w){const o=[];let l='';for(const k of s.split(' ')){const t=l?l+' '+k:k;if(width(f,t)>w&&l){o.push(l);l=k;}else l=t;}o.push(l);return o;}
function rng(seed){return()=>{seed|=0;seed=seed+0x6D2B79F5|0;let t=Math.imul(seed^seed>>>15,1|seed);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296;};}
// Puts a 1x canvas over a 2x background picture.
function over(bg, cv){const o={w:cv.w*2,h:cv.h*2,d:Buffer.alloc(cv.w*cv.h*16,255)};
  for(let y=0;y<o.h;y++)for(let x=0;x<o.w;x++){const i=(y*o.w+x)*4,k=((y>>1)*cv.w+(x>>1))*4,a=cv.d[k+3];
    for(let n=0;n<3;n++){const b=bg.d?bg.d[(y*bg.w+x)*4+n]:rgb(bg)[n];o.d[i+n]=Math.round(cv.d[k+n]*a+b*(1-a));}}return o;}
function sheet(ims,cols,gap,bg){const w=ims[0].w,h=ims[0].h,rows=Math.ceil(ims.length/cols),W=cols*w+(cols+1)*gap,H=rows*h+(rows+1)*gap,o={w:W,h:H,d:Buffer.alloc(W*H*4,255)},c=rgb(bg);
  for(let i=0;i<W*H;i++)for(let n=0;n<3;n++)o.d[i*4+n]=c[n];
  ims.forEach((m,q)=>{const X=gap+(q%cols)*(w+gap),Y=gap+Math.floor(q/cols)*(h+gap);for(let y=0;y<h;y++)m.d.copy(o.d,((Y+y)*W+X)*4,y*w*4,(y+1)*w*4);});return o;}
module.exports={GAME,PAL,rgb,readPng,writePng,FONTS,Canvas,width,wrap,rng,over,sheet};
