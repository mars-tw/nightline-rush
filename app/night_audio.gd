# SPDX-License-Identifier: AGPL-3.0-only
extends Node
## 夜線競速的音效。取代 main.gd 的 setup_audio() 合成音，配樂仍由 soundtrack.gd 管。Godot 4.7。
## var sound := preload("res://night_audio.gd").new(); add_child(sound); sound.load_set("res://audio/night")
## 進車庫 sound.garage()；開賽 sound.race_start()；每格 sound.drive(car, mask, power, dt, countdown)；結束 sound.quiet()
## 暫停 sound.hold(true)，回來 sound.hold(false)。按鈕、金幣、輸贏 sound.play("ui_tap")。
## 兩套引擎：street 一般車，top 頂級車。hz 是怠速和最高轉的音高，lo、hi 是三層換手的地方。開賽前設 sound.grade = "top"
const ENGINE := {
	"street": {"layers": ["engine_low", "engine_mid", "engine_high"], "hz": [27.4, 233.0], "lo": [33.0, 57.0], "hi": [80.0, 113.0]},
	"top": {"layers": ["top_low", "top_mid", "top_high"], "hz": [50.0, 467.0], "lo": [75.0, 110.0], "hi": [170.0, 230.0]}}
const LOOPS := ["engine_low", "engine_mid", "engine_high", "top_low", "top_mid", "top_high", "drift_loop", "road_wet", "wind_fast", "scrape_loop", "rain", "rain_roof"]
const ENGINE_LOOPS := ["engine_low", "engine_mid", "engine_high", "top_low", "top_mid", "top_high"]
const ENGINE_SFX := ["engine_start", "top_start", "backfire", "shift_up", "shift_down"]
const STEP := [0.34, 0.67, 0.98]                                                    # 甩尾蓄力三段
var wet := 1.0                                                                       # 0 乾地、1 大雨：雨聲、水聲、雷照這個
var grade := "street"; var engine_db := -4.0; var tune := 1.0                                              # tune：每台車不同，0.9～1.15
var sfx_vol := 1.0
var engine_vol := 1.0
var _set := {}; var _s := {}; var _loop := {}; var _base_v := {}; var _last := {}; var _when := {}; var _busy := {}
var weight35:=.43
var _gear := 1; var _stage := 0; var _skid := false; var _exit := 0.0; var _impact := 0.0; var _rub := 0.0; var _count := 9; var _thunder := 0.0; var _held := false
var _preview_at := {"sfx": -9.0, "engine": -9.0}

func load_set(dir: String) -> void:
	_set = JSON.parse_string(FileAccess.get_file_as_string(dir + "/audio.json"))
	for n: String in _set.sfx:
		_s[n] = []
		for f: String in _set.sfx[n].files: _s[n].append(load(dir + "/" + f))
	for n: String in LOOPS:
		var st := (load(dir + "/" + n + ".ogg") as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis; st.loop = true
		var p := AudioStreamPlayer.new(); p.stream = st; p.volume_db = -80.0; add_child(p); _loop[n] = p; _base_v[n] = 0.0

func set_volumes(sfx_v: float, eng_v: float) -> void:
	sfx_vol = clampf(sfx_v, 0.0, 1.0)
	engine_vol = clampf(eng_v, 0.0, 1.0)
	for n: String in _loop:
		var scale := engine_vol if n in ENGINE_LOOPS else sfx_vol
		var p: AudioStreamPlayer = _loop[n]
		p.volume_db = linear_to_db(maxf(float(_base_v.get(n, 0.0)) * scale, 0.0001))

func preview_sfx() -> void:
	if sfx_vol <= 0.001 or _s.is_empty(): return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_preview_at.sfx) < 0.14: return
	_preview_at.sfx = now
	play("ui_confirm", -4.0)

func preview_engine() -> void:
	if engine_vol <= 0.001 or _s.is_empty(): return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_preview_at.engine) < 0.22: return
	_preview_at.engine = now
	play("top_start" if grade == "top" else "engine_start", -4.0)

func _level(n: String, v: float, pitch := 1.0) -> void:
	_base_v[n] = v
	var scale := engine_vol if n in ENGINE_LOOPS else sfx_vol
	var p: AudioStreamPlayer = _loop[n]; p.volume_db = linear_to_db(maxf(v * scale, 0.0001)); p.pitch_scale = clampf(pitch, 0.4, 3.0)

func quiet() -> void:
	for n: String in _loop:
		_loop[n].stop()
		_base_v[n] = 0.0
func garage() -> void:
	if _loop.is_empty() or _loop.rain_roof.playing: return
	quiet(); _loop.rain_roof.play(); _level("rain_roof", 0.22)                          # 選單有配樂，雨打屋頂只當底
func race_start() -> void:
	quiet(); _gear = 1; _stage = 0; _skid = false; _exit = 0.0; _impact = 0.0; _rub = 0.0; _count = 9; _thunder = randf_range(9.0, 16.0) if wet > 0.5 else 1e9; _held = false
	for n: String in LOOPS:
		if n == "rain_roof" or ((n.begins_with("engine") or n.begins_with("top")) and not n in ENGINE[grade].layers): continue
		_level(n, 0.0); _loop[n].play()
	_level("rain", 0.8 * wet); play("top_start" if grade == "top" else "engine_start", -4.0)
# r 是 0 到 1 的轉速，g 是音量。
func _engine(r: float, g: float) -> void:
	var e: Dictionary = ENGINE[grade]; var hz := lerpf(e.hz[0], e.hz[1], r) * tune
	var a := smoothstep(e.lo[0], e.lo[1], hz); var b := smoothstep(e.hi[0], e.hi[1], hz); var w := [sqrt(1.0 - a), sqrt(a * (1.0 - b)), sqrt(b)]
	for i in 3: _level(e.layers[i], g * w[i], hz / float(_set.ambience[e.layers[i]].base))
# 過場影片：只要引擎。
func rev(r: float, db := 0.0) -> void:
	for n: String in ENGINE[grade].layers:
		if not _loop[n].playing: _loop[n].play()
	_engine(clampf(r, 0.0, 1.0), db_to_linear(engine_db + db))
func hold(on: bool) -> void:
	_held = on
	for n: String in _loop: _loop[n].stream_paused = on
	for n: String in _busy:
		for p: AudioStreamPlayer in _busy[n]: p.stream_paused = on

## car 用 main.gd 的 pos[player]：2 車速、17 撞擊、18 轉速、19 檔位、21 出彎加速、23 滑動、24 蓄力。
func drive(car: Array, mask: int, power: float, dt: float, countdown: float, breaking:=false) -> void:
	if _held: return
	var speed := float(car[2])
	_engine(clampf(car[18], 0.0, 1.0), db_to_linear(engine_db + float(car[18]) * 4.0 - (5.0 if float(car[20]) > 0.0 else 0.0)))
	_level("rain", 0.8 * wet); _level("road_wet", clampf(speed / 60.0, 0.0, 1.0) * lerpf(0.45, 1.0, wet), 0.8 + speed * 0.006); _level("wind_fast", clampf((speed - 33.0) / 40.0, 0.0, 1.0) + power * 0.3, 0.9 + speed * 0.003)
	var skid := clampf(float(car[23]), 0.0, 1.0); _level("drift_loop", skid * skid * (0.0 if speed < 6.0 else 0.8), 0.92 + 0.16 * skid)
	if skid > 0.25 and not _skid and speed > 8.0: _skid = true; play("drift_start")
	elif skid < 0.1 and _skid: _skid = false; play("drift_end", -3.0)
	var stage := 0
	for t: float in STEP: stage += int(float(car[24]) >= t)
	if stage > _stage: play("charge_%d" % stage)
	_stage = stage
	if float(car[21]) > 0.0 and _exit <= 0.0: play("boost")
	_exit = float(car[21])
	var gear := int(car[19])
	if gear != _gear and countdown <= 0.0:
		var up := gear > _gear
		play("shift_up" if up else "shift_down", lerpf(-2.4,-.65,weight35))
		if speed > 11.0:
			play("backfire", (-7. if up else -3.) + (1.5 if grade=="top" else 0.))
	_gear = gear
	var hit := absf(float(car[17]))                                                  # 撞護欄：剛撞上那一下重擊，之後貼著磨
	if hit > 0.78 and _impact <= 0.78: play("crash_heavy")
	elif hit > 0.3 and _impact <= 0.3 and not breaking: play("scrape")
	_rub = move_toward(_rub, 1.0 if hit > 0.12 and speed > 6.0 else 0.0, dt * 6.0); _impact = hit; _level("scrape_loop", _rub * hit, 0.85 + speed * 0.004)
	var c := ceili(countdown)
	if c != _count and c <= 3 and c >= 0: play("count_go" if c == 0 else "count_tick")
	_count = c; _thunder -= dt
	if _thunder <= 0.0: _thunder = 1e9; play("thunder", -4.0)

## 車碰車：main.gd 的 h = car[-1]。side 是被擦到。
func contact(side: bool) -> void: play("crash_light" if side else "crash_heavy", 0.0 if side else -2.0)

func gate_break() -> void:
	# 重擊與散落聲各一次，同樣受音效音量和暫停控制。
	play("crash_heavy",-3.)
	play("cone",-1.)

func item_cue(kind:String,id:int) -> void:
	match kind:
		"box":
			play("cone",-2.)
			play("coin")
		"special":play("lap",-3.)
		"roll":play("ui_tap",-9.)
		"got":play("ui_confirm")
		"use":play("boost" if id in [6,8,9,11,12] else "wrench",-2.)
		"guard":play("unlock",-3.)
		"hit":play("splash" if id==1 else ("backfire" if id==5 else "crash_light"),-2.)
		"wait","full":play("ui_no",-5.)

func play(n: String, db := 0.0) -> void:
	if not _s.has(n): return
	var scale := engine_vol if n in ENGINE_SFX else sfx_vol
	if scale <= 0.001: return
	var e: Dictionary = _set.sfx[n]; var now := Time.get_ticks_msec() / 1000.0; var on: Array = _busy.get_or_add(n, [])
	if now - float(_when.get(n, -9.0)) < float(e.gap): return
	_when[n] = now
	if on.size() >= int(e.voices): var old: AudioStreamPlayer = on.pop_front(); old.queue_free()
	var k: int = _s[n].size(); var i := randi() % k
	if k > 1 and i == int(_last.get(n, -1)): i = (i + 1 + randi() % (k - 1)) % k
	_last[n] = i; var p := AudioStreamPlayer.new(); p.stream = _s[n][i]; p.volume_db = db + linear_to_db(scale) - randf() * float(e.gain); p.pitch_scale = 1.0 + randf_range(-1.0, 1.0) * float(e.pitch)
	if n in ["shift_up","shift_down","backfire"]: p.pitch_scale *= lerpf(1.12,.85,weight35)
	add_child(p); on.append(p); p.finished.connect(func() -> void: on.erase(p); p.queue_free()); p.play()
