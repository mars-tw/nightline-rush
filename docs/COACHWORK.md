# 第十五版車身與彩繪

> 以下保留第十五版的資產配置。第十六版已替全部 87 台車配置專屬彩繪，現行建置指令和檔案位置請見[第十六版彩繪](PAINT.md)。

## 試駕

- Windows 電腦版完成建置後，從專案根目錄開啟 `Play-87.cmd`。試駕車庫暫時開放全 87 台，關閉後不保留進度。先選「選車試駕」，再按「開始試駕」。
- 要繼續原來的車手生涯，開啟 `Play-Studio.cmd`。在「車身圖鑑」可預覽未取得的車，限定車可直接進入對應的車手列傳。
- 在圖鑑拖曳旋轉、點箭頭換車、切換前側、正側、後側與車尾。鍵盤可用方向鍵、Tab、V 和空白鍵。按「素色看車身」會統一車漆和輪圈，隱藏彩繪、拉線、車號和可換尾翼，方便比較輪拱、車頂與車體比例。
- 在「外觀改裝」切換「車身彩繪」並按「儲存外觀」。可選原廠、墨潮、閃電、花枝、銀鱗和純色。各車分開存檔。改裝彩繪不影響性能或難度。

## 造型原檔

每台車在 [車體規格](../skins/source/coachwork.json) 都有獨立的車身尺寸、車艙位置、前後懸、曲面及造型設定。共用的 [建模程式](../tools/coachwork.py) 在 [cars](../app/motors/cars) 產生 87 個 GLB。每個檔案有展示用及賽道用車身，另有共用輪組。碰撞計算採用車寬、前懸、後懸與軸距，舊版對戰沿用原有設定。

[彩繪](../app/art/lacquer) 有五張 1254 × 1254 的 PNG 原檔。每張由上而下分四列，構圖及生成說明保存在 [skins/source](../skins/source) 的 panel0.json 到 panel4.json。前四張是車手專屬圖案，第五張提供其餘 71 台車可按車色調整的通用圖案。[材質](../app/motors/film.gdshaderinc) 依各車的軸距、腰線、車寬和引擎蓋長度映射圖案，再疊上車漆反光。

| 原圖 | 第 1 列 | 第 2 列 | 第 3 列 | 第 4 列 |
|---|---|---|---|---|
| [0](../app/art/lacquer/panel0.png) | 19 白鷺逐潮 | 86 赤隼 | 23 金夜狼 | 42 雪豹 |
| [1](../app/art/lacquer/panel1.png) | 08 銅角野牛 | 50 緋紅木蘭 | 77 機械黃蜂 | 33 浪裡金鯉 |
| [2](../app/art/lacquer/panel2.png) | 90 霓虹黑豹 | 28 冰羽雪鴞 | 05 王冠金獅 | 11 九尾白狐 |
| [3](../app/art/lacquer/panel3.png) | 66 焰羽鳳凰 | 13 雲海白魟 | 07 碧鱗翠蛇 | 000 御金龍 |
| [4](../app/art/lacquer/panel4.png) | 墨潮 | 閃電 | 花枝 | 銀鱗 |

## 重建與檢查

安裝專案依賴，使用 Blender 5.2、Godot 4.7.2 及對應的匯出模板。從專案根目錄執行。只重建某台車時，可在 Blender 指令最後加上 `-- legend15`。確認新增造型來源、授權與清單後，才更新雜湊值。將新原檔和生成檔加入版本控制後執行追蹤檢查。

```powershell
blender --background --factory-startup --threads 4 --python-exit-code 3 --python tools/coachwork.py
node tools/catalog.mjs
node tools/skin-hashes.mjs
node tools/check-skins.mjs --tracked
node --test tests/coachwork.test.mjs
./tools/build.ps1 -Target Studio
```

[造型測試](../tests/coachwork.test.mjs) 分開讀取兩種精度的車體頂點，檢查車身、輪軸、貼圖、外觀存檔及碰撞。圖鑑操作測試在 tests/atlas.gd。tests/body-studio.gd 可輸出車庫畫面，存入 release/coach15/images 後執行 `node tools/coach-view.mjs` 建立離線圖鑑。影片及驗證紀錄另存於同一資料夾。

程式採 AGPL-3.0-only。專案可授權的造型採 CC BY-SA 4.0，署名 Nightline Rush / mars-tw。
