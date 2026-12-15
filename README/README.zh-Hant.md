# YumePort

<img src="assets/yumeport-icon.png" width="96" height="96" alt="YumePort">

YumePort 是 macOS 的 Galgame（視覺小說）啟動器，第一版以吉里吉里（KiriKiri／KRKR）遊戲為主。App 內建 KiriKiri SDL3，匯入遊戲後即可從遊戲庫啟動，無須另外安裝執行環境。

遊戲庫支援資料夾掃描、收藏、VNDB 中繼資料、遊玩統計和本機存檔備份。

[简体中文](../README.md) · **繁體中文** · [English](README.en.md) · [日本語](README.ja.md) · [Русский](README.ru.md)

macOS 安裝檔可在 [GitHub Releases](https://github.com/QwQ3213/YumePort/releases) 下載。

![YumePort 繁體中文介面的精選遊戲庫](screenshots/zh-Hant/featured.jpg)

| 封面輪播 | 匯入遊戲 |
| --- | --- |
| ![繁體中文介面的 3D 封面輪播，背景隨遊戲切換](screenshots/zh-Hant/carousel.jpg) | ![繁體中文匯入頁，包含拖放區與 XP3 選擇按鈕](screenshots/zh-Hant/import.jpg) |

**Windows 遊戲（原始碼版）**　首次啟動 Windows 遊戲時按「安裝 Wine」，安裝後遊戲會自動啟動。也可以在設定中安裝或選擇現有的 Wine。YumePort 會下載並驗證 [Wine 11.0](https://github.com/Gcenx/macOS_Wine_builds/releases/tag/11.0_1)（185 MB）。配備 Apple 晶片的 Mac 需要 Rosetta。匯入可信的 x86 或 x64 遊戲 EXE。掃描時請手動勾選 EXE。混合資料夾優先使用內建引擎，直接選擇 EXE 可改用 Wine。每款遊戲有獨立的 C 槽，可在詳細資訊的「…」調整地區設定。Wine 仍能存取本機檔案，相容性視遊戲而定。

## 功能

- **瀏覽遊戲庫**：在精選、封面輪播與格狀檢視之間切換，可依遊戲名稱或備註搜尋。
- **整理本機遊戲**：自訂顯示名稱、備註與封面，查看累計遊玩時間，並在 Finder 中顯示遊戲資料夾。
- **啟動 KRKR 遊戲**：使用內建執行環境，也可在設定中選用自訂的 macOS KRKR 執行環境並查看最近的執行記錄。
- **調整介面**：設定支援淺色、深色與依照系統設定。介面提供簡體中文、繁體中文、英文、日文及俄文。

## 從原始碼執行

最低部署目標為 macOS 14。開發建置請使用 Xcode 26 或更新版本。

```sh
git clone https://github.com/QwQ3213/YumePort.git
cd YumePort
open YumePort.xcodeproj
```

在 Xcode 選擇 **YumePort → My Mac**，然後按 **⌘R** 執行。發佈狀態可在 [GitHub Releases](https://github.com/QwQ3213/YumePort/releases) 查看。

## 匯入並啟動遊戲

1. 先解壓縮遊戲，再按工具列的 **+**，拖入遊戲資料夾、`.xp3` 或 `startup.tjs`，也可以直接選取檔案。
2. 若遊戲包含多個 XP3，請選擇含啟動指令碼的主封存檔，並將其他資源留在同一資料夾。
3. 確認匯入後，從遊戲庫開啟遊戲並按 **開始遊戲**。相容性取決於遊戲及其使用的外掛。若無法啟動，可到 **設定（⌘,）** 查看執行記錄。

## 開發

- [專案目錄](../docs/project-structure.md)
- [內建執行環境的來源與重建說明](../Vendor/KiriKiri/README.md)
- [回報問題](https://github.com/QwQ3213/YumePort/issues)

在已登入 macOS 桌面的環境中執行下列指令，可測試內建引擎能否啟動和結束範例遊戲。測試涵蓋獨立指令碼與 XP3 兩種形式。

```sh
TEST_RUNNER_YUMEPORT_KRKR_TEST_RUNTIME=bundled \
  xcodebuild -scheme YumePort -destination 'platform=macOS' test
```

## Star 趨勢

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=QwQ3213/YumePort&amp;type=date&amp;theme=dark">
  <img alt="YumePort 的 GitHub Star 趨勢" src="https://api.star-history.com/svg?repos=QwQ3213/YumePort&amp;type=date">
</picture>
