# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted

# 原圖各燈具的左、右邊界與立柱中心（像素）、安裝高度（公尺）及燈光顏色。
const POSTS=[
	[34,255,152,6.6,"ffbd6d"],    # 基隆・繫船繩
	[258,560,363,6.2,"ff663b"],   # 榛山・楓燈
	[491,807,629,7.1,"ffdc99"],   # 金岸・紅帆
	[813,1015,917,7.2,"ffbb63"],  # 白石城・鏤花
	[1016,1301,1161,5.7,"ffae54"],# 松林・木屋
	[1302,1509,1401,6.8,"42fffb"],# 霧灣・船燈
	[18,263,105,8.1,"ffc052"],    # 港區・起重架
	[310,480,395,7.2,"58dcff"],   # 極光谷・冰晶
	[534,766,648,6.9,"ffad39"],   # 黑峰・日晷
	[785,1009,870,7.4,"a4efff"],  # 蘇花・浪尖
	[1028,1262,1143,6.5,"ffab43"],# 合歡・雪帽
	[1275,1535,1374,7.8,"cbebff"],# 南港・雙投燈
	[24,208,116,6.8,"ffa233"],    # 風弦・銅焰
	[265,446,353,6.3,"ff9232"],   # 雲杉・鐵路號誌
	[460,747,610,6.8,"a167ff"],   # 午夜・藍蝶
	[747,1010,872,7.1,"56e3ff"],  # 星港・星環
	[1016,1239,1129,6.5,"ffd077"],# 斷崖・水滴
	[1239,1535,1390,6.7,"39bfff"] # 環灣・魟魚
]
const SHOULDER=8.76
const BOTTOM=[1003.,995.,1003.]
const SHEET=Vector2(1536.,1024.)
const Y=Vector3.UP

static func sheet(track):
	return floori(float(track)/6.)

static func glow(track):
	var c=Color(POSTS[track][4]).srgb_to_linear()
	return Vector3(c.r,c.g,c.b)

static func place(scene,d,s,a,r):
	# 主景開口兩側、港灣看海的一側與急彎保持視線，不在隧道或岔路立燈。
	var id=scene.track
	if d%20||d==0||((d%40==0)!=(s>0)&&id!=11)||scene.opening(d,s):return
	var edge=Vector3(r.x,0.,r.z).normalized()
	var base=a+s*SHOULDER*r-Y*.32
	var axis=-s*edge
	var away=Y.cross(edge)
	var post=POSTS[id]
	var foot=BOTTOM[sheet(id)]
	# 燈桿沿中心折出前緣。兩面均朝車道偏轉，從旁邊經過時也能看見燈具。
	var span=post[3]/foot
	var left=post[0]
	var right=post[1]
	if id==1||id==2:
		# 楓燈屋簷與相鄰帆面在不同高度延伸，分區取樣以免彼此滲色。
		band(scene,base,axis,away,post,foot,0.,205.,left if id==1 else 566,right,span)
		band(scene,base,axis,away,post,foot,205.,359.,left if id==1 else 516,515 if id==1 else right,span)
		if id==1:right=461
	else:
		band(scene,base,axis,away,post,foot,0.,359.,left,right,span)
	band(scene,base,axis,away,post,foot,359.,foot,left,right,span)

static func band(scene,base,axis,away,post,foot,top,bottom,left,right,span):
	# 兩半折面和街景同一批繪製，固定在路肩，不對著鏡頭轉向。
	for edge in [left,right]:
		for k in [0,1,2,2,3,0]:
			var x=edge if k==1||k==2 else post[2]
			var y=top if k>=2 else bottom
			var h=1.-y/foot
			var dx=(x-post[2])*span*lerpf(.72,1.13,h)
			scene.layer.set_uv(Vector2(x,y)/SHEET)
			scene.layer.set_uv2(Vector2(3.,h))
			scene.layer.add_vertex(base+Y*(foot-y)*span+axis*dx+away*(absf(dx)*.21+dx*.29))
	scene.panels+=1
