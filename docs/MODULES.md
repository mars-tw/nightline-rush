# 夜線競速　第十九版白模工坊

遊戲中，車庫和外觀改裝載入 Showroom，比賽的玩家和對手都載入 Race。兩種車殼使用第十八版各車款的幾何與遮光資料。痛貼改由車漆材質投影到車身表面，能與車漆、拉線、原廠彩繪分開更換。

## 快速換件

1. 解壓縮後開啟 index.html，選車並設定輪圈、尾翼、下空力件與拉線。畫面顯示雲端算出的原廠白模，選項會寫入組裝單。
2. 下載組裝單，把 JSON 拖到同資料夾的 Build.cmd。電腦需有 Python 3.10 以上。工具會在組裝單旁產生一個可再編輯的 GLB，不會啟動遊戲或連網。
3. 也可以執行 `python compose.py . Examples/exploded_c01.json Sample.glb`。將 exploded 改成 false 可組回整車。使用其他車款的尾翼時，工具會按接合位置和寬度調整，落差過大會提示另做支架。裝上後仍要檢查支架、擋風玻璃、尾門和燈具的間隙。

## 素材配置

| 目錄 | 內容 |
|---|---|
| Built | 87 台已組裝的原廠白模 |
| Showroom、Race | 各 87 個獨立車身，保留軸心與定位點 |
| Parts | 每台 4 個尾翼、2 套下空力件、3 款拉線。共 783 個可換件 |
| Hardware | 8 款輪圈、4 個車輪總成和 1 個卡鉗 |
| Plans | 87 份對位資料，含零件尺寸、裝配原點和貼紙範圍 |
| Preview | 87 張原廠白模與 4 張跨車尾翼的拆件圖 |
| Examples | 4 份可重組的配置及對應拆件模型 |

所有模型以公尺為單位，Y 軸向上，車頭朝負 Z。Wing、Aero、Stripe 依組裝單的編號套用。各零件檔的原點在本身的安裝位置，照 Plans 中的 origin 放置。跨車安裝支援尾翼。側裙、擴散器和拉線貼合特定車身，應沿用相符的車款代碼。換輪圈不會改變遊戲碰撞和輪胎外徑。

痛貼的定位資料放在 decalZones。Bonnet 是引擎蓋，Door 和 DoorL 是兩側車門，Canopy 是車頂，Trunk 是後艙蓋。白模保留定位點，遊戲的「痛車工坊」可調整圖案、鏡像、位置、角度、大小與透明度。遊戲裡雙側車門共用同一張貼紙。白模工坊用於幾何原型，匯出的配置不會直接寫入玩家存檔或解鎖車款。

## 原始製程與授權

製程從第十八版素材庫取得 Showroom、Race 目錄及 library.json，從原始建模目錄取得 cars、running_gear.glb 和 running_gear_run.glb。執行 `python tools/modules/assemble_library.py input output` 會輸出模組及已組裝白模，兩個精度的裸車殼在 output/platform 對應的類別目錄。重新建立車漆和接地查表時，用支援的 NVIDIA CUDA 工具組編譯 tools/modules/response.cu，執行時在目前路徑預先建立 out 目錄。查表的四個通道依序為清漆反射係數、偏移量、胎面陰影與受力接觸半長。光照與輪胎壓縮為即時視覺近似。

Nightline Rush / mars-tw 製作。可授權模型與預覽採 CC BY-SA 4.0，程式採 AGPL-3.0-only。相關條款在 LICENSES。
