# SPDX-License-Identifier: AGPL-3.0-only
# Isolated headless controls, instrument and mirror geometry check. No save,
# external URLs, graphics device or rendering. The live view is captured by QA.
extends SceneTree

const Pad=preload("res://touch_drive.gd")
const Gauges=preload("res://telemetry.gd")
const Seat=preload("res://motors/cabin36.gd")
const Ride=preload("res://slipstream.gd")

class Route:
	var color=Color("80bcff")
	var night=true
	var rainfall=1.
	var forecast=0
	func underground(_d):return false
	func route_loc(d,x,h):return Vector3(x,h,-d)

var issues=[]
var receipt={"scope":"Godot headless / Dummy. Controlled vehicle inputs and geometry, no rendering or device timing.","layouts":[]}

func _initialize():run.call_deferred()

func require(ok,label):
	if !ok:issues.append(label)

func check_layout(dims,insets,mirror,items):
	var pad=Pad.new()
	var k={"size":dims,"safe":insets,"g":{"pad":pad}}
	var prefs={"mirrored":mirror,"layout":2 if mirror else 1,"haptics":false}
	pad.pickup=items
	pad.arrange(prefs,k)
	var before=[pad.stick,pad.brake,pad.nitro,pad.item]
	pad.contact(0,pad.stick,true)
	pad.contact(0,pad.stick+Vector2(37,0),true,true)
	var drive=pad.sample(.05,16.,20.,0,0.)
	pad.set_cockpit(true)
	require(pad.sample(.05,16.,20.,0,0.)==drive&&drive!=0,"steering switch")
	pad.contact(0,pad.stick,false)
	var gap=pad.brake.distance_to(pad.nitro)-204.*pad.button_scale
	require(gap>=8.,"button contact")
	if items:require(pad.item.distance_to(pad.nitro)-168.*pad.button_scale>=8.,"item contact")
	var gauge=Gauges.new()
	gauge.fit(k)
	var display=gauge.binnacle()
	var row={"logical":str(dims),"mirrored":mirror,"pickup":items,"cluster":str(display),"brake_nitro_gap":gap,"chase":str(before),"inside":{}}
	for action in (["stick","brake","nitro","item"] if items else ["stick","brake","nitro"]):
		var centre=pad.get(action)
		var radius={"stick":106.,"brake":108.,"nitro":96.,"item":72.}[action]*pad.button_scale
		var free=centre.distance_to(centre.clamp(display.position,display.end))-radius
		require(free>=0.&&radius>=22.,action+" cluster clearance")
		require(centre.x-radius>=insets.x&&centre.x+radius<=dims.x-insets.z&&centre.y+radius<=dims.y-insets.w&&centre.y-radius>=insets.y+56.,action+" safe area")
		pad.contact(1,centre,true)
		require(pad.fingers.get(1)==action,action+" input")
		pad.contact(1,centre,false)
		row.inside[action]={"centre":str(centre),"radius":radius,"cluster_clearance":free}
	pad.set_cockpit(false)
	require([pad.stick,pad.brake,pad.nitro,pad.item]==before,"chase restored")
	receipt.layouts.append(row)
	pad.free()
	gauge.free()

func run():
	if DisplayServer.get_name()!="headless"||OS.get_cmdline_user_args().size()!=1:
		quit(2)
		return
	check_layout(Vector2(844,390),Vector4(47.,0.,47.,21.),false,true)
	check_layout(Vector2(819.2,614.4),Vector4(0.,19.2,0.,0.),true,false)
	var ride=Ride.new()
	ride.route=Route.new()
	ride.cockpit=true
	ride.time=1.2
	for n in 6:ride.weather(.05,39.,140.)
	var wet=[ride.beads,ride.wipe37]
	require(wet[0]>.8&&wet[1]>.1,"water pickup")
	var seat=Seat.new()
	seat.material=ShaderMaterial.new()
	seat.material.shader=preload("res://motors/cabin36.gdshader")
	seat.rear=SubViewport.new()
	seat.reverse_eye=Camera3D.new()
	root.add_child(seat)
	seat.add_child(seat.rear)
	seat.rear.add_child(seat.reverse_eye)
	var car=[]
	car.resize(25)
	car.fill(0.)
	car[0]=143.
	car[1]=2.
	receipt.frames=[]
	for v in [[26.,.86,2.],[35.,.62,3.]]:
		car[2]=v[0]
		car[18]=v[1]
		car[19]=v[2]
		seat.update_light(ride,car,0)
		var hands=seat.material.get_shader_parameter("instruments")
		require(hands.is_equal_approx(Vector2(v[1],v[0]*.009)),"dial signal")
		receipt.frames.append({"km_h":int(v[0]*3.6),"rpm":roundi(v[1]*Gauges.REDLINE_RPM),"gear":v[2],"instrument_input":str(hands)})
		ride.time+=.1
	var eye=seat.reverse_eye
	var back=-eye.global_basis.z
	require(back.z>.97&&back.y<0.,"rear direction")
	receipt.rear={"position":str(eye.global_position),"direction":str(back),"next_sample":seat.next_glance}
	ride.route.rainfall=0.
	for n in 40:ride.weather(.05,39.,180.)
	require(ride.beads<.02&&ride.wipe37==0.,"dry park")
	receipt.water={"wet_beads_and_sweep":wet,"dry":[ride.beads,ride.wipe37]}
	receipt.widths={}
	for request in [["888",26,50],["km/h",12,34],["8888",17,45],["RPM",12,31]]:
		var width=Gauges.FAST.get_string_size(request[0],0,-1,request[1]).x
		receipt.widths[request[0]]=width
		require(width<=request[2],request[0]+" width")
	seat.free()
	receipt.issues=issues
	var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string(JSON.stringify(receipt,"  "))
	f.close()
	quit(0 if issues.is_empty() else 1)
