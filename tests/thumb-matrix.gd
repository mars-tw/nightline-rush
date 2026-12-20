extends SceneTree
const Pad=preload("res://touch_drive.gd")
const Lesson=preload("res://corner_school.gd")
var cases=0
var faults=[]
var breakdown={}
var delays={}

func check(flag,reason):
	if !flag:
		faults.append(str(cases)+": "+reason)
		breakdown[reason]=breakdown.get(reason,0)+1

func _initialize():
	for size in [Vector2(1440,810),Vector2(1752,810),Vector2(1440,1080),Vector2(1908,810)]:
		for hand in [false,true]:
			for style in 3:
				for layout in 3:
					for sensitivity in 3:
						for hz in [30,60,120]:
							run(size,hand,style,layout,sensitivity,hz)
	lessons()
	print(JSON.stringify({"cases":cases,"faults":faults.size(),"breakdown":breakdown,"failure":faults.slice(0,4),"drift_ms":delays}))
	quit(0 if !faults else 1)

func run(size,hand,style,layout,sensitivity,hz):
	cases+=1
	var pad=Pad.new()
	root.add_child(pad)
	var edge=(size-Vector2(1440,810))*.5
	pad.arrange({"style":style,"mirrored":hand,"layout":layout,"response":sensitivity,"haptics":false},edge)
	pad.pickup=true
	for button in [[pad.nitro,84.],[pad.brake,94.],[pad.item,61.],[pad.stick,145. if style==2 else 109.]]:
		var ext=button[1]*pad.button_scale
		var p=button[0]+edge
		check(p.x-ext>=0&&p.x+ext<=size.x&&p.y-ext>=0&&p.y+ext<=size.y,"bounds")
	check(pad.brake.distance_to(pad.nitro)>=204.*pad.button_scale,"button overlap")
	check(pad.item.distance_to(pad.nitro)>=166.*pad.button_scale,"item and nitro")
	check(pad.item.distance_to(pad.brake)>=178.*pad.button_scale,"item and brake")
	check(!Rect2(40.,156.,210.,209.).grow(70.*pad.button_scale).has_point(pad.item),"radar")
	var dt=1./hz
	var point=pad.stick+Vector2(-36,40) if style==0 else pad.stick
	pad.contact(4,point,true)
	check(pad.sample(dt,48,90,1,-1)==0,"neutral")
	pad.contact(4,point+Vector2(131,176),true,true)
	check(pad.sample(dt,48,90,1,-1)==2,"thumb arc")
	pad.contact(5,pad.brake,true)
	var elapsed=0.
	while !pad.slide&&elapsed<.25:
		var bits=pad.sample(dt,48,90,1,-1)
		elapsed+=dt
		check(bits==(10 if pad.slide else 6),"sequence")
	check(elapsed>=.098&&elapsed<.12,"drift latency")
	delays[hz]=roundi(elapsed*1000)
	pad.contact(4,point+Vector2(-137,-77),true,true)
	check(pad.sample(dt,48,90,1,-1)==9,"countersteer")
	pad.contact(5,pad.brake.lerp(pad.nitro,.45),true,true)
	check(pad.sample(dt,48,90,1,-1)==9,"transition gap")
	pad.contact(5,pad.nitro,true,true)
	check(pad.sample(dt,48,90,1,-1)==17,"slide to boost")
	pad.contact(6,pad.item,true)
	check(pad.sample(dt,48,33,1,-1)==49,"three touches")
	pad.contact(5,pad.nitro,false,false,true)
	pad.contact(6,pad.item,false,false,true)
	pad.contact(4,pad.stick,false,false,true)
	check(pad.sample(dt,48,90,1,-1)==0,"cancel")
	for key in [4,16,32]:
		var p={4:pad.brake,16:pad.nitro,32:pad.item}[key]
		pad.contact(7,p,true);pad.contact(7,p,false)
		var held=0.
		for n in ceili(.20*hz):
			var bits=pad.sample(dt,48,90,1,-1)
			if bits==key:held+=dt
		check(held>=.049&&held<=.09,"short tap")
	pad.contact(2,pad.stick+Vector2(74,0),true)
	pad.contact(2,pad.stick,false)
	if style==2:check(pad.sample(dt,47,66,1,-1)==2,"arrow tap")
	pad.reset()
	pad.contact(7,pad.brake,true)
	for j in hz/3:pad.sample(dt,48,99,1,-1)
	check(pad.mask==4,"straight braking")
	pad.reset()
	check(pad.sample(dt,48,90,1,-1)==0,"focus")
	pad.free()

func lessons():
	for test in ["drift","apex","touch","wall","early","short","slow","outside"]:
		var mode=1 if test in ["drift","early","short"] else 2
		var q=Lesson.new().start(mode,{"bends":[[100,100,0,1.]],"length":300})
		var row=[]
		row.resize(25);row.fill(0.)
		for i in 24:
			row[0]=i*10.
			row[1]=-2. if test=="outside" else 2.
			row[2]=37. if test=="slow" else 48.
			if i>=12:row[10]=23. if test=="short" else 27.
			row[21]=6. if i==16&&test!="early" else 0.
			row[16]=1. if i==16 else 0.
			if i==16&&test in ["touch","wall"]:
				row[11]=1.
				row[17]=1.0 if test=="wall" else .52
				if test=="wall":row[1]=6.14
			q.update(i,row)
			q.update(i,row)
		check(q.index==1&&q.score==(1 if test in ["drift","apex","touch"] else 0),test)
