# YumePort

<img src="README/assets/yumeport-icon.png" width="96" height="96" alt="YumePort">

YumePort 是一款 macOS Galgame（视觉小说）启动器，首版面向吉里吉里（KiriKiri／KRKR）游戏。应用内置 KiriKiri SDL3，导入后即可从游戏库启动。

**简体中文** · [繁體中文](README/README.zh-Hant.md) · [English](README/README.en.md) · [日本語](README/README.ja.md) · [Русский](README/README.ru.md)

macOS 安装包可在 [GitHub Releases](https://github.com/QwQ3213/YumePort/releases) 下载。

![YumePort 简体中文界面的精选游戏库](README/screenshots/zh-Hans/featured.jpg)

| 封面轮播 | 导入游戏 |
| --- | --- |
| ![简体中文界面的 3D 封面轮播，背景随当前游戏切换](README/screenshots/zh-Hans/carousel.jpg) | ![简体中文导入页，带拖放区和 XP3 文件选择按钮](README/screenshots/zh-Hans/import.jpg) |

**Windows 游戏（源码版）**　首次启动 Windows 游戏时点「安装 Wine」，安装后游戏会自动启动。也可在设置中安装或选择已有的 Wine。YumePort 会下载并校验 [Wine 11.0](https://github.com/Gcenx/macOS_Wine_builds/releases/tag/11.0_1)（185 MB）。搭载 Apple 芯片的 Mac 需要 Rosetta。导入可信的 x86 或 x64 游戏 EXE。扫描结果中的 EXE 需要手动勾选。混合目录默认用内置引擎，直接选择 EXE 可改用 Wine。每款游戏有独立的 C 盘，可在详情页的「…」中调整区域设置。Wine 仍能访问本机文件，兼容性因游戏而异。

## 功能

- **浏览游戏库**：在精选、封面轮播和网格之间切换，按游戏名称或备注搜索。
- **整理本地游戏**：扫描并挑选游戏，按标题、最近游玩或时长排序，管理收藏，关联 VNDB 条目和封面，查看累计游玩时间和近 30 天统计。
- **备份存档**：选择游戏的专用存档文件夹，建立本地备份、导入现有存档或恢复快照。
- **启动 KRKR 游戏**：使用内置运行时，也可在设置中选择自定义的 macOS KRKR 运行时并查看最近的运行日志。
- **调整界面**：在设置中切换浅色、深色或跟随系统。界面支持简体中文、繁体中文、英语、日语和俄语。

## 从源码运行

应用的最低部署目标为 macOS 14。开发构建请使用 Xcode 26 或以上版本。

```sh
git clone https://github.com/QwQ3213/YumePort.git
cd YumePort
open YumePort.xcodeproj
```

在 Xcode 中选择 **YumePort → My Mac**，然后按 **⌘R** 运行。可在 [GitHub Releases](https://github.com/QwQ3213/YumePort/releases) 查看发布状态。

## 导入并启动游戏

1. 解压游戏后，点击工具栏的 **+**，将游戏文件夹、`.xp3` 或 `startup.tjs` 拖入导入页，也可以直接选择文件。
2. 如果游戏包含多个 XP3，选择含启动脚本的主归档，并将其他资源保留在同一文件夹。
3. 也可以扫描游戏根目录，再选择需要导入的项目。
4. 确认导入，在游戏库打开游戏并点击 **开始游戏**。兼容性取决于游戏及其所用插件。启动失败时，可以前往设置查看对应的运行日志。

## 开发

- [项目目录](docs/project-structure.md)
- [内置运行时的来源与重建说明](Vendor/KiriKiri/README.md)
- [反馈问题](https://github.com/QwQ3213/YumePort/issues)

在已登录 macOS 桌面的环境中运行以下命令，可测试内置引擎能否启动和退出示例游戏。测试覆盖散装脚本和 XP3 两种形式。

```sh
TEST_RUNNER_YUMEPORT_KRKR_TEST_RUNTIME=bundled \
  xcodebuild -scheme YumePort -destination 'platform=macOS' test
```

## Star 趋势

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=QwQ3213/YumePort&amp;type=date&amp;theme=dark">
  <img alt="YumePort 的 GitHub Star 趋势" src="https://api.star-history.com/svg?repos=QwQ3213/YumePort&amp;type=date">
</picture>
