extends RefCounted
## 只讀取介面和對話文字。存檔、劇情進度、獎勵與伺服器協定維持原來的識別碼。
const DATA = preload("res://world_words.gd")
const FILE := "user://lang.txt"
const CODES := ["zh-Hant","en","ja","ko","zh-Hans"]
const NAMES := ["繁體中文","English","日本語","한국어","简体中文"]
const DEVICE := ["跟隨手機","Device","端末に合わせる","기기 설정","跟随手机"]
const TITLE := ["語言","Language","言語","언어","语言"]
static var choice := -1
static var current := 0

static func detect(language:String) -> int:
	var parts:=language.strip_edges().to_lower().replace("_","-").split("-")
	match parts[0]:
		"zh":
			if "hant" in parts:return 0
			if "hans" in parts or "cn" in parts or "sg" in parts or "my" in parts:return 4
			return 0
		"ja":return 2
		"ko":return 3
		_:return 1

static func resolve(saved:String, device:String) -> int:
	var stored:=saved.strip_edges()
	# 舊版只存 0 或 1。新選項存語言代碼，無效值回到裝置語言。
	choice=int(stored) if stored in ["0","1"] else CODES.find(stored)
	current=detect(device) if choice<0 else choice
	return int(current==1)

static func startup() -> int:
	var saved:=FileAccess.get_file_as_string(FILE) if FileAccess.file_exists(FILE) else ""
	return resolve(saved, OS.get_locale())

static func select_language(index:int) -> int:
	var value:String=CODES[index] if index>=0 and index<CODES.size() else "auto"
	var file=FileAccess.open(FILE,FileAccess.WRITE)
	if file:
		file.store_string(value)
		file.close()
	return resolve(value, OS.get_locale())

static func text(zh, en, english=false) -> String:
	if current==1 or (current==0 and english):return str(en)
	var key:=str(zh)
	if current==0:return key
	var row=DATA.WORDS.get(key)
	if row!=null and row[current-2]!="":return row[current-2]
	if current==4:
		var converted:=""
		for ch in key:converted+=DATA.CHARACTERS.get(ch,ch)
		return converted
	return str(en)

static func pair(values, english=false) -> String:
	return text(values[0],values[1],english)
