extends SceneTree
# Walk each route, including the last turn and finish, checking bounds on the active scenery.
func _initialize():
	call_deferred("run_test")
func run_test():
	var configs=JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[-1]))
	var high=0
	var driver=[]
	driver.resize(25)
	driver.fill(0.)
	for cfg in configs:
		var terrain=Node3D.new()
		root.add_child(terrain)
		var road=preload("res://highway.gd").new().init(cfg)
		road.build(terrain)
		for d in range(-12,int(cfg.length)+45,45):
			driver[0]=minf(d,cfg.length)
			road.update(driver,0)
			var sections=road.stream_nodes
			if sections.is_empty()||sections.size()>6||sections[0][0]-96>driver[0]||sections[-1][0]<driver[0]+196:
				printerr("Invalid stream at ",cfg.track," ",d)
				quit(2);return
			for i in range(1,sections.size()):
				if sections[i][0]-sections[i-1][0]!=96:quit(3);return
			high=maxi(high,sections.size())
			await process_frame
		terrain.queue_free()
		await process_frame
	print("COURSE_OK ",configs.size()," routes. Peak: ",high," active 96m scenery sections")
	quit()
