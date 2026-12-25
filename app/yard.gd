# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
# 車庫、改裝、塗裝、外觀和收藏（抽卡、看廣告領券）。
var g
var k
var car_index=0
var roster_state={"filter":0,"drawer":"","selected":"","scroll":0}
var filter_ready=false
var last_car_index=-1
var slot=0
var part_index=0
var lock=-1
var editing={}
var pool=0
var target=0
var owned_before=[]
var kit_car=""
var kit_values=[]
var kit_angle=-.76
var film_id=0
var kit_tab=0
func init(game):
	g=game;k=g.kit
	return self
func t(zh,en):return g.tr2(zh,en)
func l(v):return g.l(v)

# ---- 車庫 ----
func garage():
	car_index=maxi(0,g.p.cars.find(g.p.car))
	last_car_index=car_index
	roster_state.selected=str(g.p.car)
	roster_state.drawer=""
	if !filter_ready:
		roster_state.filter=1 if g.p.cars.size()>1 else 0
		filter_ready=true
	car_page()
func car_page():
	g.clear("garage")
	var p=g.p
	if car_index!=last_car_index&&car_index>=0&&car_index<p.cars.size():
		roster_state.selected=str(p.cars[car_index])
		last_car_index=car_index
	var id=str(roster_state.selected)
	if id.is_empty()||!g.C.cars.has(id):
		id=str(p.car)
		roster_state.selected=id
	var car=g.C.cars[id]
	var owned=p.cars.has(id)
	var mine=id==p.car
	if owned:
		car_index=p.cars.find(id)
		last_car_index=car_index
	g.world.garage(car,g.active_paint(id) if owned else {},true,g.saved_kit(id) if owned else g.factory_kit(id),g.saved_film(id) if owned else 0)
	g.shade(Color("0a0e1800"),Color("090e1bd0"))
	k.frame(t("車庫   已有 %d / %d 台","Garage   %d / %d owned")%[p.cars.size(),g.C.cars.size()],null,2)
	var right_w=clampf(k.body.size.x*.49,256.,440.)
	if k.body.size.x-right_w-k.GAP<268.:right_w=k.body.size.x-268.-k.GAP
	var r=Rect2(k.body.end.x-right_w,k.body.position.y,right_w,k.body.size.y)
	var free=k.rest(r)
	k.aim(free,.31)
	# 左上方車名、等級、性能與同級排行
	var head_box=k.column(Rect2(free.position.x,free.position.y,free.size.x,96.),2)
	var name_lbl=k.say(head_box,g.namecar(id),18,k.WHITE)
	var pi_now=g.roster.effective_pi(id)
	var info_lbl=k.say(head_box,g.grade(car.tier)+"  "+g.rating(pi_now)+"  "+g.roster.rank_text(id),13,k.LIME)
	var stats=g.roster.effective_stats(id)
	var sub_lbl=k.say(head_box,t("極速 %.0f  加速 %.0f  操控 %.0f  甩尾 %.0f","Speed %.0f  Power %.0f  Handling %.0f  Drift %.0f")%[float(stats[0]),float(stats[1]),float(stats[2]),float(stats[4])] if owned else g.roster.obtain_text(id),12,k.HINT if owned else k.GOLD)
	for word in [name_lbl,info_lbl,sub_lbl]:
		word.add_theme_color_override("font_outline_color",Color("050a16d8"))
		word.add_theme_constant_override("outline_size",4)
	# 左下方操作鍵
	var act_row=k.line(k.column(Rect2(free.position.x,free.end.y-50.,free.size.x,50.),0),8)
	var btn_sz=13 if free.size.x<310. else 14
	if mine:
		k.key(act_row,t("改裝","Tune"),tuning,"main",btn_sz,48)
		k.key(act_row,t("外觀","Looks"),begin_kit.bind(id),"plain",btn_sz,48)
		k.key(act_row,t("貼紙","Decals"),paint_editor,"plain",btn_sz,48)
		k.key(act_row,t("圖鑑","Index"),func():g.atlas.open(g,id),"plain",btn_sz,48)
	elif owned:
		k.key(act_row,t("開這台","Drive"),func():
			g.sound.play("car_door")
			g.act({"op":"drive","id":id},car_page),"main",btn_sz,48)
		k.key(act_row,t("外觀","Looks"),begin_kit.bind(id),"plain",btn_sz,48)
		k.key(act_row,t("圖鑑","Index"),func():g.atlas.open(g,id),"plain",btn_sz,48)
	else:
		k.key(act_row,t("在圖鑑細看","View in index"),func():g.atlas.open(g,id),"gold",14,48)
	# 右側可滑車卡清單（點一下 owned 立即換車並在大畫面顯示）
	g.roster.build_panel(r,roster_state,func(card_id):
		roster_state.selected=card_id
		if g.p.cars.has(card_id):
			car_index=g.p.cars.find(card_id)
			last_car_index=car_index
			if card_id!=g.p.car:
				g.sound.play("car_door")
				g.act({"op":"drive","id":card_id},car_page)
				return
		car_page()
	,car_page)
func part_label(z):
	if z.src=="black21":return t("SS 級 ","Class SS ")+l(g.C.black21.parts[int(str(z.model).trim_prefix("relic"))].name)
	return t("%s 級%s","Class %s %s")%["SS+" if z.t==5 else g.C.tiers[z.t],l(g.C.slots[z.slot])]
func tuning():
	g.clear("tuning")
	var p=g.p
	k.frame(t("改裝   ","Tuning   ")+g.rating(g.ctx.setup.pi),garage)
	var w=clampf(k.body.size.x*.19,104.,150.)
	var slots=k.scroll(null,k.GAP,Rect2(k.body.position,Vector2(w,k.body.size.y)))
	for i in 9:k.key(slots,l(g.C.slots[i]),func():slot=i;part_index=0;lock=-1;tuning(),"on" if slot==i else "plain",15)
	var arr=p.parts.filter(func(x):return int(x.slot)==slot)
	var area=Rect2(k.body.position.x+w+k.GAP,k.body.position.y,k.body.size.x-w-k.GAP,k.body.size.y)
	if arr.is_empty():
		var empty=k.column(area,12)
		k.say(empty,t("還沒有這個部位的配件。跑生涯、過許岑的工單都會拿到，抽一般配件也有。","No parts for this slot yet. Career races and Cen’s jobs give parts, and so do part draws."),16)
		k.key(empty,t("去許岑的工單","Cen’s jobs"),g.menu.listing.bind("tech"),"main",17,54)
		k.key(empty,t("去收藏","Go to draws"),collection)
		return
	part_index=clampi(part_index,0,arr.size()-1)
	var half=area.size.x*.42
	var list=k.scroll(null,k.GAP,Rect2(area.position,Vector2(half,area.size.y)))
	for i in arr.size():
		var v=arr[i]
		var on=int(p.equip.get(str(slot),-1))==int(v.id)
		k.card(list,part_label(v),t("等級 %d","Level %d")%int(v.level),func():part_index=i;lock=-1;tuning(),g.RANKS[v.t],t("裝著","On") if on else "","on" if i==part_index else "plain",15,54)
	var z=arr[part_index]
	var box=k.panel(Rect2(area.position.x+half+k.GAP,area.position.y,area.size.x-half-k.GAP,area.size.y),8)
	var power=([8,7,8,7,8,7,7,6,8][slot]-[6,5,4,2,0,0][z.t])*(.5+z.level*.05)
	var top=k.scroll(box,8)
	k.say(top,part_label(z)+"   +%.1f"%power,16,g.RANKS[z.t])
	k.say(top,t("黑峰限定，屬性固定","Black Apex. Fixed bonuses") if z.src=="black21" else t("點一條屬性鎖住，重洗時不會變","Tap a bonus to keep it when you reroll"),13,k.HINT)
	var names=t("起步|出彎|濕地|轉向|制動|氮氣|甩尾","Launch|Exit|Rain|Steering|Braking|Nitro|Drift").split("|")
	for i in z.mods.size():
		k.key(top,names[z.mods[i][0]]+"   +%.1f"%(minf(z.mods[i][1],9.)/10.)+("   "+t("鎖住","locked") if lock==i else ""),func():lock=-1 if lock==i else i;tuning(),"on" if lock==i else "plain",15)
	var use=func(action):
		g.sound.play("wrench")
		g.act({"op":"tune","id":z.id,"mode":action,"lock":lock},tuning)
	var on_car=int(p.equip.get(str(slot),-1))==int(z.id)
	var cost=int(z.level*250)
	var can=int(z.level)<10&&p.gold>=cost&&p.metal>=2
	if on_car:k.card(box,t("升到等級 %d","Upgrade to level %d")%(int(z.level)+1) if int(z.level)<10 else t("已經滿級","Max level"),t("%s 金幣和 2 份材料","%s credits and 2 materials")%g.comma(cost) if int(z.level)<10 else "",use.bind("upgrade") if can else null,null,"","main",16,56)
	else:k.key(box,t("裝上去","Fit this part"),use.bind("equip"),"main",17,54)
	if z.src!="black21":
		var low=k.line(box)
		k.key(low,t("重洗 8 材料","Reroll 8 mat."),use.bind("roll") if p.metal>=8&&z.mods.size() else null,"plain",14)
		k.key(low,t("拆解","Scrap"),(func():g.confirm(t("拆掉這個配件，換 %d 份材料。拆了就拿不回來。","Scrap this part for %d materials. You can’t get it back.")%(2+int(z.t)),use.bind("scrap"),tuning,"",t("留著","Keep"),{"hold":1.,"says":[t("按住拆解","Hold to scrap"),t("正在拆解…","Scrapping…")]})) if !on_car else null,"danger",14)

# ---- 貼紙 ----
func paint_editor():
	if g.p.decals.is_empty():g.toast(t("還沒有貼紙。到收藏的痛車貼紙抽一張就能用。","No decals yet. Draw one from Decals first."));return
	editing={"op":"paint","position":0,"slot":0,"x":0.0,"angle":0,"decal":g.p.decals[0],"alpha":1.0,"scale":1.0,"mirror":false}
	paint_page()
func edit(field,d):
	match field:
		"decal":editing.decal=g.p.decals[posmod(g.p.decals.find(editing.decal)+d,g.p.decals.size())]
		"position":editing.position=posmod(editing.position+d,4)
		"slot":
			editing.slot=posmod(int(editing.slot)+d,5)
			var preset=g.p.paint.get(g.p.car,{}).get("sets",{}).get(str(editing.slot),{})
			if preset:editing.merge(preset,true)
		"scale":editing.scale=clampf(editing.scale+.25*d,.5,2.)
		"x":editing.x=clampf(editing.x+.25*d,-1.,1.)
		"angle":editing.angle=wrapi(int(editing.angle)+15*d,-180,181)
		"alpha":editing.alpha=clampf(editing.alpha+.25*d,.25,1.)
		"mirror":editing.mirror=!editing.mirror
	paint_page()
func paint_page():
	g.clear("paint")
	var p=g.p
	g.world.garage(g.C.cars[p.car],editing,true,g.saved_kit(p.car),g.saved_film(p.car))
	g.world.garage_angle=[3.65,-.82,3.15,0.0][editing.position]
	g.world.camera.position=Vector3(5.8,6.4 if editing.position!=1 else 2.3,5.9)
	g.world.camera.look_at(Vector3(1.6,.02,-1.63))
	k.frame(t("痛車貼紙","Decals"),garage)
	var r=k.side(.46)
	k.aim(k.rest(r),.31)
	var box=k.panel(r,8)
	var v=k.scroll(box,8)
	var names=t("貼紙|部位|存在第幾組|大小|左右位置|旋轉|透明度|鏡像","Decal|Area|Saved set|Size|Position|Angle|Opacity|Mirror").split("|")
	var fields=["decal","position","slot","scale","x","angle","alpha","mirror"]
	for i in 8:
		var x=editing[fields[i]]
		match i:
			0:x=l(g.C.decals[x].name)
			1:x=t("引擎蓋|車門|車頂|後蓋","Hood|Doors|Roof|Deck").split("|")[x]
			2:x="%d / 5"%(int(x)+1)
			3:x="%d%%"%roundi(x*100)
			4:x="%+d%%"%roundi(x*100)
			5:x="%d°"%int(x)
			6:x="%d%%"%roundi(x*100)
			7:x=t("開","On") if x else t("關","Off")
		k.picker(v,names[i],str(x),func(d):edit(fields[i],d))
	k.key(box,t("儲存","Save"),func():g.act(editing,garage),"main",18,52)

# ---- 外觀改裝：只換樣子，不影響性能 ----
func begin_kit(id):
	if !g.p.cars.has(id):return
	kit_car=id
	kit_values=g.saved_kit(id)
	film_id=g.saved_film(id)
	kit_angle=-.73
	kit_page()
func edit_slot(i,d):
	kit_angle=g.world.garage_angle
	if i==5:
		film_id=posmod(film_id+d,6);kit_angle=-.71
		kit_page();return
	if i==2:kit_angle=-.33
	elif i==1||i==3:kit_angle=-.99
	elif i==4:kit_angle=2.64
	kit_values[i]=posmod(int(kit_values[i])+d,int(g.C.league.slots[i]))
	kit_page()
func exit_kit():
	car_index=maxi(0,g.p.cars.find(kit_car))
	car_page()
func save_kit():
	if g.busy:return
	g.act({"op":"bodykit","id":kit_car,"kit":kit_values.duplicate(),"film":film_id},func():
		exit_kit()
		g.toast(t("這台車的外觀存好了。","Build saved to this car.")))
func kit_page():
	g.clear("bodykit")
	g.world.garage(g.C.cars[kit_car].duplicate(),g.active_paint(kit_car),true,kit_values,film_id)
	g.world.garage_angle=kit_angle
	k.frame(t("外觀   ","Looks   ")+g.namecar(kit_car),exit_kit)
	var r=k.side(.46)
	var free=k.rest(r)
	k.aim(free,.31)
	k.say(k.column(Rect2(free.position.x,free.end.y-48,free.size.x,46)),t("拖著車身就能轉。只換樣子，不影響性能。","Drag to turn the car. Looks only, no effect on rating."),13,k.HINT)
	var box=k.panel(r,8)
	var v=k.scroll(box,8)
	var names=t("車漆|輪圈|尾翼|下空力套件|賽車拉線|車身彩繪","Paint|Wheels|Wing|Aero|Stripes|Wrap").split("|")
	var choices=["|".join(g.paint_names()),t("原廠|鍛造五爪|白金雙肋|燻黑渦扇","Factory|Bronze 5|Twin 8|Turbofan"),t("原廠|低尾鴨翼|單層競技翼|雙層高尾翼","Factory|Ducktail|Club wing|Double GT"),t("原廠|側裙與前鏟|尾擴散器與風刀","Factory|Street lip|Diffuser kit"),t("原廠|單線|雙線|側肩拉線","Factory|Single|Twin|Shoulders"),l(g.C.cars[kit_car].livery.name)+t("|墨潮|閃電|花枝|銀鱗|純色","|Breaker|Voltage|Plum bloom|Silver scale|Solid")]
	for i in 6:
		var n=int(kit_values[i]) if i<5 else film_id
		k.picker(v,names[i]+"   %d / %d"%[n+1,int(g.C.league.slots[i]) if i<5 else 6],choices[i].split("|")[n],func(d):edit_slot(i,d))
	var low=k.line(box)
	k.key(low,t("還原原廠","Factory"),func():kit_values=g.factory_kit(kit_car);film_id=0;kit_page())
	k.key(low,t("儲存","Save"),save_kit,"main",18)

# ---- 收藏 ----
func collection():
	if g.p.wallet[0]<=0&&pool==0:pool=1
	target=0
	g.send({"op":"profile"},show_pool)
const POOLS=[["新手百抽","Rookie"],["一般車輛","Cars"],["一般配件","Parts"],["限定車種","Special cars"],["特殊改裝","Special parts"],["痛車貼紙","Decals"]]
func show_pool():
	g.clear("pool")
	var p=g.p
	var week=g.ctx.week
	var ids=[[],[],[],week.fleet,week.parts.map(func(v):return v.id),week.stickers][pool]
	target=target if target<ids.size() else 0
	var id=ids[target] if ids else ""
	k.frame(t("收藏","Draws"),null,3)
	var w=clampf(k.body.size.x*.23,108.,170.)
	var side=k.scroll(null,k.GAP,Rect2(k.body.position,Vector2(w,k.body.size.y)))
	for i in 6:
		if i==0&&p.wallet[0]<=0:continue
		k.key(side,l(POOLS[i]),func():pool=i;target=0;show_pool(),"on" if i==pool else "plain",15)
	k.key(side,t("補齊新手車","Rookie trials"),rookie,"plain",14)
	var box=k.panel(Rect2(k.body.position.x+w+k.GAP,k.body.position.y,k.body.size.x-w-k.GAP,k.body.size.y),8)
	var v=k.scroll(box,8)
	var tickets=int(p.wallet[mini(pool,3)])
	if pool<3:
		k.say(v,[t("新手專屬 SS 車","Rookie SS cars"),t("一般車輛","Everyday cars"),t("一般配件","Everyday parts")][pool],19)
		k.say(v,g.namecar("n1")+"   "+g.namecar("n2")+"   "+g.namecar("n3") if !pool else t("從 C 級到 SS 級都有","Everything from Class C to SS"),14,k.HINT)
	else:
		var name=g.namecar(id) if pool==3 else (week.parts[target].name+"  "+l(g.C.slots[week.parts[target].slot]) if pool==4 else l(g.C.decals[id].name))
		var has=p.cars.has(id)||p.decals.has(id)||p.parts.any(func(z):return z.model==id)
		var row=k.line(v)
		if pool==5:
			var img=AtlasTexture.new()
			img.atlas=load("res://art/livery.png")
			var n=int(g.C.decals[id].theme)
			img.region=Rect2(n%4*362,n/4*362,362,362)
			k.picture(row,img,60).modulate=k.WHITE.lerp(Color(g.C.decals[id].color),.05*g.C.decals[id].shape)
		var words=k.stack(row,2)
		k.say(words,name+("   "+t("已經有了","owned") if has else ""),18)
		k.say(words,(t("本週絕版   ","Final release   ") if pool==3&&g.C.cars[id].retired else "")+g.menu.week_end()+t("換新",""),13,k.GOLD)
		var swap=k.key(row,t("換目標\n%d / %d","Next\n%d / %d")%[target+1,ids.size()],func():target=(target+1)%ids.size();show_pool(),"plain",13)
		swap.size_flags_horizontal=Control.SIZE_FILL;swap.custom_minimum_size.x=84
	var odds=[t("SS 車 2%、S 5%、A 10%、B 13%\n配件 SS 5%、S 15%、A 25%、B 25%","SS car 2%, S 5%, A 10%, B 13%\nParts SS 5%, S 15%, A 25%, B 25%"),t("SS 1.5%、S 6.5%、A 22%、B 40%、C 30%\n抽到重複的車換 12 份材料","SS 1.5%, S 6.5%, A 22%, B 40%, C 30%\nDuplicate cars give 12 materials"),"SS 3%、S 12%、A 30%、B 35%、C 20%",t("指定車 12%，3 份材料 88%\n已經有這台車時，抽中換成 12 份材料","Car 12%, 3 materials 88%\nIf you own the car, a win gives 12 materials"),t("指定配件 25%，5 份材料 75%\n性能上限和 SS 級配件一樣","Part 25%, 5 materials 75%\nSame top rating as Class SS parts"),t("指定貼紙 50%，3 份材料 50%\n已經有這張貼紙時，抽中換成 5 份材料","Decal 50%, 3 materials 50%\nIf you own the decal, a win gives 5 materials")][pool]
	k.say(v,odds,14,k.HINT)
	var left=[30,60,30,8,4,2][pool]-int(p.pity[pool])
	k.say(v,(t("再抽 %d 次一定中","Guaranteed within %d draws")%left if pool else t("前 30 抽一定有一台 SS 車","An SS car within the first 30"))+"     "+t("你有 %d 張券","You have %d tickets")%tickets,15,k.LIME)
	var row2=k.line(box)
	var first=true
	for i in (3 if !pool else (2 if pool<3 else 1)):
		var n=[1,10,tickets][i]
		if n<=0||n>tickets||(i==2&&n<=10):continue
		k.key(row2,t("抽 %d 次","Draw %d")%n,func():owned_before=p.cars.duplicate();g.act({"op":"draw","pool":pool,"count":n,"target":id,"week":g.ctx.clock.cycle},drawn),"main" if first else "plain",17,52)
		first=false
	if tickets<=0:k.say(row2,t("沒有券了。跑生涯和做任務都會拿到車輛券和配件券。","No tickets. Career races and tasks give car and part tickets.") if pool<3 else t("限定券用完了。","No special tickets left."),14,k.HINT)
	if pool>=3&&g.device_ads:
		var used=int(p.ads.n)
		k.card(box,t("看廣告領 1 張券","Watch ad for 1 ticket"),t("廣告還在準備，最多等一分鐘","Ad still loading, up to a minute") if g.ad_loading else t("今天看了 %d / 5 支","%d of 5 today")%used,ad_dialog if used<5&&!g.ad_loading else null,k.GOLD,"","plain" if tickets>0 else "gold",16,52)
func ad_dialog():
	var wait=mini(120,120-int((Time.get_unix_time_from_system()*1000.-g.p.ads.last)/1000.))
	if wait>0:g.toast(t("再等 %d 秒就能看下一支廣告。","Next ad in %d seconds.")%wait);return
	g.prior_tickets=g.p.wallet[3]
	g.confirm(t("看完一支廣告，領 1 張限定券，要不要抽由你決定。沒抽中會給材料：限定車種和痛車貼紙 3 份，特殊改裝 5 份。限定車和 SS+ 配件的性能上限，跟不看廣告就拿得到的一樣。每天最多 5 張，每次間隔 120 秒。","Watch one ad to the end for 1 special ticket. Drawing is up to you. A miss gives materials: 3 for special cars and decals, 5 for special parts. Special cars and SS+ parts reach the same top rating as ones you get without ads. Up to 5 tickets a day, 120 seconds apart."),func():
		if g.ad_loading:show_pool();return
		g.ad_loading=true
		g.loading(t("正在準備廣告…","Getting the ad ready…"));g.current="ad_loading"
		k.place(t("不看了","Never mind"),show_pool,Rect2(k.size.x*.5-100,k.size.y*.5+50,200,52),"plain",17)
		g.native({"op":"prepareAd","career":true})
		ad_watch()
	,show_pool,t("看廣告","Watch ad"),t("不用","No thanks"))
# 廣告端一直沒回應時把按鈕還給玩家。
func ad_watch():
	g.ad_attempt+=1
	var attempt=g.ad_attempt
	await g.get_tree().create_timer(60.).timeout
	if !g.ad_loading||attempt!=g.ad_attempt:return
	g.ad_loading=false
	if g.current in ["ad_loading","pool"]:
		show_pool()
		g.toast(t("這次沒有廣告，次數沒有扣。晚點再試。","No ad this time. It didn’t use up a turn. Try again later."))
func present_reward():
	if g.current!="ad_loading":return
	show_pool()
	g.native({"op":"ad","intent":"device"})
func refresh_ad():
	if g.current!="pool":return
	if g.p.wallet[3]>g.prior_tickets:
		show_pool()
		g.toast(t("限定券入帳了。","Ticket received."))
		return
	if g.ad_poll>=5:return
	g.ad_poll+=1
	await g.get_tree().create_timer(.4*g.ad_poll).timeout
	if g.current=="pool"&&!g.busy:g.send({"op":"profile"},refresh_ad)
func rookie():
	g.clear("rookie")
	k.frame(t("補齊新手車","Rookie trials"),show_pool)
	var box=k.scroll(null,k.GAP,k.body)
	k.say(box,t("百抽抽完後，過 3 個不同的工單可以再選一台，過 6 個可以選第三台。","After all 100 rookie draws, clear 3 different jobs to choose a second car and 6 for the third."),16)
	for i in 3:
		var id="n%d"%(i+1)
		var has=g.p.cars.has(id)
		k.card(box,g.namecar(id),g.rating(g.C.cars[id].pi),(func():g.act({"op":"rookie","id":id},rookie)) if !has else null,k.GOLD,t("有了","Owned") if has else "")
	k.key(box,t("去許岑的工單","Cen’s jobs"),g.menu.listing.bind("tech"),"main",17,54)
func drawn():
	g.clear("drawn")
	k.frame(t("抽到 %d 樣","You drew %d")%g.ctx.out.size(),show_pool)
	var results=[]
	var seen=owned_before.duplicate()
	for z in g.ctx.out:
		var title=""
		var sub=""
		var tier=1
		if z is Dictionary:title=part_label(z);tier=int(z.t)
		elif g.C.cars.has(z):
			title=g.namecar(z);tier=int(g.C.cars[z].tier);sub=g.grade(tier)
			if seen.has(z):sub=t("已經有了，換成 12 份材料","Already owned. 12 materials instead")
			else:seen.append(z)
		elif g.C.decals.has(z):title=l(g.C.decals[z].name);tier=4
		else:
			title=t("%s 份材料","%s materials")%str(z).trim_prefix("metal")
			if pool==5&&z=="metal5":sub=t("已經有這張貼紙，換成材料","You own this decal, so it became materials")
		results.append([tier,title,sub])
	results.sort_custom(func(x,y):return x[0]>y[0])
	var foot=k.body.end.y-56
	var list=k.grid(k.scroll(null,k.GAP,Rect2(k.body.position,Vector2(k.body.size.x,foot-k.body.position.y-8))),3 if k.body.size.x>560 else 2)
	for r in results:
		var v=k.panel(list,1,k.PANEL,g.RANKS[r[0]])
		k.say(v,r[1],15,g.RANKS[r[0]])
		if r[2]:k.say(v,r[2],13,k.HINT)
	var half=(k.body.size.x-8)*.5
	k.place(t("再抽","Draw again"),show_pool,Rect2(k.body.position.x,foot,half,54),"main",18)
	k.place(t("去車庫","Garage"),garage,Rect2(k.body.position.x+half+8,foot,half,54),"plain",17)
