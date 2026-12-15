# YumePort

<img src="assets/yumeport-icon.png" width="96" height="96" alt="YumePort">

YumePort は、macOS 向けのギャルゲーム（Galgame）やビジュアルノベル用のランチャーです。初期バージョンは吉里吉里（KiriKiri／KRKR）製のゲームに対応しています。KiriKiri SDL3 を同梱しているため、ゲームを読み込めば別途ランタイムをインストールせずに起動できます。

ライブラリではフォルダのスキャン、お気に入り、VNDB メタデータ、プレイ統計、ローカルのセーブバックアップが利用できます。

[简体中文](../README.md) · [繁體中文](README.zh-Hant.md) · [English](README.en.md) · **日本語** · [Русский](README.ru.md)

macOS 用のディスクイメージは [GitHub Releases](https://github.com/QwQ3213/YumePort/releases) からダウンロードできます。

![YumePort の日本語版ライブラリの特集表示](screenshots/ja/featured.jpg)

| カバーカルーセル | ゲームの読み込み |
| --- | --- |
| ![選んだゲームに合わせて背景が変化する日本語版の 3D カバーカルーセル](screenshots/ja/carousel.jpg) | ![ゲームファイルのドロップと XP3 ファイルの選択ができる日本語版の読み込み画面](screenshots/ja/import.jpg) |

**Windows ゲーム（ソースビルド版）** 初回起動時に「Wine をインストール」を選択すると、[Wine 11.0](https://github.com/Gcenx/macOS_Wine_builds/releases/tag/11.0_1)（185 MB）のダウンロードと検証が完了した後、ゲームが自動で起動します。設定からインストールするか、既存の Wine を選択することもできます。Apple シリコン搭載 Mac では Rosetta が必要です。信頼できる x86 または x64 の EXE を選んでください。スキャン結果では EXE を手動で選択します。両形式がある場合は吉里吉里が優先されます。Wine を使うには EXE を直接指定します。C ドライブはゲームごとに分かれ、詳細画面の「…」でロケールを設定できます。Wine は Mac 上のファイルにアクセスできます。互換性はゲームによって異なります。

## 主な機能

- **ライブラリを閲覧**：特集表示、カバーカルーセル、グリッド表示を切り替え、タイトルやメモからゲームを検索できます。
- **ゲームを整理**：表示名、メモ、カバーを編集できます。累計プレイ時間を確認したり、ゲームのフォルダを Finder に表示したりできます。
- **KRKR ゲームを起動**：同梱のランタイムを使用できます。設定から macOS 用の別の KRKR ランタイムを選んだり、最新の起動ログを確認したりすることもできます。
- **外観と言語を選択**：ライト、ダーク、システム設定に従う、のいずれかを選べます。簡体字中国語、繁体字中国語、英語、日本語、ロシア語に対応しています。

## ソースから実行

アプリの最低動作対象は macOS 14 です。ビルドには Xcode 26 以降を使用してください。

```sh
git clone https://github.com/QwQ3213/YumePort.git
cd YumePort
open YumePort.xcodeproj
```

Xcode で **YumePort → My Mac** を選択し、**⌘R** を押して実行します。リリース状況は [GitHub Releases](https://github.com/QwQ3213/YumePort/releases) で確認できます。

## ゲームを読み込んで起動する

1. ゲームのファイルを展開し、ツールバーの **+** を押します。ゲームフォルダ、`.xp3`、または `startup.tjs` を読み込み画面にドロップするか、ファイル選択画面から指定します。
2. XP3 が複数ある場合は、起動スクリプトを含むメインのアーカイブを選択し、ほかのファイルは同じフォルダに残してください。
3. 読み込みを確定してライブラリでゲームを開き、**プレイ**を選びます。動作はタイトルや使用されているプラグインによって異なります。起動できない場合は **設定（⌘,）** でログを確認できます。

## 開発

- [プロジェクト構成](../docs/project-structure.md)
- [同梱ランタイムのソースと再ビルド手順](../Vendor/KiriKiri/README.md)
- [問題を報告する](https://github.com/QwQ3213/YumePort/issues)

macOS のデスクトップにログインした状態で以下を実行すると、同梱ランタイムでサンプルゲームを起動・終了できることを確認できます。展開済みスクリプトと XP3 の両方をテストします。

```sh
TEST_RUNNER_YUMEPORT_KRKR_TEST_RUNTIME=bundled \
  xcodebuild -scheme YumePort -destination 'platform=macOS' test
```

## スターの推移

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=QwQ3213/YumePort&amp;type=date&amp;theme=dark">
  <img alt="YumePort の GitHub スターの推移" src="https://api.star-history.com/svg?repos=QwQ3213/YumePort&amp;type=date">
</picture>
