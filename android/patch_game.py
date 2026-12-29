"""準備 Android 匯出設定和圖示。遊戲程式兩個平台同一份，不做任何取代。
用法：python patch_game.py <副本的 app 目錄> <版本碼>"""
import importlib.util,pathlib,re,sys
app=pathlib.Path(sys.argv[1]);code=int(sys.argv[2])
version=re.search(r'config/version="([0-9.]+)"',(app/'project.godot').read_text('utf-8'))[1]  # 版號只寫在 project.godot 一處
# 和 iPhone 用同一份清單，確認沒有測試入口、測試廣告和連線程式。
spec=importlib.util.spec_from_file_location('store',app.parent/'tools/black21/store.py');store=importlib.util.module_from_spec(spec);spec.loader.exec_module(store)
for path in [*app.glob('*.gd'),app.parent/'ios/engine.mjs']:
    for token in store.HOOKS:
        if token in path.read_text('utf-8'):raise SystemExit('不該出現在正式包 '+path.name+' '+token)
p=app/'project.godot';t=p.read_text('utf-8');a='run/main_scene="res://main.tscn"\n';assert t.count(a)==1
p.write_text(t.replace(a,a+'config/quit_on_go_back=false\n'),'utf-8',newline='\n')
preset='''[preset.0]
name="Android"
platform="Android"
runnable=true
advanced_options=true
export_filter="all_resources"
include_filter="data/catalog.json,data/cabin35.json,data/lamps.json,data/street24.json,data/street24_keelung.bin,data/street24_taipei.bin,data/quarters29.json,data/street24_quarters29.bin,audio/night/audio.json,data/response.bin,art/*.txt"
exclude_filter="motors/cars/*.glb,motors/running_gear*.glb,data/modules.json,android/*"
export_path=""
script_export_mode=2
[preset.0.options]
gradle_build/use_gradle_build=true
gradle_build/export_format=FORMAT
gradle_build/min_sdk="26"
gradle_build/target_sdk="36"
architectures/armeabi-v7a=false
architectures/arm64-v8a=true
architectures/x86=false
architectures/x86_64=false
version/code=CODE
version/name="VERSION"
package/unique_name="org.example.nightlinerush"
package/name="Nightline Rush"
package/signed=SIGNED
package/app_category=2
package/retain_data_on_uninstall=false
package/exclude_from_recents=false
package/show_in_android_tv=false
package/show_in_app_library=true
package/show_as_launcher_app=false
launcher_icons/main_192x192="res://art/android_icon.png"
launcher_icons/adaptive_foreground_432x432="res://art/android_front.png"
launcher_icons/adaptive_background_432x432="res://art/android_back.png"
screen/immersive_mode=true
screen/support_small=false
screen/support_normal=true
screen/support_large=true
screen/support_xlarge=true
user_data_backup/allow=false
permissions/vibrate=true
permissions/internet=true
permissions/access_network_state=true
'''
preset=preset.replace('VERSION',version)
aab=preset.replace('CODE',str(code)).replace('FORMAT','1').replace('SIGNED','false')
apk=preset.replace('CODE',str(code)).replace('FORMAT','0').replace('SIGNED','false').replace('preset.0','preset.1').replace('name="Android"\n','name="Android APK"\n',1)
(app/'export_presets.cfg').write_text(aab+'\n'+apk,'utf-8',newline='\n')
from PIL import Image,ImageFilter
icon=Image.open(app/'art/icon.png').convert('RGB')
icon.resize((192,192),Image.LANCZOS).save(app/'art/android_icon.png')
icon.resize((432,432),Image.LANCZOS).filter(ImageFilter.GaussianBlur(26)).save(app/'art/android_back.png')
front=Image.new('RGBA',(432,432));front.paste(icon.resize((292,292),Image.LANCZOS),(70,70));front.save(app/'art/android_front.png')
print('Android 匯出設定好了',version,code)
