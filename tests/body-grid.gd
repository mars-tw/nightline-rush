# SPDX-License-Identifier: AGPL-3.0-only
# Render the unlocked roster, then replay actual fixed-tick courtesy runs.
extends SceneTree
var g
var root_dir
var film=false
var errors=[]
var frames=0
var ground=0.
var measured=0
func _initialize():call_deferred("run")
func verify(ok,msg):
	if !ok:errors.append(msg);printerr("CHECK FAILED ",msg)
func take(name):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(root_dir+"/"+name+".png")
	await process_frame
func hero(i,trial=""):
	var id="legend%02d"%i if trial=="" else trial
	var artwork=g.C.cars[id].livery
	g.atlas.primer=false
	g.atlas.view=0
	g.atlas.open(g,id)
	g.world.set_process(false)
	var car=g.world.hero
	var enamel=car.get_meta("coats").filter(func(mat):return mat.get_shader_parameter("enamel")==1.)
	verify(enamel.size()==1,"coat "+id)
	if enamel.size():
		var texture=enamel[0].get_shader_parameter("artwork")
		var params=enamel[0].get_shader_parameter("panels")
		verify(texture!=null&&texture.resource_path.ends_with("panel%d.png"%int(artwork.panel))&&int(params.w)==int(artwork.row),"paint "+id)
	var count=54 if trial!="" else (81 if i==15 else 49)
	if film:
		for f in count:
			var t=float(f)/(count-1.)
			car.rotation.y=lerpf(-.99,.87,t*t*(3.-2.*t)) if i%2 else lerpf(.95,-.91,t*t*(3.-2.*t))
			await process_frame
			frames+=1
	elif i in [1,5,7,15]:
		car.rotation.y=-.78
		await take(id)
func inspect(id,angle):
	g.atlas.open(g,id)
	g.world.set_process(false)
	g.ui.visible=false
	g.atlas.close_view=angle
	g.atlas.draw()
	verify(g.vp.use_hdr_2d,"garage shadow precision")
	var origin=g.world.camera.position
	var hero=g.world.hero
	for j in 60:
		var t=(j+.5)/60.
		if angle==0:hero.rotation.y=lerpf(-1.08,-.35,smoothstep(0.,1.,t))
		else:
			g.world.camera.position=origin+g.world.camera.basis.x*(t-.5)*.43
			g.world.camera.fov=lerpf(24.5,20.9,smoothstep(0.,1.,t))
		if film:
			await process_frame
			frames+=1
		elif j==30:await take(id+"-detail"+str(angle))
	g.ui.visible=true

func clay_demo():
	g.atlas.open(g,"legend15")
	g.world.set_process(false)
	g.ui.visible=false
	for k in 3:
		var spec=g.C.cars["legend15"].duplicate()
		spec.clay=k<2
		g.world.garage(spec,{},false,([0,0,0,0,0] if k==0 else [0,1,3,2,2]))
		var cam=g.world.camera
		cam.fov=25.
		cam.position=Vector3(9.65,2.01,0)
		cam.look_at(Vector3(0,.67,0))
		for j in 48:
			g.world.hero.rotation.y=lerpf(-.92,.69,(48*k+j)/144.)
			if film:
				await process_frame
				frames+=1
			elif j==24:await take("build-"+str(k))
	g.ui.visible=true

func race(c):
	g.ctx=c.profile;g.p=g.ctx.p
	g.m=g.missions.play5;g.track=c.track
	g.handle_packet(c.start)
	verify(g.world.vehicles.size()==6,"six cars")
	verify(!g.vp.use_hdr_2d,"race rendering budget")
	for i in 6:
		var v=g.world.vehicles[i]
		verify(v.get_meta("shell")==c.start.grid[i].id,"grid id")
		verify(v.has_node("Suspension/RoadBody")&&!v.has_node("Suspension/Coachwork")&&v.get_meta("road_mesh"),"wrong resolution")
		for j in 4:verify(g.world.tires[i*4+j].mesh.get_surface_count()==1,"wheel batch")
		var art=g.C.cars[c.start.grid[i].id].livery
		var prints=v.get_meta("coats").filter(func(mat):return mat.get_shader_parameter("artwork")!=null)
		verify(prints.size()==1,"paint "+str(i))
		if prints.size():
			var material=prints[0]
			verify(material.get_shader_parameter("artwork").resource_path.ends_with("panel%d.png"%int(art.panel))&&material.get_shader_parameter("panels").w==art.row,"grid livery "+str(i))
	for j in 255:
		var t=j*20./30.
		var n=floori(t)
		var a=c.frames[n];var b=c.frames[n+1]
		g.snap=a;g.pos=a.cars.duplicate(true);g.mask=int(a.mask)
		g.countdown=-j/30.
		for k in g.pos.size():
			for col in [0,1,2,3,4,5,10,14,15,16,17,18,22,23,24]:
				g.pos[k][col]=lerpf(a.cars[k][col],b.cars[k][col],t-n)
		g.pad.contact(0,g.pad.stick+Vector2(79 if g.mask&2 else -79,0),g.mask&3!=0)
		g.pad.contact(1,g.pad.brake,g.mask&12!=0)
		g.pad.contact(2,g.pad.nitro,g.mask&16!=0)
		g.pad.sample(.1,g.pos[0][2],g.pos[0][5],0,g.countdown,g.pos[0][21])
		g.render_race(1./30.)
		var lit=g.world.vehicles[0].get_meta("stop_lamp").get_shader_parameter("lamp")
		verify(is_equal_approx(lit,2.5 if g.mask&12 else .72),"braking state")
		for i in g.world.vehicles.size():
			var car=g.world.vehicles[i]
			if !car.visible:continue
			for k in 4:
				var hub=g.world.tires[i*4+k]
				var p=hub.global_position-car.basis.y.normalized()*hub.get_meta("rest").y
				var gap=p.y-g.world.course.asphalt_y(p,g.pos[i][0])
				measured+=1;ground=maxf(ground,absf(gap))
		if film:
			await process_frame
			frames+=1
		elif j in [87,135,218]:await take(c.start.grid[0].id+"-"+str(j))
	print("GRID ",c.start.grid[0].id," ",c.track)
func run():
	var args=OS.get_cmdline_user_args()
	root_dir=args[-1]
	film=args.has("--film")
	var fleet=JSON.parse_string(FileAccess.get_file_as_string(root_dir+"/fleet.json"))
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for j in 220:
		await process_frame
		if g.p.has("car"):break
	if g.p.is_empty():quit(2);return
	g.replaying=true;g.lang=0;g.qa_mode="tour";g.showroom=false
	g.preferences={"style":1,"response":1,"layout":1,"haptics":false,"mirrored":false}
	g.ctx=fleet.clips[0].profile;g.p=g.ctx.p
	g.loop.set_level(3)
	print("SHELL_START ",Engine.get_frames_drawn())
	if args.has("--modules"):
		await clay_demo()
		for pair in [["legend15",1],["c01",2]]:
			await inspect(pair[0],pair[1])
		for clip in fleet.clips:await race(clip)
	elif args.has("--hardware"):
		for part in [["c01",0],["c01",1],["c05",2],["legend15",1],["legend15",0],["legend15",3]]:
			await inspect(part[0],part[1])
		for clip in fleet.clips:
			if clip.start.grid[0].id in ["c01","zero"]:await race(clip)
	elif args.has("--prints"):
		var line=["c01","c03","c10","c19","n3","w01","w11","w20","story2","ace03","r02","zero"]
		for i in line.size():
			await hero(i+1,line[i])
			for clip in fleet.clips:
				if clip.start.grid[0].id==line[i]:await race(clip)
	else:
		for i in [15,0,1,2,3,4,5,6,7,8,9,10,11,12,13,14]:
			await hero(i)
			if i==15:await race(fleet.clips[2])
			elif i==5:await race(fleet.clips[1])
			elif i==14:await race(fleet.clips[0])
	verify(ground<.006&&measured>=3060,"road contact")
	print("SHELL_END ",Engine.get_frames_drawn()," duration ",frames," contacts ",measured," error_mm ",ground*1000," failures ",errors.size())
	g.clear("wait");g.loop.stop()
	g.queue_free()
	await process_frame
	await create_timer(.45).timeout
	quit(0 if errors.is_empty() else 1)
