// SPDX-License-Identifier: AGPL-3.0-only
// Refresh hashes only after reviewing the source and attribution. Never auto-add files.
import {readFileSync,writeFileSync} from 'node:fs'
import {createHash} from 'node:crypto'
const hash=d=>createHash('sha256').update(d).digest('hex')
const spec=JSON.parse(readFileSync('skins/manifest.json'))
const catalog=JSON.parse(readFileSync('app/data/catalog.json'))
const digest=name=>{if(!/^(app|tools|skins)\/[a-zA-Z0-9_.\/-]+$/.test(name)||name.includes('..'))throw Error('Invalid source');return hash(readFileSync(name))}
for(const a of spec.files){a.sha256=digest(a.path);a.sourceSha256=digest(a.source)}
spec.coachwork.sourceSha256=digest(spec.coachwork.source)
spec.styles.sourceSha256=digest(spec.styles.source)
spec.styles.paddock.sha256=digest(spec.styles.paddock.source)
for(const k of ['cars','decals'])spec.styles[k]=Object.fromEntries(Object.entries(catalog[k]).map(([id,v])=>[id,hash(JSON.stringify(v))]))
writeFileSync('skins/manifest.json',JSON.stringify(spec,null,2)+'\n')

