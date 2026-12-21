# SPDX-License-Identifier: AGPL-3.0-only
# Test actual exported pixel data. Ignore hue and overall exposure, also compare mirrored layouts.
extends SceneTree
const X=40
const Y=10
func signal_for(img,row):
	var samples=PackedFloat32Array()
	var total=0.
	for y in Y:
		for x in X:
			var s=0.
			for dy in 5:
				for dx in 5:
					var u=(x+(dx+.5)/5.)/X
					var v=(row+(y+(dy+.5)/5.)/Y)*.25
					s+=img.get_pixel(int(img.get_width()*u),int(img.get_height()*v)).get_luminance()
			samples.append(s/25.)
			total+=s/25.
	var norm=0.
	for i in samples.size():
		samples[i]-=total/samples.size()
		norm+=samples[i]*samples[i]
	for i in samples.size():samples[i]/=maxf(.000001,sqrt(norm))
	return samples

func _initialize():call_deferred("run")
func run():
	var cars=JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json")).cars
	var pages={}
	for id in cars:
		var page=int(cars[id].livery.panel)
		if !pages.has(page):pages[page]=[]
		pages[page].append(id)
	var values={}
	var failures=[]
	var largest=0.
	var pair=[]
	var comparisons=0
	for page in pages:
		var texture=load("res://art/lacquer/panel%d.png"%page)
		var img=texture.get_image()
		if img==null||img.get_height()<1200||!img.has_mipmaps():
			failures.append(page)
			continue
		for id in pages[page]:
			var a=signal_for(img,int(cars[id].livery.row))
			for prev in values:
				var b=values[prev]
				var direct=0.
				var mirror=0.
				for i in a.size():
					direct+=a[i]*b[i]
					mirror+=a[i]*b[i+X-1-2*(i%X)]
				var score=maxf(absf(direct),absf(mirror))
				comparisons+=1
				if score>largest:
					largest=score
					pair=[id,prev]
				if score>.96:failures.append([id,prev])
			values[id]=a
	if values.size()!=87||comparisons!=3741:failures.append("coverage")
	print(JSON.stringify({"cars":values.size(),"pairs":comparisons,"highest_absolute_luminance_correlation":largest,"closest":pair,"failures":failures,"sheets":pages.size()}))
	quit(0 if failures.is_empty() else 1)
