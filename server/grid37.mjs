// SPDX-License-Identifier: AGPL-3.0-only
// Resolve the solo field once, before fitting the physical hulls. A rematch,
// replay or later cup round must get the same car for the same driver.
const reserves=['c04','c05','c08','c10','c11','c12','c13','c15','c16','c18','c21','c22','c24','w03','w11','w18']
const rgb=hex=>[0,2,4].map(n=>parseInt(hex.slice(n,n+2),16))
const distance=(a,b)=>a.reduce((sum,v,i)=>sum+(v-b[i])**2,0)
export function assignGrid37(grid,fleet,featured=false){
 const {cars,league}=fleet
 const shapes=new Set(),tails=new Set(),colours=[]
 const mark=d=>{
  const car=cars[d.id]
  shapes.add(car.shell.shape);tails.add(car.shell.tail)
  colours.push(rgb(league.palette[d.kit?.[0]]||(d.id==='c01'?'d9180c':car.color)))
 }
 for(const d of grid)if(d.h){
  mark(d)
  // Reserve the relief car before the race so rivals keep their identities
  // across the halfway exchange. The next car also has its own paint kit.
  if(d.bp?.mode==='relay'&&d.bp.second)mark(d.bp.second)
 }
 const rivals=grid.filter(d=>!d.h)
 // Give the featured driver first choice of their car. Keep the slot,
 // driver, PI, skills, points, guest wrap and patrol flags intact.
 for(const d of rivals.sort((a,b)=>Number(!!b.lead||b.guest!=null)-Number(!!a.lead||a.guest!=null))){
  // A challenge card promises a particular model and kit. Preserve those
  // details when they do not collide with the player's chosen car.
  const pinned=d.slot===1&&featured
  if(pinned&&!shapes.has(cars[d.id].shell.shape)){
   const colour=rgb(league.palette[d.kit?.[0]]||cars[d.id].color)
   if(colours.every(other=>distance(colour,other)>0)){mark(d);continue}
  }
  const offset=(d.npc*7+d.slot)%reserves.length
  const choices=[d.id,...reserves.slice(offset),...reserves.slice(0,offset)]
  const distinct=choices.filter(id=>!shapes.has(cars[id].shell.shape))
  d.id=pinned&&distinct.includes(d.id)?d.id:distinct.find(id=>!tails.has(cars[id].shell.tail))??distinct[0]
  // Keep team colours if legible against the rest of the pack. Otherwise
  // choose the paint with the largest distance to its nearest neighbour.
  const kit=d.kit?.slice()??[]
  const preferred=kit[0]||fleet.npc[d.npc]?.kit[0]
  let best=-1
  for(let i=1;i<league.palette.length;i++){
   const candidate=rgb(league.palette[i])
   const nearest=Math.min(...colours.map(other=>distance(candidate,other)))
   const score=nearest+(i===preferred&&nearest>=14000?65000:0)
   if(score>best){kit[0]=i;best=score}
  }
  kit[1]=1+(d.npc+d.slot)%6
  kit[2]=[0,1,3,4,2,5][d.slot]
  kit[3]??=0
  kit[4]??=0
  d.kit=kit
  if(d.guest==null&&!d.police)d.film=0 // Each model has its own authored design.
  mark(d)
 }
}
