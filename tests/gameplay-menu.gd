# SPDX-License-Identifier: AGPL-3.0-only
# Exercise the public UI and dictionary without starting a race or saving player data.
extends SceneTree

const Words = preload("res://world_locale.gd")
const Kit = preload("res://kit.gd")

class Selector extends "res://menu.gd":
	var opened = ""
	func free_run(sprint=false):
		opened = "play6" if sprint else free_id

var m = {}
var errors = []
var taps = 0
var ui = Control.new()
var UI = preload("res://art/Noto.otf")

func l(values):
	return Words.pair(values)

func latin(text):
	return str(text)

func press(callback, _button):
	callback.call()

func tapped():
	taps += 1

func check(ok, message):
	if not ok:
		errors.append(message)

func _initialize():
	call_deferred("run")

func run():
	var menu = Selector.new()
	menu.g = self
	var catalog = JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
	var missions = {}
	for entry in catalog.missions:
		missions[entry.id] = entry
	var labels = [
		["六車競速", "同級追逐", "道具賽", "計時賽"],
		["Six-car race", "Equal cars", "Items", "Time trial"],
		["6台レース", "同クラス対戦", "アイテム戦", "タイムアタック"],
		["6대 레이스", "동급 대결", "아이템전", "타임 어택"],
		["六车竞速", "同级追逐", "道具赛", "计时赛"],
	]
	var ids = ["play0", "play5", "play3", "play4"]
	for locale in Words.CODES.size():
		Words.resolve(Words.CODES[locale], "en-US")
		for i in ids.size():
			m = missions[ids[i]]
			check(menu.race_title(m) == labels[locale][i], "title " + ids[i])
			menu.free_id = "other"
			menu.change_track()
			check(menu.opened == ids[i] and m.id == ids[i], "track " + ids[i])
	m = missions.play6
	menu.change_track()
	check(menu.opened == "play6", "sprint")
	check(menu.race_title(missions.m01) == l(missions.m01.title), "story title")
	check(Words.text("前方匯入主線","Merge") == "前方汇入主线", "road sign")
	check(Words.text("用配件券（%d 張）","Use parts") % 6 == "用配件券（6 张）", "voucher count")

	# The headless window can start at 64x64, below the second button.
	root.size = Vector2i(667, 375)
	ui.size = Vector2(root.size)
	root.add_child(ui)
	var kit = Kit.new()
	kit.g = self
	var skip = kit.place("Skip",tapped,Rect2(0,0,66,kit.HIT),"quiet",15)
	var preview = kit.key(ui,"Preview driver wraps",tapped,"on",15)
	preview.position = Vector2(0,56)
	preview.size = Vector2(300,kit.HIT)
	await process_frame
	for button in [skip,preview]:
		var rect = button.get_global_rect()
		check(rect.size.x >= 48 and rect.size.y >= 48, "target size")
		var corner = rect.position + Vector2(1,rect.size.y - 2)
		check(root.get_visible_rect().has_point(corner), "outside fixture " + button.text)
		var hover = InputEventMouseMotion.new()
		hover.position = corner
		hover.global_position = corner
		root.push_input(hover, true)
		await process_frame
		var before = taps
		for down in [true,false]:
			var event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			event.position = corner
			event.global_position = corner
			root.push_input(event,true)
			await process_frame
		check(taps == before + 1, "edge press %s at %s, viewport %s" % [button.text,corner,root.size])
	ui.queue_free()
	if not errors.is_empty():
		printerr(errors)
		quit(1)
		return
	print("MENU_OK 20 titles and track selections, sprint, story, briefing and both button edges")
	quit(0)
