# 車手挑戰賽與外觀改裝

從首頁或「賽事」進入「車手挑戰賽」。三區都可從資格賽開始，先進前三名才能參加該區決賽。每場六車、統一 PI 600。車手風格和路況會影響走線，玩家看過幾次廣告不影響難度。

| 車手 | 路線 | 決賽首勝入庫 |
|---|---|---|
| 林曜 86 | 澎湖・風弦跨海橋 | Breakwater RS |
| 星野凜 42 | 阿里山・雲杉林道 | Hinomori 4R |
| Selena 07 | 台北・午夜環線 | Viper GT-X |

資格賽首度達標會額外獲得 1,400 CR，決賽首次奪冠加發 3,600 CR 和該位車手的限定車。重跑仍有一般完賽獎勵。限定車沿用巡迴車的三種基礎車身，有獨立車號、外觀和性能設定，無法從任何卡池抽到。

在「車庫」選一台持有的車，按「外觀改裝」。拖曳旋轉車身，用箭頭更換車漆、輪圈、尾翼、下空力套件和拉線，再按「儲存外觀」。每台車各自保存。取消會放棄預覽，按「還原原廠」可預覽原配，再儲存才會生效。原有性能配件與痛車貼紙分開保存。

## 碰撞

每 50 毫秒沿賽道的縱向和橫向檢查兩車在這段時間內是否相交。追撞時依相對速度減速並推動前車，側擦會把車身往兩側推開。碰到護欄則沿用反彈和減速。兩車持續接觸時不會每一格都扣碰撞次數。此模型使用簡化車體範圍，沒有車身凹陷或永久維修費。

## 試玩與驗證

Windows 建置使用 `tools/build.ps1 -Target Rivals`。執行 `Play-Rivals.cmd` 進入本機生涯，可沿用巡迴存檔。`Play-Rivals-Arcade.cmd` 使用臨時車庫，關閉後不存檔。新車與改裝資料透過 `series=1` 辨識，新舊比賽使用各自的碰撞演算與配對群組。連線資料須搭配相容的伺服器。本機生涯與 Game Center 的存檔分開。

車體、輪圈、尾翼、下空力套件與拉線的幾何原檔在 [coachwork.py](../tools/coachwork.py)，車手和獎勵在 [rivals.mjs](../tools/rivals.mjs)。名冊、地圖與任務由 [catalog.mjs](../tools/catalog.mjs) 匯出。沿用原有三張全景和材質，實際道路、橋塔、纜索、林地與燈架由賽道幾何生成。

```sh
node tools/catalog.mjs
node tools/check-skins.mjs --tracked
node --test tests/*.test.mjs
node tests/rival-career.mjs
node tests/rivals-fixture.mjs .cache/rivals
godot --headless --path app --script ../tests/kit-all.gd
godot --path app --script "$PWD/tests/rivals.gd" -- --showroom "$PWD/.cache/rivals"
```

影片為實際輸入回放的節錄。每區顯示決賽前十秒和完整比賽結算。驗證 iOS 專案時，可將匯出的 `NightlineRush/dummy.swift` 作為 `rivals-fixture.mjs` 第二個參數，並用 `--main-pack` 載入相對應的遊戲包。
