# 車手列傳

第十四版在原本 48 場人物支線之外新增 64 場比賽。舊存檔可直接續玩。Windows 版執行 Play-Chronicles.cmd，從首頁或「賽事」選「車手列傳」。原有支線的入口在名冊左下角。

## 進度和獎勵

每位車手有四章。選階段可以看車身改裝和性能，完成前一章再參加下一章。前三章有六車賽、四車賽、測速、車道門、甩尾區和低碰撞挑戰。乾淨完賽允許最多兩次碰撞。第四章為一對一決賽。每場自動讓玩家的出賽車與對手的 PI 一致，保留外觀，無須買零件或看廣告。

- 起跑線的目擊者一開始即可挑戰。
- 維修站的證物在完成兩條列傳或主線第 20 關後開放。
- 合約裡的名字在完成五條列傳或主線第 50 關後開放。
- 黑峰的證詞在完成八條列傳或黑峰島 EX-01 後開放。軒割另須在八條中完成許岑、Zero 及 Selena 的故事，或在原主線推進至 EX-10。

各章首勝加發 1,100、1,550、2,150、3,900 CR。第四章首勝另送該車手的最終限定改裝車，可直接設為出賽車並使用原本的改裝工坊。重跑可得一般完賽獎勵。新車沒有放進卡池。集齊 16 條故事後，名冊會出現《十六份證詞》終章。

## 車手與調校

| 車手 | 風格 | 限定車 |
|---|---|---|
| 許岑 | 提早點煞 | PIT 19 Relay |
| 林曜 | 長甩尾 | Sunbreak 86 |
| 神谷蓮 | 晚煞搶彎 | Kuro 23 R |
| 星野凜 | 雨線抓地 | Mistwalker 42 |
| Ethan Cole | 起步突圍 | Titan 08 Force |
| Sofia Rossi | 平順弧線 | Aria 50 Legno |
| Lukas Weber | 分段計時 | Vector 77 Prüfer |
| Oliver Reed | 預讀連彎 | Gale 33 Scout |
| Maya Brooks | 尾流追擊 | Havoc 90 Pulse |
| Adrian Vale | 後段衝刺 | Crown 28 Beacon |
| Viktor | 高速外拋 | Regent 05 Vault |
| Reina | 短甩反打 | Fox 11 Counter |
| Dante | 換檔補壓 | Ifrit 66 Switch |
| Zero | 無聲換線 | Null 13 Echo |
| Selena | 守住內線 | Serpent 07 Ink |
| 軒割 | 交替攻勢 | X-00 AUREUS |

列傳劇情車按章節更換可見零件、六項能力與駕駛參數。原主線依每 20 關、黑峰島依每三關決定車手階段，重跑同關配置固定。其他單人賽可遇到已進化的車手，原版車手挑戰賽保留原來的三台獎勵。多人賽採用統一的車手階段，與個人進度分開。所有難度都與廣告及抽卡次數無關。

## 驗證

車身與配件幾何沿用 [coachwork.py](../tools/coachwork.py)，新故事、配色、四階改裝和駕駛參數在 [chronicles.mjs](../tools/chronicles.mjs)。可授權的車輛造型依原專案採 CC BY-SA 4.0。重新匯出後，使用以下指令比對本機與 iOS 遊戲包。

```sh
node tools/catalog.mjs
node tools/check-skins.mjs --tracked
node --test tests/*.test.mjs
node tests/rival-career.mjs --stories
node tests/stories-fixture.mjs .cache/stories release/ios-14/NightlineRush/dummy.swift
godot --main-pack release/ios-14/NightlineRush.pck --script "$PWD/tests/stories.gd" -- --showroom "$PWD/.cache/stories"
```
