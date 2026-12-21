extends SceneTree
const Coach=preload("res://motors/coach.gd")
var tested=0
var problems=[]
func _initialize():call_deferred("inspect")
func check(pass_test,id,part):
	if !pass_test:problems.append([id,part])
func inspect():
	var library=JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
	for id in library.cars:
		var c=library.cars[id].duplicate()
		for i in 4:
			c.fit=[i+1,i,i,mini(i,2),i]
			c.spray=library.league.palette[c.fit[0]]
			c.contrast=library.league.trims[c.fit[0]]
			var tires=[]
			var car=Coach.assemble(c,i%2==0,i==0,tires)
			check(tires.size()==4,id,"wheels")
			check(car.get_meta("road_mesh")==bool(i!=0),id,"all racers use Race")
			check(car.has_node("RoadBody" if i else "Coachwork")&&!car.has_node("Coachwork" if i else "RoadBody"),id,"one body")
			if i>0:
				for hub in tires:check(hub.mesh.get_surface_count()==1,id,"batched hub")
			var casting=int(car.get_meta("wheel_style"))
			check(casting==i if i else casting==0||casting>=4,id,"casting")
			for tire in tires:
				check(tire.get_child_count()==2&&tire.has_node("Rim"+str(casting)),id,"rim")
				check(tire.has_node("Upright/Caliper"),id,"caliper")
				var yaw=.41 if tire.name.begins_with("Front") else 0.
				Coach.roll(tire,yaw,-2.19)
				var still=tire.basis*tire.get_node("Upright").basis
				check(still.is_equal_approx(Basis(Vector3.UP,yaw)),id,"caliper spin")
				check(!tire.basis.is_equal_approx(still),id,"wheel spin")
			check(car.get_meta("stop_lamp")!=null,id,"brake light")
			check(car.has_node("Wing"+str(i)),id,"wing")
			if i>0:
				check(car.has_node("Aero"+str(mini(i,2))),id,"floor")
				check(car.has_node("Stripe"+str(i)),id,"stripe")
			for j in 4:
				if i!=j:check(!car.has_node("Wing"+str(j))&&!car.has_node("Stripe"+str(j)),id,"overlap")
			check(car.get_meta("fit")==c.fit,id,"selection")
			car.free()
			tested+=1
		await process_frame
	print("KITS ",tested," errors ",problems.size()," ",problems.slice(0,5))
	quit(0 if !problems else 1)
