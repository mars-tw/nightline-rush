# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted

# 中途地景依賽事實際長度定位。每張圖集依序放三條賽道的兩處主景，
# 表格記錄原圖上緣、地腳、寬度，以及取景偏好的路側。海景另對齊海面。
const CUES=[
	[[35,472,36.,-1],[4,472,38.,1]],       # 港倉和燈龍
	[[2,493,36.,1],[513,1002,42.,-1]],    # 松下茶樓和棧橋
	[[512,1002,53.,1],[509,1003,51.,1]],  # 旅店和帆船
	[[1,497,36.,1],[66,498,40.,-1]],      # 鐘樓和露天劇場
	[[6,497,32.,-1],[539,992,36.,1]],     # 樹屋和水道
	[[532,992,52.,1],[507,993,53.,1]],    # 救援船和烽火台
	[[20,480,34.,-1],[12,479,42.,1]],     # 吊架和煉油廠
	[[8,477,43.,-1],[487,985,39.,1]],     # 冰瀑和冰宮
	[[505,985,40.,1],[510,985,34.,-1]],   # 熔岩和渾天儀
	[[17,495,43.,-1],[42,494,61.,1]],     # 吊橋和鯨
	[[14,500,39.,1],[528,993,45.,-1]],    # 雷達站和雪簷
	[[511,995,53.,1],[552,994,57.,1]],    # 浮吊和渡輪
	[[4,494,58.,1],[119,486,68.,-1]],     # 風場和音樂台
	[[2,486,36.,-1],[539,996,36.,1]],     # 火車和轉車庫
	[[519,993,36.,-1],[516,991,40.,1]],   # 錦鯉和月牙
	[[11,496,62.,-1],[10,496,65.,1]],     # 摩天輪和火箭
	[[10,491,38.,1],[525,986,48.,1]],     # 山宮和熱氣球
	[[546,984,36.,1],[548,975,39.,1]],    # 章魚和魟魚
]
const STANDS=[
	Vector4(3,156,618,542),Vector4(635,141,1251,546),
	Vector4(1,770,625,1168),Vector4(632,735,1252,1164)
]
const Y=Vector3.UP
const SEA=[2,5,11,12,15]
const VIEW=104
const RAIL=8.76
var marks=[]
var final_m=-1000
var effects:ShaderMaterial
var effects_mesh:SurfaceTool

# 賽道以公尺前進，沒有重複圈。過最後一處地景後，挑離終點最近、
# 有足夠空間架看台和架設攝影機的位置。不能把觀眾放到分岔車道上。
func plan(hwy):
	var total=hwy.cfg.length
	var track=int(hwy.cfg.track)
	marks.clear()
	if total<900:return
	final_m=choose(hwy,total-32.,maxf(total*.76,total-860.),total-20.,0)
	for i in 2:
		var pick=CUES[track][i]
		var side=pick[3]
		var sea=track in SEA||(track==9&&i==1)
		var target=total*(.35 if !i else .67)
		var lo=maxf(360.,target-total*.13)
		var hi=minf(total*(.48 if !i else .79),final_m-208. if final_m>0 else total-160.)
		if i&&!marks.is_empty():lo=maxf(lo,marks[0].at+240.)
		var at=choose(hwy,target,lo,hi,side)
		if at<0:continue
		var tile=track%3*2+i
		var x=tile%3*512
		var w=pick[2]
		var h=w*(pick[1]-pick[0])/502.
		# 從高架橋上仍要看得到海面上的船和遠端平台。
		if sea:
			var ratio=clampf((hwy.center(at).y+31.)/h,1.,1.74)
			w*=ratio
			h*=ratio
		marks.append({"at":at,"side":side,"tile":tile,"sea":sea,"width":w,"height":h,
			"uv":Vector4(x+2,pick[0],x+510,pick[1])})

static func choose(hwy,target,lo,hi,side):
	# 保留岔道及隧道，優先選彎後視線長、朝向景物、沒有橫梁擋住的路段。
	var best=-1
	var cost=INF
	var step=12
	var length=hwy.cfg.length
	for d in range(ceili(lo/4.)*4,floori(hi)+1,step):
		if hwy.underground(d)||hwy.underground(d-56.)||hwy.underground(d-VIEW):continue
		if side==0&&hwy.underground(d+12.):continue
		var blocked=false
		for cut in hwy.cfg.get("forks32",[]):
			if (side==0||cut.side==side)&&d>cut.z-40&&d-VIEW<cut.z+cut.span+24:
				blocked=true
				break
		if blocked:continue
		var angle=hwy.heading(d)-hwy.heading(d-82.)
		var turn=absf(hwy.heading(d)-hwy.heading(d-40.))
		var score=absf(target-d)+320.*absf(angle+side*.095)+420.*turn
		if posmod(d,356)<84&&d<length-35:score+=115.
		if side==0:
			score+=200.*absf(hwy.heading(d-40.)-hwy.heading(d-VIEW))
			if posmod(d,356)>337:score+=130.
		if score<cost:
			cost=score
			best=d
	return best

func opening(d,s):
	if d>final_m-126&&d<final_m+46:return true
	for spot in marks:
		if s==spot.side&&d>spot.at-VIEW&&d<spot.at+30:return true
	return false

func stretch(layer,hwy,d,s,a,r):
	for spot in marks:
		if d!=spot.at||s!=spot.side:continue
		var axis=Vector3(r.x,0.,r.z).normalized()
		var width=spot.width
		var base=a+axis*s*(width*.5+(13.6 if spot.sea else 10.7))
		if spot.sea:base.y=-9.5
		else:base.y-=.48
		layer.project(base,axis,Y.cross(axis),width,spot.height,spot.uv,4.,3.5)
	if d==final_m&&s==1:
		festival(layer,hwy)

# 兩座看台一前一後，沿真實坡度與彎道每四公尺折一段。
# 閃光燈在看台觀眾席前方，直升機與煙火的位置各自固定在賽道上方。
func festival(scene,hwy):
	effects_mesh=SurfaceTool.new()
	effects_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var track=int(hwy.cfg.track)
	for index in 4:
		var side=1 if index%2 else -1
		var start=final_m-(64 if index<2 else 30)
		var box=STANDS[(track+index)%4]
		for k in 7:
			var a=start+k*4
			var b=a+4
			var edgeA=hwy.loc(a,side*RAIL,-.32)
			var edgeB=hwy.loc(b,side*RAIL,-.32)
			# 看台往後傾，側方視角能看見整片觀眾。
			var topA=hwy.loc(a,side*11.2,8.4)
			var topB=hwy.loc(b,side*11.2,8.4)
			for j in [0,1,2,2,3,0]:
				var far_edge=j==1||j==2
				var top=j>1
				var col=(k+float(far_edge))/7.
				var uv=Vector2(lerpf(box.x,box.z,col if side>0 else 1.-col),box.y if top else box.w)
				scene.layer.set_uv(uv/1254.)
				scene.layer.set_uv2(Vector2(5.,float(top)))
				scene.layer.add_vertex((topB if far_edge else topA) if top else (edgeB if far_edge else edgeA))
			scene.panels+=1
		for n in 5:
			var at=start+3+n*5
			var lens=hwy.loc(at,side*9.22,3.3+1.65*fposmod(.37*n+.6*index,1.))
			var along=Y.cross(hwy.right(at))
			var face=(along*side+hwy.right(at)*.5).normalized()
			sprite(lens,face,2.55,2.55,0.,fposmod(.43*n+.22*index,1.))
	var anchor=hwy.center(final_m)
	var edge=hwy.right(final_m)
	edge=Vector3(edge.x,0.,edge.z).normalized()
	var ahead=Y.cross(edge)
	# Keep bursts close to the stands, in front of the next street block.
	# The aircraft is drawn last so its fuselage occludes the distant sparks.
	sprite(anchor+ahead*12.-edge*23.+Y*27.,edge,26.,26.,2.,.0)
	sprite(anchor+ahead*17.+edge*25.+Y*27.,edge,25.,25.,2.,.38)
	sprite(anchor+ahead*23.-edge*3.+Y*33.,edge,23.,23.,2.,.70)
	sprite(anchor+edge*6.3+Y*14.,edge,18.,14.7,1.,0.)

func sprite(pos,axis,w,h,tag,phase):
	for j in [0,1,2,2,3,0]:
		var u=float(j==1||j==2)
		var v=float(j<2)
		effects_mesh.set_uv(Vector2(u,v))
		effects_mesh.set_uv2(Vector2(tag,phase))
		effects_mesh.add_vertex(pos+axis*w*(u-.5)+Y*h*(.5-v))

func prepare():
	# 與其他地景一起載入，避免進入最後一段時才同步讀取兩份動畫圖集。
	effects=ShaderMaterial.new()
	effects.render_priority=2
	effects.shader=preload("res://festival37.gdshader")
	effects.set_shader_parameter("helicopter",load("res://art/terrain/helicopter37.png"))
	effects.set_shader_parameter("fireworks",load("res://art/terrain/fireworks37.png"))
	effects.set_shader_parameter("flash",load("res://art/ui/flare.png"))

func finish(parent):
	if effects_mesh==null:return
	var node=MeshInstance3D.new()
	node.name="Festival37"
	node.mesh=effects_mesh.commit()
	node.material_override=effects
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end=278.
	parent.add_child(node)
	effects_mesh=null

func update(distance,clock):
	if effects&&distance>final_m-340.&&distance<final_m+120.:
		effects.set_shader_parameter("race_time",clock)
