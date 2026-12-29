"""把橋接程式、運算核心與 WebView 設定放進 Godot 官方 Android 範本。
用法：python overlay.py <app 目錄> <android_source.zip>"""
import pathlib,sys,zipfile,shutil
APP='ca-app-pub-3940256099942544~3347511713';UNIT='ca-app-pub-3940256099942544/5224354917'  # Google Android test identifiers
app,src=pathlib.Path(sys.argv[1]),pathlib.Path(sys.argv[2]);here=pathlib.Path(__file__).parent;probe=False
build=app/'android/build'
if build.exists():shutil.rmtree(build)
build.mkdir(parents=True)
with zipfile.ZipFile(src) as z:
    for n in z.namelist():
        if '..' in n or n.startswith('/'):raise SystemExit('範本路徑異常 '+n)
    z.extractall(build)
(app/'android/.build_version').write_text('4.7.2.stable\n');(build/'.gdignore').write_text('')
java=build/'src/main/java/com/godot/game';shutil.copyfile(here/'NightlineBridge.java',java/'NightlineBridge.java')
(build/'res/raw').mkdir(exist_ok=True);shutil.copyfile(here/'nightline_engine.js',build/'res/raw/nightline_engine.js')
(build/'res/values').mkdir(exist_ok=True);(build/'res/values/nightline.xml').write_text(f'<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <bool name="nightline_frame_probe">{str(probe).lower()}</bool>\n    <string name="nightline_ad_unit" translatable="false">{UNIT}</string>\n</resources>\n','utf-8')
def edit(path,pairs):
    t=path.read_text('utf-8')
    for a,b in pairs:
        if t.count(a)!=1:raise SystemExit(f'{path.name}: {t.count(a)} 處符合 {a[:60]}')
        t=t.replace(a,b)
    path.write_text(t,'utf-8',newline='\n')
edit(java/'GodotApp.java',[
 ('	private final Runnable updateWindowAppearance','	private NightlineBridge nightline;\n\n	private final Runnable updateWindowAppearance'),
 ('		super.onCreate(savedInstanceState);\n','		nightline = new NightlineBridge(this);\n		super.onCreate(savedInstanceState);\n'),
 ('		super.onResume();\n		updateWindowAppearance.run();\n	}\n','		super.onResume();\n		updateWindowAppearance.run();\n		nightline.resume();\n	}\n\n	@Override\n	public void onPause() {\n		nightline.pause();\n		super.onPause();\n	}\n\n	@Override\n	public void onDestroy() {\n		nightline.destroy();\n		super.onDestroy();\n	}\n'),
 ('	protected boolean isPiPEnabled() {\n		return true;','	protected boolean isPiPEnabled() {\n		return false;')])
# Keep Godot's own provider intact. Only this separate authority exposes shots35/.
(java/'NightlinePhotos.java').write_text('package com.godot.game;\npublic final class NightlinePhotos extends androidx.core.content.FileProvider {}\n','utf-8')
(build/'res/xml').mkdir(exist_ok=True)
(build/'res/xml/nightline_shots.xml').write_text('<paths><files-path name="photos" path="shots35/" /></paths>', 'utf-8')
edit(build/'src/main/AndroidManifest.xml',[
 ('    </application>', '        <provider android:name="com.godot.game.NightlinePhotos" android:authorities="${applicationId}.shots35" android:exported="false" android:grantUriPermissions="true"><meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/nightline_shots" /></provider>\n    </application>'),
 ('            android:supportsPictureInPicture="true"\n','            android:supportsPictureInPicture="false"\n'),
 ('        <profileable','        <!-- WebView 只執行隨 App 附上的比賽運算。關閉使用統計與安全瀏覽連線。 -->\n        <meta-data android:name="android.webkit.WebView.MetricsOptOut" android:value="true" />\n        <meta-data android:name="android.webkit.WebView.EnableSafeBrowsing" android:value="false" />\n        <!-- 玩家按下看廣告後才啟動 AdMob。 -->\n        <meta-data android:name="com.google.android.gms.ads.APPLICATION_ID" android:value="'+APP+'" />\n        <meta-data android:name="com.google.android.gms.ads.DELAY_APP_MEASUREMENT_INIT" android:value="true" />\n        <profileable')])
m=build/'src/main/AndroidManifest.xml';t=m.read_text('utf-8');k=t.index('    <application');assert 'xmlns:tools=' in t
t=t[:k]+''.join(f'    <uses-permission android:name="{x}" tools:node="remove" />\n' for x in ('com.google.android.gms.permission.AD_ID','android.permission.ACCESS_ADSERVICES_AD_ID','android.permission.ACCESS_ADSERVICES_ATTRIBUTION','android.permission.ACCESS_ADSERVICES_TOPICS'))+'\n'+t[k:];m.write_text(t,'utf-8',newline='\n')
g=build/'build.gradle';t=g.read_text('utf-8');k=t.index('dependencies {')+len('dependencies {')
g.write_text(t[:k]+'\n    implementation "com.google.android.gms:play-services-ads:25.4.0"\n    implementation "com.google.android.ump:user-messaging-platform:4.0.0"'+t[k:],'utf-8',newline='\n')
print('Android sample host ready')
