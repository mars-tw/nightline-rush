# SPDX-License-Identifier: AGPL-3.0-only
# Fixed-lens inspection of the real game meshes, including a neutral unbadged comparison.
extends SceneTree
var g
var dest
var failures=[]
var tested=0
func _initialize():call_deferred("run")
func check(ok,msg):
	if !ok:
		failures.append(msg);printerr("CHECK FAILED ",msg)

func pose(id,which):
	var w=g.world
	var hero=w.hero
	var camera=w.camera
	camera.fov=25.5
	var side=which=="side"||which=="paint"
	var front=which=="nose"||which=="clay"
	var eye=Vector3(9.05,.82,0.) if side else (Vector3(5.92,2.5,-6.12) if front else Vector3(5.86,2.39,6.35))
	camera.position=eye
	hero.rotation=Vector3.ZERO
	camera.look_at(Vector3(0.,.67,0))
	if which in ["wheel","optic","stop"]:
		var plan=g.C.cars[id].shell
		var target:Vector3=w.tires[1].position+Vector3(.095,.041,.05)
		var offset=Vector3(2.54,.31,-1.066)
		if which=="optic":
			target=Vector3(plan.width*.00217,.545,-plan.base*.005-plan.fore*.01+.13)
			offset=Vector3(1.48,1.02,-3.11)
		elif which=="stop":
			target=hero.get_meta("mounts").LampR+Vector3(-.29,-.054,-.12)
			offset=Vector3(1.41,.69,3.41)
		camera.position=target+offset
		camera.look_at(target)
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	check(img.save_jpg(dest+"/"+id+"-"+which+".jpg",.955)==OK,id+" screenshot")
	await process_frame

func run():
	var args=OS.get_cmdline_user_args()
	dest=args[-1]
	DirAccess.make_dir_recursive_absolute(dest)
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 220:
		await process_frame
		if g.p.has("car"):break
	if g.p.is_empty():quit(2);return
	g.replaying=true;g.lang=0;g.qa_mode="tour"
	g.clear("garage")
	g.ui.visible=false
	g.world.set_process(false)
	for id in g.C.cars:
		var c=g.C.cars[id].duplicate()
		if args.has("--heroes")&&c.source!="legend"&&id!="c01":continue
		if args.has("--sampler")&&id not in ["c01","c03","c04","c08","c14","w01","w14","w20","n3","zero","ace03","r02"]:continue
		g.world.garage(c)
		var prints=0
		for mat in g.world.hero.get_meta("coats"):
			var image=mat.get_shader_parameter("artwork")
			if !image:continue
			prints+=1
			check(image.resource_path=="res://art/lacquer/panel%d.png"%int(c.livery.panel),id+" wrong sheet")
			check(mat.get_shader_parameter("panels").w==c.livery.row,id+" wrong print")
			check(mat.get_shader_parameter("ink_settings").y==1.,id+" original colour")
		check(prints==1,id+" base print")
		check(g.world.hero.get_meta("shell")==id&&g.world.hero.has_node("Coachwork"),id+" wrong shell")
		check(g.world.tires.size()==4,id+" hubs")
		var wheels=g.world.tires
		check(absf((wheels[2].position.z-wheels[0].position.z)*100-c.shell.base)<.01,id+" wheelbase")
		for hub in wheels:check(absf(hub.position.y-.355)<.0001,id+" contact")
		await pose(id,"rear")
		await pose(id,"nose")
		await pose(id,"paint")
		if args.has("--parts"):
			for angle in ["wheel","optic","stop"]:await pose(id,angle)
		c.primer=true
		g.world.garage(c)
		for mat in g.world.hero.get_meta("coats"):check(!mat.get_shader_parameter("artwork"),id+" painted primer")
		for n in g.world.hero.get_children():check(!str(n.name).begins_with("Wing")&&!(n is Label3D),id+" neutral")
		await pose(id,"side")
		if c.source=="legend":await pose(id,"clay")
		tested+=1
		if tested%10==0:print("CHECKED ",tested)
	print("STUDIO ",tested," failures ",failures.size())
	g.clear("wait");g.loop.stop()
	g.queue_free()
	await process_frame
	await process_frame
	await create_timer(.42).timeout
	quit(0 if failures.is_empty() else 1)
