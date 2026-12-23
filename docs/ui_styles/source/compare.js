const L=require('./lib.js');const SH='../shots/';
const lab=(im,s)=>{const c=new L.Canvas(576,324);const w=L.width('bold',s)+16;c.rect(0,0,w,17,'black');c.text('bold',s,8,5,'cream');return L.over(im,c);};
const o=f=>L.readPng('out/'+f+'.png');
L.writePng('out/compare.png',L.sheet([lab(L.readPng(SH+'now_choice.png'),'Today'),lab(o('paper_choice'),'A  Paper trail'),lab(o('signs_choice'),'B  Town signs'),lab(o('blinds_choice'),'C  Blinds')],2,24,'black'));
