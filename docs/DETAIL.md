# 第十七版輪組、燈具與車漆

## 圖鑑操作

點「輪組特寫」可依序查看輪圈、頭燈、尾燈與整車。左右箭頭換車時會保留特寫。按前側、正側、後側或車尾可直接回到整車。鍵盤用 F 循環特寫、P 看彩繪原圖、空白鍵切換素色。全車試駕和生涯車庫各自沿用原有啟動檔。

## 參考與實作

- [Forza Motorsport 的車漆說明](https://support.forza.net/hc/en-us/articles/17466893801619-Forza-Motorsport-June-2023-Update) 說明了顏色、金屬顆粒和光澤對反射的影響。本專案以解析式光照分開處理色漆、細微金屬顆粒、彩繪和透明漆層，未使用實車量測資料。
- [Asphalt Legends Unite 的引擎介紹](https://asphaltlegends.com/news/asphalt-legends-unite-is-coming) 展示了動態光照、車漆反射及頭燈表現。本版用原創燈具網格、環境貼圖和隧道亮度變化表現這些效果。玩家煞車與甩尾時，尾燈本體和外圍光暈一起增亮。
- [Gran Turismo 7 的 GT Auto 手冊](https://www.gran-turismo.com/gb/gt7/manual/gtauto/02) 將輪圈、車漆與卡鉗列為不同部件。本專案分別製作輪圈、煞車碟與卡鉗。卡鉗顏色隨車型設定，輪圈保留三種既有改裝選項，原廠輪圈依車身類型搭配。

外部資料只用來研究公開的呈現方式。車輛網格與材質由 Nightline Rush / mars-tw 製作。程式採 AGPL-3.0-only，可授權造型採 CC BY-SA 4.0。延續[第十六版](PAINT.md)的 87 幅彩繪和存檔。

## 製作與驗證

- [建模原檔](../tools/coachwork.py) 與 [87 台車身規格](../skins/source/coachwork.json) 產生展示和賽道用網格。輪胎外徑 710 mm，19 吋輪圈，前後煞車碟直徑分別為 390 與 362 mm。軸距及車體碰撞資料沿用前版。五種原廠設計搭配三款可換輪圈。近距離可見胎肩切紋、胎壁字樣、鑽孔和螺帽，遠處對手改用簡化輪組。
- [輪組與燈具裝配](../app/motors/coach.gd) 負責轉向、輪軸與卡鉗。[材質](../app/motors/lacquer.gdshader) 分出橡膠、輪圈、煞車碟、燈殼、透鏡與車漆。車庫才啟用[地面反射](../app/motors/polished_floor.gdshader)和[影調調整](../app/motors/showroom.gdshader)，比賽時沿用原渲染解析度。行動裝置保留原本的抗鋸齒設定。
- 使用 Blender 5.2 在專案根目錄執行 `blender --background --factory-startup --threads 3 --python-exit-code 3 --python tools/coachwork.py`。僅重建輪組時，最後加上 `-- running_gear`。審核原檔及授權後再執行 `node tools/skin-hashes.mjs` 與 `node tools/check-skins.mjs --tracked`。Windows 建置目標為 `./tools/build.ps1 -Target Detail`。
- `node --test tests/coachwork.test.mjs` 讀取 GLB，檢查輪組尺寸、網格及車體。[改裝測試](../tests/kit-all.gd) 檢查四種輪圈設定、改裝件與卡鉗運動。[車庫驗證](../tests/body-studio.gd) 加上 `--parts` 可輸出三種特寫，截圖放在 release/detail17/images 後，執行 `node tools/coach-view.mjs` 產生離線圖鑑。若本機有 release/paint16/images，也會顯示舊版對照。影片、特寫總覽和測試紀錄另存於圖鑑同層。
- 以模擬車庫產生 `tests/body-grid.mjs` 的 `--prints` 回放，再用 `tests/body-grid.gd` 的 `--hardware` 檢查煞車、比賽畫面設定及接地。實機記憶體峰值、溫度及持續幀率須用裝置測量。
