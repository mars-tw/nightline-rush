# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
# 共用選車與圖鑑清單：車卡、排序、篩選、同級性能排行、取得方式與分批載入車圖。

const SORTS=[
	["pi","性能高到低","Rating"],
	["tier","等級","Class"],
	["speed","極速","Speed"],
	["power","加速","Power"],
	["handling","操控","Handling"],
	["drift","甩尾","Drift"],
	["recent","最近得到","Recent"],
]
const FILTERS=[
	["all","全部","All"],
	["owned","我有的","Owned"],
	["missing","還沒有的","Not owned"],
	["t4","SS 級","Class SS"],
	["t3","S 級","Class S"],
	["t2","A 級","Class A"],
	["t1","B 級","Class B"],
	["t0","C 級","Class C"],
	["legend","傳說車","Legends"],
]
const Arrival=preload("res://legend_arrival.gd")

var g
var k
var sort_mode=0
var class_ranks={}
var thumb_cache={}
var thumb_queue=[]
var thumb_pending={}

func init(game):
	g=game;k=g.kit
	return self

func t(zh,en):return g.tr2(zh,en)
func l(v):return g.l(v)

func arrive(id):
	if g.C.cars[id].source!="legend":return false
	Arrival.play(g,g.C.cars[id])
	return true

# 用遊戲現有的性能分數計算每台車在同等級中的名次（標準競賽排名，不編數字）。
func build_ranks():
	if !class_ranks.is_empty()||g.C.is_empty():return
	var by_tier={}
	for id in g.C.cars:
		var tier=int(g.C.cars[id].tier)
		if !by_tier.has(tier):by_tier[tier]=[]
		by_tier[tier].append([id,int(g.C.cars[id].pi)])
	for tier in by_tier:
		var arr:Array=by_tier[tier]
		arr.sort_custom(func(a,b):return a[1]>b[1] if a[1]!=b[1] else str(a[0])<str(b[0]))
		var rank=1
		for i in arr.size():
			if i>0&&arr[i][1]<arr[i-1][1]:rank=i+1
			class_ranks[arr[i][0]]={"rank":rank,"total":arr.size(),"tier":tier}

func rank_text(id:String)->String:
	build_ranks()
	var info=class_ranks.get(id,{})
	if info.is_empty():return ""
	var tier_name=g.C.tiers[int(info.tier)]
	return t("%s 級第 %d 名","Class %s #%d")%[tier_name,int(info.rank)]

func effective_pi(id:String)->int:
	if !g.p.is_empty()&&id==str(g.p.car)&&g.ctx.has("setup"):
		return int(g.ctx.setup.pi)
	return int(g.C.cars[id].pi)

func effective_stats(id:String)->Array:
	if !g.p.is_empty()&&id==str(g.p.car)&&g.ctx.has("setup"):
		return g.ctx.setup.stats
	return g.C.cars[id].stats

func obtain_text(id:String)->String:
	var c=g.C.cars[id]
	match str(c.source):
		"standard":return t("取得：收藏 → 一般車輛抽卡","How to get: Draws → Everyday cars")
		"rookie":return t("取得：新手百抽，或抽完後過許岑的工單補選","How to get: Rookie draws, or Cen’s jobs after 100 draws")
		"story":
			match id:
				"story0":return t("取得：主線第 10 關首次過關贈送","How to get: First clear of Story race 10")
				"story1":return t("取得：加入赤弦車隊，主線第 30 關過關贈送","How to get: Join Crimson Chord and clear Story race 30")
				"story2":return t("取得：加入蒼穹車隊，主線第 30 關過關贈送","How to get: Join Skyline Works and clear Story race 30")
				"story3":return t("取得：加入逆光車隊，主線第 30 關過關贈送","How to get: Join Afterlight and clear Story race 30")
				_:return t("取得：主線第 70 關首次過關贈送","How to get: First clear of Story race 70")
		"rival":return t("取得：黑峰島對手專用車（車手列傳可取得對應特裝版）","How to get: Black Apex rival car (unlock custom build in Driver stories)")
		"apex":return t("取得：通關黑峰島第 12 關贈送","How to get: Clear Black Apex island stage 12")
		"weekly":
			var wk=int(c.get("week",1))
			if bool(c.get("retired",false)):return t("取得：收藏 → 限定車種（第 %d 週絕版輪替）","How to get: Draws → Special cars (week %d final run)")%wk
			return t("取得：收藏 → 限定車種（第 %d 週輪替）","How to get: Draws → Special cars (week %d rotation)")%wk
		"season":return t("取得：每週賽事累計賽季 160 分贈送","How to get: Reach 160 season points in Weekly races")
		"tour":
			var places=["蘇花海崖","合歡雪嶺","高雄南港區"]
			var places_en=["Suhua Cliffs","Hehuan Pass","Kaohsiung Docks"]
			var idx=clampi(int(id.trim_prefix("r"))-1,0,2)
			return t("取得：巡迴「%s」第 4 場過關贈送","How to get: Clear stage 4 of Tour (%s)")%(places[idx] if !g.lang else places_en[idx])
		"signature":
			var who=l(g.C.npc[int(c.owner)].name)
			return t("取得：車手挑戰賽跑贏 %s 決賽贈送","How to get: Beat %s in Rival keys final")%who
		"legend":
			var who=l(g.C.npc[int(c.owner)].name)
			return t("取得：車手列傳跑贏 %s 第 4 章贈送","How to get: Clear %s’s chapter 4 in Driver stories")%who
		"black21":
			var ch=int(id.trim_prefix("bp"))
			return t("取得：黑峰密令第 %d 章集滿 10 件零件組裝","How to get: Collect 10 parts in Black Apex chapter %d")%ch
	return t("取得：","How to get: ")+l(g.ORIGIN.get(c.source,["特殊活動","Special event"]))

func set_sort(mode:int):
	sort_mode=clampi(mode,0,SORTS.size()-1)
	g.drive_config.set_value("garage","sort",sort_mode)
	if !g.replaying:g.drive_config.save(g.DRIVE_PREFS)

func sort_label(mode:int=sort_mode)->String:
	var row=SORTS[clampi(mode,0,SORTS.size()-1)]
	return row[1] if !g.lang else row[2]

func filter_label(flt:int)->String:
	var row=FILTERS[clampi(flt,0,FILTERS.size()-1)]
	return row[1] if !g.lang else row[2]

func query(flt:int)->Array:
	build_ranks()
	var owned_idx={}
	var cars_owned=g.p.get("cars",[])
	for i in cars_owned.size():owned_idx[cars_owned[i]]=i
	var out=[]
	for id in g.C.cars:
		var c=g.C.cars[id]
		var has=owned_idx.has(id)
		match flt:
			1:if !has:continue
			2:if has:continue
			3:if int(c.tier)!=4:continue
			4:if int(c.tier)!=3:continue
			5:if int(c.tier)!=2:continue
			6:if int(c.tier)!=1:continue
			7:if int(c.tier)!=0:continue
			8:if c.source!="legend":continue
		out.append(id)
	out.sort_custom(func(a,b):
		var ca=g.C.cars[a];var cb=g.C.cars[b]
		var pia=effective_pi(a);var pib=effective_pi(b)
		var sa=effective_stats(a);var sb=effective_stats(b)
		match sort_mode:
			0:
				if pia!=pib:return pia>pib
				if int(ca.tier)!=int(cb.tier):return int(ca.tier)>int(cb.tier)
			1:
				if int(ca.tier)!=int(cb.tier):return int(ca.tier)>int(cb.tier)
				if pia!=pib:return pia>pib
			2:
				if float(sa[0])!=float(sb[0]):return float(sa[0])>float(sb[0])
				if pia!=pib:return pia>pib
			3:
				if float(sa[1])!=float(sb[1]):return float(sa[1])>float(sb[1])
				if pia!=pib:return pia>pib
			4:
				if float(sa[2])!=float(sb[2]):return float(sa[2])>float(sb[2])
				if pia!=pib:return pia>pib
			5:
				if float(sa[4])!=float(sb[4]):return float(sa[4])>float(sb[4])
				if pia!=pib:return pia>pib
			6:
				var ia=int(owned_idx.get(a,-1));var ib=int(owned_idx.get(b,-1))
				if ia!=ib:return ia>ib
				if pia!=pib:return pia>pib
		return str(a)<str(b))
	return out

func stat_note(id:String)->String:
	var st=effective_stats(id)
	match sort_mode:
		2:return t("極速 %.0f","Speed %.0f")%float(st[0])
		3:return t("加速 %.0f","Power %.0f")%float(st[1])
		4:return t("操控 %.0f","Handling %.0f")%float(st[2])
		5:return t("甩尾 %.0f","Drift %.0f")%float(st[4])
	return ""

# 車圖分批載入：先用快取，沒快取的排隊每格載入幾張，捲動 95 台車也不卡。
func clear_queue():
	thumb_queue.clear()

func queue_thumb(rect:TextureRect,id:String):
	if thumb_cache.has(id):
		rect.texture=thumb_cache[id]
		return
	var path="res://art/cars/%s.jpg"%id
	if !ResourceLoader.exists(path):return
	thumb_queue.append([rect,id,path])
	if !thumb_pending.has(path):
		if ResourceLoader.load_threaded_request(path)==OK:
			thumb_pending[path]=true

func step_thumbs():
	if thumb_queue.is_empty():return
	var loaded_now=0
	var keep=[]
	for item in thumb_queue:
		var rect=item[0];var id:String=item[1];var path:String=item[2]
		if !is_instance_valid(rect)||rect.is_queued_for_deletion():continue
		if thumb_cache.has(id):
			rect.texture=thumb_cache[id];continue
		if loaded_now<6:
			var status=ResourceLoader.load_threaded_get_status(path) if thumb_pending.has(path) else ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
			if status==ResourceLoader.THREAD_LOAD_LOADED:
				var tex=ResourceLoader.load_threaded_get(path)
				thumb_pending.erase(path)
				if tex:
					thumb_cache[id]=tex
					rect.texture=tex
					loaded_now+=1
					continue
			elif status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				keep.append(item)
				continue
			else:
				thumb_pending.erase(path)
				var tex=load(path)
				if tex:
					thumb_cache[id]=tex
					rect.texture=tex
					loaded_now+=1
					continue
		keep.append(item)
	thumb_queue=keep

# 建立右側的車卡清單面板（車庫與圖鑑共用同一套）。
# state = {"filter":int, "drawer":""|"sort"|"filter", "selected":String, "scroll":int}
func build_panel(rect:Rect2,state:Dictionary,on_select:Callable,on_refresh:Callable):
	clear_queue()
	var box=k.panel(rect,8,k.DEEP,Color("677c9845"),8)
	var bar=k.line(box,8)
	var sort_on=state.drawer=="sort"
	var flt_on=state.drawer=="filter"
	var sort_short=sort_label(sort_mode)
	var flt_short=filter_label(int(state.filter))
	k.key(bar,t("排序：","Sort: ")+sort_short,func():
		state.drawer="" if sort_on else "sort"
		on_refresh.call(),"on" if sort_on else "plain",13,48)
	k.key(bar,t("篩選：","Filter: ")+flt_short,func():
		state.drawer="" if flt_on else "filter"
		on_refresh.call(),"on" if flt_on else "plain",13,48)
	if sort_on:
		var sv=k.scroll(box,8)
		k.say(sv,t("選擇排序方式（會自動記住）","Sort cars (saved automatically)"),13,k.HINT)
		var grid=k.grid(sv,2,8)
		for i in SORTS.size():
			var row=SORTS[i]
			k.key(grid,row[1] if !g.lang else row[2],func():
				set_sort(i)
				state.drawer=""
				state.scroll=0
				on_refresh.call(),"on" if i==sort_mode else "plain",14,48)
		return null
	if flt_on:
		var sv=k.scroll(box,8)
		k.say(sv,t("選擇篩選條件","Filter cars"),13,k.HINT)
		var grid=k.grid(sv,2,8)
		for i in FILTERS.size():
			var row=FILTERS[i]
			k.key(grid,row[1] if !g.lang else row[2],func():
				state.filter=i
				state.drawer=""
				state.scroll=0
				var next_ids=query(i)
				if !next_ids.is_empty()&&!next_ids.has(str(state.selected)):
					state.selected=next_ids[0]
				on_refresh.call(),"on" if i==int(state.filter) else "plain",14,48)
		return null
	var ids=query(int(state.filter))
	var sc_vbox=k.scroll(box,8)
	var sc:ScrollContainer=sc_vbox.get_parent()
	if ids.is_empty():
		k.say(sc_vbox,t("這個篩選裡還沒有符合的車。","No cars match this filter yet."),15,k.HINT)
		return sc
	var active_id=str(g.p.get("car",""))
	var owned_set={}
	for cid in g.p.get("cars",[]):owned_set[cid]=true
	for id in ids:
		var car=g.C.cars[id]
		var has=owned_set.has(id)
		var driving=id==active_id
		var focused=id==str(state.selected)
		var tier=int(car.tier)
		var pi=effective_pi(id)
		var b=Button.new()
		k.dress(b,"on" if focused else "plain",14)
		b.custom_minimum_size=Vector2(k.HIT,68)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var card_id=id
		k.wire(b,func():
			state.scroll=sc.scroll_vertical
			on_select.call(card_id))
		sc_vbox.add_child(b)
		var m=MarginContainer.new()
		m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		m.add_theme_constant_override("margin_left",8);m.add_theme_constant_override("margin_right",8)
		m.add_theme_constant_override("margin_top",6);m.add_theme_constant_override("margin_bottom",6)
		m.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.add_child(m)
		var h=HBoxContainer.new()
		h.add_theme_constant_override("separation",8)
		h.mouse_filter=Control.MOUSE_FILTER_IGNORE
		m.add_child(h)
		# 車身 3D 縮圖框
		var frame_box=PanelContainer.new()
		var fskin=g.style(Color("0b1220"),k.LIME if driving else (g.RANKS[tier] if has else Color("33445c")))
		fskin.set_corner_radius_all(6);fskin.set_border_width_all(2 if driving else 1)
		fskin.content_margin_left=1;fskin.content_margin_right=1;fskin.content_margin_top=1;fskin.content_margin_bottom=1
		frame_box.add_theme_stylebox_override("panel",fskin)
		frame_box.custom_minimum_size=Vector2(78,42)
		frame_box.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		frame_box.mouse_filter=Control.MOUSE_FILTER_IGNORE
		h.add_child(frame_box)
		var pic=TextureRect.new()
		pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pic.custom_minimum_size=Vector2(74,38)
		pic.mouse_filter=Control.MOUSE_FILTER_IGNORE
		if !has:pic.modulate=Color(.62,.68,.78,.85)
		frame_box.add_child(pic)
		queue_thumb(pic,id)
		# 右側文字
		var col=VBoxContainer.new()
		col.alignment=BoxContainer.ALIGNMENT_CENTER
		col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation",2)
		col.mouse_filter=Control.MOUSE_FILTER_IGNORE
		h.add_child(col)
		var top_line=HBoxContainer.new()
		top_line.add_theme_constant_override("separation",6)
		top_line.mouse_filter=Control.MOUSE_FILTER_IGNORE
		col.add_child(top_line)
		var title_lbl=k.say(top_line,g.namecar(id),14,k.WHITE if has else Color("a8b6cc"))
		var status_str=t("駕駛中","Active") if driving else (t("已有","Owned") if has else t("未取得","Locked"))
		var status_col=k.LIME if driving else (k.AQUA if has else k.HINT)
		k.tag(top_line,status_str,12,status_col,2)
		var sub=g.grade(tier)+"  "+g.rating(pi)+"  "+rank_text(id)
		if driving&&g.ctx.has("setup"):
			var bd=g.ctx.setup.get("breakdown",{})
			var sp=int(bd.get("stylePi",0))+int(g.ctx.setup.get("delta",0))
			if sp>0:sub+="  +%d"%sp
		var extra=stat_note(id)
		if extra!="":sub+="  "+extra
		k.say(col,sub,12,g.RANKS[tier] if has else k.HINT)
		b.set_meta("say",g.namecar(id)+" "+status_str+" "+sub)
		var grow=func():
			if is_instance_valid(b)&&is_instance_valid(m):b.custom_minimum_size.y=maxf(68.,m.get_combined_minimum_size().y)
		m.minimum_size_changed.connect(grow)
		grow.call_deferred()
	# 還原剛剛捲動的位置
	var saved_y=int(state.get("scroll",0))
	if saved_y>0:
		var restore=func():
			if is_instance_valid(sc):sc.scroll_vertical=saved_y
		restore.call_deferred()
	sc.get_v_scroll_bar().value_changed.connect(func(v):state.scroll=int(v))
	return sc
