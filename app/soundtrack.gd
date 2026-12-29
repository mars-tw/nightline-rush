# SPDX-License-Identifier: AGPL-3.0-only
extends Node

# Keep the compressed masters outside the launch scene. At most two are playing.
const NAMES=[["藍調時刻，準備上工","Blue Hour Shift"],["最後一圈，全下","Last Lap Surge"],["追進彎心","Apex Pursuit"],["算準那個彎","Calculating The Apex"]]
const FILES=["blue_hour_shift","last_lap_surge","apex_pursuit","calculating_the_apex"]
const GARAGE=0
const PASS=1
const PORT=2
const XUAN=3
const FADE_SECONDS=.68
const MENU_DB=-1.5
const RACE_DB=-9.5
const DUCK_DB=3.5
# The three-second countdown leads into the first full groove.
const CUE_IN=[0.,3.,22.,10.]
const LEVELS=[0.,.25,.50,.75,1.]
var level=3
var music_vol=0.75
var selected=-1
var racing=false
var duck=0.
var gain_db=MENU_DB
var garage_resume=0.
var engines=[]
var mixes=[0.,0.]
var cues=[-1,-1]
var positions=[0.,0.]
var foreground=0
var ad_visible=false
var suspended=false

func _ready():
	for i in 2:
		var deck=AudioStreamPlayer.new()
		deck.name="Music%d"%i
		deck.volume_db=-80.
		add_child(deck)
		engines.append(deck)
	set_process(false)

static func race_cue(track:int,mission:Dictionary)->int:
	if track==8||mission.get("kind","")=="apex"||mission.get("id","")=="m80":return XUAN
	return PASS if track in [1,4,7,9,10,13] else PORT

func _load_song(id:int)->AudioStreamMP3:
	var song=load("res://music/"+FILES[id]+".mp3") as AudioStreamMP3
	if !song:
		push_error("Missing music "+FILES[id])
		return null
	song.loop=true
	return song

func play_cue(id:int,competition=false,preview=false):
	if id<0||id>=FILES.size():return
	racing=competition
	if !competition:duck=0.
	if selected==id:
		var deck:AudioStreamPlayer=engines[foreground]
		if deck.stream==null:
			var song=_load_song(id)
			if !song:return
			deck.stream=song
			cues[foreground]=id
		if preview:
			positions[foreground]=0.
			deck.play(0.)
		elif !deck.playing&&!ad_visible&&!suspended&&music_vol>0.001:
			deck.play(positions[foreground])
		mixes[foreground]=maxf(mixes[foreground],0.01)
		apply_pause()
		volume(foreground)
		set_process(true)
		return
	if selected==GARAGE&&engines[foreground].playing:
		garage_resume=engines[foreground].get_playback_position()
	var slot=cues.find(id)
	if slot<0:
		var song=_load_song(id)
		if !song:return
		slot=0 if mixes[0]<=mixes[1] else 1
		var player:AudioStreamPlayer=engines[slot]
		player.stop()
		player.stream=song
		player.volume_db=-80.
		mixes[slot]=0.
		cues[slot]=id
		var start=CUE_IN[id] if competition else (garage_resume if id==GARAGE&&!preview else 0.)
		positions[slot]=start
		player.play(start)
	else:
		var player:AudioStreamPlayer=engines[slot]
		if preview:
			positions[slot]=0.
			player.play(0.)
		elif !player.playing:
			player.play(positions[slot])
	foreground=slot
	selected=id
	apply_pause()
	set_process(true)

func apply_pause():
	var muted=ad_visible||suspended||music_vol<=0.001
	for player in engines:
		player.stream_paused=muted

func resume_playback():
	suspended=false
	apply_pause()
	if ad_visible||music_vol<=0.001||selected<0:return
	var deck:AudioStreamPlayer=engines[foreground]
	if deck.stream==null:
		var song=_load_song(selected)
		if !song:return
		deck.stream=song
		cues[foreground]=selected
	deck.stream_paused=false
	if !deck.playing:
		deck.play(positions[foreground])
	volume(foreground)
	set_process(true)

func set_volume(value:float):
	music_vol=clampf(value,0.,1.)
	level=0 if music_vol<=0.001 else clampi(roundi(music_vol*4.),1,4)
	for i in 2:volume(i)
	apply_pause()
	if music_vol>0.001&&!ad_visible&&!suspended&&selected>=0:
		var deck:AudioStreamPlayer=engines[foreground]
		if deck.stream!=null&&!deck.playing:
			deck.play(positions[foreground])
		set_process(true)

func set_level(value:int):
	level=clampi(value,0,LEVELS.size()-1)
	set_volume(LEVELS[level])

func ad_pause(value:bool):
	ad_visible=value
	if !value:resume_playback()
	else:apply_pause()

func app_pause(value:bool):
	suspended=value
	if !value:resume_playback()
	else:apply_pause()

# Only duck briefly for heavy drifting, impacts, or hard braking in a slide; keep straight driving clear.
func driving(skid:float,braking:bool,rev:float,impact:float,dt:float):
	var d_skid=clampf((skid-.18)*1.6,0.,1.)
	var d_hit=clampf((absf(impact)-.12)*1.4,0.,1.)
	var demand=maxf(d_skid,d_hit)
	if braking&&skid>.12:demand=maxf(demand,.85)
	duck=lerpf(duck,demand,1.-exp(-dt*(28. if demand>duck else 8.5)))

func volume(i:int):
	engines[i].volume_db=gain_db+linear_to_db(maxf(.0001,mixes[i]*music_vol))

func _process(dt):
	if suspended||ad_visible||music_vol<=0.001:return
	if selected>=0&&cues[foreground]==selected:
		var fg:AudioStreamPlayer=engines[foreground]
		if fg.stream!=null:
			if fg.stream_paused:fg.stream_paused=false
			if !fg.playing:fg.play(positions[foreground])
			else:positions[foreground]=fg.get_playback_position()
	var wanted=RACE_DB-DUCK_DB*duck if racing else MENU_DB
	gain_db=lerpf(gain_db,wanted,1.-exp(-dt*(28. if wanted<gain_db else 9.0)))
	for i in 2:
		if cues[i]<0:continue
		mixes[i]=move_toward(mixes[i],1. if i==foreground else 0.,dt/FADE_SECONDS)
		volume(i)
		if mixes[i]<=0.&&i!=foreground:
			engines[i].stop()
			engines[i].stream=null
			cues[i]=-1
			positions[i]=0.

func stop():
	for i in engines.size():
		engines[i].stop()
		engines[i].stream=null
		cues[i]=-1
		mixes[i]=0.
		positions[i]=0.
	selected=-1
	racing=false
	duck=0.
	gain_db=MENU_DB
	garage_resume=0.
	set_process(false)
