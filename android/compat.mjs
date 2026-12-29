// 舊版 Android System WebView 補齊本遊戲用到的三個標準函式。
if(typeof structuredClone!=='function')globalThis.structuredClone=v=>v===undefined?undefined:JSON.parse(JSON.stringify(v))
if(!Object.hasOwn)Object.hasOwn=(o,k)=>Object.prototype.hasOwnProperty.call(o,k)
if(!Array.prototype.at)Object.defineProperty(Array.prototype,'at',{value(n){n=Math.trunc(n)||0;return this[n<0?this.length+n:n]},writable:true,configurable:true})
