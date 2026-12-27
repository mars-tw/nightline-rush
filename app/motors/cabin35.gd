# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
# Only the showroom needs the seat mesh and transparent glazing. Keep all
# hardware behind one surface, reusing the open-top cars' steering and seats.
static var anchors={}
static var tooling:PackedScene

static func install(root,c):
	if !tooling:
		tooling=load("res://motors/cabin35.glb")
		anchors=JSON.parse_string(FileAccess.get_file_as_string("res://data/cabin35.json"))
	var form=tooling.instantiate()
	var shell=c.shell
	var stations=anchors[c.id]
	var open=shell.shape in ["targa","barchetta"]
	var belt=float(shell.belt)*.01
	var head=stations[0]*.01
	var rear=stations[1]*.01
	var room=rear-head
	var span=float(shell.width)*stations[2]*.00005
	var width=1. if open else clampf((span-.018)/.566,.62,1.20)
	var height=1. if open else minf(1.22,(float(shell.height)*.01-belt-.048)/.438)
	var length=1. if open else minf(1.22,minf(room/.59,(head-stations[3]*.01)/.43))
	var frame=Basis.from_scale(Vector3(width,height,length))
	var seat_z=0. if open else head+minf(.28,room*.29)
	var mounts=SurfaceTool.new()
	mounts.begin(Mesh.PRIMITIVE_TRIANGLES)
	for item in form.get_children():
		if open&&item.name in ["Steering","Buckets"]:continue
		var z=head if item.name in ["Steering","Cluster"] else seat_z
		mounts.append_from(item.mesh,0,Transform3D(frame,Vector3(0.,belt,z)))
	form.free()
	var cabin=MeshInstance3D.new()
	cabin.name="Cabin35"
	cabin.mesh=mounts.commit()
	cabin.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var upholstery=ShaderMaterial.new()
	upholstery.shader=preload("res://motors/stitched35.gdshader")
	var paint=Color(c.spray if int(c.fit[0]) else c.get("accent",c.color))
	var trim=Color.from_hsv(paint.h,maxf(.68,paint.s),.97) if paint.s>.18 else Color("f1aa4d")
	upholstery.set_shader_parameter("leather_trim",trim)
	upholstery.set_shader_parameter("saddle",shell.shape in ["estate","saloon","longnose","muscle","box"])
	cabin.material_override=upholstery
	root.add_child(cabin)
	var visor=ShaderMaterial.new()
	visor.shader=preload("res://motors/windshield35.gdshader")
	visor.set_shader_parameter("studio",preload("res://art/garage.png"))
	var body=root.get_node("Coachwork")
	for i in body.mesh.get_surface_count():
		if body.mesh.surface_get_material(i).resource_name=="glass":
			body.set_surface_override_material(i,visor)
			break
	root.set_meta("windshield",visor)
	root.set_meta("cabin_center",Vector3(0.,belt+.205*height,(head+seat_z+.19*length)*.5))
