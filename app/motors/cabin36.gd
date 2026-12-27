# SPDX-License-Identifier: AGPL-3.0-only
extends TextureRect

# One active cabin at a time. Shared between the showroom and the live race.
const TRIMS=["amber","cobalt","scarlet","emerald","violet","circuit"]
const FINISH=[
	["琥珀雙環","Amber dials"],["藍麂皮","Blue suede"],["緋紅拉力","Scarlet rally"],
	["胡桃木","Walnut GT"],["紫光碳纖","Violet carbon"],["耐力賽","Endurance"]
]
# Needle centres and usable radii in the source textures. The markings on
# the outer bezels stay fixed. The two digital clusters use their own LEDs.
const INSTRUMENTS=[
	[Vector3(577,607,41),Vector3(753,605,40),158.,142.],
	[Vector3(643,658,53),Vector3(790,675,42),132.,134.],
	[Vector3(646,612,56),Vector3(798,615,54),148.,143.],
	[Vector3(544,676,65),Vector3(853,676,64),147.,143.]
]
const DASH_TOP=[.46,.51,.475,.49,.515,.535]
const DIAL_BOTTOM=[.699,.766,.719,.796,.699,.768]
const COLUMN_X=[.398,.429,.432,.418,.452,.464]
var bottom_inset=0.
var rear:SubViewport
var reverse_eye:Camera3D
var next_glance=-1.

static func style(car):
	var rank=clampi(int(car.tier),0,4)
	if rank==4&&car.shell.shape in ["prototype","bridge","targa","barchetta","mid"]:return 5
	return rank

# A relay can change the car while this camera is on or off. Only load the
# replacement when it will actually be shown, using the active grid entry.
static func seat(g):
	if g.current!="race"||g.paused||!g.world.ride||g.world.ride.director:return false
	var id=g.packet.grid[g.player].id
	if g.meta.get("cabin_id36","")==id:return true
	var car=g.C.cars[id]
	var cabin=panel(g,car)
	if !cabin:return false
	if g.meta.has("cabin36"):
		g.ui.remove_child(g.meta.cabin36)
		g.meta.cabin36.queue_free()
	g.meta.cabin36=cabin
	g.meta.cabin_id36=id
	g.world.ride.seat_height=clampf(float(car.shell.height)*.01-.18,1.06,1.37)
	if g.world is Node3D:cabin.fit_mirror(g)
	return true

static func panel(g,car,showroom=false,lights=false,colour=0):
	var trim=style(car)
	var art=load("res://art/cockpit36/"+TRIMS[trim]+".png")
	if !art:return null
	var interior=new()
	interior.name="Cockpit36"
	interior.mouse_filter=Control.MOUSE_FILTER_IGNORE
	interior.texture=art
	interior.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	interior.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	interior.stretch_mode=TextureRect.STRETCH_SCALE
	var shader=ShaderMaterial.new()
	shader.shader=preload("res://motors/cabin36.gdshader")
	shader.set_shader_parameter("trim_id",trim)
	shader.set_shader_parameter("dash_top",DASH_TOP[trim])
	if trim<4:
		shader.set_shader_parameter("left_dial",INSTRUMENTS[trim][0])
		shader.set_shader_parameter("right_dial",INSTRUMENTS[trim][1])
		shader.set_shader_parameter("left_hand",Vector2.from_angle(deg_to_rad(INSTRUMENTS[trim][2])))
		shader.set_shader_parameter("right_hand",Vector2.from_angle(deg_to_rad(INSTRUMENTS[trim][3])))
	shader.set_shader_parameter("driving",!showroom)
	interior.material=shader
	g.ui.add_child(interior)
	g.ui.move_child(interior,0)
	interior.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if showroom:
		interior.offset_top=g.kit.body.position.y-6.
		interior.offset_bottom=g.kit.body.end.y-56.-g.kit.size.y
		var tint=Color(g.C.league.palette[colour]) if colour else Color(car.color)
		shader.set_shader_parameter("light",tint.lerp(Color.WHITE,.69 if lights else .85)*(.98 if !lights else 1.28))
	else:
		interior.offset_top=g.kit.safe.y
		interior.bottom_inset=maxf(g.kit.safe.w,6.)
	interior.resized.connect(interior.fit_glass)
	interior.fit_glass()
	return interior

func fit_glass():
	if size.x<=0.||size.y<=0.:return
	# Keep the dials square inside a short showroom between the two rails.
	# Compression comes out of the open window, leaving the gear gate intact.
	var stretch=clampf(size.aspect()/(1672./941.),.90,1.82)
	material.set_shader_parameter("aspect_gain",stretch)
	if bottom_inset>0.:
		var id=int(material.get_shader_parameter("trim_id"))
		# Leave the entire dial visible above the live speed / RPM strip.
		# Squeeze the console and doors before stretching the instruments.
		var base=1.-(bottom_inset+47.)/size.y
		var dial_range=DIAL_BOTTOM[id]-DASH_TOP[id]
		var height=clampf((base-.565)/dial_range,.63,1.16)
		var correction=clampf(size.aspect()/(1672./941.)/height-.99,0.,.55)
		material.set_shader_parameter("cluster",Vector4(DIAL_BOTTOM[id],height,correction,COLUMN_X[id]))

func fit_mirror(g):
	# The mirror only exists while an in-race cockpit is mounted. It shares
	# meshes, weather, traffic and lighting with the main view, not the UI.
	rear=SubViewport.new()
	rear.name="Mirror37"
	rear.world_3d=g.vp.find_world_3d()
	rear.size=Vector2i(192,56) if g.world.ride.low_fx else Vector2i(288,84)
	rear.render_target_update_mode=SubViewport.UPDATE_DISABLED
	rear.msaa_3d=Viewport.MSAA_DISABLED
	rear.gui_disable_input=true
	add_child(rear)
	reverse_eye=Camera3D.new()
	reverse_eye.environment=g.world.camera.environment
	reverse_eye.cull_mask=g.world.camera.cull_mask&~4 # exclude the name tags
	reverse_eye.near=.15
	reverse_eye.far=g.world.camera.far
	reverse_eye.keep_aspect=Camera3D.KEEP_WIDTH
	reverse_eye.fov=76.
	rear.add_child(reverse_eye)
	reverse_eye.current=true
	var metal=load("res://art/cockpit36/cabin37.png")
	material.set_shader_parameter("hardware",metal)
	material.set_shader_parameter("water",load("res://art/terrain/beads36.png"))
	material.set_shader_parameter("rivulets",load("res://art/ui/rain.png"))
	var view=TextureRect.new()
	view.name="RearGlass"
	view.texture=rear.get_texture()
	view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	view.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	view.position=Vector2(g.kit.right()-188.,7.)
	view.size=Vector2(132.,49.)
	var bezel=ShaderMaterial.new()
	bezel.shader=preload("res://motors/cabin37_mirror.gdshader")
	bezel.set_shader_parameter("hardware",metal)
	view.material=bezel
	add_child(view)
	visibility_changed.connect(func():next_glance=-1.)

func rear_glance(ride,car):
	if ride.time<next_glance:return
	var d=float(car[0])
	var x=float(car[1])
	# Look up the road behind the vehicle, including elevation and forks.
	# The driver's own shell is already hidden from the cabin camera.
	reverse_eye.global_position=ride.route.route_loc(d+.35,x,ride.seat_height+.20)
	var yaw=clampf(car[3]*.046+car[4]*.39,-1.4,1.4)
	reverse_eye.look_at(ride.route.route_loc(d-13.,x-yaw,.48))
	rear.render_target_update_mode=SubViewport.UPDATE_ONCE
	next_glance=ride.time+(1./10. if ride.low_fx else 1./15.)

func update_light(ride,car,mask):
	var underground=ride.route.underground(car[0])
	var cast=ride.route.color.lerp(Color.WHITE,.72)
	var glint=.09*cos(car[0]*(TAU/23.))
	cast*=glint+(.74 if underground else (.96 if ride.route.night else 1.12))
	if mask&12:cast+=Color(.16,.017,.012,0.)
	if ride.dash>.05:cast+=Color(.0,.14,.23,0.)*ride.dash
	material.set_shader_parameter("light",cast)
	material.set_shader_parameter("instruments",Vector2(clampf(car[18],0.,1.),clampf(car[2]*.009,0.,1.)))
	if rear:
		rear_glance(ride,car)
		material.set_shader_parameter("rain37",Vector4(ride.beads,ride.rain_clock,ride.wipe37,ride.overspray))
