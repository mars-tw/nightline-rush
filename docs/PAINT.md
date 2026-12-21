# 第十六版原廠彩繪

## 開始試駕

在 Windows 建置後執行 `Play-87.cmd`，所有車款都能試駕，關閉後不留進度。要繼續原有生涯請使用 `Play-Studio.cmd`。

車身圖鑑會顯示每台車的彩繪名稱。按「彩繪原圖」或 P 鍵可放大圖案，左右箭頭切換車款，再點角度或按 V 回到車身。按空白鍵可檢視素色輪廓。遊戲會從同一份圖片讀取車庫和賽道上的圖案。

車庫的「外觀改裝」會顯示原廠彩繪名稱。過去選擇墨潮、閃電、花枝、銀鱗或純色的玩家會保留原設定。只想恢復彩繪時，把「車身彩繪」切回第 1 項後儲存即可，輪圈、尾翼、拉線與車漆都會保留。原廠彩繪會隨車取得，對性能與配對沒有影響。

## 圖片與來源

在 [app/art/lacquer](../app/art/lacquer) 查看未裁切的 1254 × 1254 PNG。每張圖由上而下放四幅獨立橫幅。模型依照 [skins/source](../skins/source) 同名 JSON 中的車款識別碼、位置、名稱和焦點取用插畫。遊戲只讀取當前車輛需要的圖集。遠觀用的縮小紋理會在 Godot 匯入時建立。

| PNG 編號 | 內容 |
|---|---|
| 0 至 3 | 16 位車手的原有專屬彩繪 |
| 4 | 4 款可自行選用的通用圖案 |
| 5 至 10 | 24 台街道跑車 |
| 11 至 16 | 24 台週限定車 |
| 17 至 22 | 14 台特別車款、9 台賽季與巡迴車，最後一列為圖鑑用方格旗 |

[材質](../app/motors/film.gdshaderinc) 會依腰線、車寬及引擎蓋長度計算圖案位置。調整個別新車時，可改該列的 `focus`。兩個值代表主圖焦點相對於該列左上角的水平與垂直位置。每台車的原廠圖案都必須獨立，新增造型時須附原圖、來源、對位與授權，並更新清單和車系測試。

## 重建與檢查

編輯後先檢視異動並核對來源與授權，再重算校驗值並將新增的檔案納入版本控制。以下指令在專案根目錄執行。

```powershell
node tools/catalog.mjs
node tools/skin-hashes.mjs
node tools/check-skins.mjs --tracked
node --test tests/coachwork.test.mjs
./tools/build.ps1 -Target Paint
```

使用 Godot 4.7.2 執行 `tests/atlas.gd` 檢查圖鑑和改裝介面。`tests/body-studio.gd` 會驗證各模型實際使用的彩繪及素色模式。將其截圖存入 release/paint16/images，執行 `node tools/coach-view.mjs` 建立離線圖鑑。影片、三張車款總覽及測試紀錄另存於同一目錄。

`tests/paint-audit.gd` 讀取匯出後的圖片，將每幅畫的明暗分布取樣為 40 × 10 格，移除亮度和對比差異，再逐對檢查正向、鏡像與反相的相關性。絕對值高於 0.96 時提出警示，仍須人工檢視車門、引擎蓋和輪拱。`tests/body-grid.mjs` 與 `tests/body-grid.gd` 可使用 `--prints` 測試全車系試駕與六車回放。

程式採 AGPL-3.0-only。專案可授權的造型採 CC BY-SA 4.0，署名 Nightline Rush / mars-tw。
