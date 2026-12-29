extends Control
const Words=preload("res://world_locale.gd")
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
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
	var margin=18. if preview else 14.
	scale_map=minf((size.x-2*margin)/maxf(bounds.size.x,1.),maxf(12.,size.y-2*margin-6.)/maxf(bounds.size.y,1.))
	offset=size*.5+Vector2(0,0)-bounds.get_center()*scale_map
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
	here=route.route_loc(player[0],player[1]) if route.forks.current else route.center(player[0])
	var dir=route.route_heading(player[0])
	course_x=Vector3(cos(dir),0,sin(dir))
	course_z=Vector3(-sin(dir),0,cos(dir))
	upcoming=int(player[26]) if player.size()>26 else -1
	queue_redraw()

func project(d,x=0.,branch=0):
	var point=route.route_loc(clampf(d,-40.,float(config.length)),x,0.,branch)
	if full:return Vector2(point.x,point.z).rotated(heading)*scale_map+offset
	var delta=point-here
	return size*Vector2(.5,.64)+Vector2(delta.dot(course_x),delta.dot(course_z))*size.x*.00295

var english=false
func text_at(p,s,sz,col):
	draw_string(FONT,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)

const ROAD_ART=preload("res://art/ui/road.png")
const PIN=preload("res://art/ui/pin.png")
const LAMP=preload("res://art/ui/lamp.png")
const FLAG=preload("res://art/ui/finish.png")
const BOARD=preload("res://art/ui/hud.png")
var board:StyleBoxTexture
func stamp(tex,p,wide,c=Color.WHITE,turn=0.):
	var box=Vector2(wide,wide*tex.get_height()/tex.get_width())
	draw_set_transform(p,turn,Vector2.ONE)
	draw_texture_rect(tex,Rect2(-box*.5,box),false,c)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
# 沿著賽道貼一條路面圖。
func ribbon(points,wide,c):
	if points.size()<2:return
	var sides=[]
	for i in points.size():
		var way:Vector2=points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]
		if way.length()<.01:way=Vector2.UP
		sides.append(way.normalized().orthogonal()*wide*.5)
	for i in points.size()-1:
		if points[i].distance_to(points[i+1])<.05:continue
		# 四個點直接畫，不經過切三角形，急彎時面積變成零也不會出錯
		draw_primitive(PackedVector2Array([points[i]-sides[i],points[i]+sides[i],points[i+1]+sides[i+1],points[i+1]-sides[i+1]]),PackedColorArray([c,c,c,c]),PackedVector2Array([Vector2(0.,0.),Vector2(1.,0.),Vector2(1.,1.),Vector2(0.,1.)]),ROAD_ART)

func _draw():
	if !route:return
	if map_w!=size.x:rebuild()
	if preview:
		if !board:
			board=StyleBoxTexture.new();board.texture=BOARD;board.set_texture_margin_all(30)
			board.axis_stretch_horizontal=StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT;board.axis_stretch_vertical=StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		draw_set_transform(Vector2.ZERO,0.,Vector2.ONE/3.);draw_style_box(board,Rect2(Vector2.ZERO,size*3.));draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
	var line=PackedVector2Array()
	var d=0. if preview||!cars else float(cars[own][0])
	if full:line=overview
	else:
		for u in range(-65,285,5):
			if d+u>config.length:
				line.append(project(config.length));break
			line.append(project(d+u))
	ribbon(line,7. if preview else (5. if full else 9.),tint.lerp(Color.WHITE,.25))
	for path in route.forks.paths:
		var branch=path.f
		if branch.hidden&&route.forks.current!=branch.id:continue
		if !full&&(branch.z>d+285.||branch.z+branch.span<d-65.):continue
		var cut_line=PackedVector2Array()
		for j in range(0,65,2):
			cut_line.append(project(branch.z+branch.span*j/64.,branch.side*4.55,int(branch.id)))
		ribbon(cut_line,3. if full else 5.,GOLD)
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
				ribbon(seg,7. if full else 9.,Color("d07dff") if i>=upcoming else c)
			else:
				stamp(LAMP,project(mark[0],mark[1] if test.goal=="gate" else 0.),12. if i==upcoming else 8.,c)
	if full&&preview:
		stamp(LAMP,overview[0],9.,LIME)
		text_at(overview[0]+Vector2(-8,-8),Words.text("起點","Start",english),12,LIME)
	if full||config.length-d<245:stamp(FLAG,project(config.length),14.)
	if !preview&&cars:
		if config.has("black21"):
			var b=config.black21
			var targets=b.barriers.duplicate()
			if b.proof>0:targets.append([b.proof,2.3 if b.story==2 else -2.3])
			if b.mode=="relay":targets.append([b.length*.5,0.])
			for z in b.zones:targets.append([z,0.])
			for m in targets:
				if m[0]<d||(!full&&m[0]>d+200.):continue
				stamp(LAMP,project(m[0],m[1]*2.4 if !full else 0.),7. if full else 9.,GOLD if m[0]==b.proof else MINT)
		for i in cars.size():
			if i==own||i in out21:continue
			var car=cars[i]
			if !full&&(car[0]<d-62||car[0]>d+260):continue
			var fork_id=route.forks.active(i)
			stamp(PIN,project(car[0],car[1] if fork_id else (car[1]*2.4 if !full else 0.),fork_id),13. if !full else 11.,Color("ff8a6c"),route.route_heading(car[0],fork_id)-(0. if full else route.route_heading(d)))
		stamp(PIN,project(d,cars[own][1] if route.forks.current else (cars[own][1]*2.4 if !full else 0.),route.forks.current),17. if !full else 14.,LIME,route.route_heading(d) if full else 0.)
	text_at(Vector2(8,size.y-6),(Words.text("全長   %d 公尺","Course   %d m",english))%int(config.length) if preview else ((Words.text("全程   %d%%","Whole course   %d%%",english))%clampi(int(d*100/config.length),0,100) if full else (Words.text("前方 200 公尺","Next 200 m",english))),12,WHITE)
	if !preview:
		text_at(Vector2(size.x-13,size.y-4),"-" if full else "+",15,tint)
