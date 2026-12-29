# Nightline Rush 21 · 第十秒

[Android 隱私權政策](https://mars-tw.github.io/nightline-rush/android-privacy.html) · [Google Play Games integration](tools/play-games/)


[八章單機戰役與建置說明](docs/BLACK21.md)

# 夜線競速 · Nightline Rush

從基隆港出發，駕駛日系改裝跑車和 GT 廠車挑戰山道。原創橫向 3D 賽車遊戲，包含六車競速、AI 補位、車庫、劇情、限定活動、配件和塗裝。

## 本機試玩

安裝 Godot 4.7.2 和 Node.js 24。將 Godot 加入 PATH，或將環境變數 `GODOT` 指向可執行檔。在專案根目錄執行以下指令。

```sh
npm ci
node tools/catalog.mjs
godot --headless --path app --editor --import
node server/preview.mjs --source --arcade
```

試車車庫使用記憶體存檔。省略 `--arcade` 可以在本機保存生涯。電腦版用 A、D 轉向，S 煞車，空白鍵甩尾，Shift 噴氮氣。觸控版預設左手轉向、右手煞車，過彎時按住煞車甩尾，出彎可直接滑到氮氣。電腦試玩只模擬發券。

## 開發與測試

- [Godot 用戶端](app/) 包含場景、控制球、多點觸控、追車鏡頭和賽道。[伺服器](server/) 與 [iOS 端](ios/) 共用固定時間步長的比賽模擬。
- 執行 `npm test` 驗證比賽、發券與存檔。設定 `GODOT` 後執行 `node tests/layout.mjs` 量每一頁的版面，再執行 `npm run skins` 核對造型來源。
- Windows 可用 `pwsh -File tools/build.ps1 -Target Arcade` 建置。iOS 匯出使用 `-Target iOS`，在 macOS 用 Xcode 開啟匯出的專案。以自己的 Bundle ID、Apple Team 和描述檔簽章。
- 本倉庫使用範例服務位址、Google 測試廣告單元及空白的 D1 設定。部署自己的後端前，請先更新 `wrangler.jsonc`、建立 D1、套用 `server/schema.sql` 並以 Wrangler 私密設定提供至少 32 字元的隨機 SIGNING_KEY。使用自己的廣告單元和回呼，確認驗證成功後才啟用 SSV_VERIFIED。請替換支援頁、隱私權、授權賣方和聯絡資料。範例設定關閉付費排位。正式帳號、憑證、簽章和玩家資料不在此處。

## 開源授權與造型投稿

程式、著色器與產生器採 [GNU AGPL 第 3 版](LICENSE)（AGPL-3.0-only）。若你修改程式並提供網路互動服務，請依授權條款第 13 條向使用者提供對應原始碼。

專案自有車體、原創圖像、貼紙、造型與塗裝資料採 [CC BY-SA 4.0](LICENSES/CC-BY-SA-4.0.txt)。署名 Nightline Rush / mars-tw，保留原作者資訊並標示修改。以權利人有權授權的部分為限。字型、引擎及其他第三方依各自授權，詳見 [來源說明](CREDITS.md)。名稱和商標不代表官方背書。

**官方收錄新造型須附可編輯原檔。** 請閱讀[投稿規則](CONTRIBUTING.md)和[造型清單](skins/manifest.json)。如有程式碼與素材混合，生成邏輯適用 AGPL，造型內容和生成的美術素材適用 CC BY-SA。
