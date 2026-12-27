# SPDX-License-Identifier: AGPL-3.0-only
extends RefCounted
# 車庫、改裝（含一鍵拆解與上鎖）、外觀造型加成、痛貼抽卡／任務圖鑑／碎片商店與 SS 級自選券。
var g
var k
var car_index=0
var roster_state={"filter":0,"drawer":"","selected":"","scroll":0}
var filter_ready=false
var last_car_index=-1
var presented_car=""
var slot=0
var part_index=0
var lock=-1
var scrap_tier=0
var scrap_busy=false
var editing={}
var pool=0
var target=0
var decal_ticket_slot=2
var owned_before=[]
var kit_car=""
var kit_values=[]
var kit_angle=-.76
var film_id=0
var kit_tab=0
var ad_return_cb:Callable
var ss_pick=""
var ss_scroll=0
var codex_tab=0
var print_driver=0
var print_cell=5
const Prints=preload("res://paddock.gd")

func init(game):
	g=game;k=g.kit
	return self
func t(zh,en):return g.tr2(zh,en)
func l(v):return g.l(v)
func stat_name(idx):
	return t("極速|加速|操控|抓地|甩尾|氮氣","Speed|Power|Handling|Grip|Drift|Nitro").split("|")[clampi(int(idx),0,5)]
func bonus_text(entry):
	if !(entry is Dictionary)||int(entry.get("stat",-1))<0:return t("無加成","No bonus")
	var parts=["%s +%.1f%%"%[stat_name(entry.stat),float(entry.pct)*100.]]
	if int(entry.get("stat2",-1))>=0&&float(entry.get("pct2",0.))>0.:
		parts.append("%s +%.1f%%"%[stat_name(entry.stat2),float(entry.pct2)*100.])
	return "  ".join(parts)
func part_score(item):
	var base=([8,7,8,7,8,7,7,6,8][int(item.slot)]-[6,5,4,2,0,0][int(item.t)])*(.5+int(item.level)*.05)
	var mods=0.
	for m in item.get("mods",[]):mods+=minf(float(m[1]),9.)*.1
	var ad_extra=base*float(g.C.bonuses.adPartExtraPct)*8. if int(item.t)==5 else 0.
	return base+mods+ad_extra
func is_part_protected(item):
	if item.src=="intro31"&&int(g.p.get("intro31",4))==3:return true
	if bool(item.get("locked",false)):return true
	var src=str(item.get("src",""))
	if src in ["black21","weekly"]||int(item.t)>=5:return true
	for eq_id in g.p.get("equip",{}).values():
		if int(eq_id)==int(item.id):return true
	return false
func decal_tex(id):
	var d=g.C.decals[id]
	if d.has("sheet"):return Prints.tile(int(d.sheet),int(d.tile))
	var img=AtlasTexture.new()
	img.atlas=load("res://art/livery.png")
	var n=int(d.theme)
	img.region=Rect2(n%4*362,int(n/4)*362,362,362)
	return img
func common_by_id(id):
	for item in g.C.gachaDecal.common:
		if str(item.id)==str(id):return item
	return {}
func has_wrap(w):
	var wraps=g.p.get("wraps",[])
	if wraps.has(w)||wraps.has(float(w)):return true
	if bool(g.p.get("gm",false)):return true
	for v in g.p.get("films",{}).values():
		if int(v)==int(w):return true
	return false

# 即時預覽改裝／造型套用後的性能與六項能力（和 server/domain.mjs 同一套公式）。
func preview_setup(car_id,kit_arr,wrap_idx):
	var car=g.C.cars[car_id]
	var B=g.C.bonuses
	var free_stats=[]
	for v in car.stats:free_stats.append(float(v))
	var free_power=0.
	var src_counts={}
	var ad_part_pct=0.
	var ad_stat_pct=[0.,0.,0.,0.,0.,0.]
	var p=g.p
	var slot_bonus=[8,7,8,7,8,7,7,6,8]
	var slot_stat=[0,1,1,3,3,2,0,4,5]
	var mod_stat=[1,1,3,2,3,5,4]
	for item in p.parts:
		var s=int(item.slot)
		if int(p.equip.get(str(s),-1))!=int(item.id):continue
		var tt=int(item.t)
		var base=(slot_bonus[s]-[6,5,4,2,0,0][tt])*(.5+int(item.level)*.05)
		free_stats[slot_stat[s]]+=base;free_power+=base
		var src=str(item.src)
		src_counts[src]=int(src_counts.get(src,0))+1
		for m in item.mods:
			var q=minf(float(m[1]),9.)*.1
			free_stats[mod_stat[int(m[0])]]+=q;free_power+=q
		if tt==5:
			ad_part_pct+=float(B.adPartExtraPct)
			ad_stat_pct[slot_stat[s]]+=float(B.adPartExtraPct)
	var max_src=0
	for c in src_counts.values():max_src=maxi(max_src,int(c))
	var part_set_pct=float(B.partSet6Pct) if max_src>=6 else (float(B.partSet4Pct) if max_src>=4 else 0.)
	var kit_stat=[0.,0.,0.,0.,0.,0.]
	var kit_pct=0.
	for pair in [[B.wheel,int(kit_arr[1])],[B.wing,int(kit_arr[2])],[B.aero,int(kit_arr[3])],
			[B.exhaust,int(kit_arr[5]) if kit_arr.size()>5 else 0],[B.hood,int(kit_arr[6]) if kit_arr.size()>6 else 0]]:
		var e=pair[0][pair[1]]
		if int(e.get("stat",-1))>=0:
			kit_stat[int(e.stat)]+=float(e.pct);kit_pct+=float(e.pct)
			if int(e.get("stat2",-1))>=0:kit_stat[int(e.stat2)]+=float(e.pct2);kit_pct+=float(e.pct2)
	var kit_set_pct=0.
	if int(kit_arr[1])>0&&int(kit_arr[2])>0&&int(kit_arr[3])>0:
		var matched=(int(kit_arr[1])==int(kit_arr[2])&&(int(kit_arr[3])==int(kit_arr[1])||(int(kit_arr[1])==3&&int(kit_arr[3])==2)))
		kit_set_pct=float(B.kitSetMatchedPct) if matched else float(B.kitSetMixedPct)
	var cos_stat=[0.,0.,0.,0.,0.,0.]
	var cos_tot=0.
	for e in [B.paint[int(kit_arr[0])],B.stripe[int(kit_arr[4])],B.film[clampi(int(wrap_idx),0,5)]]:
		if int(e.get("stat",-1))>=0:
			cos_stat[int(e.stat)]+=float(e.pct);cos_tot+=float(e.pct)
			if int(e.get("stat2",-1))>=0:cos_stat[int(e.stat2)]+=float(e.pct2);cos_tot+=float(e.pct2)
	var ap=g.active_paint(car_id)
	var ad_cos_pct=0.
	if !ap.is_empty()&&g.C.decals.has(str(ap.decal)):
		var d=g.C.decals[str(ap.decal)]
		if bool(d.get("adTier",false)):
			ad_cos_pct+=float(B.adDecalPct)
			ad_stat_pct[int(d.stat)]+=float(B.adDecalPct)
		else:
			cos_stat[int(d.stat)]+=float(d.pct);cos_tot+=float(d.pct)
	var c27=p.get("cosmetics27",{})
	var own27=c27.get("owned",[])
	for ck in ["mini","plate","horn","nitroColor"]:
		var cid=str(c27.get(ck,""))
		if cid!=""&&own27.has(cid):
			var ce=common_by_id(cid)
			if int(ce.get("stat",-1))>=0:cos_stat[int(ce.stat)]+=float(ce.pct);cos_tot+=float(ce.pct)
	if bool(p.get("founderLook",false))&&bool(c27.get("founder",false)):
		var fe=B.founder
		cos_stat[int(fe.stat)]+=float(fe.pct);cos_tot+=float(fe.pct)
		cos_stat[int(fe.stat2)]+=float(fe.pct2);cos_tot+=float(fe.pct2)
	var cos_cap=float(B.freeCosmeticCap)
	var cos_scale=cos_cap/cos_tot if cos_tot>cos_cap else 1.
	var capped_cos=minf(cos_tot,cos_cap)
	for i in 6:
		free_stats[i]=free_stats[i]*(1.+part_set_pct+kit_stat[i]+kit_set_pct+cos_stat[i]*cos_scale)
	var max_pis=[350,480,650,820,1000]
	var cap=float(max_pis[int(car.tier)])
	var base_pi=roundf(float(car.pi)+(cap-float(car.pi))*free_power/60.)
	var style_pct=part_set_pct+kit_pct+kit_set_pct+capped_cos
	var style_pi=roundf(float(car.pi)*style_pct*.55)
	var free_pi=int(floorf(minf(cap,base_pi+style_pi)))
	var ad_cap=float(B.adPowerCap)
	var raw_ad=ad_part_pct+ad_cos_pct
	var ad_pct=minf(ad_cap,raw_ad)
	var ad_scale=ad_cap/raw_ad if raw_ad>ad_cap&&raw_ad>0. else 1.
	var final_stats=[]
	for i in 6:
		var extra=minf(ad_cap,ad_stat_pct[i]*ad_scale)
		final_stats.append(minf(free_stats[i]*(1.+ad_cap),free_stats[i]*(1.+extra)))
	var final_pi=mini(int(floorf(free_pi*(1.+ad_cap))),mini(int(floorf(cap*(1.+ad_cap))),int(floorf(free_pi*(1.+ad_pct)))))
	return {"pi":final_pi,"base":free_pi,"delta":maxi(0,final_pi-free_pi),"stats":final_stats,"kit_pct":kit_pct*100.,"kit_set_pct":kit_set_pct*100.,"cos_pct":capped_cos*100.,"ad_pct":ad_pct*100.}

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
	var entering=g.current!="garage"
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
	var changed=entering||id!=presented_car
	presented_car=id
	var pi_now=g.roster.effective_pi(id)
	var bd=g.ctx.setup.get("breakdown",{}) if mine&&g.ctx.has("setup") else {}
	var bonus_tag=""
	if mine&&!bd.is_empty():
		var pct_tot=float(bd.get("kitPct",0.))+float(bd.get("kitSetPct",0.))+float(bd.get("cosPct",0.))
		var ad_pct=float(bd.get("adPct",0.))
		if pct_tot>0.05:bonus_tag+="  "+t("造型改裝 +%.1f%%","Style +%.1f%%")%pct_tot
		if ad_pct>0.05:bonus_tag+="  "+t("限定 +%.1f%%","Special +%.1f%%")%ad_pct
	var ss_cnt=int(p.get("ssTickets",0))
	var boost=int(p.get("nextBoost",0))>0&&mine
	var score=g.grade(car.tier)+"  "+g.rating(pi_now)+"  "+g.roster.rank_text(id)+bonus_tag
	var stats=g.roster.effective_stats(id)
	var note=t("極速 %.0f  加速 %.0f  操控 %.0f  抓地 %.0f  甩尾 %.0f","Speed %.0f  Power %.0f  Handling %.0f  Grip %.0f  Drift %.0f")%[float(stats[0]),float(stats[1]),float(stats[2]),float(stats[3]),float(stats[4])] if owned else g.roster.obtain_text(id)
	# 上排放車名與性能，下排放燈條與數值，完整車身另留淨空。
	var bar=Rect2(k.body.position,Vector2(k.body.size.x,56. if !boost else 78.))
	k.glass(bar)
	var row=Rect2(bar.position.x+12.,bar.position.y+3.,bar.size.x-24.,25.)
	var info_lbl=k.spec_row(row,g.namecar(id),score,18,14,k.WHITE,k.LIME)[1]
	var beat=info_lbl.create_tween().set_parallel() if changed else null
	var room=row.size.x-g.UI.get_string_size(g.latin(note),0,-1,13).x-12.
	var power=clampf(float(pi_now)/1080.,0.,1.)
	var meter=k.progress(k.column(Rect2(row.position.x,row.end.y+8.,minf(158.,room),8.),0),0. if changed else power,k.LIME if mine else k.AQUA) if room>=40. else null
	var sub_lbl=g.txt(row.position.x,row.end.y,row.size.x,22.,note,13,k.HINT if owned else k.GOLD,false,2)
	sub_lbl.set_meta("spec",true)
	if boost:
		g.txt(row.position.x,row.end.y+22.,row.size.x,22.,t("下一場加強就緒：開局滿氮氣＋金幣兩倍（剩 %d 次）","Next-race boost ready: full nitro + 2x credits (%d left)")%int(p.nextBoost),13,k.GOLD,false,2)
	k.body.position.y+=bar.size.y+k.GAP
	k.body.size.y-=bar.size.y+k.GAP
	var right_w=clampf(k.body.size.x*.49,256.,440.)
	if k.body.size.x-right_w-k.GAP<268.:right_w=k.body.size.x-268.-k.GAP
	var r=Rect2(k.body.end.x-right_w,k.body.position.y,right_w,k.body.size.y)
	var free=k.rest(r)
	var act_y=free.end.y-(106. if ss_cnt>0 else 50.)
	k.park(Rect2(free.position,Vector2(free.size.x,act_y-free.position.y-4.)),car.shell)
	if changed:
		# 傳說車的入場與一般選車分開，避免兩段鏡頭與燈光互搶。
		if !g.roster.arrive(id):
			var eye=g.world.camera
			beat.tween_property(eye,"fov",eye.fov,.5).from(eye.fov+5.).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			for coat in g.world.hero.get_meta("coats",[]):
				var light=coat.get_shader_parameter("lamp")
				if light==null||light<=0.:continue
				beat.tween_property(coat,"shader_parameter/lamp",light*1.8,.16).from(light*.32)
				beat.tween_property(coat,"shader_parameter/lamp",light,.32).from(light*1.8).set_delay(.16)
		k.illuminate(beat,info_lbl,.045)
		k.illuminate(beat,sub_lbl,.105)
		if meter:beat.tween_method(func(amount):
			meter.fill=amount
			meter.queue_redraw()
		,0.,power,.42).set_delay(.045).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if mine&&!entering:g.sound.play("car_door")
		else:g.sound.play("near_miss",-13.)
		if mine:beat.tween_callback(g.sound.play.bind("ui_confirm",-8.)).set_delay(.28)
	if ss_cnt>0:
		k.place(t("使用 SS 級自選券（%d 張）","Use SS car voucher (%d)")%ss_cnt,ss_selector,Rect2(free.position.x,act_y,free.size.x,48.),"gold",14)
	var act_row=k.line(k.column(Rect2(free.position.x,free.end.y-50.,free.size.x,50.),0),8)
	var btn_sz=13 if free.size.x<310. else 14
	if mine:
		k.key(act_row,t("改裝","Tune"),tuning,"main",btn_sz,48)
		k.key(act_row,t("外觀","Looks"),begin_kit.bind(id),"plain",btn_sz,48)
		k.key(act_row,t("貼紙","Decals"),paint_editor,"plain",btn_sz,48)
		k.key(act_row,t("圖鑑","Index"),func():g.atlas.open(g,id),"plain",btn_sz,48)
	elif owned:
		k.key(act_row,t("開這台","Drive"),func():
			g.act({"op":"drive","id":id},car_page),"main",btn_sz,48)
		k.key(act_row,t("外觀","Looks"),begin_kit.bind(id),"plain",btn_sz,48)
		k.key(act_row,t("圖鑑","Index"),func():g.atlas.open(g,id),"plain",btn_sz,48)
	else:
		k.key(act_row,t("在圖鑑細看","View in index"),func():g.atlas.open(g,id),"gold",14,48)
	g.roster.build_panel(r,roster_state,func(card_id):
		roster_state.selected=card_id
		if g.p.cars.has(card_id):
			car_index=g.p.cars.find(card_id)
			last_car_index=car_index
			if card_id!=g.p.car:
				g.act({"op":"drive","id":card_id},car_page)
				return
		car_page()
	,car_page)

# ---- 改裝、上鎖與一鍵拆解 ----
func part_label(z):
	if z.src=="black21":return t("SS 級 ","Class SS ")+l(g.C.black21.parts[int(str(z.model).trim_prefix("relic"))].name)
	return t("%s 級%s","Class %s %s")%["SS+" if int(z.t)==5 else g.C.tiers[int(z.t)],l(g.C.slots[int(z.slot)])]
func scrap_candidates(max_tier:int)->Array:
	var p=g.p
	var eq_score={}
	for s in 9:
		var eq_id=int(p.equip.get(str(s),-1))
		if eq_id<0:continue
		for x in p.parts:
			if int(x.id)==eq_id:eq_score[s]=part_score(x);break
	var out=[]
	for x in p.parts:
		var s=int(x.slot)
		if !eq_score.has(s):continue
		if int(x.t)>max_tier:continue
		if is_part_protected(x):continue
		if part_score(x)<float(eq_score[s]):out.append(x)
	return out
func tuning():
	g.clear("tuning")
	var p=g.p
	var bd=g.ctx.setup.get("breakdown",{})
	var title=t("改裝   ","Tuning   ")+g.rating(g.ctx.setup.pi)
	if float(bd.get("partSetPct",0.))>0.05:title+="  "+t("套裝 +%.1f%%","Set +%.1f%%")%float(bd.partSetPct)
	k.frame(title,garage)
	var w=clampf(k.body.size.x*.21,116.,162.)
	var left_col=k.column(Rect2(k.body.position,Vector2(w,k.body.size.y)),8)
	var slots_box=k.scroll(left_col,8)
	for i in 9:
		var s_stat=stat_name(g.C.bonuses.partSlotStat[i])
		k.key(slots_box,l(g.C.slots[i])+" · "+s_stat,func():slot=i;part_index=0;lock=-1;tuning(),"on" if slot==i else "plain",13,48)
	var bulk_n=scrap_candidates(scrap_tier).size()
	k.key(left_col,t("一鍵拆解","Bulk scrap")+(" (%d)"%bulk_n if bulk_n>0 else ""),bulk_scrap_page,"gold" if bulk_n>0 else "plain",14,48)
	if g.device_ads&&int(p.ads.n)<5:
		k.key(left_col,t("看廣告加強","Ad boost"),func():ad_dialog(tuning),"plain",13,48)
	var arr=p.parts.filter(func(x):return int(x.slot)==slot)
	var area=Rect2(k.body.position.x+w+k.GAP,k.body.position.y,k.body.size.x-w-k.GAP,k.body.size.y)
	if arr.is_empty():
		var empty=k.column(area,12)
		k.say(empty,t("還沒有這個部位的配件。跑生涯、過許岑的工單都會拿到，抽一般配件也有。","No parts for this slot yet. Career races and Cen’s jobs give parts, and so do part draws."),16)
		k.key(empty,t("去許岑的工單","Cen’s jobs"),g.menu.listing.bind("tech"),"main",17,54)
		k.key(empty,t("去收藏","Go to draws"),collection)
		return
	part_index=clampi(part_index,0,arr.size()-1)
	var half=area.size.x*.44
	var list=k.scroll(null,k.GAP,Rect2(area.position,Vector2(half,area.size.y)))
	var pstat=stat_name(g.C.bonuses.partSlotStat[slot])
	for i in arr.size():
		var v=arr[i]
		var on=int(p.equip.get(str(slot),-1))==int(v.id)
		var lk=bool(v.get("locked",false))
		var lim=str(v.src) in ["black21","weekly"]||int(v.t)>=5
		var tag_str=t("裝著","On") if on else (t("已鎖","Locked") if lk else (t("限定","Special") if lim else ""))
		var pwr=([8,7,8,7,8,7,7,6,8][slot]-[6,5,4,2,0,0][int(v.t)])*(.5+int(v.level)*.05)
		k.card(list,part_label(v),t("等級 %d · %s +%.1f","Lv.%d · %s +%.1f")%[int(v.level),pstat,pwr],func():part_index=i;lock=-1;tuning(),g.RANKS[int(v.t)],tag_str,"on" if i==part_index else "plain",14,56)
	var z=arr[part_index]
	var box=k.panel(Rect2(area.position.x+half+k.GAP,area.position.y,area.size.x-half-k.GAP,area.size.y),8)
	var power=([8,7,8,7,8,7,7,6,8][slot]-[6,5,4,2,0,0][int(z.t)])*(.5+int(z.level)*.05)
	var top=k.scroll(box,8)
	k.say(top,part_label(z)+"   "+pstat+" +%.1f"%power,16,g.RANKS[int(z.t)])
	if int(z.t)==5:
		k.say(top,t("限定改裝額外 +2.5%（廣告總加成上限 8%）","Special part extra +2.5% (8% max ad bonus cap)"),13,k.GOLD)
	k.say(top,t("同系列裝備滿 4 件全能力 +1.0%，滿 6 件 +1.5%","4 same-series parts: +1.0% all stats; 6 parts: +1.5%"),12,k.AQUA)
	k.say(top,t("黑峰限定，屬性固定","Black Apex. Fixed bonuses") if z.src=="black21" else t("點一條屬性鎖住，重洗時不會變","Tap a bonus to keep it when you reroll"),13,k.HINT)
	var names=t("起步|出彎|濕地|轉向|制動|氮氣|甩尾","Launch|Exit|Rain|Steering|Braking|Nitro|Drift").split("|")
	for i in z.mods.size():
		k.key(top,names[int(z.mods[i][0])]+"   +%.1f"%(minf(float(z.mods[i][1]),9.)/10.)+("   "+t("鎖住","locked") if lock==i else ""),func():lock=-1 if lock==i else i;tuning(),"on" if lock==i else "plain",14,48)
	var use=func(action):
		g.sound.play("wrench")
		g.act({"op":"tune","id":z.id,"mode":action,"lock":lock},tuning)
	k.key(box,t("試裝跑 10 秒","Test for 10 s"),start_trial.bind({"id":p.car,"part":int(z.id)}),"on",15,48)
	var on_car=int(p.equip.get(str(slot),-1))==int(z.id)
	var locked_part=bool(z.get("locked",false))
	var prot=is_part_protected(z)
	var cost=int(z.level*250)
	var can=int(z.level)<10&&p.gold>=cost&&p.metal>=2
	if on_car:k.card(box,t("升到等級 %d","Upgrade to level %d")%(int(z.level)+1) if int(z.level)<10 else t("已經滿級","Max level"),t("%s 金幣和 2 份材料","%s credits and 2 materials")%g.comma(cost) if int(z.level)<10 else "",use.bind("upgrade") if can else null,null,"","main",15,54)
	else:k.key(box,t("裝上去","Fit this part"),use.bind("equip"),"main",16,52)
	var low=k.line(box)
	k.key(low,t("解除上鎖","Unlock") if locked_part else t("上鎖保護","Lock"),func():
		g.sound.play("ui_tap",-4.)
		g.act({"op":"tune","id":z.id,"mode":"lock","locked":!locked_part},tuning),"on" if locked_part else "plain",13,48)
	if z.src!="black21":
		k.key(low,t("重洗 8 材料","Reroll 8 mat."),use.bind("roll") if p.metal>=8&&z.mods.size() else null,"plain",13,48)
		k.key(low,t("拆解","Scrap"),(func():g.confirm(t("拆掉這個配件，換 %d 份材料。拆了就拿不回來。","Scrap this part for %d materials. You can’t get it back.")%(2+int(z.t)),use.bind("scrap"),tuning,"",t("留著","Keep"),{"hold":1.,"says":[t("按住拆解","Hold to scrap"),t("正在拆解…","Scrapping…")]})) if !prot else null,"danger",13,48)

func set_scrap_tier(tier_idx):
	scrap_tier=clampi(tier_idx,0,2)
	g.drive_config.set_value("garage","scrap_tier",scrap_tier)
	if !g.replaying:g.drive_config.save(g.DRIVE_PREFS)
	bulk_scrap_page()
func bulk_scrap_page():
	scrap_busy=false
	g.clear("bulk_scrap")
	k.frame(t("一鍵拆解","Bulk scrap"),tuning)
	var box=k.column(k.body,8)
	k.say(box,t("自動挑出比目前裝備弱、沒上鎖、沒裝著、非限定的配件。正在用的、上鎖的、限定的絕不會拆。","Auto-picks unequipped, unlocked, non-limited parts weaker than what you have fitted. Equipped, locked, and special parts are never scrapped."),14,k.HINT)
	k.tabs(box,[t("C 級以下","Class C"),t("B 級以下","Class B & below"),t("A 級以下","Class A & below")],scrap_tier,set_scrap_tier,15)
	var victims=scrap_candidates(scrap_tier)
	var total_metal=0
	var ids=[]
	for z in victims:
		total_metal+=2+int(z.t)
		ids.append(int(z.id))
	var summary=t("將拆解 %d 件配件，獲得 %d 份材料","Will scrap %d parts for %d materials")%[victims.size(),total_metal] if victims.size()>0 else t("這個範圍內沒有比身上差的可拆解配件。","No weaker parts available to scrap in this range.")
	k.say(box,summary,16,k.GOLD if victims.size()>0 else k.HINT)
	var sc=k.scroll(box,k.GAP)
	var rows=k.grid(sc,2 if k.body.size.x>600 else 1)
	for z in victims:
		var pstat=stat_name(g.C.bonuses.partSlotStat[int(z.slot)])
		var v=k.panel(rows,2,k.PANEL,g.RANKS[int(z.t)],10)
		k.say(v,part_label(z)+"   "+t("等級 %d","Lv.%d")%int(z.level),14,g.RANKS[int(z.t)])
		k.say(v,t("%s · 拆得 %d 材料","%s · +%d mat.")%[pstat,2+int(z.t)],12,k.HINT)
	var foot=k.line(box)
	k.key(foot,t("取消","Cancel"),tuning,"plain",16,52)
	k.key(foot,t("確認拆解 %d 件（+%d 材料）","Confirm scrap %d (+%d mat.)")%[victims.size(),total_metal] if victims.size()>0 else t("沒有可拆解配件","Nothing to scrap"),(func():
		if g.busy||scrap_busy:return
		scrap_busy=true
		g.sound.play("wrench")
		g.act({"op":"tune","mode":"scrap_bulk","ids":ids,"maxTier":scrap_tier},func():
			scrap_busy=false
			var got=g.ctx.get("out",{})
			var n=int(got.get("scrapped",victims.size())) if got is Dictionary else victims.size()
			var m=int(got.get("metal",total_metal)) if got is Dictionary else total_metal
			tuning()
			g.toast(t("拆解完成：共 %d 件，獲得 %d 份材料。","Scrapped %d parts for %d materials.")%[n,m]))) if victims.size()>0 else null,"danger" if victims.size()>0 else "plain",16,52)

# ---- 貼紙 ----
func paint_editor(wanted=""):
	if g.p.decals.is_empty():g.toast(t("還沒有痛貼。到收藏抽卡或完成任務解鎖就能用。","No decals yet. Earn them from tasks or Decal draws."));return
	var cur=g.active_paint(g.p.car)
	editing={"op":"paint","position":int(cur.get("position",0)),"slot":int(g.p.paint.get(g.p.car,{}).get("active",0)),"x":float(cur.get("x",0.)),"angle":int(cur.get("angle",0)),"decal":str(cur.get("decal",g.p.decals[0])),"alpha":float(cur.get("alpha",1.)),"scale":float(cur.get("scale",1.)),"mirror":bool(cur.get("mirror",false))}
	if !g.p.decals.has(editing.decal):editing.decal=g.p.decals[0]
	if wanted!=""&&g.p.decals.has(wanted):
		editing.decal=wanted
		editing.position=1
		editing.scale=1.25;editing.alpha=1.;editing.x=0.;editing.angle=0;editing.mirror=false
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
	var wrap=g.C.decals[editing.decal].get("fullWrap",false)
	if wrap:
		g.world.showpiece(g.C.cars[p.car],editing,g.saved_kit(p.car),g.saved_film(p.car),k.size.x/k.size.y,.27,.72,.46)
		g.world.garage_angle=-.47
	else:
		g.world.garage(g.C.cars[p.car],editing,true,g.saved_kit(p.car),g.saved_film(p.car))
		g.world.garage_angle=[3.65,-.82,3.15,0.0][editing.position]
		g.world.camera.position=Vector3(5.8,6.4 if editing.position!=1 else 2.3,5.9)
		g.world.camera.look_at(Vector3(1.6,.02,-1.63))
	k.frame(t("痛車貼紙","Decals"),garage)
	var r=k.side(.46)
	if !wrap:k.aim(k.rest(r),.31)
	var box=k.panel(r,8)
	var d_info=g.C.decals[editing.decal]
	k.say(box,l(d_info.name)+"   "+bonus_text(d_info)+("  "+t("限定痛貼","Special") if bool(d_info.get("adTier",false)) else ""),14,k.LIME)
	var v=k.scroll(box,8)
	var names=t("貼紙|部位|存在第幾組|大小|左右位置|旋轉|透明度|鏡像","Decal|Area|Saved set|Size|Position|Angle|Opacity|Mirror").split("|")
	var fields=["decal","position","slot","scale","x","angle","alpha","mirror"]
	for i in 8:
		if wrap&&i not in [0,2,6]:continue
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

# ---- 外觀與改裝造型（每件寫清楚加成＋即時能力條對照）----
func begin_kit(id):
	if !g.p.cars.has(id):return
	kit_car=id
	kit_values=g.saved_kit(id)
	film_id=g.saved_film(id)
	kit_tab=3
	kit_angle=-.89
	kit_page()

var previous_track=0
func start_trial(draft):
	if g.busy:return
	previous_track=g.track
	g.m=g.missions.play0.duplicate(true)
	g.m.trial35=draft.duplicate(true)
	g.m.title=["改裝試跑　10 秒","10 s test run"]
	g.mode="open"
	g.training=0;g.coach=-1
	g.track=1
	g.start_race(false)

func return_trial():
	var parts=g.m.trial35.has("part")
	g.track=previous_track
	g.m={}
	if parts:tuning()
	else:kit_page()

func inspect_slot(i):
	kit_tab=i
	# 鏡頭從車尾開始，換零件時直接對準安裝位置。拖曳仍可自由轉車。
	kit_angle=[-.93,-1.42,-.56,-.89,-2.48,-.39,-2.62,-1.18][i]
	kit_page()

func edit_slot(i,d):
	kit_angle=g.world.garage_angle
	if i==7:
		var unlocked_wraps=[]
		for wi in 6:
			if has_wrap(wi):unlocked_wraps.append(wi)
		if unlocked_wraps.is_empty():unlocked_wraps=[5]
		var idx=unlocked_wraps.find(film_id)
		if idx<0:idx=0
		film_id=unlocked_wraps[posmod(idx+d,unlocked_wraps.size())]
		kit_page()
		g.atlas.fit_preview(g.world,i)
		return
	kit_values[i]=posmod(int(kit_values[i])+d,int(g.C.league.slots[i]))
	kit_page()
	g.atlas.fit_preview(g.world,i)
	g.sound.play("wrench",-5.)
func exit_kit():
	car_index=maxi(0,g.p.cars.find(kit_car))
	car_page()
func save_kit():
	if g.busy:return
	g.act({"op":"bodykit","id":kit_car,"kit":kit_values.duplicate(),"film":film_id},func():
		exit_kit()
		g.toast(t("這台車的造型與改裝加成存好了。","Looks and stat bonuses saved to this car.")))
func kit_page():
	g.clear("bodykit")
	g.world.garage(g.C.cars[kit_car].duplicate(),g.active_paint(kit_car),true,kit_values,film_id)
	g.world.garage_angle=kit_angle
	g.world.hero.rotation.y=kit_angle
	k.frame(t("外觀與改裝   ","Looks & Aero   ")+g.namecar(kit_car),exit_kit)
	var r=k.side(.47,286.)
	var free=k.rest(r)
	k.aim(free,.5)
	var stats_height=104. if free.size.x>=342. else 118.
	var eye=g.world.camera
	var plan=g.C.cars[kit_car].shell
	var frame_width=sqrt(pow(plan.length*.01,2)+pow(plan.width*.01,2))+.72
	var wide=minf(k.size.x,k.size.y*16./9.)
	var height=wide*9./16.
	var span=maxf(frame_width*height/free.size.x,2.65*height/maxf(120.,free.size.y-stats_height))
	if kit_tab==6:span*=1.18
	var y_target=(.54 if kit_tab==6 else .70)+(free.get_center().y-stats_height*.5-k.size.y*.5)*span/height
	eye.fov=28.
	eye.position=Vector3(0.,y_target,0.)+Vector3(0.,.37 if kit_tab==6 else (.13 if kit_tab==5 else .21),1.).normalized()*span/(2.*tan(deg_to_rad(14.)))
	eye.look_at(Vector3(0.,y_target,0.))
	var before=preview_setup(kit_car,g.saved_kit(kit_car),g.saved_film(kit_car))
	var after=preview_setup(kit_car,kit_values,film_id)
	var pi_diff=int(after.pi)-int(before.pi)
	# 六條能力分成兩欄，保留側裙與排氣管的視野。
	var stat_panel=k.panel(Rect2(free.position.x,free.end.y-stats_height,free.size.x,stats_height),2,k.DEEP,k.LIME if pi_diff>0 else Color("677c9850"),8)
	var pi_line=g.rating(after.pi)
	if pi_diff!=0:pi_line+="  (%+d)"%pi_diff
	pi_line+="  "+t("改裝 +%.1f%% · 造型 +%.1f%%/5%%","Kit +%.1f%% · Style +%.1f%%/5%%")%[after.kit_pct+after.kit_set_pct,after.cos_pct]
	k.say(stat_panel,pi_line,13,k.LIME if pi_diff>=0 else k.CORAL)
	var s_names=t("極速|加速|操控|抓地|甩尾|氮氣","SPD|ACC|HDL|GRIP|DRIFT|N2O").split("|")
	var meters=k.grid(stat_panel,2,3)
	var change=stat_panel.create_tween().set_parallel()
	change.tween_property(eye,"fov",28.,.26).from(29.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for i in 6:
		var d=float(after.stats[i])-float(before.stats[i])
		var shown="%.0f"%float(after.stats[i])+((" %+.1f"%d) if absf(d)>=0.05 else "")
		var row=k.line(meters,3)
		var shade=k.LIME if d>=.05 else (k.CORAL if d<=-.05 else k.AQUA)
		k.tag(row,s_names[i],12,k.HINT)
		var bar=k.progress(row,float(before.stats[i])/125.,shade)
		bar.custom_minimum_size.x=22.
		k.tag(row,shown,12,shade,2)
		change.tween_method(func(amount):
			bar.fill=amount
			bar.queue_redraw()
		,float(before.stats[i])/125.,float(after.stats[i])/125.,.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var box=k.panel(r,8,k.DEEP,k.AQUA.darkened(.68),8)
	var v=k.scroll(box,8)
	var B=g.C.bonuses
	var names=t("車漆|輪框|尾翼|大包圍|拉線|排氣|引擎蓋|塗裝","Paint|Rims|Wing|Aero|Stripes|Tips|Hood|Wrap").split("|")
	var choices=["|".join(g.paint_names()),
		t("原廠|鍛造五爪|白金雙肋|燻黑渦扇|古銅雙五輻|鈦藍九輻|雪銀雙七輻","Factory|Bronze five|Platinum Y8|Smoke fan|Copper Y5|Blue nine|Ice Y7"),
		t("原廠|低尾鴨翼|單層競技翼|雙層高尾翼|後掠刀鋒|海鷗曲翼|長橋雙翼","Factory|Ducktail|Club wing|Double GT|Swept blade|Gull wing|Twin bridge"),
		t("原廠|側裙與前鏟|尾擴散器與風刀|寬體拱眉|低趴長唇|鯊鰓側裙|耐久賽寬體","Factory|Street lip|Diffuser fins|Wide arches|Long splitter|Gill skirts|Endurance"),
		t("原廠|單線|雙線|側肩拉線","Factory|Single|Twin|Shoulders"),
		t("原廠|鈦合金圓管|扁橢圓尾嘴|六角切面|斜切梯形|雙邊四出|雙邊六出","Factory|Titanium|Oval|Hex tips|Trapezoid|Quad tips|Six tips"),
		t("原廠|中央進氣口|雙側散熱鰭|雙孔低風阻|橫向百葉|三孔直吸|雙層導流罩","Factory|Ram scoop|Twin vents|Twin ducts|Louvres|Triple intake|Split cowl"),
		l(g.C.cars[kit_car].livery.name)+t("|墨潮基本|閃電基本|花枝彩繪|銀鱗彩繪|輕量純色","|Breaker|Voltage|Plum bloom|Silver scale|Solid")]
	var tables=[B.paint,B.wheel,B.wing,B.aero,B.stripe,B.exhaust,B.hood,B.film]
	for group in [[3,2,1,5],[6,0,4,7]]:
		var tabs=k.line(v,8)
		for i in group:k.key(tabs,names[i],inspect_slot.bind(i),"on" if kit_tab==i else "plain",14)
	var n=int(kit_values[kit_tab]) if kit_tab<7 else film_id
	var label=choices[kit_tab].split("|")[n]
	if kit_tab==1&&n>0&&g.world.hero.get_meta("wheel_style")==7:
		label=[t("古銅十二輻","Copper twelve"),t("鈦藍十二輻","Blue twelve"),t("雪銀十二輻","Ice twelve")][n-4]
	var btxt=bonus_text(tables[kit_tab][n])
	k.picker(v,btxt,label,func(d):edit_slot(kit_tab,d),15)
	var tip=t("輪框、尾翼、大包圍湊齊就有套裝加成","Fit rims, wing and aero for a set bonus")
	if after.kit_set_pct>0.05:tip=t("套裝加成　全能力 +%.1f%%","Set bonus   All stats +%.1f%%")%after.kit_set_pct
	k.say(v,tip,13,k.GOLD,1)
	var more=k.line(v)
	k.key(more,t("飾品與喇叭","Trims & Horn"),cosmetics_page,"plain",13,48)
	k.key(more,t("還原原廠","Factory"),func():kit_values=g.factory_kit(kit_car);film_id=5 if !has_wrap(0) else 0;kit_page(),"plain",14,48)
	var low=k.line(box,8)
	k.key(low,t("試跑 10 秒","Test 10 s"),func():
		kit_angle=g.world.garage_angle
		start_trial({"id":kit_car,"kit":kit_values.duplicate(),"film":film_id}),"on",14,48)
	k.key(low,t("拍照","Photo"),g.photos.studio,"plain",14,48)
	k.key(low,t("儲存","Save"),save_kit,"main",16,48)

func cosmetics_page():
	g.clear("cosmetics")
	k.frame(t("飾品、喇叭與限定造型","Trims, Horns & Special Looks"),kit_page if kit_car!="" else garage)
	var p=g.p
	var c27=p.get("cosmetics27",{})
	var owned=c27.get("owned",[])
	var box=k.scroll(null,8,k.body)
	var bd=g.ctx.setup.get("breakdown",{})
	k.say(box,t("免費造型總加成：+%.1f%%（上限 5.0%%） · 目前性能 %d","Free style bonus: +%.1f%% (5.0%% cap) · Current rating %d")%[float(bd.get("cosPct",0.)),int(g.ctx.setup.pi)],15,k.LIME)
	if bool(p.get("founderLook",false)):
		var on_f=bool(c27.get("founder",false))
		k.card(box,t("限定造型：初代車手塗裝套組","Special Look: Founder Edition"),bonus_text(g.C.bonuses.founder)+t("（與免費造型同級）"," (same tier as free looks)"),func():
			g.sound.play("ui_tap",-4.)
			g.act({"op":"cosmetic27","kind":"founder","on":!on_f},cosmetics_page),k.GOLD,t("使用中","Equipped") if on_f else t("啟用","Equip"),"on" if on_f else "plain",15,58)
	var cats=[["mini",t("單色小貼紙","Mini Stickers")],["plate",t("車牌框","Plate Frames")],["horn",t("喇叭聲","Horns")],["nitroColor",t("氮氣顏色","Nitro Flame")]]
	for cat in cats:
		var ck=cat[0]
		k.say(box,cat[1],16,k.AQUA)
		var items=g.C.gachaDecal.common.filter(func(x):return str(x.kind)==ck)
		var grid=k.grid(box,2)
		for it in items:
			var has=owned.has(it.id)
			var active=str(c27.get(ck,""))==str(it.id)
			var b=k.card(grid,l(it.name),bonus_text(it)+(t(" · 抽卡普通獎獲得"," · From Decal draw") if !has else ""),(func():
				if ck=="horn":g.sound.play("ui_tap",0.)
				g.act({"op":"cosmetic27","kind":ck,"id":"" if active else it.id},cosmetics_page)) if has else null,Color(it.tint),t("使用中","On") if active else (t("已擁有","Owned") if has else t("未取得","Locked")),"on" if active else "plain",14,56)
			if has&&ck=="horn":b.set_meta("horn",it.id)

# ---- 收藏（抽卡、四級痛貼獎池、機率表、碎片商店、痛貼任務圖鑑）----
func collection():
	if g.p.wallet[0]<=0&&pool==0:pool=1
	target=0
	g.send({"op":"profile"},show_pool)
const POOLS=[["新手百抽","Rookie"],["一般車輛","Cars"],["一般配件","Parts"],["限定車種","Special cars"],["特殊改裝","Special parts"],["痛貼抽卡","Decal draws"]]
func show_pool():
	g.clear("pool")
	var p=g.p
	var week=g.ctx.week
	var ids=[[],[],[],week.fleet,week.parts.map(func(v):return v.id),[]][pool]
	target=target if target<ids.size() else 0
	var id=ids[target] if ids else ""
	k.frame(t("收藏","Draws"),null,3)
	var w=clampf(k.body.size.x*.23,108.,172.)
	var side=k.scroll(null,k.GAP,Rect2(k.body.position,Vector2(w,k.body.size.y)))
	if int(p.get("ssTickets",0))>0:
		k.key(side,t("SS 自選券 (%d)","SS Voucher (%d)")%int(p.ssTickets),ss_selector,"gold",13,48)
	for i in 6:
		if i==0&&p.wallet[0]<=0:continue
		k.key(side,l(POOLS[i]),func():pool=i;target=0;show_pool(),"on" if i==pool else "plain",14,48)
	k.key(side,t("痛貼圖鑑與任務","Decal Tasks"),decal_codex,"plain",13,48)
	k.key(side,t("補齊新手車","Rookie trials"),rookie,"plain",13,48)
	var box=k.panel(Rect2(k.body.position.x+w+k.GAP,k.body.position.y,k.body.size.x-w-k.GAP,k.body.size.y),8)
	var v=k.scroll(box,8)
	if pool==5:
		show_decal_pool(v,box)
		return
	var tickets=int(p.wallet[mini(pool,3)])
	if pool<3:
		k.say(v,[t("新手專屬 SS 車","Rookie SS cars"),t("一般車輛","Everyday cars"),t("一般配件","Everyday parts")][pool],19)
		k.say(v,g.namecar("n1")+"   "+g.namecar("n2")+"   "+g.namecar("n3") if !pool else t("從 C 級到 SS 級都有","Everything from Class C to SS"),14,k.HINT)
	else:
		var name=g.namecar(id) if pool==3 else (week.parts[target].name+"  "+l(g.C.slots[week.parts[target].slot]))
		var has=p.cars.has(id)||p.parts.any(func(z):return z.model==id)
		var row=k.line(v)
		var words=k.stack(row,2)
		k.say(words,name+("   "+t("已經有了","owned") if has else ""),18)
		k.say(words,(t("本週絕版   ","Final release   ") if pool==3&&g.C.cars[id].retired else "")+g.menu.week_end()+t("換新",""),13,k.GOLD)
		var swap=k.key(row,t("換目標\n%d / %d","Next\n%d / %d")%[target+1,ids.size()],func():target=(target+1)%ids.size();show_pool(),"plain",13)
		swap.size_flags_horizontal=Control.SIZE_FILL;swap.custom_minimum_size.x=84
	var odds=[t("SS 車 2%、S 5%、A 10%、B 13%\n配件 SS 5%、S 15%、A 25%、B 25%","SS car 2%, S 5%, A 10%, B 13%\nParts SS 5%, S 15%, A 25%, B 25%"),t("SS 1.5%、S 6.5%、A 22%、B 40%、C 30%\n抽到重複的車換 12 份材料","SS 1.5%, S 6.5%, A 22%, B 40%, C 30%\nDuplicate cars give 12 materials"),"SS 3%、S 12%、A 30%、B 35%、C 20%",t("指定車 12%，3 份材料 88%\n已經有這台車時，抽中換成 12 份材料","Car 12%, 3 materials 88%\nIf you own the car, a win gives 12 materials"),t("指定限定改裝 25%，5 份材料 75%\n單件比同級免費配件多 +2.5% 加成，廣告總加成上限 8%","Special part 25%, 5 materials 75%\n+2.5% stronger than same-tier free parts, capped at 8% max ad bonus")][pool]
	k.say(v,odds,14,k.HINT)
	var left=[30,60,30,8,4][pool]-int(p.pity[pool])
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
		k.card(box,t("看廣告領 1 張券＋下場加強","Watch ad: 1 ticket + next-race boost"),t("廣告還在準備，最多等一分鐘","Ad still loading, up to a minute") if g.ad_loading else t("今天看了 %d / 5 支（開局滿氮氣＋金幣×2）","%d of 5 today (full nitro + 2x credits)")%used,(func():ad_dialog(show_pool)) if used<5&&!g.ad_loading else null,k.GOLD,"","plain" if tickets>0 else "gold",15,52)

func show_decal_pool(v,box):
	var p=g.p
	var gd=g.C.gachaDecal
	var r=gd.rates
	var pity_cur=int(p.get("decalPity",0))
	var pity_left=maxi(1,int(gd.legendaryPity)-pity_cur)
	var shards=int(p.get("shards",0))
	var t_game=int(p.wallet[2])
	var t_ad=int(p.wallet[3])
	if decal_ticket_slot==2&&t_game<=0&&t_ad>0:decal_ticket_slot=3
	var tickets=t_game if decal_ticket_slot==2 else t_ad
	var head=k.line(v)
	var showcase_id="d"+str(78+6*((int(g.ctx.week.id)-1)%10))
	k.picture(head,decal_tex(showcase_id),64)
	var wcol=k.stack(head,2)
	k.key(wcol,t("車手系列・預覽整車塗裝","Preview driver wraps"),print_album,"on",15,44)
	k.say(wcol,t("普通 %d%% · 稀有 %d%% · 史詩 %d%% · 傳說 %d%%","Common %d%% · Rare %d%% · Epic %d%% · Legendary %d%%")%[int(r[0]),int(r[1]),int(r[2]),int(r[3])],13,k.GOLD)
	k.say(v,t("最多再抽 %d 次出傳說（%d / 60），%d 次內出稀有以上。單抽和十連一起算。","Legendary in ≤%d (%d / 60), Rare+ in ≤%d. Singles and ten-pulls count.")%[pity_left,pity_cur,10-int(p.get("commonRun",0))],14,k.LIME)
	k.say(v,t("抽到重複自動轉成貼紙碎片（目前 %d 碎片），可換指定痛貼。普通獎含小金幣、材料、小貼紙、車牌框、喇叭聲與氮氣色。","Duplicates convert to Decal Shards (%d owned) to redeem any decal. Common prizes include credits, materials, mini stickers, plate frames, horns & nitro flames.")%shards,13,k.HINT)
	var t_row=k.line(v)
	k.key(t_row,t("用配件券（%d 張）","Use Part Tickets (%d)")%t_game,func():decal_ticket_slot=2;show_pool(),"on" if decal_ticket_slot==2 else "plain",13,48)
	k.key(t_row,t("用限定券（%d 張）","Use Special Tickets (%d)")%t_ad,func():decal_ticket_slot=3;show_pool(),"on" if decal_ticket_slot==3 else "plain",13,48)
	var info_row=k.line(v)
	k.key(info_row,t("完整獎池與機率","Full Odds & Pool"),decal_odds_page,"plain",14,48)
	k.key(info_row,t("碎片商店 (%d)","Shard Shop (%d)")%shards,shard_shop,"gold" if shards>=30 else "plain",14,48)
	var draw_row=k.line(box)
	k.key(draw_row,t("抽 1 次","Draw 1"),(func():g.act({"op":"draw","pool":5,"count":1,"ticketSlot":decal_ticket_slot},drawn)) if tickets>=1 else null,"main",16,52)
	k.key(draw_row,t("十連抽（保底稀有）","Draw 10 (Rare+ guaranteed)"),(func():g.act({"op":"draw","pool":5,"count":10,"ticketSlot":decal_ticket_slot},drawn)) if tickets>=10 else null,"gold" if tickets>=10 else "plain",15,52)
	if g.device_ads:
		var used=int(p.ads.n)
		k.card(box,t("看廣告領 1 張限定券＋下場加強","Watch ad: 1 ticket + next-race boost"),t("今天看了 %d / 5 支（開局滿氮氣＋金幣×2）","%d of 5 today (full nitro + 2x credits)")%used,(func():ad_dialog(show_pool)) if used<5&&!g.ad_loading else null,k.GOLD,"","plain",14,48)

func decal_odds_page():
	g.clear("decal_odds")
	k.frame(t("痛貼獎池與基礎機率","Decal Pool & Base Odds"),show_pool)
	var gd=g.C.gachaDecal
	var box=k.scroll(null,8,k.body)
	k.say(box,t("以下是每抽的基礎機率。連續 9 次普通獎，下一抽只抽稀有以上。連續 59 次沒抽到傳說，下一抽必得傳說。重複飾品與痛貼轉為 2、10、25 或 60 碎片。","Base rates below. After nine Commons, the next pull is Rare or better. After 59 pulls without a Legendary, the next is Legendary. Duplicate items yield 2/10/25/60 shards."),14,k.HINT)
	var tiers_meta=[
		[t("傳說痛貼（總機率 %d%%，每款 %.3f%%）","Legendary Decals (%d%% total, %.3f%% each)")%[int(gd.rates[3]),float(gd.rates[3])/gd.legendary.size()],gd.legendary,k.CORAL,true],
		[t("史詩痛貼（總機率 %d%%，每款 %.3f%%）","Epic Decals (%d%% total, %.3f%% each)")%[int(gd.rates[2]),float(gd.rates[2])/gd.epic.size()],gd.epic,Color("b69aff"),true],
		[t("稀有痛貼（總機率 %d%%，每款 %.3f%%）","Rare Decals (%d%% total, %.3f%% each)")%[int(gd.rates[1]),float(gd.rates[1])/gd.rare.size()],gd.rare,k.AQUA,true],
		[t("普通獎（總機率 %d%%，每項 %.3f%%）","Common Prizes (%d%% total, %.3f%% each)")%[int(gd.rates[0]),float(gd.rates[0])/gd.common.size()],gd.common,k.WHITE,false]
	]
	for tm in tiers_meta:
		k.say(box,tm[0],15,tm[2])
		var grid=k.grid(box,3 if k.body.size.x>680 else 2)
		for entry in tm[1]:
			var pbox=k.panel(grid,4,k.PANEL,tm[2],8)
			var row=k.line(pbox,6)
			if tm[3]:
				var d=g.C.decals[entry]
				k.picture(row,decal_tex(entry),38)
				var col=k.stack(row,1)
				k.say(col,l(d.name),13,tm[2])
				k.say(col,bonus_text(d),12,k.HINT)
			else:
				var pic=k.picture(row,k.art(entry.art),36)
				pic.modulate=Color(entry.tint)
				var col=k.stack(row,1)
				k.say(col,l(entry.name),13,k.WHITE)
				k.say(col,bonus_text(entry) if int(entry.get("stat",-1))>=0 else t("即時入帳","Instant"),12,k.HINT)

func shard_shop():
	g.clear("shard_shop")
	var p=g.p
	var shards=int(p.get("shards",0))
	k.frame(t("貼紙碎片商店   目前 %d 碎片","Shard Shop   %d Shards")%shards,show_pool)
	var gd=g.C.gachaDecal
	var box=k.scroll(null,8,k.body)
	k.say(box,t("抽到重複痛貼或飾品會自動換成貼紙碎片，可直接兌換任何想要的獎池痛貼。","Duplicate pulls convert to Decal Shards. Redeem any gacha decal below."),14,k.HINT)
	for pair in [[3,t("傳說痛貼 · 150 碎片","Legendary · 150 Shards"),gd.legendary,k.CORAL],[2,t("史詩痛貼 · 80 碎片","Epic · 80 Shards"),gd.epic,Color("b69aff")],[1,t("稀有痛貼 · 30 碎片","Rare · 30 Shards"),gd.rare,k.AQUA]]:
		var cost=int(gd.shardCost[pair[0]])
		k.say(box,pair[1],15,pair[3])
		var grid=k.grid(box,2)
		for did in pair[2]:
			var d=g.C.decals[did]
			var has=p.decals.has(did)
			var can=!has&&shards>=cost
			k.card(grid,l(d.name),bonus_text(d),func():
				g.sound.play("coin")
				g.act({"op":"exchange_decal","id":did},func():
					shard_shop()
					g.toast(t("已兌換痛貼：","Redeemed decal: ")+l(d.name))) if can else null,pair[3],t("已擁有","Owned") if has else t("%d 碎片","%d sh.")%cost,"plain",14,56)

func decal_task_label(d):
	if d.task.kind=="chapter":return t("累計完賽 %d 場","Finish %d races")%(int(d.task.target)*10)
	return l(d.task.label)
func decal_task_progress(did):
	var d=g.C.decals[did]
	var tk=d.get("task",{})
	if tk.is_empty():return [0,0]
	var cur=0
	match str(tk.kind):
		"chapter":return [maxi(int(g.p.get("races31",0)),int(g.p.cursor)-1),int(tk.target)*10]
		"trust":cur=int(g.p.trust)
		"drift":cur=int(g.p.get("totalDrift",0))
		"streak":cur=int(g.p.get("bestStreak",0))
		"weekly":cur=int(g.p.get("totalWeekly",0))
	return [cur,int(tk.target)]
func decal_codex():
	g.clear("decal_codex")
	var p=g.p
	k.frame(t("痛貼圖鑑與任務   %d / %d","Decal Index & Tasks   %d / %d")%[p.decals.size(),g.C.decals.size()],show_pool)
	var top=k.column(k.body,8)
	var n=g.C.decals.values().filter(func(d):return d.via=="task").size()
	k.tabs(top,[t("任務 %d","Tasks %d")%n,t("抽卡 %d","Draws %d")%(g.C.decals.size()-n),t("車手系列","Drivers")],codex_tab,func(i):
		if i==2:print_album()
		else:codex_tab=i;decal_codex(),15)
	var sc=k.scroll(top,8)
	var grid=k.grid(sc,2)
	for did in g.C.decals:
		var d=g.C.decals[did]
		var is_task=str(d.get("via",""))=="task"
		if (codex_tab==0)!=is_task:continue
		var has=p.decals.has(did)
		if is_task:
			var prog=decal_task_progress(did)
			var ready=!has&&prog[0]>=prog[1]
			var sub=decal_task_label(d)+"  (%s / %s)\n"%[g.comma(mini(prog[0],prog[1])),g.comma(prog[1])]+bonus_text(d)
			k.card(grid,l(d.name),sub,(func():
				g.sound.play("coin")
				g.act({"op":"claim_decal","id":did},func():
					decal_codex()
					g.toast(t("領取痛貼：","Claimed decal: ")+l(d.name)))) if ready else null,k.LIME if ready else (k.AQUA if has else k.HINT),t("可領取","Claim") if ready else (t("已擁有","Owned") if has else ""),"main" if ready else "plain",14,66)
		else:
			var r_col=[k.WHITE,k.AQUA,Color("b69aff"),k.CORAL][clampi(int(d.get("rarity",1)),0,3)]
			var r_name=t("普通|稀有|史詩|傳說","Common|Rare|Epic|Legendary").split("|")[clampi(int(d.get("rarity",1)),0,3)]
			k.card(grid,l(d.name),r_name+" · "+bonus_text(d)+t(" · 痛貼抽卡或碎片兌換"," · Decal draw or Shard shop"),null,r_col,t("已擁有","Owned") if has else t("未取得","Locked"),"plain",14,60)

func print_album():
	g.clear("wrap_preview")
	var guest=g.C.guests[print_driver]
	var first=73+6*print_driver
	var did="d"+str(first+print_cell)
	var d=g.C.decals[did]
	var id=g.p.car
	var owned=g.p.decals.has(did)
	var k_count=0
	for i in 6:
		if g.p.decals.has("d"+str(first+i)):k_count+=1
	var preview={"position":1,"scale":1.25,"angle":0,"x":0.,"mirror":false,"alpha":1.,"decal":did}
	k.frame(t("車手系列","Driver prints")+"    /    "+l(guest.sign)+"   %d / 6"%k_count,decal_codex)
	var r=k.side(.44,275.)
	var zone=k.rest(r)
	g.world.showpiece(g.C.cars[id],preview,g.saved_kit(id),g.saved_film(id),k.size.x/k.size.y,zone.get_center().x/k.size.x,.72,zone.size.x/k.size.x*.91)
	g.world.garage_angle=-.40
	var head=k.column(Rect2(zone.position,Vector2(zone.size.x,56.)))
	k.picker(head,"%02d / 10"%(print_driver+1),l(guest.name),func(step):print_driver=posmod(print_driver+step,10);print_album(),17)
	var box=k.panel(r,6)
	var strip=k.scroll(box,5)
	var row=k.grid(strip,3,4)
	for i in 6:
		var card_id="d"+str(first+i)
		var choice=k.key(row,"",func():print_cell=i;print_album(),"gold" if print_cell==i else "plain",14,clampf((r.size.y-146.)*.5,48.,116.))
		choice.set_meta("say",l(g.C.decals[card_id].name))
		var art=k.picture(choice,decal_tex(card_id),0)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.offset_left=3.;art.offset_top=3.;art.offset_right=-3.;art.offset_bottom=-3.
	var label=l(d.name)+"   "+bonus_text(d)
	k.say(strip,label,15,k.GOLD if int(d.rarity)==3 else k.WHITE)
	var action=null
	var caption=""
	if owned:
		caption=t("貼到我的車","Fit to my car")
		action=paint_editor.bind(did)
	elif d.via=="task":
		var prog=decal_task_progress(did)
		caption=decal_task_label(d)+"   %d / %d"%[mini(prog[0],prog[1]),prog[1]]
		if prog[0]>=prog[1]:
			action=func():g.act({"op":"claim_decal","id":did},print_album)
			caption=t("領取痛貼","Claim decal")
	else:
		var cost=int(g.C.gachaDecal.shardCost[int(d.rarity)])
		caption=t("去抽卡  ·  也可用 %d 碎片換","Draws  ·  or %d shards")%cost
		action=func():pool=5;show_pool()
		if int(g.p.shards)>=cost:
			caption=t("用 %d 碎片兌換","Redeem for %d shards")%cost
			action=func():g.confirm(t("確定用 %d 碎片換%s？","Spend %d shards on %s?")%[cost,l(d.name)],func():g.act({"op":"exchange_decal","id":did},print_album),print_album)
	k.key(box,caption,action,"main" if action is Callable else "plain",14,48)

# ---- 廣告獎勵對話框（支援從收藏、改裝、戰敗結算任一頁觸發）----
func ad_dialog(return_cb=null):
	ad_return_cb=return_cb if return_cb is Callable else show_pool
	var wait=mini(120,120-int((Time.get_unix_time_from_system()*1000.-g.p.ads.last)/1000.))
	if wait>0:g.toast(t("再等 %d 秒就能看下一支廣告。","Next ad in %d seconds.")%wait);return
	g.prior_tickets=int(g.p.wallet[3])
	g.confirm(t("看完一支廣告，可領 1 張限定券＋下一場加強（開局氮氣滿格、金幣兩倍，限用一次）。\n限定改裝與限定造型可帶來額外能力加成，廣告來源總加成上限 8%%。不看廣告一樣能通關全部關卡。\n每天最多 5 支，間隔 120 秒（今日已看 %d / 5 支）。","Watch one ad to earn 1 special ticket + Next-Race Boost (full launch nitro and 2x credits for one race).\nSpecial parts and looks add bonus performance, hard-capped at 8%% above non-ad builds. Every stage is clearable without ads.\nUp to 5 ads/day, 120s apart (%d of 5 used today).")%int(g.p.ads.n),func():
		if g.ad_loading:ad_return_cb.call();return
		g.ad_loading=true
		g.loading(t("正在準備廣告…","Getting the ad ready…"));g.current="ad_loading"
		k.place(t("不看了","Never mind"),ad_return_cb,Rect2(k.size.x*.5-100,k.size.y*.5+50,200,52),"plain",17)
		g.native({"op":"prepareAd","career":true})
		ad_watch()
	,ad_return_cb,t("看廣告","Watch ad"),t("不用","No thanks"))
func ad_watch():
	g.ad_attempt+=1
	var attempt=g.ad_attempt
	await g.get_tree().create_timer(60.).timeout
	if !g.ad_loading||attempt!=g.ad_attempt:return
	g.ad_loading=false
	if g.current in ["ad_loading","pool","tuning","results"]:
		ad_failed()
func ad_failed():
	g.ad_loading=false
	if ad_return_cb.is_valid():ad_return_cb.call()
	else:show_pool()
	g.toast(t("這次沒有廣告，次數沒有扣。晚點再試。","No ad this time. It didn’t use up a turn. Try again later."))
func present_reward():
	if g.current!="ad_loading":return
	if ad_return_cb.is_valid():ad_return_cb.call()
	else:show_pool()
	g.native({"op":"ad","intent":"device"})
func refresh_ad():
	if g.p.wallet[3]>g.prior_tickets:
		g.sound.play("coin")
		if ad_return_cb.is_valid():ad_return_cb.call()
		else:show_pool()
		g.toast(t("限定券與下一場加強已入帳！","Special ticket and next-race boost received!"))
		return
	if g.ad_poll>=5:return
	g.ad_poll+=1
	await g.get_tree().create_timer(.4*g.ad_poll).timeout
	if !g.busy:g.send({"op":"profile"},refresh_ad)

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
	var r_names=t("普通|稀有|史詩|傳說","Common|Rare|Epic|Legendary").split("|")
	var r_cols=[k.WHITE,k.AQUA,Color("b69aff"),k.CORAL]
	for z in g.ctx.out:
		var title=""
		var sub=""
		var tier=1
		var icon_tex=null
		var car_id=""
		var icon_tint=Color.WHITE
		var col=k.WHITE
		if z is Dictionary&&z.has("kind")&&(z.kind=="common"||z.kind=="decal"):
			var rar=int(z.get("rarity",0))
			tier=rar+1
			col=r_cols[clampi(rar,0,3)]
			if z.kind=="common":
				var ci=common_by_id(z.id)
				title=l(ci.name)
				icon_tex=k.art(ci.art)
				icon_tint=Color(ci.tint)
				sub=t("普通獎 · 重複換 +%d 貼紙碎片","Common · Duplicate +%d shards")%int(z.shards) if bool(z.get("dup",false)) else (t("普通獎 · ","Common · ")+(bonus_text(ci) if int(ci.get("stat",-1))>=0 else t("已入帳","Added")))
			else:
				var di=g.C.decals[z.id]
				title=l(di.name)
				icon_tex=decal_tex(z.id)
				sub=t("%s痛貼 · 重複換 +%d 貼紙碎片","%s · Duplicate +%d shards")%[r_names[rar],int(z.shards)] if bool(z.get("dup",false)) else ("%s · %s"%[r_names[rar],bonus_text(di)])
		elif z is Dictionary:
			title=part_label(z);tier=int(z.t);col=g.RANKS[tier]
			icon_tex=k.art("icon_garage_on")
		elif g.C.cars.has(z):
			car_id=str(z)
			icon_tex=k.art("icon_draws_on")
			title=g.namecar(z);tier=int(g.C.cars[z].tier);col=g.RANKS[tier];sub=g.grade(tier)
			if seen.has(z):sub=t("已經有了，換成 12 份材料","Already owned. 12 materials instead")
			else:seen.append(z)
		elif g.C.decals.has(z):
			title=l(g.C.decals[z].name);tier=4;col=k.CORAL;icon_tex=decal_tex(z)
		else:
			title=t("%s 份材料","%s materials")%str(z).trim_prefix("metal");col=g.RANKS[1]
			icon_tex=k.art("icon_tasks_on")
		results.append([tier,title,sub,icon_tex,icon_tint,col,car_id])
	results.sort_custom(func(x,y):return x[0]>y[0])
	var foot=k.body.end.y-56
	var zone=Rect2(k.body.position,Vector2(k.body.size.x,foot-k.body.position.y-8))
	var single=results.size()==1
	var list=k.grid(k.scroll(null,k.GAP,zone),1 if single else (3 if zone.size.x>630 else 2))
	var beat=list.create_tween().set_parallel() if !results.is_empty() else null
	# 排序與獎項和原本相同。新手百抽只讓前九張依序亮起，不替每張卡各跑一條動畫。
	if beat:
		var rare=results[0][0]>=3
		g.sound.play("unlock" if rare else "charge_1",-7.)
		beat.tween_callback(g.sound.play.bind("charge_2" if rare else "ui_confirm",-6.)).set_delay(.43 if rare else .16)
	for i in results.size():
		var r=results[i]
		var delay=.045*i
		var accent=k.PANEL.lerp(r[5],.12 if i==0 else .035)
		var v=k.panel(list,4,accent,r[5],12 if single else 9)
		var row=k.line(v,14 if single else 8)
		var side=clampf(zone.size.y-32.,74.,144.) if single else 44.
		var pic=k.lit_icon(row,r[3],side,r[5],beat,delay+.075) if i<3 else k.picture(row,r[3],side)
		pic.self_modulate=r[4]
		if r[6]!="":
			pic.custom_minimum_size.x=minf(side*2.,zone.size.x*.45) if single else 64.
			g.roster.queue_thumb(pic,r[6])
		var col=k.stack(row,2)
		col.alignment=BoxContainer.ALIGNMENT_CENTER
		k.say(col,r[1],22 if single else 14,r[5])
		if r[2]:k.say(col,r[2],16 if single else 12,k.HINT)
		if i<9:k.illuminate(beat,v.get_parent(),delay,.22)
	var half=(k.body.size.x-8)*.5
	k.place(t("再抽","Draw again"),show_pool,Rect2(k.body.position.x,foot,half,54),"main",18)
	k.place(t("去車庫","Garage"),garage,Rect2(k.body.position.x+half+8,foot,half,54),"plain",17)

# ---- SS 級自選券（53 台 SS 任選一台，先看車和能力，再按確認）----
func ss_cars_list()->Array:
	var out=[]
	for id in g.C.cars:
		if int(g.C.cars[id].tier)==4:out.append(id)
	out.sort_custom(func(a,b):
		var pa=int(g.C.cars[a].pi);var pb=int(g.C.cars[b].pi)
		return pa>pb if pa!=pb else str(a)<str(b))
	return out
func ss_selector():
	var list=ss_cars_list()
	if ss_pick==""||!list.has(ss_pick):
		ss_pick=list[0]
		for id in list:
			if !g.p.cars.has(id):ss_pick=id;break
	g.clear("ss_select")
	var car=g.C.cars[ss_pick]
	var owned=g.p.cars.has(ss_pick)
	g.world.garage(car,{},true,g.factory_kit(ss_pick),0)
	g.shade(Color("0a0e1800"),Color("090e1bd0"))
	k.frame(t("SS 級自選券（剩 %d 張 · 共 %d 台）","SS Car Voucher (%d left · %d cars)")%[int(g.p.get("ssTickets",0)),list.size()],garage,-1,false)
	var right_w=clampf(k.body.size.x*.46,260.,420.)
	var r=Rect2(k.body.end.x-right_w,k.body.position.y,right_w,k.body.size.y)
	var free=k.rest(r)
	var st=car.stats
	var head=k.panel(Rect2(free.position,Vector2(free.size.x,104.)),1,k.DEEP,Color.TRANSPARENT,6)
	k.say(head,g.namecar(ss_pick),17,k.WHITE)
	k.say(head,g.grade(4)+"  "+g.rating(car.pi)+"  "+g.roster.rank_text(ss_pick),13,k.LIME)
	k.say(head,t("極速 %.0f  加速 %.0f  操控 %.0f\n抓地 %.0f  甩尾 %.0f  氮氣 %.0f","Speed %.0f  Power %.0f  Handling %.0f\nGrip %.0f  Drift %.0f  Nitro %.0f")%[float(st[0]),float(st[1]),float(st[2]),float(st[3]),float(st[4]),float(st[5])],13,k.GOLD)
	k.park(Rect2(free.position.x,free.position.y+108.,free.size.x,free.size.y-164.),car.shell)
	k.place(t("選擇這台車","Choose this car"),func():
		var msg=t("確定要使用 1 張 SS 級自選券領取「%s」（性能 %d）嗎？\n極速 %.0f · 加速 %.0f · 操控 %.0f · 抓地 %.0f · 甩尾 %.0f · 氮氣 %.0f","Use 1 SS Car Voucher to claim %s (Rating %d)?\nSpeed %.0f · Power %.0f · Handling %.0f · Grip %.0f · Drift %.0f · Nitro %.0f")%[g.namecar(ss_pick),int(car.pi),float(st[0]),float(st[1]),float(st[2]),float(st[3]),float(st[4]),float(st[5])]
		if owned:msg+="\n"+t("注意：車庫裡已經有這台車，會改發 50 份材料。","Note: you already own this car, so you will receive 50 materials instead.")
		g.confirm(msg,func():
			if g.busy:return
			g.sound.play("coin")
			var chosen=ss_pick
			g.act({"op":"redeem_ss","id":chosen},func():
				roster_state.selected=chosen
				garage()
				g.toast(t("已領取 SS 級賽車：","Claimed SS car: ")+g.namecar(chosen)))
		,ss_selector,t("確認領取","Confirm claim"),t("再看看","Back")),Rect2(free.position.x,free.end.y-52.,free.size.x,52.),"main",17)
	var box=k.panel(r,6,k.DEEP,Color("677c9845"),8)
	k.say(box,t("車庫已有這台（重複領會換 50 份材料）","Already owned (gives 50 materials instead)") if owned else t("尚未擁有，確認後直接開回車庫","Not owned yet — added directly to your garage"),13,k.CORAL if owned else k.AQUA)
	var sc_v=k.scroll(box,k.GAP)
	var sc:ScrollContainer=sc_v.get_parent()
	for id in list:
		var c=g.C.cars[id]
		var has=g.p.cars.has(id)
		var cid=id
		k.card(sc_v,g.namecar(id),g.rating(c.pi)+"  "+g.roster.rank_text(id),func():
			ss_scroll=sc.scroll_vertical
			ss_pick=cid
			ss_selector(),k.GOLD if id==ss_pick else k.CORAL,t("已有","Owned") if has else "","on" if id==ss_pick else "plain",14,54)
	if ss_scroll>0:
		var restore=func():
			if is_instance_valid(sc):sc.scroll_vertical=ss_scroll
		restore.call_deferred()
	sc.get_v_scroll_bar().value_changed.connect(func(v):ss_scroll=int(v))
