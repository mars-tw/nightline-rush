# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
const Coach=preload("res://motors/coach.gd")
const DURATION=1.65

# 沿用展示車、輪組與燈具。整個鏡頭以車身中心為軸，保留原本分欄構圖。
# Tween 綁在這一台車上，換頁卸掉車模時一起停止，不會拉動下一頁的相機。
static func play(g,car):
	var hero:Node3D=g.world.hero
	var eye:Camera3D=g.world.camera
	var parked=hero.position
	var target=eye.transform
	var fov=eye.fov
	var pivot=parked+Vector3.UP*float(car.shell.height)*.005
	var arm=target.origin-pivot
	var right=Vector3(arm.z,0.,-arm.x).normalized()
	var run_in=float(car.shell.length)*.0046
	var wheels=g.world.tires.duplicate()
	var lights=[]
	var stop=hero.get_meta("stop_lamp") if hero.has_meta("stop_lamp") else null
	for coat in hero.get_meta("coats",[]):
		var level=coat.get_shader_parameter("lamp")
		if level!=null&&level>0.:
			lights.append([coat,float(level),coat==stop])
	var frame=func(u:float):
		# 車子減速進定位，輪圈按接地半徑轉，卡鉗固定。拖曳轉向仍由車庫控制。
		var remaining=1.-clampf(u/.72,0.,1.)
		var distance=run_in*remaining*remaining
		var shift:Vector3=hero.basis.z*distance
		hero.position=parked+shift
		for hub in wheels:
			Coach.roll(hub,0.,distance/maxf(.2,hub.position.y))
		# 從低角度車頭掠過車側，拉高到後三分之四。車停穩時鏡頭仍在移動。
		var sweep=1.-smoothstep(.03,1.,u)
		var orbit=Basis(Vector3.UP,1.70*sweep)*Basis(right,.145*sweep)
		eye.transform=Transform3D(orbit*target.basis,pivot+orbit*arm+shift)
		eye.fov=fov+3.5*sin(u*PI)-2.5*sweep
		var start=smoothstep(.01,.12,u)
		var flash=start*(1.-smoothstep(.12,.31,u))
		var brake=smoothstep(.44,.67,u)*(1.-smoothstep(.72,.97,u))
		for light in lights:
			var strength=lerpf(.24,1.,start)+(.95*brake if light[2] else .86*flash)
			light[0].set_shader_parameter("lamp",light[1]*strength)
	frame.call(0.)
	g.sound.play("top_start",-9.)
	hero.create_tween().tween_method(frame,0.,1.,DURATION)
