# SPDX-License-Identifier: AGPL-3.0-only
# The same moving assemblies, tyre contacts and camber used in racing drive these camera cuts.
extends RefCounted
var game
var elapsed=0.
var duration=10.
var shot=0
var chapter=0
var cars=[]
var done=Callable()
var live=false
var heading
var fade
var caption
var lighted=false
func start(g,c,n,callback):
	game=g;chapter=c;shot=n;elapsed=0.;live=true;done=callback
	duration=11. if n==3 else (12. if n>=4 else 8.5+.45*c)
	var act=g.C.black21.acts[c]
	g.clear("bp_film",c==7)
	g.show_world(true)
	g.scene_view.material=null
	g.backdrop.texture=g.SKY
	var cast=g.C.npc[act.actors[1]]
	var label=g.l(act.name)
	if n>=4:label=g.l(g.C.black21.endings[n-4][0])
	if n==3:
		label=g.namecar(act.car)
		g.world.garage(g.C.cars[act.car],{},true,g.saved_kit(act.car))
		lighted=false
		reveal(g.world,0)
		g.loop.play_cue(g.loop.GARAGE)
	else:
		var cfg=g.C.black21.shots[c][mini(n,2)].duplicate(true)
		var hero=act.car if n>=4||n==1 else g.p.car
		var rival=g.C.stories.roster[act.actors[1]].key if g.C.stories.roster[act.actors[1]].has("key") else cast.career.key
		if n>=4:rival="legend15"
		var grid=[{"id":hero,"h":true},{"id":rival,"h":false,"alias":cast.alias,"npc":act.actors[1]}]
		cars=[frame(0.),frame(4.)]
		g.world.english=g.lang==1
		g.world.race({"cfg":cfg,"grid":grid,"you":0,"initial":{"cars":cars}})
		g.world.vehicles[1].get_node("RacerTag").modulate=Color.TRANSPARENT
		g.loop.play_cue(g.loop.XUAN if c==7||n>=4 else g.loop.race_cue(int(cfg.track),{}),true)
		g.engine.play()
	var k=g.kit
	var strip=k.safe.y+40.
	g.block(-200,-200,k.size.x+400,200+strip,Color("040710"))
	g.block(-200,k.size.y-56,k.size.x+400,260,Color("040710"))
	g.txt(k.left(),k.safe.y+4,320,34,g.tr2("黑峰密令   第 %d 章","Black Apex   Chapter %d")%(c+1),14,g.GOLD)
	heading=g.txt(k.left(),k.size.y-54,k.size.x*.5,46,label,20,g.WHITE)
	caption=g.txt(k.size.x*.5,k.size.y-54,k.right()-k.size.x*.5,46,g.l(g.C.places[act.tracks[[0,4,9,9,9,9,9][n]]]),14,g.AQUA,false,2)
	fade=g.block(-200,-200,k.size.x+400,k.size.y+400,Color.BLACK)
	fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	k.place(g.tr2("略過 ›","Skip ›"),finish,Rect2(k.right()-92,k.safe.y+4,92,48),"quiet",15)
	tick(.001)
func frame(d):
	return [d,0.,24.,0.,0.,65.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,.6,3.,0.,0.,0.,0.,0.,0.]
func reveal(world,amount):
	var car=world.hero
	var rig=car.get_node_or_null("AssemblyRig")
	if !rig:
		rig=load("res://motors/workshop21.glb").instantiate()
		rig.name="AssemblyRig"
		car.add_child(rig)
		for child in rig.find_children("*","MeshInstance3D",true,false):
			for i in child.mesh.get_surface_count():
				var mat=child.mesh.surface_get_material(i)
				if mat is StandardMaterial3D:
					var metal=mat.duplicate()
					var original={"Steel":Color("526779"),"Titanium":Color("acb6c2"),"Bronze":Color("c78648"),"Carbon":Color("293342"),"Ocean":Color("20abb8"),"Valve":Color("e53230")}
					var paint=original.get(mat.resource_name,Color("858c9b"))
					metal.albedo_color=paint.darkened(.43)
					metal.metallic=.63
					metal.roughness=.35
					metal.emission_enabled=true
					metal.emission=paint.darkened(.77)
					child.set_surface_override_material(i,metal)
		var dimensions=world.library.cars[game.C.black21.acts[chapter].car].shell if game else null
		if dimensions:rig.scale=Vector3(dimensions.width/192.,1.,dimensions.base/260.)
	for n in 6:
		var piece=rig.get_node_or_null("Install"+str(n+1))
		if piece:
			var progress=smoothstep(float(n),float(n+1),amount)
			piece.visible=(amount>=n||n==0)&&amount<9
			piece.position.y=(1.-progress)*(.68 if n else .04)
	for child in car.get_children():
		if !child is Node3D||child==rig:continue
		var tag=str(child.name)
		if !child.has_meta("parked"):child.set_meta("parked",child.position)
		var rest=child.get_meta("parked")
		var wheel=child in world.tires
		var part=tag.begins_with("Wing")||tag.begins_with("Stripe")||tag.begins_with("Aero")
		var required=7 if wheel else (8 if part else (10 if child is Label3D else 9))
		if child is MeshInstance3D&&child.material_override:
			if child.scale.y<0:child.visible=amount>=9
			continue
		child.visible=amount>required-1
		var f=1.-smoothstep(float(required-1),float(required),float(amount))
		child.position=rest+(Vector3(signf(rest.x)*1.25,.13,0.) if wheel else Vector3.UP*(.86 if part else .33))*f
		if wheel:child.rotation.x=f*2.4
	car.position.y=.2*(1.-smoothstep(4.,7.,float(amount)))
	var lamp=car.get_meta("stop_lamp")
	if lamp:lamp.set_shader_parameter("lamp",.12+1.85*smoothstep(8.,9.,float(amount)))
func tick(dt):
	if !live:return
	elapsed+=dt
	if elapsed>=duration:finish();return
	var t=elapsed/duration
	var w=game.world
	var cam=w.camera
	fade.modulate.a=maxf(1.-smoothstep(0.,.065,t),smoothstep(.94,1.,t))
	if shot==3:
		var amount=clampf(elapsed*1.26,0.,10.)
		caption.text=game.l(game.C.black21.pieces[mini(9,int(amount))])
		reveal(w,amount)
		w.garage_angle=-1.3+3.4*t
		if t<.39:
			cam.position=Vector3(2.6+t*3.,1.15,-2.8)
			cam.look_at(Vector3(0,.68,0))
		elif t<.71:
			var p=w.tires[0].global_position
			cam.position=p+w.hero.basis.x*signf(w.tires[0].position.x)*(1.75+t)+Vector3.UP*.33
			cam.look_at(p+Vector3.UP*.14)
		else:
			cam.position=Vector3(4.,1.6+2.*(t-.71),5.7)
			cam.look_at(Vector3(0,.6,0))
			if !lighted:
				game.engine.volume_db=-13.
				game.engine.pitch_scale=.82
				game.engine.play();lighted=true
		return
	var road=w.course
	var d=45.+(28.+chapter*1.5)*elapsed+elapsed*elapsed*.94
	var v=28.+chapter*1.5+1.88*elapsed
	var lead=cos(PI*t)*6.*(-1. if shot==2 else 1.)
	for i in 2:
		var row=cars[i]
		row[0]=d+(lead if i else 0.)
		row[1]=(1. if i else -1.)*(1.65+.37*sin(t*6.+chapter))
		row[2]=v
		row[4]=clampf(road.curve(row[0])*36.,-.52,.52)
		row[14]=row[4]*.45
		row[16]=1. if t>.62&&t<.83 else 0.
		row[23]=absf(row[4])
	w.drive(cars,0,dt,16 if t>.62 else 0)
	game.engine.pitch_scale=.73+.83*t
	var focus=w.vehicles[0]
	var pos=focus.position
	var side=1. if (chapter+shot)%2 else -1.
	var target=pos+Vector3.UP*.63
	var rig
	var order=(floori(t*3.)+chapter+shot)%3
	match order:
		0:
			rig=road.loc(d+6.2,side*(3.9-1.5*t),.92+t*.5)
			cam.fov=47.+t*6.
		1:
			rig=road.loc(d-2.+t*3.,side*6.35,.67+.54*t)
			cam.fov=61.
		_:
			rig=road.loc(d-9.+2.*t,-.5,3.3-1.6*t)
			cam.fov=54.
			target=road.loc(d+3.,0.,.4)
	cam.position=rig
	cam.look_at(target)
func finish():
	if !live:return
	live=false
	game.engine.stop()
	var cb=done
	done=Callable()
	if cb.is_valid():cb.call()
