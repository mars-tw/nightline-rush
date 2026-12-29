extends RefCounted
const Words=preload("res://world_locale.gd")
## 只讀正式比賽快照。挑戰不影響車速、完賽、獎勵、賽程或伺服器存檔。
const SECTION := "clean_run"
const FIRST := 150
var enabled := false
var finished := false
var key := ""
var distance := 0
var before := 0
var best := 0
var streak := 0
var next := FIRST
var last_tick := -1
var previous_hits := 0
var start_at := 0.
var last_distance := 0.
var note := ""
var note_until := 0
var saved := false
var replay_goal := 0

# 只提一個容易再試的短距離。第一次沒穩住先試 20 公尺，
# 之後再多一小段。已能連跑 150 公尺的車手只需先穩住起步。
static func small_goal(longest:int,length:int) -> int:
	var step:=clampi((longest/5+1)*5,20,FIRST)
	if longest>=FIRST:
		step=clampi((longest/30)*10,50,FIRST)
	return mini(length,step)

func prepare(mission:Dictionary,cfg:Dictionary,mode:int,settings:ConfigFile) -> void:
	enabled=mission.get("kind","") in ["main","open"] and mode==0 and not cfg.has("black21")
	for flag in ["cup37","event35","duel34","trial35","challenge"]:
		if mission.has(flag) or cfg.has(flag):enabled=false
	finished=false
	replay_goal=0
	saved=false
	last_tick=-1
	best=0
	streak=0
	note=""
	note_until=0
	start_at=0.
	last_distance=0.
	previous_hits=0
	if not enabled:return
	distance=maxi(1,int(cfg.length))
	# 相同路線的短版和長版分開比較。
	key="%d_%d"%[int(cfg.track),distance]
	var record:Variant=settings.get_value(SECTION,key,0)
	before=clampi(int(record),0,distance) if record is int or record is float else 0
	var recent:Variant=settings.get_value(SECTION,key+"_target",0)
	if (recent is int or recent is float) and int(recent)>0:
		replay_goal=clampi(int(recent),1,mini(FIRST,distance))
	elif before>0:
		# 舊存檔只有個人最佳，也能接到一個可達成的目標。
		replay_goal=small_goal(before,distance)
	next=replay_goal if replay_goal>0 else mini(FIRST,distance)

func sample(tick:int,meters:float,hits:int) -> void:
	if not enabled or finished or tick<=last_tick or tick<=0:return
	last_tick=tick
	last_distance=maxf(last_distance,clampf(meters,0.,distance))
	if hits>previous_hits:
		# 碰撞保留這場最長距離。不要讓只剩幾十公尺的玩家追上一段的六百公尺。
		var left:=maxi(0,distance-ceili(last_distance))
		next=mini(small_goal(streak,distance),left) if left>=20 else 0
		note="retry"
		note_until=tick+22
		start_at=last_distance
		streak=0
	else:
		streak=floori(last_distance-start_at)
		best=maxi(best,streak)
		if next>0 and streak>=next:
			note="won"
			note_until=tick+34
			while next>0 and streak>=next:
				next=mini(distance,next*2) if next<distance else 0
	previous_hits=hits

func prompt(english:bool) -> String:
	if replay_goal>0 and last_tick>=0 and last_tick<62 and note=="":
		return (Words.text("先試 %d 公尺不碰撞","Stay clear for %d m",english))%replay_goal
	if last_tick<note_until:
		if note=="won":return (Words.text("穩穩開了 %d 公尺","Clean run!  %d m",english))%streak
		if note=="retry":
			if next==0:return Words.text("快到了，穩穩開！","Nearly there!",english)
			return (Words.text("再試試，先穩開 %d 公尺","Try %d m now",english))%next
	if next<=0:return ""
	# 若剩餘距離不夠再破下一階，改為引導最後一段。
	if distance-last_distance<next-streak:
		return Words.text("最後一段，穩穩開","Stay clean to the finish",english)
	return (Words.text("不碰撞   %d / %d 公尺","No hits   %d / %d m",english))%[streak,next]

func finish(result:Dictionary,settings:ConfigFile,file:String) -> void:
	if not enabled or finished:return
	var valid:=not bool(result.get("dnf",false)) and last_tick>=0
	if valid:
		# 完賽時最後一個畫面可能尚未到終點，只有碰撞數一致才補尾段。
		if result.has("hits") and int(result.hits)==previous_hits:
			sample(last_tick+1,float(distance),previous_hits)
		var candidate:=small_goal(best,distance)
		var old_goal:Variant=settings.get_value(SECTION,key+"_target",0)
		settings.set_value(SECTION,key+"_target",candidate)
		if best>before:settings.set_value(SECTION,key,best)
		if settings.save(file)==OK:
			saved=best>before
			replay_goal=candidate
		else:
			# 不把這次無法保存的目標說成下次會帶入。
			settings.set_value(SECTION,key,before)
			settings.set_value(SECTION,key+"_target",old_goal)
			replay_goal=0
	else:
		replay_goal=0
	finished=true

func invitation(english:bool) -> String:
	if not enabled or not finished or replay_goal<=0:return ""
	return (Words.text("再跑一次，試試 %d 公尺不碰撞","Try %d m without a hit next",english))%replay_goal

func summary(english:bool) -> String:
	if not enabled or not finished or last_tick<0:return ""
	if saved:
		return (Words.text("新紀錄！連續 %d 公尺沒撞車","New best   %d m without a hit",english))%best
	if best>before or before==0:
		return (Words.text("這場最長 %d 公尺沒撞車","Longest clean run   %d m",english))%best
	return (Words.text("不碰撞 %d 公尺　最佳 %d 公尺","Clean   %d m   Best   %d m",english))%[best,before]
