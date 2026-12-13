# 城市沉浸式 3D 導覽 (fmap4)

![fmap4 城市沉浸式 3D 導覽](web/og-preview.jpg)

基於 **Flutter** 與 **Google Maps Photorealistic 3D Tiles（Maps JS API `maps3d`）** 打造的跨平台沉浸式 3D 實景城市導覽應用，支援 **Web（Chrome / GitHub Pages）** 與 **行動／桌面端（WebView）**。

🌐 **線上體驗（GitHub Pages）**：https://mtctw2030.github.io/fmap4/  
📦 **GitHub 儲存庫**：https://github.com/mtctw2030/fmap4

---

## 主要功能特色

- **全螢幕 3D 立體實景地圖**：整合 Google Maps 3D 地圖引擎（[assets/map3d.html](assets/map3d.html)），呈現真實建物與地形視角。
- **14 個精選城市導覽**：預設從台灣「台中」出發，收錄 12 個台中熱門地標（台中市政府、科博館、台中公園、彩虹眷村、秋紅谷、路思義教堂、一中街、勤美誠品、逢甲夜市、文心森林公園、臺中國家歌劇院、國立臺灣美術館）與全球 13 座知名城市。
- **自動巡迴導覽與 3D 環繞旋轉**：一鍵啟動自動飛行導覽，依距離動態計算飛行時間，飛抵景點後自動進行順／逆時針 3D 環繞展示，並支援 `1x / 1.5x / 2x` 飛行速度切換。
- **全球地點搜尋**：整合 Google Places 自動完成搜尋，可飛往全球任何地點並將喜愛的地點加入個人收藏清單。
- **景點探索器與收藏管理**：支援切換「🏛️ 城市 / ⭐ 收藏 / 🌐 全部」導覽模式，收藏清單與主題偏好自動儲存於本地 `SharedPreferences`。
- **多樣化視角與圖層控制**：
  - 底圖圖層切換：混合（Hybrid）／衛星（Satellite）／道路（Roadmap）
  - 視角模式切換：中心目標俯瞰／第一人稱高空視角
  - 鎖定正北方向、重設城市總覽視角、深／淺色玻璃擬態介面切換
- **自訂 API Key 設定**：右上角鑰匙按鈕可即時檢視連線狀態並切換自訂 Google Maps API Key。

---

## 支援城市一覽（共 14 座城市）

| 城市 | 國家／地區 | 城市 | 國家／地區 |
| :--- | :--- | :--- | :--- |
| 🇹🇼 台中 | 台灣（預設起始城市） | 🇪🇸 巴塞隆納 | 西班牙 |
| 🇺🇸 舊金山 | 美國 | 🇦🇺 雪梨 | 澳洲 |
| 🇯🇵 東京 | 日本 | 🇳🇱 阿姆斯特丹 | 荷蘭 |
| 🇫🇷 巴黎 | 法國 | 🇸🇬 新加坡 | 新加坡 |
| 🇮🇹 羅馬 | 義大利 | 🇮🇹 威尼斯 | 義大利 |
| 🇺🇸 紐約 | 美國 | 🇮🇹 佛羅倫斯 | 義大利 |
| 🇬🇧 倫敦 | 英國 | 🇧🇷 里約熱內盧 | 巴西 |

---

## 專案結構

```text
fmap4/
├── assets/
│   ├── map3d.html                 # Google Maps 3D JS 引擎與雙向通訊橋接
│   └── images/taichung/           # 台中景點本地圖資
├── lib/
│   ├── main.dart                  # 應用程式進入點
│   ├── data/
│   │   └── cities_data.dart       # 14 座城市與地標預設設定
│   ├── models/
│   │   └── landmark.dart          # 地標、攝影機視角與飛行時間計算模型
│   ├── pages/
│   │   └── tour_home_page.dart    # 主導覽頁面（3D 地圖、控制列、資訊卡、搜尋）
│   ├── services/
│   │   └── places_service.dart    # Google Places 地點搜尋服務
│   └── widgets/
│       ├── map3d_view.dart        # 跨平台 3D 地圖抽象介面
│       ├── map3d_view_web.dart    # Web 平台 iframe + postMessage 橋接實作
│       ├── map3d_view_mobile.dart # 行動／桌面平台 webview_flutter 實作
│       ├── api_key_dialog.dart    # Google Maps API Key 設定對話框
│       └── places_explorer_sheet.dart # 景點探索器底部面板
└── pubspec.yaml                   # 套件相依設定（pointer_interceptor、webview_flutter 等）
```

---

## 本機開發與建置

### 環境需求
- Flutter SDK（Dart `^3.14.0`）
- 具備 Google Maps JavaScript API（含 `maps3d`、`places`）權限之 API Key

### 安裝與執行
```bash
# 1. 安裝相依套件
flutter pub get

# 2. 在 Chrome 執行 Web 版
flutter run -d chrome
```

### 建置 GitHub Pages 版本
```bash
flutter build web --base-href "/fmap4/"
```
