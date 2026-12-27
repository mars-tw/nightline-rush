extends RefCounted
# The 65 arc samples come from the same physical road as replay. Keep the
# original signed merge-lane coordinate until both ends have joined.
const names=[["夜市後巷","Market alley"],["工地便道","Works access"],["隧道側門","Service tunnel"],["河床小徑","Riverbed"],["停車場坡道","Garage ramp"],["廢棄月台","Lost platform"]]
const COLORS=[Color("ffb65d"),Color("f76d44"),Color("59e5ff"),Color("70eaca"),Color("caa0ff"),Color("92cfec")]
const Y=Vector3.UP
var paths=[]
var lanes=[]
var current=0

func setup(h):
	for f in h.cfg.get("forks32",[]):
		var a=h.loc(f.z,f.side*4.55)
		var b=h.loc(f.z+f.span,f.side*4.55)
		var line=PackedVector3Array()
		var yaw=PackedFloat32Array()
		var tilt=[1.,-1.2,-3.8,-5.,4.5,-2.6][int(f.type)]
		for i in 65:
			var pt=f.points[i]
			var u=i/64.
			var p=Vector3(pt[0],lerpf(a.y,b.y,u)+sin(PI*u)*tilt,pt[1])
			# Match the bank at the split, before the roads separate.
			var d=f.z+u*f.span
			var bank=h.loc(d,4.55*f.side).y
			p.y=lerpf(bank,p.y,smoothstep(0.,29.,minf(u,1.-u)*f.length))+.023
			line.append(p)
		for i in 65:
			var v=line[mini(i+1,64)]-line[maxi(i-1,0)]
			var angle=atan2(v.x,-v.z)
			var last=h.heading(f.z) if !i else yaw[i-1]
			yaw.append(last+wrapf(angle-last,-PI,PI))
		paths.append({"f":f,"line":line,"yaw":yaw})

func active(i):
	return int(lanes[i]) if i<lanes.size() else 0
func index_at(id,d):
	var f=paths[id-1].f
	return clampf((d-f.z)*64./f.span,0.,64.)
func angle(id,d):
	var path=paths[id-1]
	var r=index_at(id,d)
	var j=mini(floori(r),63)
	return lerpf(path.yaw[j],path.yaw[j+1],r-j)
func across(id,d):
	var a=angle(id,d)
	return Vector3(cos(a),0.,sin(a))
func point(id,d,x=0.,lift=0.):
	var path=paths[id-1]
	var r=index_at(id,d)
	var j=mini(floori(r),63)
	var f=path.f
	var extra=d-clampf(d,f.z,f.z+f.span)
	var axis=across(id,d)
	return path.line[j].lerp(path.line[j+1],r-j)+axis*(x-4.55*f.side)+Y*lift+Y.cross(axis)*extra
func bend(id,d):
	return paths[id-1].f.bends[roundi(index_at(id,d))]

func visible_fork(d,s):
	for path in paths:
		var f=path.f
		if f.side==s&&d+4.>f.z-12.&&d<f.z+f.span+12.:return f
	return null
func open_edge(f,d):
	return minf(d-f.z,f.z+f.span-d)<36.

# Share the existing scenery batches, concrete, steel, asphalt atlas and
# emission material. No per-lamp node or extra full-screen effect.
func bake(h,d,f):
	var id=int(f.id)
	var style=int(f.type)
	var color=COLORS[style]
	var v=h.vista
	var start=maxf(f.z,d)
	var stop=minf(f.z+f.span,d+4.)
	if start>=stop:return
	var x=4.55*f.side
	var a=point(id,start,x)
	var b=point(id,stop,x)
	var r=across(id,start)
	var t=across(id,stop)
	var u=(start-f.z)/f.span
	var dist=minf(start-f.z,f.z+f.span-stop)*f.length/f.span
	var roof=style in [2,4,5]
	var hi=[3.6,1.3,4.8,1.1,3.8,4.3][style]
	var scale=(stop-start)*f.length/f.span
	var pavement=[2,0,7,1,2,6][style]
	v.slab(a-r*3.12,b-t*3.12,b+t*3.12,a+r*3.12,start,0.,scale,6.24,pavement,Color("666e79"))
	for side in [-1,1]:
		var p=a+r*side*3.05
		var q=b+t*side*3.05
		var inside=side==f.side
		# Reflectors lead from the racing line to the split and back.
		var stripe=color if d%12 else h.WHITE
		if dist<48.||style==4:
			var rim=p-r*side*.42+Y*.068
			var next_rim=q-t*side*.42+Y*.068
			h.plane(rim,next_rim,next_rim-t*side*.24,rim-r*side*.24,stripe)
		if !inside&&dist<36.:
			var lane0=h.loc(start,7.46*f.side,-.065)
			var lane1=h.loc(stop,7.46*f.side,-.065)
			v.slab(lane0,lane1,q-Y*.09,p-Y*.09,start,0.,scale,3.,2)
		if style==5&&inside&&dist>30.:
			v.slab(p+Y*.33,q+Y*.33,q+t*side*1.4+Y*.33,p+r*side*1.4+Y*.33,start,0.,scale,1.4,2)
		if style==0&&inside&&dist>28.&&d%16==0:
			v.slab(p+Y*2.6,q+Y*2.6,q-t*side*1.6+Y*2.36,p-r*side*1.6+Y*2.36,start,0.,scale,1.6,3,color)
		if style==3&&inside&&d%16==0:v.outcrop(p,r*f.side,(b-a).normalized(),f.side,2.,0,int(d/16))
		if !inside&&dist<27.:continue
		var high=hi if dist>26. else 1.15
		v.slab(p-Y*.32,q-Y*.32,q+Y*high,p+Y*high,start,0.,scale,high,7 if roof else (3 if style==0 else 2),Color("99a8be"))
		var band=p-r*side*.045
		var end=q-t*side*.045
		h.plane(band+Y*.71,end+Y*.71,end+Y*.83,band+Y*.83,color if d%16!=0 else h.WHITE)
		if d%12==0:
			v.beam(p,p+Y*(high+.1),.11,Color("c4deea"))
			if high>2.:
				h.plane(band+Y*1.6,end+Y*1.6,end+Y*1.74,band+Y*1.74,h.WHITE)
	if roof&&dist>26.:
		v.slab(a-r*3.1+Y*hi,b-t*3.1+Y*hi,b+t*3.1+Y*hi,a+r*3.1+Y*hi,start,0.,scale,6.2,7)
		if d%12==0:
			var top=a+Y*(hi-.13)
			h.plane(top-r*2.,top+r*2.,top+r*2.+(b-a)*.14,top-r*2.+(b-a)*.14,h.WHITE)
	if start==f.z:
		var offset=f.z+10.
		var axis=across(id,offset)
		var post=point(id,offset,x)+axis*(f.side*3.05)
		v.beam(post,post+Y*4.1,.105,color)
		var reach=post+Y*4.1
		v.beam(reach,reach-axis*(f.side*5.95),.115,color)
		var far=reach-axis*(f.side*6.1)
		var light=color if !f.hidden else color.darkened(.24)
		h.plane(reach+Y*.07,far+Y*.07,far+Y*.29,reach+Y*.29,light)
		h.plane(post-axis*.12,post+axis*.12,reach+axis*.12,reach-axis*.12,light)
		if !f.hidden:
			v.slab(reach-Y*1.16,far-Y*1.16,far,reach,0.,0.,6.1,1.16,6,Color("152239"))
			h.plane(reach-Y*1.23,far-Y*1.23,far-Y*1.11,reach-Y*1.11,color)
		if !f.hidden:
			var n=Label3D.new()
			n.font=preload("res://art/Noto.otf")
			n.text=names[style][int(h.english)]+("  DRIFT" if h.english else "  甩尾") if f.drift else names[style][int(h.english)]
			n.modulate=color
			n.font_size=75;n.outline_size=14;n.pixel_size=.012 if !h.english else .0085
			n.position=point(id,offset-.36,x,3.53)
			n.rotation.y=-angle(id,offset)
			n.visibility_range_end=122.
			h.current_section.add_child(n)
	# The bollard leaves a clear lane on the other side. Its inner rim is
	# one bumper half-width beyond the same trigger used by the simulation.
	if u<=.54&&(stop-f.z)/f.span>.54:
		var at=f.z+.54*f.span
		var p=point(id,at,x+f.obstacle*1.22)
		var q=point(id,at,x+f.obstacle*3.06)
		v.slab(p,q,q+Y*1.13,p+Y*1.13,0.,0.,1.84,1.13,6)
		v.beam(p+Y*1.17,q+Y*1.17,.105,Color("ff6633"))
		v.beam(p,p+Y*1.46,.12,Color("ffd75b"))
