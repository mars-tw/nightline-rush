# 夜線競速　可攜車輛素材庫 18

這次交付獨立的 3D 素材庫，保留第十七版遊戲的車身、彩繪、輪圈選擇和原有綁定座標。遊戲內的物理控制與受保護的服務設定不會打包。檔案用法見[使用說明](../tools/baking/README.md)。

## 原檔與遮光

[原始車殼](../app/motors/cars)、[輪組與車身建模](../tools/coachwork.py)、[原廠彩繪](../app/art/lacquer)和[車款目錄](../app/data/catalog.json)是模型輸入。兩種精度都使用[烘焙資料](../skins/source/baked/fields.json)。原始遮光資料為同目錄的 accessibility.npz，每個車款代碼對應一個陣列，依序存放位置編號、環境可見度及上方可見度。Python 載入時請使用 allow_pickle=False。

以原有模型直接重建不必再租用 GPU。準備 Python 3.12、NumPy、Numba 和 Node.js，從專案根目錄執行下列指令。兩種精度都只保留原廠需要的輪圈和改裝件。額外產出單檔 GLB 時，工具會從共用的輪組檔取出當台車需要的部分。

```powershell
python -B tools/baking/library.py release/fleet18 --bake skins/source/baked
python -B tools/baking/export.py release/fleet18 .cache/Portable
```

改過車殼或輪軸時，請先更新遮光資料。prepare 階段以公尺座標建立 128 × 96 × 256 格的三維資料。CUDA 主機只需要精簡的 surfaces.bin 和 visibility.cu。以適合該 NVIDIA 裝置的架構編譯，將 light.bin 壓縮為 light.bin.xz 後取回到工作資料夾，與 cells.json、surfaces.bin 一起交給 resolve.py。這段流程不含租機或雲端帳務操作。

```sh
python -B tools/baking/geometry.py .cache/bake
nvcc -O3 -std=c++17 -arch=native -o bake tools/baking/visibility.cu
./bake .cache/bake/surfaces.bin .cache/bake/light.bin
xz -3 -k .cache/bake/light.bin
python -B tools/baking/resolve.py .cache/bake skins/source/baked
```

## 呈現與檢查

- 使用 Blender 背景模式執行 tools/baking/catalogue.py，分別設 NIGHTLINE_VIEW 為 Showroom 與 Race。雲端設定 NIGHTLINE_CUDA=1，將素材根目錄與 Preview 目錄作為參數。第十八版在 Linux 上以 Blender 4.5.6、Cycles 和 RTX 5090 OptiX 算圖。
- 準備好兩組預覽圖和獨立 GLB 壓縮檔後，執行 `node tools/baking/catalogue.mjs release/fleet18` 產生離線圖鑑與車款索引。
- 在素材庫的上層準備 Khronos 的 gltf-validator 套件，執行 `node tools/baking/check-library.mjs release/fleet18 checks.json`。程式逐台檢查兩組車模、卡鉗父節點、軸距和 UV 取樣列次。車牌、排氣和燈具等空定位點是刻意保留的，原始 PNG 保留生成時的像素尺寸。
- 這份圖鑑呈現離線光線追蹤預覽。手機遊戲的畫面品質與效能須另以實機確認。
