# 夜線競速 · Nightline Rush

開著剛交到你手上的跑車，從基隆港的第一個彎，一路追到台北高架橋下。

![夜線競速，雨後的基隆港](ios/launch.jpg)

## 下載

[下載 Android 安裝檔](https://github.com/mars-tw/nightline-rush/releases/download/v1.1.3-open.42/nightline-rush-1.1.3-42.apk) · [遊戲介紹](https://mars-tw.github.io/nightline-rush/) · iPhone 版審查中

Android 8.0 以上，使用 64 位元 ARM 處理器。已安裝上一版的玩家可以直接更新，請保留原 App。請在手機下載 APK，依裝置提示完成安裝。這份開源版使用獨立的套件名稱和測試簽章，與商店版分開保存進度。換手機前可到「設定」複製備份碼，換到新的手機再貼上。

## 手機畫面

| 台北高架 | 基隆港 |
| --- | --- |
| ![高架橋下追上前車](docs/screens/taipei.webp) | ![夜雨裡駛過貨櫃吊臂](docs/screens/keelung.webp) |
| 車庫彩繪 | 雪地長直線 |
| ![車庫裡的專屬彩繪](docs/screens/wrap.webp) | ![雪松上方的極光](docs/screens/snow.webp) |

## 今晚想怎麼跑？

- **第一次開車**　車子會自動加速。用左手轉向，進彎前按住煞車甩尾，出彎滑到氮氣。熟悉操作後可以略過提示。
- **和上次的自己比**　主線和一般自由賽會記下最長的連續無碰撞距離，下次回到相同賽道再挑戰。
- **跑完三站看總分**　完成四場新手賽後，在「飆車世界」選「山海錦標賽」，從基隆港跑上阿里山，最後在台北決勝。
- **把車改成你喜歡的樣子**　到車庫挑塗裝，換上不同輪圈，試駕後再決定要不要換零件。

單人賽離線就能玩。設定裡可以跟隨手機語言，也可以選繁體中文、English、日本語、한국어 或簡體中文。你可以隨時選擇要不要看獎勵廣告。開源版只用測試廣告，沒有內購。[查看更新紀錄](CHANGELOG.md)

## 自己編譯

兩個平台共用 Godot 4.7.2 與同版匯出範本、Node.js 24、Python 3.11 以上。先在專案根目錄執行以下指令。

~~~sh
npm ci
node tools/catalog.mjs
~~~

### Android

安裝 JDK 17、Android SDK 36、對應的 Build Tools 及 Pillow。在 Godot 的編輯器設定指定 Java SDK 和 Android SDK，再設定 `GODOT` 與 `ANDROID_SOURCE`，分別指向 Godot 執行檔和 4.7.2 範本內的 `android_source.zip`。

~~~sh
python -m pip install Pillow
python android/build.py ../nightline-build --template "$ANDROID_SOURCE" --godot "$GODOT"
~~~

使用新的工作目錄。輸出為 `NightlineRush-unsigned.apk`，安裝前請用 Android SDK 的 `zipalign` 與 `apksigner` 對齊並以自己的金鑰簽署。開源 APK 使用 `org.example.nightlinerush`。預設保留 [Google Play Games 整合](tools/play-games/)，停用網路登入、成就、排行榜和雲端備份。若要自行啟用，請使用自己核准的 Play Games 設定和簽章，並確認套件名稱一致。

### iPhone 和 iPad

在 macOS 安裝 Xcode 與 iOS 匯出範本。在新的工作副本執行以下指令，將 `GODOT` 指向 Godot 執行檔。

~~~sh
mkdir -p release/ios
"$GODOT" --headless --path app --editor --import
"$GODOT" --headless --path app --export-release iOS ../release/ios/NightlineRush.xcodeproj
node tools/native.mjs
~~~

開啟 `release/ios/NightlineRush.xcodeproj`，讓 Xcode 解析原生套件，換成自己的 Bundle ID、開發團隊與簽章。裝置需要 iOS 16.0 以上及 A12 以上晶片。預設的服務位址與廣告設定只供範例使用。

## 授權與支援

程式、著色器和產生工具採 [AGPL-3.0-only](LICENSE)。專案有權授權的自有車體、美術、貼紙和塗裝採 [CC BY-SA 4.0](LICENSES/CC-BY-SA-4.0.txt)，署名 Nightline Rush / mars-tw，改作時請標示變更。字型、引擎及其他第三方內容依[來源與授權](CREDITS.md)說明。造型投稿請附可編輯原檔，詳見[投稿規則](CONTRIBUTING.md)與[造型清單](skins/manifest.json)。

[Android 隱私權政策](https://mars-tw.github.io/nightline-rush/android-privacy.html) · [遊戲支援](https://mars-tw.github.io/nightline-rush/support/) · [回報問題](https://github.com/mars-tw/nightline-rush/issues)
