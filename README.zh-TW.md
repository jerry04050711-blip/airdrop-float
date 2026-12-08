[English](README.md) | [繁體中文](README.zh-TW.md)

# 隔空投送懸浮窗（AirDrop Float）

輕量級 macOS 選單列與懸浮拖放工具。只需將檔案、資料夾、網址或文字拖曳至浮窗或選單列圖示，即可立即呼叫系統原生「隔空投送（AirDrop）」視窗傳送內容，免去切換 Finder 或右鍵尋找分享選單的步驟。

## 介面預覽

![隔空投送懸浮窗三種核心狀態](docs/screenshots/floating-panel-states.png)

![選單列圖示狀態、操作選單與支援拖放類型示意](docs/screenshots/menubar-and-menu.png)

> 註：以上預覽圖採離屏原生 AppKit 渲染搭配合成背景與範例檔名（Demo）製作，不含任何個人桌面或真實資料。

## 功能簡介

- **雙拖放入口**：支援將檔案、資料夾、網址（URL）與純文字拖放至懸浮視窗或選單列圖示。
- **拖曳時自動出現（預設模式）**：偵測系統拖曳事件後，自動在游標旁浮現毛玻璃懸浮窗；放開或傳送完成後自動淡出收起。
- **常駐顯示模式**：可自由切換為常駐浮窗並拖移擺放至螢幕任意位置，自動記住位置與顯示狀態。
- **單擊多選傳送**：直接單擊懸浮窗即可開啟檔案選擇器，支援多選檔案與資料夾。
- **原生系統整合**：純 AppKit 單檔實作、零第三方套件相依，支援 macOS 輔助使用「減少動態效果」與「登入時啟動（`SMAppService`）」。

## 系統需求

- **作業系統**：macOS 14.0（Sonoma）或以上版本（自動對應 Apple Silicon `arm64` 或 Intel `x86_64` 本機架構）
- **建置工具**：Xcode Command Line Tools（需含 Swift 6 編譯器與 macOS SDK，可透過 `xcode-select --install` 安裝）

## 系統架構與檔案說明

### 專案檔案

| 檔案 | 說明 |
| --- | --- |
| `App.swift` | 應用程式全部原始碼（純 AppKit + OSLog + ServiceManagement，單檔架構） |
| `Info.plist` | macOS `.app` Bundle 設定檔（Bundle ID：`io.github.airdropfloat.app`，`LSUIElement = true` 不佔用 Dock） |
| `build.sh` | 呼叫 `swiftc` 編譯執行檔、組裝 `build/隔空投送懸浮窗.app` 並執行本機 ad-hoc 簽章與驗證 |
| `install.sh` | 呼叫 `build.sh` 後安全安裝至 `/Applications/隔空投送懸浮窗.app`（若已存在則中止，不自動覆蓋） |
| `launch.command` | 雙擊快速啟動腳本，優先開啟 `/Applications` 安裝版，若未安裝則開啟 `build/` 本機建置版 |
| `.gitignore` | 排除建置產物、`.app` Bundle 與 macOS／編輯器暫存檔 |
| `LICENSE` | MIT 授權條款 |

### 核心模組運作流程

1. **`DropTarget`（拖放目標視圖）**
   - 同時掛載於懸浮窗（`DropView`）與選單列按鈕（`NSStatusBarButton`），向系統註冊 `.fileURL`、`.URL`、`.string` 三種拖放型別。
   - 進入與離開拖放區時觸發視覺回饋；放下後依序解析本機檔案 URL、一般網址與純文字，並將項目派送至主執行緒交由分享服務處理。
2. **`DropView`（懸浮窗外觀與互動）**
   - 採用 `NSVisualEffectView`（`.hudWindow` 材質、圓角 26pt）呈現毛玻璃視覺，搭配 SF Symbols 圖示與狀態字幕。
   - 區分點擊（開啟檔案選擇器）與拖移（移動超過 4pt 時改為拖動視窗並保存座標至 `UserDefaults`），傳送成功或失敗後顯示 3 秒提示回饋。
3. **`AppDelegate`（生命週期、模式切換與系統整合）**
   - 建立無邊框、跨所有桌面空間與全螢幕輔助層級的 `NSPanel`（`.nonactivatingPanel`），避免搶走前景視窗焦點。
   - 自動模式透過 `NSEvent` 全域／本地滑鼠監看結合 `NSPasteboard(name: .drag).changeCount` 判斷是否正拖曳可傳送項目，於游標旁計算不超出螢幕可視範圍的座標後淡入顯示。
   - 呼叫 `NSSharingService(named: .sendViaAirDrop)` 進行系統隔空投送，並透過 `NSSharingServiceDelegate` 回報結果與安排自動收起。
   - 透過 `SMAppService.mainApp` 管理「登入時啟動」，並支援 `--register-login` 與 `--report-login` 命令列參數。

## 建置與安裝

### 1. 建置並安裝至「應用程式」（建議）

```bash
chmod +x build.sh install.sh launch.command
./install.sh
```

安裝完成後，應用程式會位於 `/Applications/隔空投送懸浮窗.app`，且不顯示於 Dock，僅常駐於選單列。

### 2. 僅在本機建置測試（不安裝至 `/Applications`）

```bash
./build.sh
```

建置產物會輸出於 `./build/隔空投送懸浮窗.app`。

### 3. 啟動應用程式

- 在 Finder 中雙擊 `launch.command`（優先啟動 `/Applications` 安裝版，若無則啟動 `./build/` 本機版）。
- 或直接從「應用程式」資料夾開啟「隔空投送懸浮窗」。

### 4. 更新版本

因 `install.sh` 預設不覆蓋既有檔案，更新時請依序操作：

1. 從選單列右鍵選單點選「結束」關閉執行中的應用程式。
2. 手動將 `/Applications/隔空投送懸浮窗.app` 移出「應用程式」資料夾。
3. 重新執行 `./install.sh`。
4. 更新完成後，可從選單確認「登入時啟動」勾選狀態。

## 使用方式

- **拖放傳送**：將檔案、資料夾、網址或選取文字拖曳至浮窗或選單列同心圓圖示，放開後於系統隔空投送視窗選擇收件者。
- **點擊選檔**：單擊懸浮窗，或從操作選單點選「選擇檔案傳送…」，可一次多選多個檔案或資料夾。
- **切換顯示模式**：
  - **拖曳時自動出現（預設）**：偵測到可傳送項目的拖曳動作時於游標旁自動出現，放開或傳送完成後自動收起。
  - **常駐顯示**：浮窗持續停留在畫面上，可直接拖移浮窗調整位置並自動記憶。
- **選單列圖示操作**：
  - **左鍵單擊**：手動顯示或隱藏浮窗（自動模式下手動叫出的浮窗會保留至再次點擊或傳送完成）。實心圓代表浮窗已顯示，線條圖示代表已隱藏。
  - **右鍵單擊（或 Control + 左鍵）**：開啟操作選單（也可於浮窗上按右鍵開啟）。
  - **按住 Command 拖移**：調整選單列圖示的排列位置。
- **設定登入時啟動**：
  - 從 `/Applications` 啟動後，於操作選單勾選「登入時啟動」。
  - 也可先結束 App，再從終端機執行：
    ```bash
    open "/Applications/隔空投送懸浮窗.app" --args --register-login
    ```
  - 若 macOS 跳出授權提示，請至「系統設定 → 一般 → 登入項目與延伸功能」允許此應用程式。

## 隱私與安全

- **100% 本機運作、零遙測**：本專案不含任何網路請求、分析追蹤或第三方相依套件。
- **委由系統原生分享服務**：所有檔案與文字傳輸皆直接交由 macOS 原生 `NSSharingService(named: .sendViaAirDrop)` 處理。
- **最小化拖曳偵測**：自動浮窗模式僅檢查 `NSPasteboard(name: .drag)` 的 `changeCount` 與可用型別（`.fileURL`、`.URL`、`.string`），不會在放下前讀取拖曳內容；系統 `OSLog` 日誌僅記錄事件計數與狀態，不記錄檔名或傳輸內容。
- **本機偏好設定**：僅在 `UserDefaults` 保存浮窗座標、隱藏狀態與常駐模式偏好。

## 常見問題

### 1. 收件者清單沒有出現目標裝置？

隔空投送的探索與傳輸完全由 macOS 系統負責，目標裝置須出現在系統隔空投送清單中。請確認雙方裝置的 Wi-Fi、藍牙與 AirDrop 接收設定（例如設為「所有人 10 分鐘」或「僅限聯絡人」）。若要傳送給 Windows 裝置，Windows 端須先安裝並設定相容的跨平台接收工具（如 NekoDrop）。

### 2. 為什麼有些拖曳內容不會觸發自動浮窗或無法傳送？

自動浮窗僅在偵測到剪貼簿包含檔案路徑（`.fileURL`）、網址（`.URL`）或純文字（`.string`）時才會現身；實際是否支援透過隔空投送傳送，最終由 macOS `NSSharingService` 判定。

### 3. 登入時啟動狀態顯示半選（橫線）或無法啟用？

這表示 `SMAppService` 正在等待系統核准，或應用程式未從 `/Applications/隔空投送懸浮窗.app` 啟動。請確認已安裝至 `/Applications`，並至「系統設定 → 一般 → 登入項目與延伸功能」開啟權限。

### 4. 如何查看除錯日誌？

本工具使用系統 `OSLog` 記錄拖放、全域監看與登入項目事件（subsystem 為 `io.github.airdropfloat.app`），可在終端機即時檢視：

```bash
log stream --info --predicate 'subsystem == "io.github.airdropfloat.app"'
```

## 授權條款

本專案採用 [MIT License](LICENSE) 授權。
