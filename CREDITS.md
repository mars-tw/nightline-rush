# 素材與授權

- Godot Engine 4.7.2，Godot Engine contributors。引擎採 MIT 授權，附 [引擎授權](store/Godot-LICENSE.txt) 及 [第三方聲明](store/Godot-COPYRIGHT.txt)。
- Barlow Condensed Bold Italic 來自 Google Fonts 的 barlowcondensed，採 SIL Open Font License，詳見 [OFL](app/art/OFL.txt)。
- Noto Sans CJK TC Medium 來自 notofonts/noto-cjk，採 SIL Open Font License，詳見 [OFL](app/art/Noto-LICENSE.txt)。
- 第九版三個遠景、雪地樹木與路面材質圖集由 OpenAI 內建圖像工具產生，原始點陣圖在 app/art/terrain。skins/source 保留生成說明和場景取樣參數。可授權的圖像內容採 CC BY-SA 4.0，署名 Nightline Rush / mars-tw。這些是遊戲場景，不是實際地點攝影。
- 車庫、遠景、X-00 與軒割劇情插畫、12 組痛車圖案及圖示使用 OpenAI 內建圖像生成工具製作。工具未提供可供驗證的模型版本編號。軒割以虛構插畫形象出現，未使用本人照片。
- 第四版車身、輪圈與空力套件由專案原創，使用 Blender 5.2 的 tools/coachwork.py 建立與匯出 GLB。日系街車、GT 及 X-00 是三個車體版本，另有兩個賽道輕量模型。Godot 負責車身反射、貼紙、輪胎動畫和賽道，引擎、路面和輪胎等音效由程式合成。
- 第十一版的[四首配樂](docs/MUSIC.md)由 Google Gemini 的 Lyria 純音樂模式生成，未剪輯的 MP3 在 app/music。專案享有且能授權的權利採 CC BY-SA 4.0，署名 Nightline Rush / mars-tw。純 AI 生成的部分不主張排他權。
- 桌面連線服務使用 ws，授權見 node_modules/ws/LICENSE。其餘開發工具與版本記載於 package-lock.json。
- iOS 專案透過 Swift Package Manager 參照 Google Mobile Ads 與 UMP。正式發行前須完成適用的 SDK 聲明及使用條件核對。
- 第十三版加入三位車手的限定改裝、可換式輪圈與空力套件，造型由 Nightline Rush / mars-tw 製作。可編輯的幾何原檔在 tools/coachwork.py，車手配置在 tools/rivals.mjs。新賽道沿用原有全景與材質。可授權的造型採 CC BY-SA 4.0。
- 第十四版車手列傳新增 16 組限定改裝車，沿用原有六種基礎車身。Nightline Rush / mars-tw 製作的可授權造型採 CC BY-SA 4.0。改裝與配色資料在 tools/chronicles.mjs，幾何原檔在 tools/coachwork.py。
- [第十五版](docs/COACHWORK.md) 的 87 種車身由 Nightline Rush / mars-tw 製作，車身原檔為 skins/source/coachwork.json 和 tools/coachwork.py。16 款車手彩繪與 4 款通用彩繪使用 OpenAI 內建圖像生成工具，工具未提供可驗證的模型版本。原始 PNG 在 app/art/lacquer，構圖和生成說明在 skins/source/panel0.json 至 panel4.json。可授權造型採 CC BY-SA 4.0，署名 Nightline Rush / mars-tw。
- [第十六版彩繪](docs/PAINT.md) 新增 71 幅車身插畫與一幅圖鑑用方格旗，由 OpenAI 內建圖像生成工具產生，工具未提供可驗證的模型版本。Nightline Rush / mars-tw 製作車款配置、材質及遊戲實作。PNG 原檔在 app/art/lacquer/panel5.png 至 panel22.png，構圖說明、車款與對位資料在 skins/source 同名 JSON。可授權的造型採 CC BY-SA 4.0。
- [第十七版](docs/DETAIL.md) 的輪胎、輪圈、燈具、卡鉗與車漆效果由 Nightline Rush / mars-tw 製作。幾何原檔在 tools/coachwork.py，材質原檔在 app/motors。沿用既有 87 幅原廠彩繪。可授權的新增造型採 CC BY-SA 4.0。
- [車輛素材庫 18](docs/FLEET.md) 由 Nightline Rush / mars-tw 製作，沿用原創車身、輪組與彩繪。GPUtw.ai 提供雲端算力，環境遮光使用自製 CUDA 程式，預覽使用 Blender Cycles 算圖。幾何、遮光與可授權插畫採 CC BY-SA 4.0，程式採 AGPL-3.0-only。
- [第十九版模組工坊](docs/MODULES.md) 的白模、選配定位、車漆與接地查表由 Nightline Rush / mars-tw 製作，使用 GPUtw.ai 的 NVIDIA RTX 5090 與 Blender Cycles。製作程式和可編輯配置位於 tools/modules、app/data/modules.json 和 skins/source。白模與可授權預覽採 CC BY-SA 4.0，程式採 AGPL-3.0-only。
- 24 版的基隆與台北街屋、12 台主力車車尾、氮氣火焰與輪框（app/street24、app/motors/tail24）由 Nightline Rush / mars-tw 製作。基隆外牆、店面、招牌、天空、火焰、Kestrel R 車尾與台北玻璃帷幕／現代住商外牆及 15 塊台北招牌（含基隆替換招牌潮伯滷肉飯）的底圖由 Google Gemini 與 Flow 的圖像模型產生，再自行裁切、修圖、排版和建模，模型與其餘 11 台主力車車尾（c02 至 c10、boss5、zero）、台北現代店面及無標誌高架橋以 Blender 5.2 Cycles 製作與算圖。輪框圖由專案自己的輪框模型算圖。所有招牌店名均為虛構並查核商業登記。車庫、軒割插畫、港口全景和台北夜空裡的高塔均為自己設計的雙片塔／單片塔造型。每個檔的做法列在 skins/source/street24.json。純 AI 生成的部分不主張排他權。
- 24 版的 45 種音效（app/audio/night，119 個檔）由 Nightline Rush / mars-tw 疊合而成，來源有三種：實錄、AI 產生的聲音、自製合成音。實錄是 Kenney（kenney.nl）的 Impact Sounds、Sci-Fi Sounds、UI Pack 共 48 個，以及 Joseph SARDIN（BigSoundBank.com）0154、0187、0189、0291、0303、0495、0616、1290、1295、1296、1524、1526、1714、1771、1776、2358、2369、2987 共 18 個，都是 CC0 公眾領域。AI 原檔 31 個由 EzAudio s3_xl 產生（程式與權重 MIT），用在 13 種音效，包含高轉引擎、頂級車引擎、甩尾、煞車、重撞和會車。每個聲音用了哪些原檔、AI 的描述文字，都列在 skins/source/sounds.json。純 AI 生成的部分不主張排他權。
- 1.0.1 的導覽圖示、碳纖面板、出發鍵、雨和車燈眩光由 Nightline Rush / mars-tw 製作，用 Blender 5.2 的 Cycles 以處理器算圖，腳本是 tools/ui/render.py。車頭與輪圈圖示直接使用遊戲自己的車模。首頁出發卡的 18 張底圖是遊戲內賽道的實景，做法在 tools/ui/cards.py。

- 29 版的白石城、港區與大阪街景、山林岩叢及四段天空使用 OpenAI 圖像生成工具製作底圖。街屋依立面量測窗框、雨棚及外梯位置，以 Blender 編製各級模型，沿用本作橋梁及吊車。其餘 83 台車尾依原車定位點調整既有配件，使用原有尾部圖集。選車、結算與抽卡沿用本作授權音效。素材索引見 skins/source/landscape29.json、quarters29.py、trim29.py。可授權的重製與組合部分依 CC BY-SA 4.0 提供，純生成素材不主張排他權。

- 30 版的車手表情、痛貼與雪花紋理由 OpenAI 內建影像工具生成。角色設定、構圖與圖集分區見 skins/source/paddock30.json。車身塗裝沿用本作車漆材質，依車型調整圖案。改裝配件以 Blender 5.2 製作，重建檔在 skins/source/kit30.py。可授權的編排和模型依 CC BY-SA 4.0 提供，純生成素材不主張排他權。

## Black Apex / Second Ten (21)

Original additional body profiles, geometry, sockets, six mechanical assemblies, eight wrap paintings and sixteen character expression sets by Nightline Rush / mars-tw. CC BY-SA 4.0. The six original texture sheets were generated using OpenAI image generation. Source PNGs, prompts and layout metadata are supplied with the artwork. See docs/BLACK21.md for the rebuild sequence and skins/manifest.json for individual source paths. No third-party vehicle body or character assets are required by this chapter.

### Night market items

Original AI-generated item, pickup and road-effect atlas, Nightline Rush / mars-tw, CC BY-SA 4.0. The PNG master is in app/art/items32/night_market.png.

## 1.1.0（35）

- 十八處賽道主景與兩套路旁景物由 OpenAI 內建影像工具產生。原始提示詞與圖集分區在 skins/source/landmark35.json。分層投影與配置由 Nightline Rush / mars-tw 製作，可授權部分採 CC BY-SA 4.0，純生成素材不主張排他權。
- Nightline Rush / mars-tw 以 Blender 5.2 重製本作 c12 的座椅、方向盤與燈具。座艙模型與車型定位資料的來源為 skins/source/cabin35.py，模型採 CC BY-SA 4.0。
- 換檔、排氣、煙霧與火花沿用本作原有音效及材質。播放時機、音高、攝影機彈簧與粒子運動由本作控制。

## 1.1.0（36）

- 六款駕駛座艙、十八款地區路燈、柏油路面與雨珠法線貼圖由 OpenAI 內建影像工具產生。原圖說明與提示詞見 skins/source/cabin36.json、skins/source/road36.json、skins/source/beads36.json。
- Nightline Rush / mars-tw 製作車款分配、動態儀表、座艙視角、分區燈具與濕地光影。車漆反射使用本作既有的沿街建築與各地天際線。可授權的美術內容採 CC BY-SA 4.0，純生成素材不主張排他權。

## 1.1.0（37）

- 後照鏡框、雨刷連桿和膠條，以及 36 處地景、看台、直升機與煙火逐格圖集，共十張透明圖，由 OpenAI 內建影像工具產生。工具未回傳模型識別碼。素材與製作說明見 skins/source/cabin37.json 和 skins/source/scenery37.json。
- Nightline Rush / mars-tw 製作座艙後視攝影機、掃水效果、沿線配置與演出。錦標賽沿用本作賽道和車輛圖鑑照片。對手車使用既有車隊、專屬彩繪和改裝套件。可授權的美術內容採 CC BY-SA 4.0，純生成素材不主張排他權。
