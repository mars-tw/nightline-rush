// SPDX-License-Identifier: AGPL-3.0-only
// Offline salted PBKDF2-HMAC-SHA256 redeem code verification.
// Zero plaintext codes live here; only per-code random salts and derived hashes.
const K=[
 0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
 0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
 0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
 0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
 0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
 0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
 0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
 0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
]
const W=new Int32Array(64)
function sha256(bytes){
 const len=bytes.length,bitLen=len*8
 const padLen=((len+9+63)&~63)
 const buf=new Uint8Array(padLen)
 buf.set(bytes);buf[len]=0x80
 buf[padLen-4]=(bitLen>>>24)&255;buf[padLen-3]=(bitLen>>>16)&255;buf[padLen-2]=(bitLen>>>8)&255;buf[padLen-1]=bitLen&255
 let h0=0x6a09e667|0,h1=0xbb67ae85|0,h2=0x3c6ef372|0,h3=0xa54ff53a|0
 let h4=0x510e527f|0,h5=0x9b05688c|0,h6=0x1f83d9ab|0,h7=0x5be0cd19|0
 for(let o=0;o<padLen;o+=64){
  for(let i=0;i<16;i++)W[i]=(buf[o+i*4]<<24)|(buf[o+i*4+1]<<16)|(buf[o+i*4+2]<<8)|buf[o+i*4+3]
  for(let i=16;i<64;i++){
   const x=W[i-15],y=W[i-2]
   const s0=((x>>>7)|(x<<25))^((x>>>18)|(x<<14))^(x>>>3)
   const s1=((y>>>17)|(y<<15))^((y>>>19)|(y<<13))^(y>>>10)
   W[i]=(W[i-16]+s0+W[i-7]+s1)|0
  }
  let a=h0,b=h1,c=h2,d=h3,e=h4,f=h5,g=h6,h=h7
  for(let i=0;i<64;i++){
   const S1=((e>>>6)|(e<<26))^((e>>>11)|(e<<21))^((e>>>25)|(e<<7))
   const ch=(e&f)^(~e&g)
   const t1=(h+S1+ch+K[i]+W[i])|0
   const S0=((a>>>2)|(a<<30))^((a>>>13)|(a<<19))^((a>>>22)|(a<<10))
   const maj=(a&b)^(a&c)^(b&c)
   const t2=(S0+maj)|0
   h=g;g=f;f=e;e=(d+t1)|0;d=c;c=b;b=a;a=(t1+t2)|0
  }
  h0=(h0+a)|0;h1=(h1+b)|0;h2=(h2+c)|0;h3=(h3+d)|0
  h4=(h4+e)|0;h5=(h5+f)|0;h6=(h6+g)|0;h7=(h7+h)|0
 }
 const out=new Uint8Array(32)
 const hs=[h0,h1,h2,h3,h4,h5,h6,h7]
 for(let i=0;i<8;i++){out[i*4]=(hs[i]>>>24)&255;out[i*4+1]=(hs[i]>>>16)&255;out[i*4+2]=(hs[i]>>>8)&255;out[i*4+3]=hs[i]&255}
 return out
}
function hmacSha256(key,msg){
 const k=key.length>64?sha256(key):key
 const ipad=new Uint8Array(64+msg.length),opad=new Uint8Array(96)
 for(let i=0;i<64;i++){const b=i<k.length?k[i]:0;ipad[i]=b^0x36;opad[i]=b^0x5c}
 ipad.set(msg,64)
 opad.set(sha256(ipad),64)
 return sha256(opad)
}
function utf8(s){
 const out=[]
 for(let i=0;i<s.length;i++){
  const c=s.charCodeAt(i)
  if(c<128)out.push(c)
  else if(c<2048){out.push(0xc0|(c>>6),0x80|(c&63))}
  else{out.push(0xe0|(c>>12),0x80|((c>>6)&63),0x80|(c&63))}
 }
 return new Uint8Array(out)
}
function hexToBytes(h){
 const out=new Uint8Array(h.length>>1)
 for(let i=0;i<out.length;i++)out[i]=parseInt(h.slice(i*2,i*2+2),16)
 return out
}
function bytesToHex(b){
 let s='';for(let i=0;i<b.length;i++)s+=b[i].toString(16).padStart(2,'0')
 return s
}
export function pbkdf2Sha256(password,saltHex,iterations=10000){
 const pw=utf8(password),salt=hexToBytes(saltHex)
 const block=new Uint8Array(salt.length+4)
 block.set(salt);block[salt.length+3]=1
 let u=hmacSha256(pw,block)
 const t=new Uint8Array(u)
 for(let i=1;i<iterations;i++){
  u=hmacSha256(pw,u)
  for(let j=0;j<32;j++)t[j]^=u[j]
 }
 return bytesToHex(t)
}
export function normalizeCode(raw){
 if(typeof raw!=='string')return ''
 return raw.replace(/[\s\u3000\u200b-]+/g,'').toUpperCase()
}
function sameHex(a,b){
 if(a.length!==b.length)return false
 let diff=0
 for(let i=0;i<a.length;i++)diff|=a.charCodeAt(i)^b.charCodeAt(i)
 return diff===0
}
// 有效期到 2027-03-31 23:59:59+08:00 (Taiwan time)
export const FOUNDER_EXPIRY=Date.UTC(2027,2,31,15,59,59)
export const ITERATIONS=10000
// __CODE_TABLE_START__
export const CODE_TABLE=[
 {
  "id": "gm1",
  "kind": "gm",
  "salt": "617b76e78496754394b8329debc24178",
  "hash": "73bcfa54d68b08715301d6563b928338b7498a29a6fcb2efecb2df1c1b1e60ab"
 },
 {
  "id": "gm2",
  "kind": "gm",
  "salt": "281402fbdda5dd430380036555487147",
  "hash": "24916901b1dc75d8b7c6907d4576f4fc98192ea92b909f2aeabf548a95f3d76c"
 },
 {
  "id": "founder1",
  "kind": "founder",
  "salt": "4598ee496a8d308e9e859b9e5c0f79f8",
  "hash": "3bc563e42a101528476b3f61fe9f6fcb606059afacb73bd9c14bd3a2296ea4d6",
  "expires": 1806508799000
 },
 {
  "id": "ev1",
  "kind": "event",
  "salt": "d71114b6b302213baf4740869c6a467f",
  "hash": "736954a29efd77549e372533360a4151882fc1e21e79a9e09f23f2a97fa6c0ac"
 },
 {
  "id": "ev2",
  "kind": "event",
  "salt": "4dce0de3757da2ef460f6f4a53187c4b",
  "hash": "745879d113b9d5b39005bedd3f9d86cab7840bc7b4123e9531bea76037d65180"
 },
 {
  "id": "ev3",
  "kind": "event",
  "salt": "4b1dab73f543d67130293d3027a0d5e1",
  "hash": "125d16b45912dff5cf93175be16dc9e09ffa7f53db17a0e4f3b1090c9e638e17"
 },
 {
  "id": "ev4",
  "kind": "event",
  "salt": "a02661f8990d38f1cd6a11d93948f2ec",
  "hash": "df5544e2cde74d4aca12ea7ef021b38ecd28e438ab8abed97f7775ec6431064e"
 },
 {
  "id": "ev5",
  "kind": "event",
  "salt": "63e4348f78e547d11ed688c2053c8854",
  "hash": "124409e17bdc803f7fe818ca013f160d376b02e6a9c815dad72c277f0ca0342d"
 },
 {
  "id": "apple_review",
  "kind": "review",
  "salt": "c2f2d35ebfdb822ed28f52ed048a206f",
  "hash": "9a6007fce67b1db1d36a725fd39bbb91aa6d8615ebec23a67c932d2684e7aa87"
 }
]
// __CODE_TABLE_END__

export function matchCode(raw,now){
 const clean=normalizeCode(raw)
 if(!/^[23456789ABCDEFGHJKLMNPQRSTUVWXYZ]{16}$/.test(clean))return null
 for(const entry of CODE_TABLE){
  const derived=pbkdf2Sha256(clean,entry.salt,ITERATIONS)
  if(sameHex(derived,entry.hash)){
   if(entry.expires&&now>entry.expires)return {expired:true,id:entry.id,kind:entry.kind}
   return {expired:false,id:entry.id,kind:entry.kind}
  }
 }
 return null
}
