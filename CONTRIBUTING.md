# 官方造型收錄規則

所有提交到 Nightline Rush 的新車體、輪圈、車身套件、車貼與塗裝，都要公開可編輯的原檔，並採用 [CC BY-SA 4.0](LICENSES/CC-BY-SA-4.0.txt)。作者保留著作權。程式與產生器適用 [AGPL-3.0-only](LICENSE)。

1. 將分層圖、向量圖、Blender 專案或可重建的產生器放在 `skins/source/`。單獨的 PNG、GLB、外部下載連結或 Git LFS 指標不能取代原檔。若沿用既有車體產生器，直接修改 `tools/coachwork.py`。
2. 將遊戲使用的輸出放入 `app/`。在 [manifest.json](skins/manifest.json) 登錄每個輸出及其原檔、作者、授權和重建指令。改作須保留原作者、來源連結和修改說明。程序產生的車色及貼紙參數由 `tools/catalog.mjs` 管理。
3. 在專案根目錄執行 `node tools/catalog.mjs`，核對輸出後執行 `node tools/skin-hashes.mjs` 更新摘要。把原檔和輸出一起加入 Git，執行 `node tools/check-skins.mjs --tracked` 與 `node --test tests/skin-source.test.mjs`。
4. 提出合併請求，附上作者、改作來源、預覽、工具版本與重建步驟。維護者需核對權利及可重建性。自動檢查只能驗證清單、檔案、授權欄位及雜湊。

目前的五張原始點陣圖只有生成當時的 PNG，沒有額外分層檔。原始圖可直接編輯，已在清單標示。現有車體可用 Blender 5.2 從 Python 腳本重新匯出。

本規則適用於官方專案收錄。下游依 CC BY-SA 4.0 分享改作時須署名、標示修改及相同方式分享。授權本身沒有強制下游提供分層原檔的條款。
