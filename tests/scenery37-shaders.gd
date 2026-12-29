# SPDX-License-Identifier: AGPL-3.0-only
# Headless shader reflection only. Actual image checks use the shared play harness.
extends SceneTree

func _initialize():
	if DisplayServer.get_name()!="headless":
		quit(2)
		return
	var layers={
		"landmarks35":["scene","shore","upland","posts","midway","stands","haze"],
		"festival37":["race_time","helicopter","fireworks","flash"]
	}
	var errors=[]
	for name in layers:
		var shader=load("res://"+name+".gdshader")
		var names=shader.get_shader_uniform_list().map(func(field):return field.name)
		print(name," uniforms ",names)
		for expected in layers[name]:
			if !names.has(expected):errors.append([name,expected])
	print("Missing bindings: ",errors)
	quit(0 if errors.is_empty() else 1)
