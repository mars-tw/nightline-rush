extends RefCounted
# 排氣管噴出的火焰：真的火焰圖貼在面向鏡頭的長條上，四個形狀輪流換。
# 用法：new().setup(root) 一次；每格 begin()，每根排氣管 add(...)，最後 finish()。
var mesh=ImmediateMesh.new()
var list=[]
func setup(root):
	var n=MeshInstance3D.new()
	n.mesh=mesh;n.extra_cull_margin=250.
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m=ShaderMaterial.new()
	m.shader=load("res://jet24.gdshader")
	m.set_shader_parameter("sheet",load("res://street24/jet.png"))
	m.render_priority=3
	n.material_override=m
	root.add_child(n)
	return self
func begin():list.clear()
# tip 管口、back 往後的單位方向、power 0 到 1.2、hot 1 是出彎的橘火、seed 讓左右兩根不同
# across 是鏡頭的右方向：火焰稍微往中間收，畫面上看起來才會平行往後
func add(tip,back,eye,across,time,power,hot,seed):
	list.append([tip,(back-across*(tip-eye).dot(across)/maxf(2.,tip.distance_to(eye))*.82).normalized(),eye,time,power,hot,seed])
func finish():
	mesh.clear_surfaces()
	if list.is_empty():return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in list:
		var step=int(q[3]*24.)+int(q[6])*7
		var side=q[1].cross((q[0]-q[2]).normalized())
		var seen=maxf(.08,side.length())
		if side.length()<.05:side=Vector3.RIGHT
		side=side.normalized()
		for layer in 2:
			var row=posmod(step*(1+layer*2)+layer+int(q[6]),4)
			var beat=fposmod(sin(step*12.9898+layer*4.1+q[6]*7.7)*43758.5,1.)
			var shake=.79+.28*beat+.085*sin(q[3]*48.+q[6])
			var length=(2.27 if layer==0 else 1.02)*clampf(q[4],0.,1.15)*shake
			var half=(.193 if layer==0 else .099)*(.69+.31*minf(1.,q[4]))
			var width=side*half
			# 從車後看火焰是縮短的：照看得到的長度取圖，紋路才不會被壓扁，尾端再淡掉
			var reach=clampf(length*seen/(half*16.)*2.24,.31,1.)
			var a=q[0]-q[1]*.05
			var b=a+q[1]*length+Vector3.UP*(.038*length)+width*(beat-.5)*.72
			var v0=row*.25+.003;var v1=v0+.244
			if step%2==layer:var s=v0;v0=v1;v1=s
			for z in [[a+width,0.,v0],[a-width,0.,v1],[b-width,reach,v1],[b-width,reach,v1],[b+width,reach,v0],[a+width,0.,v0]]:
				mesh.surface_set_color(Color(q[5],minf(1.,q[4]*1.4)*(.83 if layer==0 else .58)*(.77+.37*beat),1.-minf(1.,z[1]/reach),float(layer)))
				mesh.surface_set_uv(Vector2(z[1],z[2]));mesh.surface_add_vertex(z[0])
	mesh.surface_end()
