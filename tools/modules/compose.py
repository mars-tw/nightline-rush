# SPDX-License-Identifier: AGPL-3.0-only
"""Assemble an editable white concept from an individual body, donor wing and a kit."""
import argparse,math,json,sys
from pathlib import Path
from modules import White,Source,save,read,AXLES,DECALS

def compose(root,opts):
    car=opts['base']
    plan=read(root/'Plans'/(car+'.json'))
    kit=plan['kit']
    tier=opts.get('tier','Showroom')
    assert tier in ('Showroom','Race')
    label='Coachwork' if tier=='Showroom' else 'RoadBody'
    shell=Source(root/tier/(car+'.glb'))
    exploded=opts.get('exploded',False)
    build=White('exploded' if exploded else 'configured')
    build.g['extras'].update(base=car,recipe=opts)
    build.add(label,shell.mesh(label))
    for name,point in plan['sockets'].items():
        if name not in AXLES:build.marker(name,point)
    build.marker('DoorL',plan['decalZones']['DoorL']['origin'])
    def shift(point,d):return [p+q for p,q in zip(point,d)] if exploded else point
    for slot,limit,fitted,delta in [('Wing',3,kit[2],[0,.82,.22]),('Aero',2,kit[3],[0,-.59,0]),('Stripe',3,kit[4],[0,.55,0])]:
        variant=opts.get(slot.lower(),fitted)
        if variant==-1 or (variant==0 and slot!='Wing'):continue
        assert isinstance(variant,int) and 0<=variant<=limit
        code=slot+str(variant)
        donor=opts.get('wing_from',car) if slot=='Wing' else car
        source=Source(root/'Parts'/donor/(code+'.glb'))
        outname=slot+str(variant)
        loc=shift(plan['parts'][code]['origin'],delta)
        build.add(outname,source.mesh(code),loc=loc)
        if donor!=car:
            other=read(root/'Plans'/(donor+'.json'))
            scale=plan['parts'][code]['extent'][0]/max(.01,other['parts'][code]['extent'][0])
            if not .68<scale<1.45:raise ValueError('wing needs a custom bracket')
            build.g['nodes'][-1]['scale']=[scale,1,1]
    def tool(n):return Source(root/'Hardware'/(n+'.glb')).mesh(n)
    for hub in AXLES:
        s=1 if hub.endswith('R') else -1
        a=plan['sockets'][hub]
        build.add(hub,tool(hub),loc=shift(a,[s*.55,0,0]))
        choice=opts.get('rim',plan['rim'])
        assert isinstance(choice,int) and 0<=choice<8
        rim='Rim'+str(choice)
        build.add(rim+'_'+hub,tool(rim),loc=shift(a,[s*1.06,0,0]))
        if s<0:build.g['nodes'][-1]['rotation']=[0,1,0,0]
        build.add('Caliper_'+hub,tool('Caliper'),loc=shift(a,[s*.24,0,0]))
        build.g['nodes'][-1]['scale']=[s,1,1] if hub.startswith('Front')else [s,.91,-.91]
    return build.pack()

if __name__=='__main__':
    ap=argparse.ArgumentParser()
    ap.add_argument('root',type=Path)
    ap.add_argument('recipe',type=Path)
    ap.add_argument('output',type=Path)
    args=ap.parse_args()
    if args.output.exists():ap.error('Provide a new output name.')
    save(args.output,compose(args.root,read(args.recipe)))
