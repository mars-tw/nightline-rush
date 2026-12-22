// Only staged into a disposable physical QA pack, never linked into normal careers.
import {init21,act21} from '../server/black21.mjs'
export function car(){
 const p=profile()
 p.offline=true
 const t=Date.UTC(2026,11,22)
 const state=init21(p,t)
 for(let i=0;i<16;i++)state.stars[i]=2
 state.choice={0:1,1:1}
 act21(p,{type:'build',index:9},current(t),t,'bench',setup)
 p.car='bp01'
 return act21(p,{type:'start',index:16,loan:false},current(t),t,'grid',setup).spec
}
