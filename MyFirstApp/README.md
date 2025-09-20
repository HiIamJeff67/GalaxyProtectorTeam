# MyFirstApp

一個以 SwiftUI 製作的簡單射擊小遊戲。玩家控制戰機在螢幕底部水平移動，自動發射子彈擊落從上方降落的敵人。隨著分數提升，射擊頻率與彈幕擴散會逐步增強。若有敵人漏接並落至畫面底部，玩家會失去生命值；生命歸零時遊戲結束。

- 平台：iOS（SwiftUI）
- 語言：Swift（使用 Swift Concurrency）
- 建議環境：Xcode 15+、iOS 17+

## 特色

- 觸控/拖曳控制：點擊或拖曳螢幕，戰機會平滑地朝目標 X 位置移動
- 自動射擊：發射間隔會隨分數提高而縮短，最短 0.2 秒
- 進階彈幕：子彈以「由內而外」的扇形方式擴散，分數越高單次發射的子彈數越多（最多 5 發）
- 敵人生成：敵人自上而下隨機位置生成，速度帶有抖動
- 簡易碰撞判定：子彈/敵人以圓形近似，命中即消滅敵人並加分
- 生命與結束：漏接的敵人會扣血，生命值歸零時顯示 Game Over 視窗，可重玩
- 美術資源：支援背景圖、戰機與 UFO 圖像（需於 Assets 中提供）

## 遊戲玩法

- 目標：盡可能擊落更多敵人以獲得高分
- 操作：
  - 點擊或拖曳螢幕任意位置：設定戰機的目標 X 位置，戰機會以固定速度平滑移動
  - 左下角 Reset：可在遊戲中或結束後重置遊戲
- 規則：
  - 擊落敵人 +1 分（分數上限 999）
  - 敵人落出畫面底部會扣除 1 點生命
  - 生命值歸零時遊戲結束，可點「Play Again」再玩一次

## 專案結構（節錄）

- ContentView.swift
  - GameModel（@MainActor ObservableObject）
    - 遊戲狀態：玩家位置、子彈、敵人、分數、生命、結束狀態
    - 主要迴圈（Swift Concurrency Task）：
      - 更新/物理迴圈（約 60 FPS）：移動玩家、子彈、敵人與碰撞判定
      - 生成迴圈：定期生成敵人
      - 自動射擊迴圈：依分數縮短發射間隔
    - 碰撞檢測：距離平方比較（子彈/敵人視為圓）
    - 難度調整：
      - 發射間隔：每 +20 分縮短 0.1 秒，最短 0.2 秒
      - 每次發射子彈數：每 +100 分增加 1 發，最多 5 發
  - ContentView（SwiftUI）
    - 背景、分數、生命顯示
    - 玩家戰機、子彈、敵人渲染
    - Game Over 視窗與 Reset 按鈕
    - 觸控/拖曳手勢：設定目標 X 位置

## 安裝與執行

1. 使用 Xcode 15 或以上版本開啟專案。
2. 確保 Deployment Target 為 iOS 17 或以上（可依需求調整）。
3. 在 Assets 中加入以下圖像資源（建議 PNG/SVG）：
   - Background
   - Fighter
   - UFO
4. 選擇 iOS 模擬器或連接裝置，按下 Run 執行。

若暫無美術資源，請先在 Assets 內新增對應名稱的占位圖，以免畫面空白。

## 主要參數與自訂

可在 ContentView.swift 中調整以下參數以改變手感與難度：

- 視覺尺寸
  - fighterSize：戰機顯示大小
  - ufoSizeScale：敵人半徑轉為圖片顯示大小的倍率
- 遊戲數值（GameModel）
  - maxLives：最大生命值（預設 5）
  - playerYInset：戰機距底部的垂直偏移（預設 50）
  - playerMoveSpeed：戰機水平移動速度（點/秒，預設 480）
  - edgePadding：左右邊界內縮（預設 20）
  - bulletSpeed：子彈速度（向上，預設 360）
  - enemyBaseSpeed：敵人下落基礎速度（預設 120）
  - enemySpawnInterval：敵人生成間隔（秒，預設 0.9）
  - updateFPS：更新迴圈目標 FPS（預設 60）
  - maxScore：分數上限（預設 999）
- 難度曲線
  - currentFireInterval(for:)：分數對應的射擊間隔（最短 0.2 秒）
  - bulletsPerShot(for:)：分數對應的單次發射子彈數（最多 5 發）
  - fireBullet()：彈幕角度配置（扇形展開、角度步進）

## 效能與架構說明

- 使用 Swift Concurrency（Task）建立三個獨立迴圈：更新/物理、敵人生成、自動射擊。
- 所有遊戲狀態更新在 @MainActor 上執行，避免資料競態。
- onAppear 時啟動迴圈、onDisappear 時停止迴圈；用 .task(id:) 監控畫面尺寸變化。
- 碰撞檢測採用簡易距離平方比較，效率佳且易於理解。

## 截圖

- 可於此處放置遊戲畫面截圖（Running、Game Over 等）。
- 建議尺寸：iPhone 15/15 Pro 或常用模擬器解析度。

## 待辦與延伸功能

- 暫停/繼續功能與 Pause UI
- 音效與背景音樂（AVFoundation）
- 不同敵人類型、Boss、關卡制
- 強化道具（加速、護盾、穿透彈等）
- 高分紀錄與分享
- 震動回饋（裝置支援時）
- 更完整的資源載入與失敗回退（無圖時顯示占位圖）

## 疑難排解

- 看不到圖片：
  - 請確認 Assets 內存在名稱為 Background、Fighter、UFO 的圖片資源。
- 操作無反應或不移動：
  - 請確認 ContentView 有顯示，並且未處於 Game Over 狀態。
- 效能不佳：
  - 可調整 updateFPS、enemySpawnInterval、bulletSpeed 或限制畫面上實體數量。
- 遊戲未開始：
  - 確認 onAppear 有呼叫 model.startIfNeeded()，且未處於 isGameOver 狀態。

## 授權

依團隊需求加入專案授權條款（例如 MIT License）。

## 致謝

- SwiftUI 與 Apple 平台開發社群的資源與教學
- 圖像素材作者（若使用第三方素材，請於此處列出授權與來源）
