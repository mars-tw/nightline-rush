# 夜線競速配樂

遊戲在本機播放四份未剪輯的 MP3，不需登入音樂服務。從「設定」進入「配樂試聽與音量」，點曲名可從頭試聽。音樂預設 75%，可單獨關閉。音效與音樂的總開關仍會影響全部聲音。

| 曲名 | 使用場景 |
|---|---|
| [Blue Hour Shift](../app/music/blue_hour_shift.mp3) | 選車、改裝、一般選單與結算 |
| [Last Lap Surge](../app/music/last_lap_surge.mp3) | 榛山、松林環道、極光谷、蘇花海崖、合歡雪嶺 |
| [Apex Pursuit](../app/music/apex_pursuit.mp3) | 基隆港、金岸、白石城、霧灣、港區高架、高雄南港區 |
| [Calculating The Apex](../app/music/calculating_the_apex.mp3) | 軒割登場、主線第 80 關與黑峰島 |

比賽依實際載入的賽道選曲，軒割劇情優先。兩首不同的音樂會交疊淡入淡出約 0.68 秒。首次進入比賽時，山道、港區和黑峰島分別從第 3、22 和 10 秒開始，讓三秒倒數接近各自主段。相同曲目繼續播放。回選單會接回原來的車庫音樂。

比賽中的音樂比選單低 2.5 dB。轉速上升、煞車、甩尾或撞擊會再降低音樂，最多 12 dB，恢復抓地後逐漸回升。廣告顯示期間暫停音樂，關閉或顯示失敗時恢復。領取獎勵和恢復播放分開處理。

## 原始檔與使用範圍

四首均於 2026 年 12 月 21 日透過 Google Gemini 網頁版「創作音樂」的 Lyria 純音樂模式生成。僅提供文字，未上傳參考歌曲、演唱錄音或第三方取樣。保留原始下載檔、[生成提示與設定](../skins/source/soundtrack.json)及[檔案摘要](../skins/manifest.json)。生成服務沒有提供分軌或工程檔，同一提示也不保證重現相同錄音。

Nightline Rush / mars-tw 對這批音樂中依法享有且可授權的著作權及相關權利，採用 [CC BY-SA 4.0](../LICENSES/CC-BY-SA-4.0.txt)。在授權適用時，可商用、重製、公開散布和改作。請保留署名與來源、附授權連結、標示修改並以相同方式分享改作。對本來就不受保護或依法可自由使用的部分，不增加限制。未主張純 AI 生成內容的排他權，也未授予任何第三方的權利。播放程式依專案的 AGPL-3.0-only 公開。

[Google 服務條款](https://policies.google.com/terms?hl=zh-TW)說明 Google 不主張擁有生成的原創內容。[Gemini 音樂說明](https://support.google.com/gemini/answer/16901237?hl=zh-Hant)提供下載和分享方式。[使用限制政策](https://policies.google.com/terms/generative-ai/use-policy?hl=zh-TW)仍要求尊重第三方權利。這些說明不保證每個輸出與現有樂曲沒有實質近似。另可參閱[台灣智慧財產局函釋](https://www.tipo.gov.tw/tw/copyright/692-105770.html)及 [Creative Commons 對生成式 AI 的說明](https://creativecommons.org/2023/08/18/understanding-cc-licenses-and-generative-ai/)。

## 重跑測試

先匯出含試用廣告的 iOS 專案，安裝所需 Node.js 套件並指定 Godot 4.7.2。測試需要音訊混音器運作，使用 Dummy 輸出即可。

```sh
node tools/check-skins.mjs --tracked
node tests/tour-fixture.mjs .cache/music
node tests/thumb-film.mjs release/ios-11/NightlineRush/dummy.swift .cache/music
godot --headless --main-pack release/ios-11/NightlineRush.pck --script "$PWD/tests/music-mix.gd" -- --showroom "$PWD/.cache/music"
```

測試會將配樂、引擎和輪胎分開量測，並記錄每首音檔解包後的 SHA-256。測試的數值來自遊戲音訊匯流排，無法代替手機揚聲器、耳機和實際持機環境的試聽。
