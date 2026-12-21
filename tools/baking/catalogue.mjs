// SPDX-License-Identifier: AGPL-3.0-only
import {readFileSync as read,writeFileSync as write,copyFileSync as copy,mkdirSync,existsSync} from 'node:fs'
import {join} from 'node:path'
import assert from 'node:assert/strict'
const out=process.argv[2]
const db=JSON.parse(read(join(out,'library.json')))
const C=JSON.parse(read('app/data/catalog.json'))
const categories=[['legend'],['standard'],['rookie','story','rival','apex'],['weekly'],['tour','season','signature']]
const cards=db.cars.map(c=>{
 const spec=C.cars[c.id],group=categories.findIndex(a=>a.includes(c.category)),npc=['legend','signature'].includes(c.category)?C.npc[spec.owner].name[0]:''
 const pictures=['Preview/'+c.id+'.jpg','Preview/race'+c.id+'.jpg']
 for(const img of pictures)assert(existsSync(join(out,img)),img)
 return {id:c.id,n:c.model,paint:c.livery.name[0],body:c.body.name[0],grade:c.tier,owner:npc,g:group+1,pics:pictures,ax:c.body.base*10,w:c.body.width*10,len:c.body.length*10,models:[c.Showroom,c.Race],panel:c.livery.panel,row:c.livery.row,wheel:c.rim}
})
assert.equal(cards.length,87)
const fmt=s=>'"'+String(s).replaceAll('"','""')+'"'
const csv=[['車款代碼','車名','稀有度','車手','造型','彩繪','車長 mm','車寬 mm','軸距 mm','展示版三角面','賽道版三角面','展示版路徑','賽道版路徑','彩繪原檔','彩繪列次'],...cards.map(c=>[c.id,c.n,c.grade,c.owner,c.body,c.paint,c.len,c.w,c.ax,c.models[0].triangles,c.models[1].triangles,c.models[0].path,c.models[1].path,'paint/panel'+c.panel+'.png',c.row+1])]
write(join(out,'車款索引.csv'),'\uFEFF'+csv.map(a=>a.map(fmt).join(',')).join('\r\n')+'\r\n')
copy('tools/baking/README.md',join(out,'README.md'))
copy('tools/baking/export.py',join(out,'export.py'))
mkdirSync(join(out,'LICENSES'),{recursive:true})
for(const file of ['AGPL-3.0-only.txt','CC-BY-SA-4.0.txt'])copy(join('LICENSES',file),join(out,'LICENSES',file))
const html=`<!doctype html>
<html lang="zh-Hant"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>夜線競速　車輛素材庫</title>
<style>
*{box-sizing:border-box}body{margin:0;background:#0a1016;color:#f2f4f6;font:16px/1.5 system-ui,"Microsoft JhengHei",sans-serif;--acid:#c9ff4c;--sep:#303b47;--muted:#a2afbd;--num:"Cascadia Mono",Consolas,monospace}
main{width:94%;max-width:1560px;margin:auto;padding:24px 0 48px}button,select,input{color:inherit;background:#101921;border:1px solid var(--sep);border-radius:4px;font:inherit;padding:10px 16px;cursor:pointer}button:hover,a:hover{color:var(--acid)}:is(button,select,input,a):focus-visible{outline:2px solid #a1edff;outline-offset:3px}a{color:#c7d7df;text-decoration:none}button[aria-pressed=true]{background:var(--acid);border-color:var(--acid);color:#0b1218}
button:disabled{opacity:.38;cursor:default}
h1,h2,p,figure{margin:0}header,.bar,nav,.spread,footer{display:flex;align-items:center;gap:12px;flex-wrap:wrap}.bar,header,.spread,footer{justify-content:space-between}header{padding-bottom:17px;border-bottom:1px solid var(--sep)}
.logo{font:italic 950 clamp(22px,2.3vw,34px)/1 Arial;letter-spacing:-1px}.logo b,.active{color:var(--acid)}
header span{font-size:15px;font-weight:700;padding-left:18px;border-left:1px solid #53616d;margin-left:17px}
header a,footer{font-size:14px;color:var(--muted)}
.view{display:grid;grid-template-columns:minmax(0,2.25fr) minmax(325px,1fr);margin:22px 0;align-items:stretch;border:1px solid var(--sep);background:#111923;border-radius:8px;overflow:hidden}
figure{min-width:0;display:flex;flex-direction:column;justify-content:center;background:#0d151f}#stage{position:relative;aspect-ratio:16/9;flex-shrink:0;width:100%;isolation:isolate;overflow:hidden}
#stage img{display:block;width:100%;height:100%;object-fit:contain;position:absolute;inset:0}
#top{clip-path:inset(0 calc(100% - var(--split)) 0 0)}
#slider{position:absolute;inset:0;width:100%;height:100%;opacity:0;padding:0;margin:0;cursor:ew-resize}
#rule{position:absolute;top:0;bottom:0;left:var(--split);width:2px;background:#efffffdb;pointer-events:none}
#rule:after{content:'‹  ›';position:absolute;left:-19px;top:47%;background:#0e1923;border:1px solid #e4fafc;border-radius:100%;width:38px;height:38px;text-align:center;line-height:34px;color:var(--acid);font-size:23px}
.labels{position:absolute;top:14px;left:18px;right:18px;display:flex;justify-content:space-between;pointer-events:none}
.labels span{background:#0a1016ba;font:600 13px var(--num);padding:5px 9px;border-radius:3px}
#stage:focus-within{outline:2px solid var(--acid);outline-offset:-4px}
figcaption{display:flex;align-items:center;justify-content:center;gap:8px;padding:14px 10px;flex-wrap:wrap}
figcaption button{font-size:14px;padding:9px 16px}figcaption a{font-size:14px;margin-left:12px}
aside{padding:clamp(18px,2.1vw,32px);display:flex;flex-direction:column;justify-content:center;gap:14px}
.code{font:600 14px var(--num);color:var(--muted);letter-spacing:.06em}#grade{color:var(--acid);font:italic 900 26px Arial}
h1{font:italic 850 clamp(26px,2.55vw,43px)/1.08 Arial,"Microsoft JhengHei",sans-serif;letter-spacing:-.035em}
#shape{color:#c5d1dc;font-size:15px;margin:8px 0 2px}#skin{width:100%;aspect-ratio:4/1;background-size:100% 400%;background-repeat:no-repeat;display:block;border-radius:4px;box-shadow:inset 0 0 0 1px #ffffff1f}
dl{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:0}
dt,.micro{font-size:13px;color:var(--muted)}dd{font:600 20px var(--num);margin:3px 0}
.spec{border-top:1px solid var(--sep);padding-top:10px;font-size:14px;line-height:1.75}
.spec strong{font:600 16px var(--num);color:#dde6ed}.track{background:#2d3a45;height:4px;margin:9px 0}.track b{background:var(--acid);display:block;height:100%}
.path{background:#080e14;padding:10px 12px;font:14px var(--num);overflow-wrap:anywhere;color:#cddaea}
#prev,#next{font-weight:700;padding:9px 20px}#filters{margin:27px 0 18px;padding-top:19px;border-top:1px solid var(--sep)}
#find{cursor:text;min-width:260px;background:#0e161d}#tabs{gap:7px;margin-bottom:19px}#tabs button{font-size:14px}
#wall{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:14px}
#wall button{display:block;text-align:left;padding:0;overflow:hidden;background:#111b25;color:#f2f5f7;position:relative;border:1px solid var(--sep)}
#wall button[aria-pressed=true]{border:2px solid var(--acid)}#wall img{width:100%;display:block;aspect-ratio:16/9}
#wall strong,#wall small{display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;padding:11px 13px 0}#wall small{padding:3px 13px 12px;color:var(--muted)}#wall em{position:absolute;top:10px;left:12px;color:var(--acid);font-weight:800;font-size:14px}
#count{font:500 17px var(--num);color:var(--acid)}footer{border-top:1px solid var(--sep);margin-top:28px;padding-top:18px}
[hidden]{display:none!important}
@media(max-width:1020px){.view{grid-template-columns:1fr}aside{display:grid;grid-template-columns:1fr 1fr;gap:12px 26px}#wall{grid-template-columns:repeat(3,1fr)}}
@media(max-width:660px){main{width:94%;padding-top:16px}header span{display:block;margin:8px 0 0;padding:0;border:0}.view{margin-top:13px}aside{display:flex;gap:10px}#wall{grid-template-columns:1fr 1fr;gap:9px}#wall strong{font-size:14px}figcaption button{font-size:14px;padding:8px}figcaption a{margin-left:0}#find{width:100%}#filters{margin-top:16px}#tabs button{flex:auto}.labels{left:8px;right:8px;top:8px}#prev,#next{padding:9px 13px}#hint{font-size:12px}.bar{gap:6px}}
</style>
<main>
<header><div class="logo">NIGHTLINE <b>RUSH</b></div><b>車輛素材庫　<span class="code">VOL. 18</span></b><nav><a href="車款索引.csv" download>車款索引 ↓</a><a href="Nightline-GLB.7z" download>獨立 GLB 模型包 ↓</a></nav></header>
<section class="view" id="focus">
<figure><div id="stage" style="--split:50%"><img id="base" alt="賽道版"><img id="top" alt="展示版"><div id="rule" hidden></div><div class="labels"><span id="left"></span><span id="right" hidden>賽道版</span></div><input hidden id="slider" type="range" min="0" max="100" value="50" aria-label="左右移動比較模型細節"></div>
<figcaption><button data-mode="0">展示版</button><button data-mode="1">賽道版</button><button data-mode="2">拉桿比對</button><a id="large" target="_blank" rel="noopener">全尺寸 ↗</a></figcaption></figure>
<aside><div><div class="spread"><span id="code" class="code"></span><span id="grade"></span></div><h1 id="name"></h1><p id="shape"></p></div>
<div><a id="skin" target="_blank" rel="noopener" title="查看原始彩繪圖集"></a><div class="spread micro"><span id="art"></span><span id="row"></span></div></div>
<dl><div><dt>車長 mm</dt><dd id="length"></dd></div><div><dt>車寬 mm</dt><dd id="width"></dd></div><div><dt>軸距 mm</dt><dd id="axle"></dd></div></dl>
<div class="spec"><div class="spread"><span>展示版三角面</span><strong id="hq"></strong></div><div class="spread"><span>賽道版三角面</span><strong id="lq"></strong></div><div class="track"><b id="bar"></b></div><div class="spread"><span id="saved" class="active"></span><span class="micro">賽道版減量</span></div></div>
<div><div class="micro">模型相對路徑</div><div id="path" class="path"></div></div></aside></section>
<div class="bar"><button id="prev">‹ 上一台</button><span id="hint" class="micro">左右鍵切換車款</span><button id="next">下一台 ›</button></div>
<div id="filters" class="bar"><h2>全車索引　<span id="count"></span></h2><nav><select id="tier" aria-label="稀有度"><option value="">全部等級</option><option>SS</option><option>S</option><option>A</option><option>B</option><option>C</option></select><input id="find" placeholder="搜尋車名、車手、彩繪或代碼" aria-label="搜尋"></nav></div>
<nav id="tabs"></nav><div id="wall"></div><p id="none" hidden>沒有符合條件的車款。<button id="reset">清除篩選</button></p>
<footer><span>Nightline Rush / mars-tw　·　CC BY-SA 4.0</span><span>Blender Cycles　·　RTX 5090　·　1600 × 900</span><a href="README.md">匯入說明 ↗</a><a href="#focus">回到車款 ↑</a></footer>
</main>
<script>
const all=${JSON.stringify(cards)},$=id=>document.getElementById(id),groups=['全部','車手限定','街道跑車','特別車款','週限定','賽季與巡迴'],modes=[...document.querySelectorAll('[data-mode]')];
let current=all.find(c=>c.id==='legend15'),mode=0,group=0,shown=[];
const set=(id,value)=>$(id).textContent=value;
const make=tag=>document.createElement(tag);
function frame(){
 const c=current,a=mode===1?1:0,compare=mode===2;
 $('base').src=c.pics[1];$('top').src=c.pics[0];$('large').href=c.pics[a];
 $('slider').hidden=$('rule').hidden=$('right').hidden=!compare;
 $('stage').style.setProperty('--split',(compare?$('slider').value:(a?0:100))+'%');
 set('left',a?'賽道版':'展示版');
 modes.forEach((b,i)=>b.setAttribute('aria-pressed',mode===i));
 set('code',c.id.toUpperCase()+'   /   '+groups[c.g]);set('grade',c.grade);set('name',c.n);
 set('shape',(c.owner?c.owner+'　·　':'')+c.body);
 set('art',c.paint);set('row','圖集 '+String(c.panel).padStart(2,'0')+'　/　第 '+(c.row+1)+' 列');
 const master='paint/panel'+c.panel+'.png';
 $('skin').href=master;$('skin').style.backgroundImage='url("'+master+'")';
 $('skin').style.backgroundPosition='center '+(c.row*100/3)+'%';
 set('length',c.len);set('width',c.w);set('axle',c.ax);
 set('hq',c.models[0].triangles.toLocaleString('zh-TW'));set('lq',c.models[1].triangles.toLocaleString('zh-TW'));
 const left=100*c.models[1].triangles/c.models[0].triangles;
 set('saved',(100-left).toFixed(1)+'%');$('bar').style.width=left+'%';
 set('path',compare?c.models.map(m=>m.path).join(' • '):c.models[a].path);
 set('hint',compare?'拖曳分隔線比對細節':'左右鍵切換車款');
 for(const b of $('wall').children)b.setAttribute('aria-pressed',b.dataset.id===c.id);
}
function list(){
 const needle=$('find').value.trim().toLowerCase();
 shown=all.filter(c=>(!group||c.g===group)&&(!$('tier').value||c.grade===$('tier').value)&&[c.n,c.paint,c.owner,c.body,c.id].join(' ').toLowerCase().includes(needle));
 $('wall').replaceChildren();
 if(shown.length&&!shown.includes(current))current=shown[0];
 $('prev').disabled=$('next').disabled=shown.length<2;
 $('none').hidden=shown.length!==0;
 set('count',shown.length+' / '+all.length);
 for(const c of shown){
  const b=make('button'),img=make('img'),n=make('strong'),label=make('small'),tag=make('em');
  b.dataset.id=c.id;img.loading='lazy';img.src=c.pics[0];img.alt=c.n;
  n.textContent=c.n;label.textContent=(c.owner||c.body)+' · '+c.paint;tag.textContent=c.grade;
  b.append(img,n,label,tag);b.onclick=()=>{current=c;frame();$('focus').scrollIntoView({block:'start'})};
  $('wall').append(b);
 }
 Array.from($('tabs').children).forEach((b,i)=>b.setAttribute('aria-pressed',i===group));
 frame()
}
function step(offset){if(shown.length){current=shown[(shown.indexOf(current)+offset+shown.length)%shown.length];frame()}}
groups.forEach((name,k)=>{let b=make('button');b.textContent=name+'  '+all.filter(c=>!k||c.g===k).length;b.onclick=()=>{group=k;list()};$('tabs').append(b)});
modes.forEach((b,i)=>b.onclick=()=>{mode=i;frame()});
$('slider').oninput=()=>$('stage').style.setProperty('--split',$('slider').value+'%');
$('prev').onclick=()=>step(-1);$('next').onclick=()=>step(1);
$('tier').onchange=$('find').oninput=list;
$('reset').onclick=()=>{group=0;$('tier').value=$('find').value='';list()};
document.onkeydown=e=>{if(['INPUT','SELECT'].includes(e.target.tagName))return;if(e.key==='ArrowRight')step(1);if(e.key==='ArrowLeft')step(-1)};
list()
</script></html>`
write(join(out,'index.html'),html)
console.log('Catalogue',cards.length,'vehicles ·',cards.length*2,'renders')
