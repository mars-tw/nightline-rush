extends SceneTree
func _initialize():
	var counter=preload("res://frame_probe.gd").new()
	var cars=[]
	for i in 6:
		var car=Node3D.new()
		car.set_meta("road_mesh",true)
		cars.append(car)
	counter.enabled=true
	counter.start(cars.slice(0,5))
	assert(!counter.armed)
	cars[0].set_meta("road_mesh",false)
	counter.start(cars)
	assert(!counter.armed)
	cars[0].set_meta("road_mesh",true)
	for freq in [30,60,120]:
		counter.start(cars)
		assert(counter.armed)
		var complete=false
		for j in 20*freq:
			if counter.tick(cars,100+roundi(j*1000000./freq)):
				complete=true
				break
		assert(complete)
		assert(absf(counter.last_report.fps-freq)<.02)
		assert(counter.last_report.over_33ms==0)
		assert(counter.last_report.frames==16*freq)
	for car in cars:car.free()
	print("Synthetic timing check 30/60/120; no device result")
	quit()
