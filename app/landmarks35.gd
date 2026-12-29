# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted

# 主景只出現一次。欄位依序為圖集、格、中心里程、橫向位置、寬、高與底部離地高度。
# 跨路建物依各自開口量過淨寬，岸邊的船和浪則以海平面為準。
const SITES=[
	[1,0,172,0.,46.,21.,-.6],        # 基隆魚市
	[1,1,188,0.,52.,22.,-.8],        # 榛山紅楓
	[2,0,212,28.,35.,34.,-9.],       # 金岸浪頭
	[1,2,160,0.,48.,22.,-.8],        # 白石城拱廊
	[2,1,176,-22.,24.,21.,-.7],      # 松林水車
	[2,2,192,30.,37.,34.,-9.],       # 霧灣燈塔
	[1,3,212,.78,40.,21.,-.8],       # 港口吊臂
	[1,4,196,.58,52.,24.,-1.],       # 極光冰川
	[2,3,200,28.,36.,31.,-3.],       # 黑峰天文站
	[2,4,192,31.,40.,39.,-9.],       # 蘇花潮洞
	[2,5,180,-25.,30.,25.,-2.],      # 合歡救援站
	[3,0,196,49.,76.,35.,-9.],       # 南港貨輪
	[3,1,228,-48.,74.,39.,-9.],      # 風弦紅帆
	[1,5,176,0.,42.,19.,-.6],        # 雲杉鐵橋
	[3,2,160,0.,46.,23.,-.6],        # 午夜蝶橋
	[3,3,252,64.,106.,50.,-9.],      # 星港煙火
	[3,4,184,37.,54.,28.,-3.],       # 花蓮飛瀑
	[3,5,144,.35,37.,18.,-.5]        # 環灣水族館
]
const WINDOWS=[
	[Vector4(4,0,760,321),Vector4(770,0,1534,321),Vector4(1,331,764,665),
	 Vector4(773,331,1534,665),Vector4(1,672,764,1018),Vector4(769,667,1534,1018)],
	[Vector4(2,1,507,475),Vector4(514,1,1023,475),Vector4(1025,1,1534,475),
	 Vector4(2,495,507,996),Vector4(514,495,1023,996),Vector4(1025,495,1534,996)],
	[Vector4(1,1,765,321),Vector4(776,1,1534,321),Vector4(1,338,767,646),
	 Vector4(776,326,1534,646),Vector4(1,651,766,1016),Vector4(771,651,1534,1010)]
]

# 每款由兩側各自挑選。以不等距的小群落銜接既有街屋、杉林和海面。
const STANDS=[
	[[0,5,10],[5,0,6,10]],[[1,11,12],[11,1,20]],
	[[2,8,11],[22,9,23]],[[3,11,10],[1,3,11]],
	[[11,20,12],[12,11,1]],[[8,11,5],[9,22,19]],
	[[15,6,5],[6,15,13]],[[7,14,4],[4,7,13]],
	[[8,11,13],[13,8,20]],[[20,8,11],[22,19,9]],
	[[14,7,13],[7,4,14]],[[6,15,5],[15,6,13]],
	[[16,22,23],[9,19,16]],[[17,11,20],[20,12,17]],
	[[10,18,3],[18,1,10]],[[19,9,23],[23,22,19]],
	[[8,20,11],[11,20,12]],[[15,6,5],[21,10,1]]
]
const SIZES=[3.5,5.4,7.5,4.6,4.7,2.4,3.8,5.4,5.0,17.,3.6,3.3,
	8.5,7.4,7.2,6.4,29.,4.5,3.6,19.,4.1,3.8,21.,25.]
const Y=Vector3.UP
var track:int
var site:Array
var material=ShaderMaterial.new()
var layer:SurfaceTool
var panels=0
var midway=preload("res://scenery37.gd").new()
const Lamps=preload("res://lamps36.gd")

func setup(id,mist):
	track=id
	site=SITES[track]
	material.shader=preload("res://landmarks35.gdshader")
	material.set_shader_parameter("haze",mist)
	material.set_shader_parameter("scene",load("res://art/terrain/landmark35%d.png"%site[0]))
	material.set_shader_parameter("shore",load("res://art/terrain/landmark354.png"))
	material.set_shader_parameter("upland",load("res://art/terrain/landmark355.png"))
	material.set_shader_parameter("posts",load("res://art/terrain/lights36%d.png"%Lamps.sheet(track)))
	material.set_shader_parameter("midway",load("res://art/terrain/midway37%d.png"%(1+floori(track/3.))))
	material.set_shader_parameter("stands",load("res://art/terrain/grandstand37.png"))
	midway.prepare()

func begin():
	layer=SurfaceTool.new()
	layer.begin(Mesh.PRIMITIVE_TRIANGLES)
	panels=0

func finish(parent):
	midway.finish(parent)
	if !panels:return
	var node=MeshInstance3D.new()
	node.name="Landmarks35"
	node.mesh=layer.commit()
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end=295.
	parent.add_child(node)

# 固定在路肩或山坡的投影面。寬景分成八段，中央向前，兩端往後接入街屋或山壁。
# 以路的切線作基準，不隨攝影機移動或翻面。每段和路邊小景一起送一次。
func project(base,across,away,w,h,uv,atlas,depth):
	var wide=atlas==0.||atlas==4.
	var n=8 if wide else 2
	var pixels=Vector2(1536.,1024.) if wide else Vector2(1448.,1086.)
	for i in n:
		var a=float(i)/n
		var b=float(i+1)/n
		var left=base+across*w*(a-.5)+away*depth*(a-.5)*(a-.5)*4.
		var right=base+across*w*(b-.5)+away*depth*(b-.5)*(b-.5)*4.
		for k in [0,1,2,2,3,0]:
			var side=k==1||k==2
			var top=float(k>=2)
			layer.set_uv(Vector2(lerpf(uv.x,uv.z,b if side else a),lerpf(uv.w,uv.y,top))/pixels)
			layer.set_uv2(Vector2(atlas,top))
			layer.add_vertex((right if side else left)+Y*h*top)
	panels+=1

func opening(d,s):
	if midway.opening(d,s):return true
	if absf(site[3])<1.:
		return absf(d-site[2])<=19.
	return s*site[3]>0.&&d>site[2]-68&&d<site[2]+18

func stretch(hwy,d,s,a,r):
	if d<=0||d>=hwy.cfg.length:return
	midway.stretch(self,hwy,d,s,a,r)
	var offset=d-site[2]
	if offset==0&&s==1:
		var axis=Vector3(r.x,0.,r.z).normalized()
		var base=a+axis*site[3]
		if site[6]==-9.:base.y=-9.
		else:base.y+=site[6]
		project(base,axis,Y.cross(axis),site[4],site[5],WINDOWS[site[0]-1][site[1]],0.,3.6 if site[0]==2 else 2.3)
	if opening(d,s)||absf(offset)<12.:return
	var cell=floori(d/32.)
	var index=posmod(cell*97+s*29+track*53,137)
	if d%32!=4*(index%6)+4:return
	if s*hwy.curve(d)>.018:return
	var row=STANDS[track][int(s>0)]
	var tile=row[posmod(cell+floori(cell/4.)+track,row.size())]
	var water=tile in [9,16,19,22,23]
	if water&&(a.y>18.||s*hwy.curve(d)>.004||index%3==0):return
	var axis=Vector3(r.x,0.,r.z).normalized()
	var ahead=Y.cross(axis)
	var size=SIZES[tile]*(.88+.035*(index%9))
	var width=size*1.1
	var z=9.05+.5*width+.24*(index%5)
	if water:z+=7.+float(index%17)
	var base=a+axis*s*z
	base.y=-9.4 if water else (a.y-.09-r.y*0.2)
	var face=axis.rotated(Y,s*(.24+.064*(index%7)))
	var local=tile%12
	var corner=Vector2((local%4)*362,floori(local/4.)*362)
	var uv=Vector4(corner.x+5,corner.y+5,corner.x+355,corner.y+354)
	# 這幾格的輪子、水線較高，去掉多餘的底部空間，讓它們落地。
	if tile==6:uv.w-=37.
	if tile in [9,19,21]:uv.w-=13.
	project(base,face,ahead,width,size,uv,1. if tile<12 else 2.,size*.11)
