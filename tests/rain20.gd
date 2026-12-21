# SPDX-License-Identifier: AGPL-3.0-only
extends SceneTree
const Pad=preload("res://touch_drive.gd")
const Road=preload("res://highway.gd")
func _initialize():call_deferred("run")
func run():
	var passes=0
	var pad=Pad.new()
	root.add_child(pad)
	for hz in [30,60,120]:
		var dt=1./hz
		for mirror in [true,false]:
			for style in 3:
				pad.arrange({"style":style,"mirrored":mirror,"haptics":false},Vector2.ZERO)
				pad.contact(3,pad.stick,true)
				pad.contact(3,pad.stick+Vector2(70,0),true,true)
				pad.contact(5,pad.brake,true)
				for j in hz/2:pad.sample(dt,41.,60.,0,-1.)
				assert(pad.slide&&pad.exit_ready)
				pad.contact(9,pad.nitro,true)
				pad.contact(9,pad.nitro,false)
				for j in ceili(.08*hz):assert(pad.sample(dt,41.,60.,0,-1.)&8)
				pad.contact(5,pad.brake,false)
				var bits=pad.sample(dt,41.,60.,0,-1.)
				assert(bits&16&&!(bits&12))
				pad.reset()
				assert(pad.sample(dt,41.,60.,0,-1.)==0)
				pad.contact(1,pad.nitro,true)
				pad.contact(2,pad.nitro,true)
				pad.contact(1,pad.nitro,false,false,true)
				assert(pad.sample(dt,41.,60.,0,-1.)==0)
				passes+=1
	pad.free()
	var layouts=JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	for data in layouts:
		var world=Node3D.new()
		root.add_child(world)
		var road=Road.new().init(data)
		road.build(world)
		var rain=0.
		var lane=0.
		for d in range(0,int(data.length),32):
			road.update([float(d),0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.],0)
			assert(road.center(d).is_finite()&&road.right(d).is_normalized())
			rain=maxf(rain,road.rainfall)
			lane+=absf(road.curve(d))
			if d%192==0:await process_frame
		assert(rain>.99&&lane>.04)
		print("Circuit ",data.track,"  segments ",data.bends.size()," water ",rain)
		world.free()
		await process_frame
	print("Touch transitions OK ",passes)
	quit()
