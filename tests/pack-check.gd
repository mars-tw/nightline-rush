extends SceneTree
# 直接載入要交出去的安裝包內容：每支程式都能用、測試用的東西不在裡面、資料版本對。
# godot --headless --main-pack <pck> --script <這支>   或   --path <解開的 assets 資料夾>
const BANNED=["beta_open","beta_draw_busy","device_lab","sim_shots","qa_start","qa_more","run_movie","lab_driver","lab_readout","sim_capture","arcade_test"]
func walk(dir,out):
	for f in DirAccess.get_files_at(dir):out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):walk(dir.path_join(d),out)
func _initialize():
	var files=[];walk("res://",files);var bad=[]
	var scripts=files.filter(func(f):return f.get_extension() in ["gd","gdc"])
	for f in scripts:
		var s=load(f.trim_suffix("c") if f.ends_with(".gdc") else f)
		if !s||!s.can_instantiate():bad.append("載不進來 "+f)
	var main=load("res://main.gd");var names=[]
	for x in main.get_script_method_list()+main.get_script_property_list():names.append(x.name)
	for n in BANNED:if n in names:bad.append("測試用的還在 "+n)
	for need in ["flush_outbox","save_again","pause_race","resume_race","go_race","next_up","teach","press"]:if need not in names:bad.append("少了這版的修正 "+need)
	var menu=load("res://menu.gd");var pages=menu.get_script_method_list().map(func(x):return x.name)
	for need in ["erase_page","copy_code","ask_restore","free_run","route"]:if need not in pages:bad.append("少了頁面 "+need)
	for f in files:if f.contains("shot")&&!f.contains("Showroom")||f.contains("ads_check")||f.contains("play-shell")||f.contains("lab.")||f.ends_with("modules.json"):bad.append("不該有的檔案 "+f)
	var c=JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
	if !FileAccess.file_exists("res://data/lamps.json"):bad.append("少了頭燈位置")
	for i in c.places.size():if !ResourceLoader.exists("res://art/start/%d.jpg"%i):bad.append("少了賽道實景 %d"%i)
	for n in ["home","races","garage","draws","tasks"]:
		for on in ["","_on"]:if !ResourceLoader.exists("res://art/ui/icon_"+n+on+".png"):bad.append("少了圖示 "+n+on)
	var cars=0
	for id in c.cars:
		for tier in ["Race","Parts","Showroom"]:
			if !ResourceLoader.exists("res://motors/platform/%s/%s.glb"%[tier,id]):bad.append("少了車 "+tier+"/"+id)
		cars+=1
	print("檔案 ",files.size(),"  程式 ",scripts.size(),"  車 ",cars,"  關卡 ",c.missions.size(),"  版號 ",ProjectSettings.get_setting("application/config/version"),"  斷行資料 ",TextServerManager.get_primary_interface().load_support_data("res://icudt_godot.dat") if FileAccess.file_exists("res://icudt_godot.dat") else "另存")
	print("安裝包內容 ","全過" if bad.is_empty() else bad);quit(1 if bad.size() else 0)
