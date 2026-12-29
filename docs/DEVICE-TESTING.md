# 遊戲實機測試與錄影

## 費用與選擇

Firebase Test Lab 的 [Spark 免費配額](https://firebase.google.com/docs/test-lab/usage-quotas-pricing)目前每個專案每天上限為 5 次實體裝置執行、10 次虛擬裝置執行。iPhone 測試使用實機。不同遊戲共用同一個 QA 專案時會共用配額。每次送測前查看主控台顯示的組合數量。建議每款先跑一台，確認能安裝、有產生預期畫面，再安排更多裝置。若專案共用，請先確認相關人員都有權檢視其中的遊戲與測試報告。

Google 已公告 [Firebase Test Lab 將在 2027 年 9 月 30 日全面停止服務](https://firebase.google.com/docs/test-lab/migrate-faq)。之後的 [Developer Device Platform 遷移](https://firebase.google.com/docs/test-lab/migrate)與收費須另行評估，請勿直接假設舊專案的免費配額會延續。

## iOS 遊戲測試

1. 以 Xcode 把測試版編譯為真實裝置用的 arm64 IPA。用自有遊戲代碼作為測試識別。各款遊戲要有自己的 Bundle ID。測試包內不含正式登入憑證、自動購買、正式廣告展示或真實玩家存檔。
2. 依 [iOS Game Loop 文件](https://firebase.google.com/docs/test-lab/game-loop)註冊 `firebase-game-loop`，啟動後自動完成一段固定路線。遊戲引擎若採用場景或自訂委派，請驗證收到網址後會啟動正確的情境。遊戲自動演示時應包含轉向、煞車和加速，並將摘要畫面停留數秒。
3. 用實際時鐘記錄幀間隔，另計首次載入時間、總幀數、平均 FPS、P95 幀時間、超過 33.3 ms 的幀數和機型。把結果寫進應用程式 Documents 下的 GameLoopResults。結束時由應用程式開啟 `firebase-game-loop-complete://`。
4. 在 Test Lab 選「執行測試 → iOS 遊戲迴圈」。上傳測試 IPA，依遊戲方向選裝置。建議標籤包括遊戲、版本、情境、日期。確認方案和執行次數後送出。Robo 適合基本導覽；需要可重複遊戲操作時用遊戲迴圈。
5. 到[測試結果](https://firebase.google.com/docs/test-lab/ios/analyzing-results)檢查是否實際執行，再看裝置影片、日誌和自訂報表。分開記錄安裝成功、測試通過、錄影可播放、達成幀率目標四件事。被略過的裝置沒有實測數據。錄影本身無法證明手機的原生幀率或觸控延遲。

## 本專案

通過驗證的第十九版測試包分兩輪執行。第一輪離線六車試駕，暖機 2 秒，再量測約 16 秒。第二輪另存遊戲自有畫面，不擷取桌面或麥克風。iOS 18 以上不提供 [Test Lab 內建影片](https://firebase.google.com/docs/test-lab/ios/available-testing-devices)，本輪以 GameLoopResults 自行輸出影片。這項測試無法量到長時間發熱、真人連線延遲或其他 iPhone 型號的表現。實機與模擬器、桌面軟體繪圖和固定影格的展示影片分開報告。完成後保留原始測試連結、版本雜湊、結果摘要與可用錄影。

2026 年 12 月 21 日，iPhone SE 第三代、iOS 26.3 已通過。僅測試包使用 arm64 宣告，仍指定 A12 或以上的手機，並以合法的 Apple 簽章及配套描述檔建立。正式版的硬體要求不變。第一輪量到 59.98 FPS，P95 為 20.728 ms，最慢 22.032 ms。第二輪以約 20 FPS 保存 320 張畫面。檔案位於 release/phone19。其他遊戲請從工作區的 _共用文件/FIREBASE_IOS.md 與 _維護工具/firebase-ios-lab 開始接線。
