# YumePort

<img src="assets/yumeport-icon.png" width="96" height="96" alt="YumePort">

YumePort is a macOS launcher for Galgames (visual novels). The first version focuses on KiriKiri (KRKR) games and includes KiriKiri SDL3, so you can import and launch games without installing a separate runtime.

The library supports folder scanning, favorites, VNDB metadata, play statistics, and local save backups.

[简体中文](../README.md) · [繁體中文](README.zh-Hant.md) · **English** · [日本語](README.ja.md) · [Русский](README.ru.md)

Download the macOS disk image from [GitHub Releases](https://github.com/QwQ3213/YumePort/releases).

![YumePort's featured game library in English](screenshots/en/featured.jpg)

| Cover carousel | Game import |
| --- | --- |
| ![The English 3D cover carousel with a background that follows the selected game](screenshots/en/carousel.jpg) | ![The English import page with a drop zone and an XP3 picker](screenshots/en/import.jpg) |

**Windows games (source build)** Click **Install Wine** on first play. YumePort downloads and verifies [Wine 11.0](https://github.com/Gcenx/macOS_Wine_builds/releases/tag/11.0_1) (185 MB), then starts the game. You can also install Wine or select an existing copy in Settings. Apple silicon requires Rosetta. Import a trusted x86 or x64 game EXE. Select EXEs manually in scan results. Mixed folders prefer KiriKiri, so choose the EXE directly to use Wine. Each game gets a separate C drive. Use the … menu in game details to set its locale. Wine can access local files. Compatibility varies by game.

## Features

- **Browse your library.** Switch between featured, carousel, and grid views. Search by game title or notes.
- **Organize local games.** Edit display names, notes, and covers. See total playtime and reveal the game folder in Finder.
- **Launch KRKR games.** Use the bundled engine, or select a custom macOS KRKR runtime and check the latest launch log in Settings.
- **Choose your appearance and language.** Use light mode, dark mode, or the system setting. The app supports Simplified Chinese, Traditional Chinese, English, Japanese, and Russian.

## Run from source

The app targets macOS 14 or later. Use Xcode 26 or later to build it.

```sh
git clone https://github.com/QwQ3213/YumePort.git
cd YumePort
open YumePort.xcodeproj
```

In Xcode, select **YumePort → My Mac** and press **⌘R**. See [GitHub Releases](https://github.com/QwQ3213/YumePort/releases) for release status.

## Import and launch a game

1. Extract the game, select **+** in the toolbar, then drop the game folder, an `.xp3` archive, or `startup.tjs` into the import page. You can also use the file picker.
2. If the game has several XP3 archives, choose the main archive containing the startup script and keep the other resources in the same folder.
3. Confirm the import, open the game in your library, and select **Play**. Compatibility depends on the game and its plugins. If launching fails, check the runtime log in **Settings (⌘,)**.

## Development

- [Project structure](../docs/project-structure.md)
- [Bundled runtime sources and rebuilding instructions](../Vendor/KiriKiri/README.md)
- [Report an issue](https://github.com/QwQ3213/YumePort/issues)

Run the following in a logged-in macOS desktop session to check that the bundled runtime can launch and exit a sample game in both loose-script and XP3 forms.

```sh
TEST_RUNNER_YUMEPORT_KRKR_TEST_RUNTIME=bundled \
  xcodebuild -scheme YumePort -destination 'platform=macOS' test
```

## Star history

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=QwQ3213/YumePort&amp;type=date&amp;theme=dark">
  <img alt="YumePort GitHub star history" src="https://api.star-history.com/svg?repos=QwQ3213/YumePort&amp;type=date">
</picture>
