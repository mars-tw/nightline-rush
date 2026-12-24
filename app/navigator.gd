extends Control
# Both scales use the same metre grid as the chase camera; no screen-space estimate of a bend.
const FONT=preload("res://art/Speed.ttf")
const WHITE=Color("f8fafc")
const MINT=Color("57efde")
const LIME=Color("ddff52")
const GOLD=Color("ffbd69")
const ROAD=Color("4a607c")
const DARK=Color("071221e8")
var route
var config
var own=0
var cars=[]
var full=false
var preview=false
var overview=PackedVector2Array()
var bounds=Rect2()
var tint=MINT
var scale_map=1.
var offset=Vector2.ZERO
var here=Vector3.ZERO
var course_x=Vector3.RIGHT
var course_z=Vector3.BACK
var upcoming= -1
var heading=0.
var map_w=0.
var out21=[]

func bind(r,config_data,info=false):
	route=r
	config=config_data
	preview=info
	full=preview
	tint=route.color
	mouse_filter=Control.MOUSE_FILTER_IGNORE if preview else Control.MOUSE_FILTER_STOP
	clip_contents=true
	if !preview:
		position=Vector2(40,156)
		size=Vector2(210,209)
	rebuild()
	return self

func rebuild():
	overview.clear()
	var raw=PackedVector2Array()
	for d in range(0,int(config.length)+10,10):
		var p=route.center(minf(d,config.length))
		raw.append(Vector2(p.x,p.z))
	var ang=0.
	if preview:ang=-raw[-1].angle()
	for i in raw.size():
		var p=raw[i].rotated(ang)
		bounds=Rect2(p,Vector2.ZERO) if !i else bounds.expand(p)
	map_w=size.x
	var margin=34. if preview else 24.
	scale_map=minf((size.x-2*margin)/maxf(bounds.size.x,1.),(size.y-2*margin-17.)/maxf(bounds.size.y,1.))
	offset=size*.5+Vector2(0,-5)-bounds.get_center()*scale_map
	for p in raw:overview.append(p.rotated(ang)*scale_map+offset)
	heading=ang

func _gui_input(e):
	if preview:return
	if e is InputEventMouseButton&&e.button_index==MOUSE_BUTTON_LEFT&&e.pressed:
		full=!full
		queue_redraw()
		accept_event()

func refresh(rows,index):
	cars=rows
	own=index
	var player=rows[own]
	here=route.center(player[0])
	var dir=route.heading(player[0])
	course_x=Vector3(cos(dir),0,sin(dir))
	course_z=Vector3(-sin(dir),0,cos(dir))
	upcoming=int(player[26]) if player.size()>26 else -1
	queue_redraw()

func project(d,x=0.):
	var point=route.loc(clampf(d,-15.,float(config.length)),x)
	if full:return Vector2(point.x,point.z).rotated(heading)*scale_map+offset
	var delta=point-here
	return Vector2(105,133)+Vector2(delta.dot(course_x),delta.dot(course_z))*.62

var english=false
func text_at(p,s,sz,col):
	draw_string(FONT,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)

func marker(p,r,c):
	draw_circle(p,r+2.,Color("061021"),true,-1.,true)
	draw_circle(p,r,c,true,-1.,true)

func _draw():
	if !route:return
	if map_w!=size.x:rebuild()
	draw_rect(Rect2(Vector2.ZERO,size),DARK)
	var step=42 if preview else 29
	for i in range(1,int(size.x),step):draw_line(Vector2(i,0),Vector2(i,size.y),Color("263d554b"),1.)
	for j in range(1,int(size.y),step):draw_line(Vector2(0,j),Vector2(size.x,j),Color("263d554b"),1.)
	var line=PackedVector2Array()
	var d=0. if preview||!cars else float(cars[own][0])
	if full:line=overview
	else:
		for u in range(-65,285,5):
			if d+u>config.length:
				line.append(project(config.length));break
			line.append(project(d+u))
	if line.size()>1:
		draw_polyline(line,Color("030814"),16. if preview else 11.,true)
		draw_polyline(line,ROAD if !preview else tint.darkened(.60),11. if preview else 7.,true)
		draw_polyline(line,tint,4. if preview else 2.4,true)
	if config.has("challenge"):
		var test=config.challenge
		for i in test.marks.size():
			var mark=test.marks[i]
			if !full&&(mark[0]>d+285||mark[0]<d-65&&test.goal!="zone"):continue
			var c=GOLD if test.goal=="speed" else MINT
			if i<upcoming:c=Color("69839f")
			if test.goal=="zone":
				if !full&&mark[1]<d-65:continue
				var seg=PackedVector2Array()
				for u in range(int(mark[0]),int(mark[1])+5,5):seg.append(project(minf(u,mark[1])))
				draw_polyline(seg,Color("d597ff") if i>=upcoming else c,6.,true)
			else:
				var lane=mark[1] if test.goal=="gate" else 0.
				var pos=project(mark[0],lane)
				marker(pos,7. if preview else 5.,c)
				if i==upcoming:draw_arc(pos,9.,0.,TAU,16,WHITE,1.6,true)
	if full:
		marker(overview[0],6.,LIME)
		if preview:text_at(overview[0]+Vector2(-15,-13),"Start" if english else "起點",16,LIME)
	if full||config.length-d<245:
		var end=project(config.length)
		for a in 4:
			for b in 3:draw_rect(Rect2(end+Vector2(5*a-10,5*b-7),Vector2(5,5)),WHITE if (a+b)%2 else Color("14182a"))
	if !preview&&cars:
		if config.has("black21"):
			var b=config.black21
			var targets=b.barriers.duplicate()
			if b.proof>0:targets.append([b.proof,2.3 if b.story==2 else -2.3])
			if b.mode=="relay":targets.append([b.length*.5,0.])
			for z in b.zones:targets.append([z,0.])
			for m in targets:
				if m[0]<d||(!full&&m[0]>d+200.):continue
				var mark=project(m[0],m[1]*2.4 if !full else 0.)
				marker(mark,4. if full else 5.,GOLD if m[0]==b.proof else MINT)
		for i in cars.size():
			if i==own||i in out21:continue
			var car=cars[i]
			if !full&&(car[0]<d-62||car[0]>d+260):continue
			var p=project(car[0],car[1]*2.4 if !full else 0.)
			marker(p,4.7 if !full else 3.5,Color("ff7d63"))
		var me=project(d,cars[own][1]*2.4 if !full else 0.)
		var angle=route.heading(d) if full else 0.
		var tri=PackedVector2Array()
		for q in [Vector2(0,-12),Vector2(9,9),Vector2(0,5),Vector2(-9,9)]:tri.append(me+q.rotated(angle))
		draw_colored_polygon(tri,LIME)
		tri.append(tri[0]);draw_polyline(tri,Color("0b172d"),1.8,true)
	draw_rect(Rect2(0,0,size.x,3),tint)
	draw_rect(Rect2(0,size.y-29,size.x,29),Color("0b1629f8"))
	text_at(Vector2(12,size.y-8),("Course   %d m" if english else "全長   %d 公尺")%int(config.length) if preview else (("Whole course   %d%%" if english else "全程   %d%%")%clampi(int(d*100/config.length),0,100) if full else ("Next 200 m" if english else "前方 200 公尺")),17,WHITE)
	if !preview:
		text_at(Vector2(size.x-34,size.y-6),"-" if full else "+",24,tint)

