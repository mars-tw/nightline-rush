import {createHmac,createHash,timingSafeEqual,X509Certificate,verify} from 'node:crypto'
import {guard} from './domain.mjs'
const sha=x=>createHash('sha256').update(x).digest('hex')
function mac(key,body){
 guard(key&&key.length>=32,'configuration')
 return createHmac('sha256',key).update(body).digest('base64url')
}
export function sign(key,data){
 const raw=Buffer.from(JSON.stringify(data)).toString('base64url')
 return raw+'.'+mac(key,raw)
}
export function open(key,token,use,now=Date.now()){
 guard(typeof token==='string'&&token.length<2048,'unauthorized')
 const parts=token.split('.'),sig=Buffer.from(parts[1]||''),expected=Buffer.from(mac(key,parts[0]))
 guard(parts.length===2&&sig.length===expected.length&&timingSafeEqual(sig,expected),'unauthorized')
 const body=JSON.parse(Buffer.from(parts[0],'base64url'))
 guard(body.exp>now&&body.use===use,'unauthorized')
 return body
}
export async function apple(env,a,now){
 guard(Math.abs(now-Number(a.ts))<180000&&typeof a.id==='string'&&a.id.length<256,'stale')
 const url=new URL(a.url)
 guard(url.origin==='https://static.gc.apple.com'&&!url.username&&!url.password&&/^\/public-key\/[a-zA-Z0-9._-]+\.cer$/.test(url.pathname)&&!url.search&&!url.hash,'origin')
 const res=await fetch(url.href,{redirect:'manual',cf:{cacheTtl:3600,cacheEverything:true}})
 guard(res.ok,'certificate')
 const cert=new X509Certificate(Buffer.from(await res.arrayBuffer()))
 const stamp=Buffer.alloc(8);stamp.writeBigUInt64BE(BigInt(a.ts))
 const bytes=Buffer.concat([Buffer.from(a.id),Buffer.from(env.BUNDLE_ID),stamp,Buffer.from(a.salt,'base64')])
 guard(verify('RSA-SHA256',bytes,cert.publicKey,Buffer.from(a.proof,'base64')),'identity')
 // One-time proofs only matter while Apple's timestamp is still accepted. Drop the old ones.
 await env.DB.batch([env.DB.prepare('DELETE FROM auth_replays WHERE expires<=?').bind(now),env.DB.prepare('INSERT INTO auth_replays VALUES (?,?)').bind(sha(bytes),now+360000)])
 return sha(env.BUNDLE_ID+'/'+a.id)
}
// Google's P-256 signatures are DER sequences; WebCrypto uses fixed-width r || s.
export function rawSignature(der){
 guard(der[0]===48&&der.length===der[1]+2,'der')
 const out=new Uint8Array(64)
 let pos=2
 for(const start of [0,32]){
  guard(der[pos++]===2,'der')
  let len=der[pos++]
  guard(len>=1&&len<=33&&pos+len<=der.length&&der[pos]<128,'der')
  if(len>1&&der[pos]===0){guard(der[pos+1]>=128,'der');pos++;len--}
  guard(len<=32,'der')
  out.set(der.subarray(pos,pos+len),start+32-len)
  pos+=len
 }
 guard(pos===der.length,'der')
 return out
}
let adKeys,until=0,asked=0
export async function verifySSV(url,env,now){
 const args=url.searchParams
 const probe=args.get('custom_data')==='nightline-verify-v1'
 const unit=!!env.AD_UNIT&&[env.AD_UNIT,env.AD_UNIT.split('/').pop()].includes(args.get('ad_unit'))
 const reward=args.get('reward_amount')==='1'&&args.get('reward_item')===env.AD_REWARD
 guard(probe||(unit&&reward),'unit')
 const raw=url.search.slice(1),i=raw.indexOf('&signature=')
 guard(i>0&&/^signature=[^&]+&key_id=\d+$/.test(raw.slice(i+1)),'signature')
 // An unknown key may be a rotation. Ask again at most once a minute, whatever callers send.
 if(now>until||now-asked>60000&&!adKeys?.some(k=>String(k.keyId)===args.get('key_id'))){
  asked=now
  const r=await fetch('https://www.gstatic.com/admob/reward/verifier-keys.json',{redirect:'manual'})
  guard(r.ok,'verifier');adKeys=(await r.json()).keys;until=now+3600000
 }
 const key=adKeys.find(k=>String(k.keyId)===args.get('key_id'))
 guard(key?.base64,'no-key')
 const publicKey=await crypto.subtle.importKey('spki',Buffer.from(key.base64,'base64'),{name:'ECDSA',namedCurve:'P-256'},false,['verify'])
 const signature=rawSignature(Buffer.from(args.get('signature'),'base64url'))
 guard(await crypto.subtle.verify({name:'ECDSA',hash:'SHA-256'},publicKey,signature,Buffer.from(raw.slice(0,i))),'signature')
 if(probe)return {probe:true,unit,reward}
 const grant=open(env.SIGNING_KEY,args.get('custom_data'),'reward',now)
 const tx=args.get('transaction_id')
 const stamp=Number(args.get('timestamp')),ms=stamp>1e14?stamp/1000:stamp
 guard(tx&&tx.length<255&&ms>=grant.ts-30000&&ms<=now+30000,'transaction')
 return {...grant,tx}
}
