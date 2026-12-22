# Headless race/vehicle geometry test only. No GUI, timers, FPS sample, or local gameplay.
extends SceneTree
const World=preload("res://world.gd")
func _initialize():call_deferred("test_grid")
func test_grid():
	var clips=JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var world=World.new()
	world.library=JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
	root.add_child(world)
	for row in clips:
		world.race(row.start)
		assert(world.vehicles.size()==6&&world.ride!=null)
		var most=0
		var angles=Vector2(90.,0.)
		for e in row.states:
			world.drive(e.cars,0,.05,int(e.input))
			var count=0
			for obj in world.vehicles:
				assert(obj.transform.is_finite()&&obj.get_meta("road_mesh"))
				if obj.visible:count+=1
			most=maxi(count,most)
			assert(world.camera.transform.is_finite())
			angles.x=minf(angles.x,world.camera.fov)
			angles.y=maxf(angles.y,world.camera.fov)
			if int(e.tick)%40==0:await process_frame
		assert(most==6&&angles.y<=76.&&angles.y-angles.x>10.)
		print("grid ",row.start.cfg.track," cars ",most," fov ",angles)
	world.free()
	await process_frame
	print("GRID CHECK COMPLETE")
	quit()
