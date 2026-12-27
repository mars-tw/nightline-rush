# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted

# 儲存在 app 私有資料夾，使用者明確點選才把單張圖交給系統分享。
const DIR="user://shots35"
var g
var k
var saving=false
var selected=""
var lens=0
var panel
var preview
var caption

func init(game):
	g=game
	k=g.kit

func studio():
	g.clear("studio35")
	var y=g.yard
	var car=g.C.cars[y.kit_car]
	g.world.garage(car,g.active_paint(y.kit_car),true,y.kit_values,y.film_id)
	g.world.garage_angle=y.kit_angle
	g.world.hero.rotation.y=y.kit_angle
	lens=0
	focus(0)
	k.place(g.tr2("回工廠","Back"),y.kit_page,Rect2(k.left(),k.safe.y+6,112,k.HIT),"quiet",16)
	k.place(g.tr2("換鏡頭","Camera"),focus.bind(1),Rect2(k.right()-112,k.safe.y+6,112,k.HIT),"on",16)
	var words=g.txt(k.left()+118,k.safe.y+6,k.right()-k.left()-236,k.HIT,g.tr2("左右拖曳轉動車身","Drag to turn the car"),15,k.WHITE,false,1)
	words.add_theme_constant_override("outline_size",5)
	var row=k.line(k.column(Rect2(k.size.x*.5-146,k.bottom()-k.HIT-4,292,k.HIT),0),8)
	k.key(row,g.tr2("相簿","Album"),album,"plain",16)
	k.key(row,g.tr2("拍照","Capture"),take,"main",16)

func focus(delta):
	lens=(lens+delta)%3
	var eye=g.world.camera
	var shell=g.C.cars[g.yard.kit_car].shell
	var radius=sqrt(pow(shell.width*.01,2)+pow(shell.length*.01,2))*.5
	var height=shell.height*.005
	var tilt=[.22,.06,.76][lens]
	var target=Vector3.UP*height
	eye.fov=[32.,25.,39.][lens]
	var span=maxf(radius*.76,height*1.55) if lens!=2 else radius*1.15
	var distance=span/tan(deg_to_rad(eye.fov*.5))
	eye.position=target+Vector3(.28,tilt,1.).normalized()*distance
	eye.look_at(target)

func take():
	if saving||g.current not in ["studio35","highlight"]:return
	if DisplayServer.get_name()=="headless":return
	saving=true
	var page=g.current
	var epoch=g.load_cycle
	g.ui.visible=false
	await RenderingServer.frame_post_draw
	var shot=g.get_viewport().get_texture().get_image() if epoch==g.load_cycle else null
	g.ui.visible=true
	saving=false
	if epoch!=g.load_cycle||g.current!=page:return
	var name="NL_%d_%d.png"%[int(Time.get_unix_time_from_system()),Time.get_ticks_usec()]
	if shot==null||shot.is_empty()||DirAccess.make_dir_recursive_absolute(DIR)!=OK||shot.save_png(DIR.path_join(name))!=OK:
		g.toast(g.tr2("照片沒存到，請檢查儲存空間。","Could not save. Check available space."))
		return
	selected=name
	album()

func album():
	if saving||is_instance_valid(panel):return
	var files=DirAccess.get_files_at(DIR) if DirAccess.dir_exists_absolute(DIR) else PackedStringArray()
	var shots=[]
	for f in files:
		if f.begins_with("NL_")&&f.ends_with(".png"):shots.append(f)
	if shots.is_empty():
		g.toast(g.tr2("還沒有照片。按「拍照」存下第一張。","Tap Capture to save your first shot."))
		return
	shots.sort()
	if selected not in shots:selected=shots.back()
	panel=ColorRect.new()
	panel.color=Color("060b13")
	panel.size=k.size
	g.ui.add_child(panel)
	var x=k.left()
	var w=k.right()-x
	preview=TextureRect.new()
	preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.position=Vector2(x,k.safe.y)
	preview.size=Vector2(w,k.bottom()-k.safe.y-k.HIT-8.)
	panel.add_child(preview)
	var bar=k.column(Rect2(x,k.bottom()-k.HIT,w,k.HIT),0)
	bar.reparent(panel,false)
	var row=k.line(bar,8)
	k.key(row,g.tr2("返回","Back"),close,"plain",15)
	k.key(row,g.tr2("上一張","Prev"),show_shot.bind(shots,-1),"plain",15)
	caption=k.say(row,"",15,k.WHITE,1)
	k.key(row,g.tr2("下一張","Next"),show_shot.bind(shots,1),"plain",15)
	k.key(row,g.tr2("分享","Share"),share,"main",15)
	show_shot(shots,0)

func show_shot(shots,delta):
	var i=posmod(shots.find(selected)+delta,shots.size())
	selected=shots[i]
	var image=Image.load_from_file(DIR.path_join(selected))
	preview.texture=ImageTexture.create_from_image(image) if image!=null&&!image.is_empty() else null
	caption.text="%d / %d"%[i+1,shots.size()] if preview.texture else g.tr2("讀不到","Unreadable")

func close():
	if is_instance_valid(panel):
		panel.queue_free()
		panel=null
		preview=null
		caption=null

func share():
	if !is_instance_valid(preview)||!preview.texture||saving:return
	if DisplayServer.get_name()=="headless"||OS.get_name() not in ["iOS","Android"]:
		g.toast(g.tr2("照片已存入遊戲相簿，手機版可分享。","Saved in the album. Share on mobile."))
		return
	g.native({"op":"shareShot","name":selected})
