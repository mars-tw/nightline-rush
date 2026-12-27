# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
# 箱面、跳台、陷阱和飛散碎片共用一張圖集、一個表面。只送出鏡頭前方的物件。
const SHEET=preload("res://art/items32/night_market.png")
const CRATE=Rect2(.013,.76,.226,.219)
const RAMP=Rect2(.252,.756,.244,.23)
const TEA=Rect2(.501,.759,.245,.228)
const CONE=Rect2(.77,.012,.209,.229)
const FLARE=Rect2(-.998,.002,.996,.996)
const UP=Vector3.UP
var mesh=ImmediateMesh.new()
var active=false
var burst=[]
var at=0.
var eye:Camera3D

func setup(world,label="NightMarket"):
	var node=MeshInstance3D.new()
	node.name=label
	node.mesh=mesh
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin=180.
	var m=ShaderMaterial.new()
	m.shader=preload("res://item32.gdshader")
	m.set_shader_parameter("sheet",SHEET)
	m.set_shader_parameter("lamp",preload("res://art/ui/flare.png"))
	node.material_override=m
	world.car_root.add_child(node)
	eye=world.camera

func clear_batch():
	mesh.clear_surfaces()
	active=false

func end_batch():
	if active:mesh.surface_end()
	active=false

func patch(p,across,up,region,tint=Color.WHITE):
	if !active:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		active=true
	var u=region.position
	var v=region.end
	mesh.surface_set_color(tint)
	mesh.surface_set_uv(u);mesh.surface_add_vertex(p-across+up)
	mesh.surface_set_uv(Vector2(v.x,u.y));mesh.surface_add_vertex(p+across+up)
	mesh.surface_set_uv(v);mesh.surface_add_vertex(p+across-up)
	mesh.surface_set_uv(v);mesh.surface_add_vertex(p+across-up)
	mesh.surface_set_uv(Vector2(u.x,v.y));mesh.surface_add_vertex(p-across-up)
	mesh.surface_set_uv(u);mesh.surface_add_vertex(p-across+up)

func crate(r,d,x,seconds):
	var phi=seconds*2.65+x*.68
	var pulse=.83+.16*sin(phi*2.)
	var half=.89
	var p=r.loc(d,x,1.38+.145*sin(phi*1.6))
	var facing=eye.basis
	patch(p,facing.x*3.65,facing.y*3.65,FLARE,Color(.14,.86,1.,pulse))
	patch(r.loc(d,x,.09),r.right(d)*2.27,(r.center(d+1.)-r.center(d-1.))*1.42,FLARE,Color(.08,.79,1.,pulse))
	var box=Basis(UP,phi-r.heading(d))*Basis(Vector3.RIGHT,.11*sin(phi))
	# 逐面依實際箱體和相機位置剔除背面。各面的亮度隨入射角而改變。
	var view=eye.position-p
	for n in [box.x,box.z,-box.x,-box.z,box.y,-box.y]:
		if n.dot(view)<=half:continue
		var vertical=box.y if absf(n.y)<.7 else box.z
		var light=.72+.28*absf(n.dot(facing.z))
		patch(p+n*half,vertical.cross(n)*half,vertical*half,CRATE,Color(light,light,light))
	patch(p+facing.z*1.54,facing.x*2.26,facing.y*.52,FLARE,Color(.56,.97,1.,.25*pulse))

func smash(r,d,x,own_d):
	burst=[at,r.loc(d,x,1.38),own_d,x]

func spray(r,d):
	if !burst:return
	var t=at-burst[0]
	if t>.45:
		burst=[]
		return
	# 碎片承接車子的前進動量，依初速、重力和角速度分別散開。
	var p=burst[1]+(r.loc(d,burst[3])-r.loc(burst[2],burst[3]))*.83
	var fade=1.-smoothstep(.18,.45,t)
	patch(p,eye.basis.x*3.,eye.basis.y*2.35,FLARE,Color(.66,.96,1.,fade))
	for j in 12:
		var spin=Basis(Vector3(.43,.9,.67).normalized(),t*(10.+j)*(-1 if j%2 else 1))
		var row=floori(j/4.)
		var u=CRATE.size/Vector2(4.,3.)
		var rect=Rect2(CRATE.position+Vector2(j%4,row)*u,u)
		var speed=eye.basis.x*(j%4-1.5)*6.+UP*(7.5-row*4.)+eye.basis.z*float(j%3)
		patch(p+speed*t-UP*9.8*t*t,spin.x*.22,spin.y*.29,rect,Color(1.,1.,1.,fade))

func ramps(g,gear):
	var r=g.world.course
	for ramp in r.cfg.ramps32:
		var d=ramp[0]
		var x=ramp[1]
		var gap=d-g.pos[g.player][0]
		if gap>160.||gap< -95.:continue
		if gap> -3.:
			var toe=r.loc(d-10,x,.08)
			var lip=r.loc(d,x,.75)
			patch((toe+lip)*.5,r.right(d-5.)*1.84,(lip-toe)*.5,RAMP)
		for i in g.pos.size():
			var car=g.world.vehicles[i]
			if !car.visible:continue
			var k=g.pos[i]
			var lift=0.
			if absf(k[1]-x)<1.64&&k[0]>d-10&&k[0]<d:
				lift=.72*clampf(1.+(k[0]-d)*.10,0.,1.)
			elif gear[i][2]>0:
				var t=clampf(1.-gear[i][2]/15.,0.,1.)
				lift=(.72+3.24*t)*(1.-t)
			if lift>0.:
				car.position.y+=lift
				if i==g.player:eye.position.y+=lift*.76

func draw(g,state,tick):
	var r=g.world.course
	if !r:return
	at=tick*.05
	var d=g.pos[g.player][0]
	clear_batch()
	ramps(g,state.gear)
	for row in r.cfg.boxes32:
		if d>=row[0]||row[0]-d>165.:continue
		for lane in row[1]:crate(r,row[0],lane,at)
	for trap in state.traps:
		var z=trap[0]
		if z-d>128.||z<d-1.:continue
		if int(trap[2])==1:
			patch(r.loc(z,trap[1],.067),r.right(z)*1.94,(r.center(z+1.)-r.center(z-1.))*.93,TEA)
		else:patch(r.loc(z,trap[1],.83),r.right(z)*.78,UP*.85,CONE)
	spray(r,d)
	end_batch()
