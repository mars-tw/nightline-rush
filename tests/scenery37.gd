# SPDX-License-Identifier: AGPL-3.0-only
# Godot --headless --audio-driver Dummy --path app --script ../tests/scenery37.gd -- report.json
extends SceneTree

const Road=preload("res://highway.gd")
const Sights=preload("res://landmarks35.gd")
var problems=[]
var cases=[]
var unique={}
var min_edge=INF

func verify(ok,id,why):
	if !ok:problems.append([id,why])

func clearance(verts,hwy,at):
	# Include transparent edges of the panels. Sample points along the base
	# against the same road ribbon used by the chase camera.
	var nearest=INF
	for i in range(0,verts.size(),6):
		for n in 4:
			var p=verts[i].lerp(verts[i+1],n/3.)
			var v=Vector2(p.x,p.z)
			for d in range(at-164,at+164,2):
				var a=hwy.center(d)
				var b=hwy.center(d+2)
				var q=Geometry2D.get_closest_point_to_segment(v,Vector2(a.x,a.z),Vector2(b.x,b.z))
				nearest=minf(nearest,v.distance_to(q))
	min_edge=minf(min_edge,nearest)
	return snappedf(nearest,.001)

func examine(catalog,track,length,full):
	var data=catalog.roads.routes[track]
	var cfg={"track":track,"length":length,"seed":0,"phase":0,"grade":data.grade,"bends":[]}
	var from=0
	var angle=0.
	for arc in catalog.roads.layouts[track]:
		var z=from+arc[0]
		var to=deg_to_rad(arc[2])
		cfg.bends.append([z,arc[1],angle,to-angle])
		angle=to
		from=z+arc[1]
	var hwy=Road.new().init(cfg)
	# The side and occupied interval suffice for the scenery planner.
	cfg.forks32=[]
	if full:
		for cut in data.cuts:
			cfg.forks32.append({"z":cut[0],"span":cut[1],"side":cut[2]})
	var sights=Sights.new()
	sights.track=track
	sights.site=Sights.SITES[track]
	var plan=sights.midway
	plan.plan(hwy)
	var summary={"track":track,"route":catalog.places[track][0],"length":length,
		"full":full,"marks":[],"final":plan.final_m,"photoFinishAt":plan.final_m-86}
	verify(plan.marks.size()==2,track,"midway count")
	var sheet=1+floori(track/3.)
	for item in plan.marks:
		var d=item.at
		var s=item.side
		var key="%d-%d"%[sheet,item.tile]
		if full:unique[key]=true
		verify(!hwy.underground(d)&&!hwy.underground(d-76),track,"tunnel")
		verify(d%4==0&&d>length*.2&&d<length*.81,track,"distance")
		verify(sights.opening(d,s)&&sights.opening(d-76,s),track,"occupied sight line")
		for cut in cfg.forks32:
			verify(s!=cut.side||d<=cut.z-40||d>=cut.z+cut.span+128,track,"fork")
		sights.begin()
		sights.stretch(hwy,d,s,hwy.center(d),hwy.right(d))
		var mesh=sights.layer.commit_to_arrays()
		var verts=mesh[Mesh.ARRAY_VERTEX]
		verify(verts.size()==48&&mesh[Mesh.ARRAY_TEX_UV2][0].x==4.,track,"projection")
		var gap=clearance(verts,hwy,d)
		verify(gap>7.48,track,"clearance at "+str(d))
		summary.marks.append({"at":d,"photoAt":d-76,"side":s,"sheet":sheet,"tile":item.tile,
			"water":item.sea,"width":snappedf(item.width,.01),"clearance":gap})
	var last=plan.final_m
	verify(last>length*.75&&last<length&&last%4==0,track,"finish placement")
	if last>0:
		var bad=[]
		for d in range(last-104,last+13,4):
			if hwy.underground(d):bad.append(d)
		verify(bad.is_empty(),track,"roof")
		sights.begin()
		sights.stretch(hwy,last,1,hwy.center(last),hwy.right(last))
		var deck=sights.layer.commit_to_arrays()[Mesh.ARRAY_VERTEX]
		var flashes=plan.effects_mesh.commit_to_arrays()[Mesh.ARRAY_VERTEX]
		summary.standClearance=clearance(deck,hwy,last)
		verify(summary.standClearance>7.48,track,"stands clearance")
		verify(deck.size()==4*7*6&&flashes.size()==(20+3+1)*6,track,"festival data")
	cases.append(summary)

func _initialize():
	if DisplayServer.get_name()!="headless"||OS.get_cmdline_user_args().size()!=1:
		quit(2)
		return
	var catalog=JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
	for track in 18:examine(catalog,track,catalog.roads.lengths[track],true)
	examine(catalog,0,catalog.missions[0].length,false)
	verify(unique.size()==36,-1,"repeated tiles")
	var report={"method":"Godot headless. Full routes with marked fork intervals and the first story route without forks. Centerline from the game catalog, sample four points along each panel base within +/-164 m, including transparent margins. Asphalt extends 7.48 m. No camera or device measurements.",
		"uniqueTiles":unique.size(),"minimumCentreDistance":snappedf(min_edge,.001),"cases":cases,"issues":problems}
	var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"  "))
	f.close()
	print("Scenery37: ",unique.size()," tiles, ",cases.size()," placements, ",problems)
	quit(0 if problems.is_empty() else 1)
