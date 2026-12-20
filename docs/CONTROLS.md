# 手機操控與彎道特訓

到「設定」→「觸控設定與試按」試手感。先用浮動控制球、標準靈敏度和中型按鈕。轉向時若常超過預期，先把靈敏度調成「穩定」。要在短距離內反打，可以試「靈敏」。轉向用手、按鈕大小和震動偏好會存在裝置上。

- 浮動控制球會記住拇指落下的位置。往左、右滑動就能轉向，上下移動不會改變轉向力道。
- 固定控制球從圓心算轉向幅度。點按版則用左右箭頭，按下就轉到底。
- 車子會自動加速。輕點煞車減速，速度足夠時，轉向至少兩格並按住煞車約 0.1 秒即可甩尾。直線按住只會煞車。
- 過了彎心，放開煞車讓車尾回正。想立刻加速，直接從煞車滑到氮氣。甩尾蓄力成功後，氮氣環會亮起。
- 觸控配置可左右互換。道具賽可以同時轉向、煞車或加速，再用另一指按道具鍵。

## 兩種練習

選「賽事」→「同級追逐」→「彎道特訓」。12 條路線各有兩種練習，玩家和五名電腦車手都使用 PI 600 的規格。

1. 甩尾接氮氣。單彎有效甩尾至少 24 公尺，過彎心後趁出彎加速還在時接上氮氣。
2. 彎心走線。在彎道中段走內線，車速至少 137 km/h。別貼著護欄跑。

每個符合條件的彎道都能拿一分，直到出彎後 12 公尺內碰牆會失去這一分。擦到其他車仍按原競賽規則處理。特訓最佳紀錄只存在本機，與車庫、排名、廣告獎勵分開。

## 重跑檢查

在專案根目錄執行。先匯入 Godot 資源，再執行前兩行。其餘步驟需要已匯出的 iOS 測試專案。

```sh
godot --headless --path app --script ../tests/touch.gd
godot --headless --path app --script ../tests/thumb-matrix.gd
node tests/tour-fixture.mjs .cache/tour
node tests/thumb-film.mjs release/ios-10/NightlineRush/dummy.swift .cache/tour
godot --headless --main-pack release/ios-10/NightlineRush.pck --script "$PWD/tests/thumb-film.gd" -- --showroom --verify "$PWD/.cache/tour"
godot --main-pack release/ios-10/NightlineRush.pck --script "$PWD/tests/thumb-film.gd" --fixed-fps 60 --write-movie "$PWD/.cache/tour/run.avi" -- --showroom "$PWD/.cache/tour"
```

測試會把轉向幅度、煞車與氮氣轉成模擬觸控，再與實際輸入指令比對。影片使用每秒 20 次的比賽狀態，遊戲以每秒 60 格呈現。錄影時請讓遊戲視窗維持焦點。切換視窗會觸發放開手指的保護機制，測試會回報指令不符。

自動檢查無法測出實機觸控延遲、長時間握持的感受或不同機型的持續幀率。實機試玩請特別記下機型、賽道、手勢和發生問題的位置。
