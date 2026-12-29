// SPDX-License-Identifier: AGPL-3.0-only
// An offline viewer for actual Godot screenshots and the original ink sheets.
import {readFileSync,writeFileSync,existsSync} from 'node:fs'
import assert from 'node:assert/strict'
const out='release/detail17/'
const C=JSON.parse(readFileSync('app/data/catalog.json'))
const groups=[['legend'],['standard'],['rookie','story','rival','apex'],['weekly'],['season','tour','signature']]
const cards=Object.values(C.cars).map(c=>{
 const owner=c.source==='legend'
 const driver=owner?C.npc[c.owner]:null
 const group=groups.findIndex(all=>all.includes(c.source))
 const ink=c.livery.panel*4+c.livery.row
 const {name,length,base,width}=c.shell
 const imgs=['wheel','optic','stop','rear','nose','paint','side',...(owner?['clay']:[])]
 for(const img of imgs)assert(existsSync(out+'images/'+c.id+'-'+img+'.jpg'))
 return {id:c.id,n:c.name,g:group,d:driver?driver.name[0]:'',code:owner?C.stories.roster[c.owner].code:'',shape:name[0],length:length*10,base:base*10,width:width*10,ink,wrap:c.livery.name[0],tier:C.tiers[c.tier]}
}).sort((a,b)=>a.g-b.g)
const compare=cards.every(c=>existsSync('release/paint16/images/'+c.id+'-nose.jpg'))
assert.equal(cards.length,87)
assert.equal(new Set(cards.map(c=>c.ink)).size,87)
assert.equal(new Set(cards.map(c=>c.wrap)).size,87)
const html=`<!doctype html>
<html lang="zh-Hant">
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>夜線競速｜車身與彩繪圖鑑</title>
<style>
*{box-sizing:border-box}body{margin:0;background:#060b11;color:#eef5f7;font:16px/1.5 system-ui,"Microsoft JhengHei",sans-serif}main{max-width:1450px;width:94%;margin:auto;padding:23px 0 46px}header,nav,.line{display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap}header{font:italic 900 clamp(22px,3vw,32px) Arial;padding-bottom:16px;border-bottom:1px solid #2a3644}header em{font-size:13px;letter-spacing:.17em;color:#9caebf}strong{color:#ceff51}a{color:#69e2ea;text-decoration:none}h1,h2,h3,p{margin:0}h1{font-size:clamp(24px,3vw,40px);letter-spacing:-.04em}h2{font-size:23px;margin:15px 0 6px}main>p,.muted,small{color:#a5b9cb}button,select,input{border:1px solid #25364a;border-radius:5px;background:#101b2a;color:#e1ebf2;font:600 15px system-ui,"Microsoft JhengHei",sans-serif;cursor:pointer;padding:11px 17px}button:focus-visible,button:hover,select:focus,input:focus{outline:2px solid #73e6ec}button[aria-pressed=true]{background:#cdfc5e;border-color:#cdfc5e;color:#0c1322}button:disabled{opacity:.41;cursor:default}
#stage{display:grid;grid-template-columns:minmax(0,2fr) minmax(310px,1fr);gap:18px;margin:20px 0 15px}#stage.duo{grid-template-columns:1fr 1fr}section{background:#0b1521;border-radius:9px;overflow:hidden}figure{margin:0}img,video{width:100%;display:block}figure img{aspect-ratio:16/9;object-fit:contain}#panel{padding:20px 23px;display:flex;flex-direction:column;justify-content:space-around;gap:9px}#panel small{font:bold 13px monospace;letter-spacing:2px;color:#62ebea}
#strip,#art{display:block;padding:0;border:none;background-repeat:no-repeat;background-size:100% 400%;aspect-ratio:4/1;width:100%;border-radius:5px}dialog{background:#0b1521;border:1px solid #364459;border-radius:8px;color:white;width:min(96vw,1320px)}dialog::backdrop{background:#020911e8}#art{margin-top:12px}#pilot{color:#ceff51;font-weight:700}dl{display:flex;gap:21px;margin:7px 0}dl div{flex:1}dt{font-size:13px;color:#9eafbb}dd{margin:0;font:bold italic 24px Arial}#captions{font-size:13px;color:#88a3bb}#actions{padding:11px;display:flex;gap:7px;flex-wrap:wrap}#actions button{flex:1;white-space:nowrap;padding:10px 12px}#actions button:nth-child(n+4):nth-child(-n+6):not([aria-pressed=true]){color:#67ecfa;border-color:#2d666b}#compare.version{padding:0}#compare.version .line{padding:10px 12px}.line button[hidden]{display:none}nav{padding:13px 0 18px}nav button{flex:auto}#wall{display:grid;grid-template-columns:repeat(4,1fr);gap:13px}#wall button{border-radius:6px;overflow:hidden;padding:0;text-align:left}#wall img{aspect-ratio:16/9;object-fit:cover}#wall span{display:block;padding:10px 12px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}#wall small{display:block;padding:0 12px 10px;color:inherit;opacity:.75}#compare{padding:12px;background:#162331}#compare select{max-width:100%}#stage.duo #panel{display:none}#stage.duo img{aspect-ratio:16/9}figcaption{padding:10px 12px}video{max-height:74vh}hr{margin:28px 0 14px;border:0;border-bottom:1px solid #263444}#query{width:238px;cursor:text}.tag{font-size:12px;color:#62ebea}#tabs{margin-top:8px}#tabs button:last-child{order:-1}header em{background:linear-gradient(90deg,#060b11 24%,#060b1166),url("../../app/art/lacquer/panel22.png") right bottom / 100% 400%;padding:7px 30px;color:#fff}
@media(max-width:940px){#stage{grid-template-columns:1fr}#wall{grid-template-columns:repeat(3,1fr)}#strip{max-width:450px}#panel{padding:17px}#stage.duo{grid-template-columns:1fr}}
@media(max-width:640px){#wall{grid-template-columns:repeat(2,1fr);gap:7px}main{width:96%}button,select,input{padding:10px;font-size:14px}#actions{padding:9px 5px}#actions button{min-width:40%}#query{width:100%}header em{font-size:10px}nav{gap:6px}#wall span{font-size:13px}#wall small{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}}
</style>
<main>
<header><div>NIGHTLINE <strong>RUSH</strong></div><em>VOL. 17　/　DETAIL STUDIO</em><a style="font-size:15px" href="#movie">看實跑影片 ↘</a></header>
<div id="stage">
<section><figure><a id="orig" href="#"><img id="hero" src="images/c01-nose.jpg" alt="車身展示"></a><figcaption id="mainText"></figcaption></figure>
<div id="actions"><button data-angle="nose">前側</button><button data-angle="paint">正側</button><button data-angle="rear">後側</button><button data-angle="wheel">輪組特寫</button><button data-angle="optic">頭燈特寫</button><button data-angle="stop">尾燈特寫</button><button data-angle="side">素色側影</button><button data-angle="clay" id="clay">素色前側</button></div></section>
<section id="panel">
<small id="source"></small>
<h1 id="name"></h1><p id="pilot"></p><p class="muted" id="style"></p>
<dl><div><dt>車長 mm</dt><dd id="len"></dd></div><div><dt>軸距 mm</dt><dd id="wb"></dd></div><div><dt>設計車寬 mm</dt><dd id="width"></dd></div></dl>
<div><p id="theme"></p><button id="strip" aria-label="放大彩繪原圖"></button></div>
<p id="captions">點選彩繪看原圖，點選車身查看完整遊戲截圖。</p></section>
<section id="compare" hidden><img id="other" alt="比較車款"><div class="line"><select id="options" aria-label="比較車款"></select><span id="otherText"></span></div></section>
</div>
<div class="line"><button id="prev">‹ 上一台</button><button id="before" ${compare?'':'hidden'}>第十六版對照</button><button id="pair">並排比較車款</button><button id="next">下一台 ›</button></div>
<hr>
<div class="line"><h2>車身圖鑑　<strong id="count"></strong></h2><input id="query" placeholder="搜尋車款、車手或彩繪" aria-label="搜尋"></div>
<nav id="tabs"></nav><div id="wall"></div>
<nav><a href="Details.jpg">輪組與燈具特寫 ↗</a><a href="phone.png">手機圖鑑 ↗</a><a href="tablet.png">平板圖鑑 ↗</a></nav>
<hr><h2 id="movie">車身細節與六車競速</h2>
<p>遊戲引擎錄製的車庫近拍與兩段六車模擬賽。</p>
<video src="Nightline-Detail.mp4" controls preload="metadata" poster="images/legend15-nose.jpg" playsinline></video>
<nav><a href="checks.json">測試紀錄</a><a href="#stage">返回圖鑑 ↑</a></nav></main>
<dialog id="light"><div class="line"><h2 id="artname"></h2><button id="close">關閉 ×</button></div><div id="art"></div><nav><a id="master" target="_blank" rel="noopener">查看完整 PNG 原檔 ↗</a></nav></dialog>
<script>
const cars=${JSON.stringify(cards)},el=id=>document.getElementById(id),angles=[...document.querySelectorAll('[data-angle]')];
let current=cars.find(c=>c.id==='c01'),mode='nose',pair=false,prior=false,group=5,filtered=[];
const categories=['車手限定','街道跑車','特別車款','週限定','賽季與巡迴','全部','一般與活動'];
const path=(c,m)=>'images/'+c.id+'-'+m+'.jpg';
function draw(){
 const c=current,view=mode==='clay'&&c.g!==0?'side':mode;
 const a=prior?({optic:'nose',wheel:'paint',stop:'rear'}[view]||view):view;
 el('hero').src=el('orig').href=path(c,a);el('hero').alt=c.n+' '+c.shape;
 el('source').textContent=categories[c.g]+'     /     '+c.tier;el('name').textContent=c.n;
 el('mainText').textContent=(prior?'第十七版　':'')+c.n+'　·　'+c.wrap+'　/　'+c.shape;
 el('pilot').textContent=c.d?'#'+c.code+'　'+c.d:'';
 el('style').textContent=c.shape;el('len').textContent=c.length;el('wb').textContent=c.base;el('width').textContent=c.width;
 el('theme').textContent='彩繪原圖　/　'+c.wrap;
 el('master').href='../../app/art/lacquer/panel'+Math.floor(c.ink/4)+'.png';
 el('artname').textContent=c.n+'　/　'+c.wrap;
 el('art').style.backgroundImage=el('strip').style.backgroundImage='url("../../app/art/lacquer/panel'+Math.floor(c.ink/4)+'.png")';
 el('art').style.backgroundPosition=el('strip').style.backgroundPosition='center '+(c.ink%4*100/3)+'%';
 el('clay').disabled=c.g!==0;
 angles.forEach(b=>b.setAttribute('aria-pressed',b.dataset.angle===a));
 el('compare').hidden=!(pair||prior);el('stage').classList.toggle('duo',pair||prior);
 el('compare').classList.toggle('version',prior);el('options').hidden=prior;
 el('before').textContent=prior?'返回第十七版':'第十六版對照';el('before').setAttribute('aria-pressed',prior);
 el('pair').textContent=pair?'返回圖鑑':'並排比較車款';
 el('pair').setAttribute('aria-pressed',pair);
 const other=cars.find(x=>x.id===el('options').value);
 el('other').src=prior?'../paint16/'+path(c,a):path(other,a==='clay'&&other.g!==0?'side':a);
 el('otherText').textContent=prior?'第十六版　'+c.n:other.wrap;
 document.querySelectorAll('[data-id]').forEach(b=>b.setAttribute('aria-pressed',b.dataset.id===c.id));
}
function list(){
 const q=el('query').value.toLowerCase().trim();
 filtered=cars.filter(c=>(q||group===5||group===c.g||(group===6&&c.g!==0))&&[c.n,c.shape,c.d,c.wrap,c.id,c.code].join(' ').toLowerCase().includes(q));
 el('count').textContent=filtered.length+' / 87';el('wall').replaceChildren();
 for(const c of filtered){
  let b=document.createElement('button');b.dataset.id=c.id;
  let image=document.createElement('img');image.loading='lazy';image.src=path(c,'nose');image.alt=c.n;
  let n=document.createElement('span');n.textContent=c.n;
  let l=document.createElement('small');l.textContent=(c.d||c.shape)+' · '+c.wrap;
  b.append(image,n,l);b.onclick=()=>{current=c;draw();el('stage').scrollIntoView({block:'start'})};el('wall').append(b);
 }
 document.querySelectorAll('#tabs button').forEach((v,i)=>v.setAttribute('aria-pressed',!q&&group===i));
 el('prev').disabled=el('next').disabled=filtered.length===0;draw()
}
function cycle(n){if(!filtered.length)return;let i=filtered.indexOf(current);current=filtered[i<0?0:(i+n+filtered.length)%filtered.length];draw()}
categories.forEach((text,i)=>{let b=document.createElement('button');b.textContent=text+' '+(i===5?87:i===6?71:cars.filter(c=>c.g===i).length);b.onclick=()=>{group=i;el('query').value='';list();current=filtered[0];draw()};el('tabs').append(b)});
for(const c of cars)el('options').add(new Option((c.d?c.d+'  /  ':'')+c.n,c.id));
el('strip').onclick=()=>el('light').showModal();el('close').onclick=()=>el('light').close();
el('options').value='w01';el('options').onchange=draw;
el('prev').onclick=()=>cycle(-1);el('next').onclick=()=>cycle(1);el('before').onclick=()=>{prior=!prior;pair=false;draw()};el('pair').onclick=()=>{prior=false;pair=!pair;draw()};el('query').oninput=()=>{list();if(filtered.length){current=filtered[0];draw()}};
angles.forEach(b=>b.onclick=()=>{mode=b.dataset.angle;if(['wheel','optic','stop'].includes(mode))prior=false;draw()});
document.onkeydown=e=>{if(!el('light').open&&!['INPUT','SELECT','VIDEO'].includes(e.target.tagName)&&e.key.startsWith('Arrow')){if(e.key==='ArrowLeft')cycle(-1);if(e.key==='ArrowRight')cycle(1)}};
list();
</script></html>`
writeFileSync(out+'index.html',html)
console.log('GALLERY',cards.length, 'plates',new Set(cards.map(c=>c.ink)).size)
