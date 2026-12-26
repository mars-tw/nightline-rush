extends RefCounted
# 街屋：沿路兩排真的街屋，後面一排簡化的樓，港邊有貨櫃吊車和看得到海的缺口。
# 每 96 公尺合成一個網格，近中遠三級只畫一級；近景左右分開，看不到的那邊不畫。
# 合併拆成很多小步（step），一格做一步，開車時才不會卡。模型是預先存好的四邊形陣列，合併只是接起來。
const NEAR=122.
const MIDDLE=218.
const FAR=350.
const LOD=[["0",NEAR],["1",MIDDLE],["2",FAR]]
var parts={}
var info={}
var upto={-1:-40.,1:-40.}
var back={-1:-60.,1:-60.}
var order={}
var rear=[]
var turn={-1:0,1:0}
var hung=0
var solid=ShaderMaterial.new()
var cut=ShaderMaterial.new()
var waiting=[]
var paving=[]
var masts=[]
var crane_at={-1:-30.,1:60.}
var viaducts=[]
var v_at=16.
var cross_at=220.
var todo=[]
var pattern=PackedInt32Array()
var bag=[]
func setup(city,data):
	info=data
	order={-1:data.left,1:data.right};rear=data.rear
	for m in [solid,cut]:
		m.shader=load("res://street24.gdshader")
		m.set_shader_parameter("atlas",load("res://street24/"+city+".png"))
		m.set_shader_parameter("haze",Color(data.haze))
	cut.set_shader_parameter("cut",1.)
	var raw=FileAccess.get_file_as_bytes("res://data/street24_"+city+".bin")
	for name in data.index:
		var two=[null,null]
		for kind in data.index[name]:
			var from=int(data.index[name][kind][0]);var n=int(data.index[name][kind][1])
			two[1 if kind=="cut" else 0]=[raw.slice(from,from+n*12).to_vector3_array(),raw.slice(from+n*12,from+n*20).to_vector2_array(),raw.slice(from+n*20,from+n*36).to_color_array()]
		parts[name]=two
	# 全部都是四邊形，三角形的順序永遠一樣，先排好一長串再切
	for q in 9000:
		var k=q*4
		pattern.append_array(PackedInt32Array([k,k+1,k+2,k+2,k+3,k]))
	return self

# 每 230 公尺留一個看得到港口的缺口，左右錯開
func open_view(d,s):
	return info.get("harbour",false)&&fposmod(d-(70. if s>0 else 185.),230.)<58.
# 離整條路中心最近多遠：彎道內側的樓不能壓到路面
func gap(hwy,p,d):
	var best=1e9
	for j in range(-56,57,8):
		var c=hwy.center(clampf(d+j,-110.,hwy.cfg.length+400.))
		best=minf(best,Vector2(p.x-c.x,p.z-c.z).length_squared())
	return sqrt(best)
func nearest(hwy,p,d):
	var best=1e9;var at=d
	for j in range(-6,42,2):
		var c=hwy.center(d+j);var g=Vector2(p.x-c.x,p.z-c.z).length_squared()
		if g<best:best=g;at=d+j
	return at

func stand(hwy,key,d,s,off,lift,near,front):
	var w=float(info.houses[key].w)
	var side=hwy.right(d);side.y=0.
	var z=side.normalized()*s
	var x=Vector3.UP.cross(z).normalized()
	var o=hwy.center(d)
	var level=o.y
	o+=z*off
	for step in 4:
		var least=1e9
		for t in [-.5,0.,.5]:least=minf(least,gap(hwy,o+x*w*t,d))
		if least>=near:break
		o+=z*(near-least+.2)
	o.y=level+lift
	var at=Transform3D(Basis(x,Vector3.UP,z),o)
	waiting.append([key,at,front,s])
	return at

func stretch(vista,hwy,d,s,a,b,r,t):
	var y=Vector3.UP
	var view=open_view(d,s)
	var via=bool(info.get("viaduct",false))
	var base_edge=float(info.get("edge",18.4))
	if via&&s>0:base_edge=maxf(base_edge,24.5)
	var edge=20. if view else base_edge
	# 人行道一路鋪到護欄外側，不留黑縫
	# 彎道的路面是斜的，人行道從護欄邊慢慢抬回水平，跟店面同高
	var fa=Vector3(r.x,0.,r.z).normalized()*s;var fb=Vector3(t.x,0.,t.z).normalized()*s
	var a1=a+r*s*7.95+y*-.05;var b1=b+t*s*7.95+y*-.05
	var a2=a+fa*12.+y*-.05;var b2=b+fb*12.+y*-.05
	paving.append([PackedVector3Array([a1,b1,b2,a2]),true,s])
	paving.append([PackedVector3Array([a2,b2,b+fb*edge+y*-.05,a+fa*edge+y*-.05]),view,s])
	if view:
		vista.ocean(s,a,b,r,t)
		hwy.plane(a+fa*20.+y*-.05,b+fb*20.+y*-.05,b+fb*20.+y*-9.,a+fa*20.+y*-9.,Color("141a28"),Color("080b14"))
		vista.beam(a+fa*19.6+y*.95,b+fb*19.6+y*.95,.05,Color("7f90a3"))
		vista.beam(a+fa*19.6,a+fa*19.6+y*.95,.05,Color("7f90a3"))
	else:hwy.plane(a+fa*(edge-.1)+y*-.12,a+fa*(edge+28.)+y*-1.6,b+fb*(edge+28.)+y*-1.6,b+fb*(edge-.1)+y*-.12,Color("0f131e"),Color("0f131e"))
	if via&&s>0&&!hwy.underground(d)&&!hwy.underground(d+32.):
		# 隧道中沒有橋墩，出隧道時由當前位置續接，不能補蓋到洞內。
		if v_at<d-4.:v_at=d
		if cross_at<d-4.:cross_at=d+72.
		if d>=v_at:
			var vm=v_at+16.
			v_at+=32.
			var vside=hwy.right(vm);vside.y=0.
			var vz=vside.normalized()
			var vx=Vector3.UP.cross(vz).normalized()
			var vo=hwy.center(vm)+vz*14.6
			for step in 3:
				var least=minf(gap(hwy,vo-vx*14.,vm),minf(gap(hwy,vo,vm),gap(hwy,vo+vx*14.,vm)))
				if least>=13.6:break
				vo+=vz*(13.6-least+.25)
			vo.y=hwy.center(vm).y
			viaducts.append(["viaduct_0",Transform3D(Basis(vx,Vector3.UP,vz),vo),1])
		if d>=cross_at&&!hwy.underground(cross_at+16.):
			var cm=cross_at
			cross_at+=340.
			var cside=hwy.right(cm);cside.y=0.
			var cz=cside.normalized()
			var cx=Vector3.UP.cross(cz).normalized()
			var co=hwy.center(cm)
			viaducts.append(["viaduct_cross",Transform3D(Basis(cx,Vector3.UP,cz),co),0])
	if info.get("harbour",false)&&!hwy.underground(d)&&d>=crane_at[s]:
		crane_at[s]=d+140.
		var side=hwy.right(d);side.y=0.
		var z=side.normalized()*s;var o=hwy.center(d)+z*60.
		for step in 4:
			var least=gap(hwy,o,d)
			if least>=52.:break
			o+=z*(52.-least+.5)
		o.y=hwy.center(d).y-3.
		masts.append(Transform3D(Basis(Vector3.UP.cross(z).normalized(),Vector3.UP,z).scaled(Vector3.ONE*1.4),o))
	if hwy.underground(d)||hwy.underground(d+12.):
		upto[s]=maxf(upto[s],d+14.);return
	if upto[s]<d-3.:upto[s]=d+6.
	if back[s]<d-30.:back[s]=d
	if view:upto[s]=maxf(upto[s],d+4.4)
	var base_off=float(info.get("setback",13.4))+(6.2 if (via&&s>0) else 0.)
	var base_near=float(info.get("near",13.2))+(6.2 if (via&&s>0) else 0.)
	while upto[s]<d+4.:
		var row=order[s]
		var key=row[turn[s]%row.size()];turn[s]+=1
		var w=float(info.houses[key].w)
		var mid=upto[s]+w*.5
		if hwy.underground(mid+w*.5):upto[s]=mid+w*.5;break
		if open_view(mid+w*.5-3.,s)&&!open_view(upto[s],s):
			# 缺口前剩下的空間放不下整棟，就換矮的
			key=info.low[turn[s]%info.low.size()];w=float(info.houses[key].w);mid=upto[s]+w*.5
		var at=stand(hwy,key,mid,s,base_off+[0.,1.9,.4,3.6,0.,2.6,.8][turn[s]%7],.02,base_near,true)
		var e=maxf(nearest(hwy,at*Vector3(-w*.5*s,0.,0.),mid),nearest(hwy,at*Vector3(w*.5*s,0.,0.),mid))
		upto[s]=maxf(e,mid+w*.3)+(5.5 if turn[s]%4==0 else .4)
	while back[s]<d+4.:
		if !open_view(back[s]+9.,s)&&!open_view(back[s]+22.,s)&&!open_view(back[s]-6.,s):stand(hwy,rear[int(absf(back[s]*.13)+s+1)%rear.size()],back[s]+9.,s,(44. if via else 36.)+11.*sin(back[s]),-.9,(40. if via else 33.),false)
		back[s]+=27.+7.*sin(back[s]*.7)

func panel(o,u,v,box,tone):
	var x=box[0]/4096.;var y=box[1]/4096.;var w=box[2]/4096.;var h=box[3]/4096.
	bag[0].append_array(PackedVector3Array([o,o+u,o+u+v,o+v]))
	bag[1].append_array(PackedVector2Array([Vector2(x,y+h),Vector2(x+w,y+h),Vector2(x+w,y),Vector2(x,y)]))
	bag[2].append_array(PackedColorArray([tone,tone,tone,tone]))
# 直招牌：垂直牆面伸向馬路，兩面都亮，外框有厚度
func hang(at,slot,number,thin):
	var box=info.signs[number]
	var tall=float(slot[2]);var wide=tall*float(box[4])
	var o=at*Vector3(slot[0],slot[1],-.35)
	var x=at.basis.x*.12;var out=-at.basis.z*wide;var up=Vector3.UP*tall
	var lit=Color(.44,.44,.44);var edge=Color(.2,.2,.22)
	panel(o-x+out,-out,up,box,lit)
	panel(o+x,out,up,box,lit)
	if thin:return
	panel(o+x+out,-x*2.,up,info.metal,edge)
	panel(o-x,x*2.,out,info.metal,Color(.12,.12,.13))

func add(name,kind,at):
	var part=parts[name][kind]
	if part==null:return
	bag[kind*3].append_array(at*part[0]);bag[kind*3+1].append_array(part[1]);bag[kind*3+2].append_array(part[2])
func pave(side):
	var p=info.pave
	var uv=PackedVector2Array([Vector2(p[0],p[1])/4096.,Vector2(p[0]+p[2],p[1])/4096.,Vector2(p[0]+p[2],p[1]+p[3])/4096.,Vector2(p[0],p[1]+p[3])/4096.])
	var dim=Color(0.438,0.521,0.642)
	for q in paving:
		if side!=0&&q[2]!=side:continue
		var warm=dim if q[1] else Color(0.973,0.889,0.713)
		bag[0].append_array(q[0]);bag[1].append_array(uv);bag[2].append_array(PackedColorArray([dim,dim,warm,warm]))

# 一段路排完，把要做的事列成清單
func plan():
	var number=hung
	var numbers=[]
	for item in waiting:
		numbers.append(number)
		if item[2]:number+=info.houses[item[0]].slots.size()
	hung=number
	for tier in 3:
		for side in ([-1,1] if tier==0 else [0]):
			todo.append(["open"]);todo.append(["pave",side])
			for at in masts:
				if side==0||(at.basis.z.dot(waiting[0][1].basis.z)*waiting[0][3]*side>0. if waiting.size() else side>0):todo.append(["part","crane_0",at])
			for v in viaducts:
				# 橫跨道路的橋面只併入右側一次。
				if side==0||side==v[2]||(v[2]==0&&side>0):todo.append(["part",v[0],v[1]])
			for i in waiting.size():
				var item=waiting[i]
				if side!=0&&item[3]!=side:continue
				todo.append(["part",item[0]+"_"+str(tier if item[2] else (3 if tier==0 else 4)),item[1]])
				if item[2]&&tier<2&&!info.signs.is_empty():todo.append(["signs",item[0],item[1],numbers[i],tier>0])
			todo.append(["close",tier]);todo.append(["show",tier])
	todo.append(["done"])
var made:ArrayMesh
# 做一小步。整段做完回傳 true。
func step(parent)->bool:
	if todo.is_empty():
		if waiting.is_empty()&&paving.is_empty():return true
		plan();return false
	var job=todo.pop_front()
	match job[0]:
		"open":bag=[PackedVector3Array(),PackedVector2Array(),PackedColorArray(),PackedVector3Array(),PackedVector2Array(),PackedColorArray()]
		"pave":pave(job[1])
		"part":
			add(job[1],0,job[2]);add(job[1],1,job[2])
		"signs":
			var n=job[3]
			for slot in info.houses[job[1]].slots:
				hang(job[2],slot,n%info.signs.size(),job[4]);n+=1
		"close":
			made=ArrayMesh.new()
			for k in 2:
				var count=bag[k*3].size()
				if count==0:continue
				var list=[];list.resize(Mesh.ARRAY_MAX)
				list[Mesh.ARRAY_VERTEX]=bag[k*3];list[Mesh.ARRAY_TEX_UV]=bag[k*3+1];list[Mesh.ARRAY_COLOR]=bag[k*3+2]
				list[Mesh.ARRAY_INDEX]=pattern.slice(0,count/4*6)
				made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,list)
				made.surface_set_material(made.get_surface_count()-1,solid if k==0 else cut)
			bag=[]
		"show":
			var node=MeshInstance3D.new()
			node.mesh=made;made=null
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_begin=0. if job[1]==0 else LOD[job[1]-1][1]
			node.visibility_range_end=LOD[job[1]][1]
			parent.add_child(node)
		"done":
			waiting.clear();paving.clear();masts.clear();viaducts.clear();return true
	return false
