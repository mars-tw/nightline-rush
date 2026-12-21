# 夜線競速 · Nightline Rush

從基隆港出發，駕駛日系改裝跑車和 GT 廠車挑戰山道。原創橫向 3D 賽車遊戲，包含六車競速、AI 補位、車庫、劇情、限定活動、配件和塗裝。

## 第十一版配樂

在「設定」→「配樂試聽與音量」切換四首曲目或單獨關閉音樂。進入比賽會自動切換配樂，甩尾和煞車時降低音量。配樂以 Google Gemini 的 Lyria 生成，可授權的權利採 CC BY-SA 4.0。[曲目、來源及授權範圍](docs/MUSIC.md)

## 手機操控與彎道特訓

在「設定」→「觸控設定與試按」選擇浮動控制球、固定控制球或左右點按。可更換轉向用手、調整靈敏度與按鈕大小。到「同級追逐」練習甩尾接氮氣與彎心走線。[操作與驗證方式](docs/CONTROLS.md)

## 同級追逐與賽道光影

[玩法與美術原檔](docs/SPEC.md)。進入「賽事」→「同級追逐」，即可在 12 條路線挑戰五名電腦車手。比賽統一 PI 600。原有車庫及任務的性能規則維持不變。

## 失落的三段錄音

[巡迴任務與車款資料](docs/TOUR.md) 收錄三張新地圖、12 場分支賽事、9 件配件和 3 台獎勵車。點左上角小地圖可在雷達與全程間切換。iOS 的「本機生涯」將遊戲進度留在裝置，連線對戰使用獨立的 Game Center 車庫。

## 本機試玩

安裝 Godot 4.7.2 和 Node.js 24。將 Godot 加入 PATH，或將環境變數 `GODOT` 指向可執行檔。在專案根目錄執行以下指令。

```sh
npm ci
node tools/catalog.mjs
godot --headless --path app --editor --import
node server/preview.mjs --source --tour
```

加上 `--arcade` 可用臨時車庫直接試駕三台巡迴獎勵車。電腦版用 A、D 轉向，S 煞車，空白鍵甩尾，Shift 噴氮氣。觸控版預設左手轉向、右手煞車，過彎時按住煞車甩尾，出彎可直接滑到氮氣。電腦試玩只模擬發券。

## 開發與測試

- [Godot 用戶端](app/) 包含場景、控制球、多點觸控、追車鏡頭和賽道。[伺服器](server/) 與 [iOS 端](ios/) 共用固定時間步長的比賽模擬。
- 執行 `npm test` 驗證比賽、發券與存檔。執行 `godot --headless --path app --script ../tests/touch.gd` 驗證觸控，再執行 `npm run skins` 核對造型來源。
- Windows 可用 `pwsh -File tools/build.ps1 -Target Night` 建置。iOS 匯出使用 `-Target iOS`，在 macOS 用 Xcode 開啟匯出的專案。公開版的 Apple Team ID 為 0000000000，僅供未簽章匯出。以自己的 Bundle ID、Apple Team、Game Center 和描述檔簽章。
- 本倉庫使用範例服務位址、Google 測試廣告單元及空白的 D1 設定。部署自己的後端前，請先更新 `wrangler.jsonc`、建立 D1、套用 `server/schema.sql` 並以 Wrangler 私密設定提供至少 32 字元的隨機 SIGNING_KEY。使用自己的廣告單元和回呼，確認驗證成功後才啟用 SSV_VERIFIED。請替換支援頁、隱私權、授權賣方和聯絡資料。範例設定關閉付費排位。正式帳號、憑證、簽章和玩家資料不在此處。

## 開源授權與造型投稿

程式、著色器與產生器採 [GNU AGPL 第 3 版](LICENSE)（AGPL-3.0-only）。若你修改程式並提供網路互動服務，請依授權條款第 13 條向使用者提供對應原始碼。

專案自有車體、原創圖像、貼紙、造型與塗裝資料採 [CC BY-SA 4.0](LICENSES/CC-BY-SA-4.0.txt)。署名 Nightline Rush / mars-tw，保留原作者資訊並標示修改。以權利人有權授權的部分為限。字型、引擎及其他第三方依各自授權，詳見 [來源說明](CREDITS.md)。名稱和商標不代表官方背書。

**官方收錄新造型須附可編輯原檔。** 請閱讀[投稿規則](CONTRIBUTING.md)和[造型清單](skins/manifest.json)。如有程式碼與素材混合，生成邏輯適用 AGPL，造型內容和生成的美術素材適用 CC BY-SA。

## TestFlight 試駕和廣告驗證

內測入口使用獨立的 Google 示範廣告。看完廣告取得一張測試券，使用測試券抽車後，可直接試駕抽中的車。車庫只存在於本次遊戲程序，不傳送到正式帳號。正式商店建置與測試建置分開，請勿將測試設定用於商店發行。

在 Windows 使用 PowerShell 執行以下測試。測試會啟動 Godot 畫面，請使用空的測試目錄。原生訊息由測試資料替代，實機播放須另驗。

```powershell
pwsh -File tools/build.ps1 -Target iOS -IosOutput ios-9 -TestFlight
node tools/verify-export.mjs release/ios-9 --testflight
$qa = (New-Item -ItemType Directory -Force .cache/boot).FullName
node tests/native-fixture.mjs release/ios-9/NightlineRush/dummy.swift "$qa/frames7.json"
godot --path app --audio-driver Dummy --script "$PWD/tests/launch_harness.gd" -- --view=mobile --capture-sprint "$qa"
godot --headless --path app --script ../tests/stream.gd -- "$qa/sections.json"
```

模擬器用的 Mobile playability 工作流程只接受手動執行，檢查乾淨安裝後能否載入試駕、送出控制指令並取得不同時間的比賽畫面。該工作流程不需要簽章金鑰。
