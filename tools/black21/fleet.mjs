// SPDX-License-Identifier: AGPL-3.0-only
export function fleet21(cars){
 const designs=[
  ['PHANTOM R32X','123348','38dcf9',2,566,[66,72,77,69,73,70],[0,2,1,2,0]],
  ['RAIJIN GT','581522','ffd031',2,607,[71,79,77,73,87,66],[0,1,3,1,0]],
  ['TITAN RS','1a1920','ff7223',3,720,[88,90,62,78,75,85],[0,3,2,2,0]],
  ['VECTOR GT-S','153778','cce3fa',3,743,[75,73,90,93,77,74],[0,2,1,1,0]],
  ['ECLIPSE V12','2b0d4d','fa4bcc',3,785,[92,86,76,72,75,97],[0,3,3,2,0]],
  ['REGALIA LM','3a0e26','ffcf71',4,894,[96,92,89,91,82,95],[0,1,2,2,0]],
  ['SPECTRE RX','092618','97ef30',4,913,[85,91,98,94,99,83],[0,3,1,1,0]],
  ['X-01 IMPERATOR','0e121b','efba45',4,960,[96,99,92,93,94,99],[0,1,3,2,0]]
 ]
 designs.forEach(([name,color,accent,tier,pi,stats,kit],i)=>{
   const id='bp0'+(i+1)
   if(cars[id])throw Error('duplicate reward')
   cars[id]={id,name,body:id,color,accent,tier,pi,stats,kit,model:87+i,number:81+i,mark:['TRACE','THUNDER','FORGE','COURIER','TWINS','REBORN','CIPHER','IMPERATOR'][i],source:'black21',owner:2*i+1}
 })
}
