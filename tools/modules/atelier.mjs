// SPDX-License-Identifier: AGPL-3.0-only
import {readFileSync,writeFileSync,existsSync} from 'node:fs'
import {join} from 'node:path'
const root=process.argv[2]
const cars=Object.values(JSON.parse(readFileSync('app/data/modules.json')).cars).map(x=>({id:x.id,name:x.name,body:x.body.name[0],label:x.surface.name[0],rim:x.rim,kit:x.kit,base:x.body.base,deck:x.parts.Wing3.extent[0],wheelbase:x.body.base*10}))
const examples=['c01','legend15','r02','w01']
for(const c of cars)if(!existsSync(join(root,'Preview',c.id+'.jpg')))throw Error(c.id)
const html=`<!doctype html><html lang="zh-Hant"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>夜線競速　模組工坊</title>
<style>
*{box-sizing:border-box}body{background:#0b1017;color:#f0f4fa;font:16px/1.5 system-ui,"Microsoft JhengHei",sans-serif;margin:0}
main{width:94%;max-width:1450px;margin:auto;padding:20px 0 60px}header,nav,.bar{display:flex;align-items:center;justify-content:space-between;flex-wrap:wrap;gap:12px}
header{border-bottom:1px solid #304357;padding-bottom:16px}h1{font-size:clamp(23px,2.5vw,36px);margin:0;letter-spacing:-.04em}small,label,footer{color:#a9bed1;font-size:14px}header strong{font:italic 950 27px Arial}b,strong span,a{color:#beff52}a{text-decoration:none}nav{justify-content:flex-start}nav a{padding:9px 12px;font-weight:700;color:#86e4ee}
article{display:grid;grid-template-columns:minmax(0,2.3fr) minmax(320px,1fr);gap:18px;background:#131e29;border:1px solid #293b4d;margin:20px 0 12px;border-radius:8px;overflow:hidden}
figure{margin:0;align-self:center}aside,figcaption{padding:16px 21px}aside{display:flex;flex-direction:column;gap:13px;justify-content:center}
img{display:block;max-width:100%;width:100%;aspect-ratio:16/9;object-fit:contain}
select,input,button{background:#0d151e;border:1px solid #344a5d;color:#ecf0f4;font:inherit;border-radius:5px;padding:10px;cursor:pointer;min-width:0}
button:hover,select:hover,button[aria-pressed=true]{border-color:#beff52}select{width:100%;display:block;margin-top:4px}
aside section{display:grid;grid-template-columns:1fr 1fr;gap:12px}p{margin:0;color:#a7bbce;font-size:14px}#make{background:#beff52;color:#0d151e;border:none;font-weight:800;padding:13px}
h2{margin:20px 0 12px;font-size:21px}#wall{display:grid;grid-template-columns:repeat(5,1fr);gap:12px}#wall button{padding:0;overflow:hidden;text-align:left}#wall button span,#wall button small{display:block;margin:10px 12px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}footer{padding-top:20px;margin-top:22px;border-top:1px solid #344a5d}
#notes{color:#86e4ee}#switch{font-weight:700;color:#86e4ee}#search{cursor:text;max-width:100%}
@media(max-width:950px){article{grid-template-columns:1fr}#wall{grid-template-columns:repeat(3,1fr)}aside{padding-top:0}}@media(max-width:580px){#wall{grid-template-columns:1fr 1fr}select,input,button{font-size:14px}header strong{font-size:23px}nav a{padding:0}}
</style>
<main><header><strong>NIGHTLINE <span>RUSH</span>　/　19</strong><nav><a href="README.md">組裝說明</a><a id="movie" href="Nightline-Modular.mp4">實跑影片 ↗</a><a id="zip" href="White-Kit.7z" download>下載白模庫 ↓</a></nav></header>
<article id="work"><figure><a id="full" target="_blank" rel="noopener"><img id="preview" alt="原廠白模"></a>
<figcaption><div class="bar"><div><small id="series"></small><h1 id="model"></h1></div><button id="switch">查看拆件示例</button></div>
<div class="bar" style="margin-top:14px"><button id="prev">‹ 上一台</button><small id="number"></small><button id="next">下一台 ›</button></div></figcaption></figure>
<aside><h2>白模組裝單</h2><label>車身精度<select id="quality"><option value="Showroom">車庫展示</option><option value="Race">輕量賽道</option></select></label>
<label>尾翼來源<select id="donor"></select></label>
<section><label>輪圈<select id="rim"></select></label><label>尾翼<select id="wing"></select></label><label>空力套件<select id="aero"></select></label><label>拉線<select id="stripe"></select></label></section>
<label><input type="checkbox" id="apart"> 匯出拆件展示</label>
<p id="notes">圖片為原廠白模或拆件示例。選項會寫入組裝單，生成 GLB 後可檢視新配置。</p>
<button id="make">下載組裝單 JSON ↓</button><p>將下載的組裝單拖到解壓後的 Build.cmd。跨車款尾翼須檢查支架間隙。</p></aside></article>
<div class="bar"><h2>選擇車體　<b id="total"></b></h2><input type="search" id="search" aria-label="搜尋" placeholder="車名、車型或彩繪"></div><div id="wall"></div>
<footer>Nightline Rush / mars-tw　·　車體與配件 CC BY-SA 4.0　·　87 台車體　/　796 個可拆件</footer></main>
<script>
const cars=${JSON.stringify(cars)},examples=${JSON.stringify(examples)},el=id=>document.getElementById(id);
let current=cars.find(c=>c.id==='legend15'),explode=false,visible=cars;
function opt(id,set){set.forEach(([v,t])=>el(id).add(new Option(t,v)))}
function range(labels){return labels.map((l,i)=>[i,l])}
opt('donor',cars.map(c=>[c.id,c.name]));
opt('rim',range(['六輻','鍛造五爪','雙肋八爪','渦扇','雙肋五爪','九輻','雙肋七爪','十二輻']));
opt('wing',[[-1,'無尾翼'],...range(['原廠','鴨尾','單層','雙層'])]);opt('aero',range(['原廠','側裙前鏟','擴散風刀']));opt('stripe',range(['無','單線','雙線','側肩']));
function picture(){let c=current;
 el('full').href=el('preview').src='Preview/'+(explode?'exploded_':'')+c.id+'.jpg';
 el('preview').alt=c.name+(explode?' 拆件示例':' 原廠白模');
 el('switch').hidden=!examples.includes(c.id);el('switch').textContent=explode?'回到整車':'查看拆件示例'
}
function choose(c){current=c;explode=false;
 el('series').textContent=c.id.toUpperCase()+'　·　'+c.body+'　/　'+c.wheelbase+' mm';
 el('model').textContent=c.name;el('number').textContent='痛貼定位　引擎蓋、左右車門、車頂、後艙蓋';
 for(const [id,v]of Object.entries({donor:c.id,rim:c.rim,wing:c.kit[2],aero:c.kit[3],stripe:c.kit[4]}))el(id).value=v;
 for(const b of el('wall').children)b.setAttribute('aria-pressed',b.dataset.id===c.id);
 picture()
}
function filter(){const q=el('search').value.toLowerCase().trim();visible=cars.filter(c=>[c.id,c.name,c.body,c.label].join(' ').toLowerCase().includes(q));el('total').textContent=visible.length+' / 87';el('wall').replaceChildren();
 for(const c of visible){const b=document.createElement('button'),p=document.createElement('img'),n=document.createElement('span'),l=document.createElement('small');p.src='Preview/'+c.id+'.jpg';p.loading='lazy';p.alt=c.name;n.textContent=c.name;l.textContent=c.body+' · '+c.label;b.append(p,n,l);b.dataset.id=c.id;b.onclick=()=>{choose(c);el('work').scrollIntoView({block:'start'})};el('wall').append(b)}
 el('prev').disabled=el('next').disabled=!visible.length;if(visible.length)choose(visible.includes(current)?current:visible[0])
}
function recipe(){return {base:current.id,tier:el('quality').value,wing_from:el('donor').value,rim:+el('rim').value,wing:+el('wing').value,aero:+el('aero').value,stripe:+el('stripe').value,exploded:el('apart').checked}}
el('make').onclick=()=>{let a=document.createElement('a');a.download=current.id+'-design.json';a.href=URL.createObjectURL(new Blob([JSON.stringify(recipe(),null,2)],{type:'application/json'}));a.click();setTimeout(()=>URL.revokeObjectURL(a.href),1000)};
el('switch').onclick=()=>{explode=!explode;picture()};el('search').oninput=filter;el('prev').onclick=()=>choose(visible[(visible.indexOf(current)+visible.length-1)%visible.length]);el('next').onclick=()=>choose(visible[(visible.indexOf(current)+1)%visible.length]);
filter();
</script></html>`
writeFileSync(join(root,'index.html'),html)
if(process.argv[3])writeFileSync(join(process.argv[3],'index.html'),html.replace(/<a id="movie".*?<\/a><a id="zip".*?<\/a>/,''))
