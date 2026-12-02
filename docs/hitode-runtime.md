# 在 YumePort 中运行 Windows 游戏

Windows 游戏使用独立的 Hitode `adv-run` 和与之配套的 Wine 用户态文件，需要 Apple 芯片 Mac。可以导入原版 32 位 x86 Windows `.exe`。兼容性取决于游戏使用的 Windows API 和插件。[Hitode 支持范围](https://github.com/hitode-project/hitode/tree/v0.3.0#which-games-run)

## 安装运行时

在有 Xcode 命令行工具、稳定版 Rust 和 Python 3.9 或更新版本的终端中运行以下命令。请把完整目录保留在固定位置，YumePort 会记住两个选择路径。[Hitode macOS 构建说明](https://github.com/hitode-project/hitode/blob/v0.3.0/docs/building.md#macos-release-package)

```sh
(
  set -e
  mkdir -p "$HOME/Developer/YumePort-Runtimes"
  cd "$HOME/Developer/YumePort-Runtimes"
  curl -fL --retry 3 https://codeload.github.com/hitode-project/hitode/tar.gz/v0.3.0 -o hitode-v0.3.0.tar.gz
  printf '%s  %s\n' 6f32e1c0fae93aa694072a3e27992b7f8a5a3da2b74e52854d4e13ebd92eaf9f hitode-v0.3.0.tar.gz | shasum -a 256 -c
  tar -xzf hitode-v0.3.0.tar.gz
  cd hitode-0.3.0
  mkdir -p target/yumeport-wine
  curl -fL --retry 3 https://github.com/hitode-project/hitode/releases/download/wine-dist-11.0-5/hitode-wine-11.0-sse.tar.xz -o target/yumeport-wine/wine.tar.xz
  printf '%s  %s\n' 204723b3ec676dd3ecdb0c3cfea01972541b7f246f68f252feeeed0a4f66572f target/yumeport-wine/wine.tar.xz | shasum -a 256 -c
  tar -xJf target/yumeport-wine/wine.tar.xz -C target/yumeport-wine
  python3 tools/macos/build.py
)
```

在 YumePort 设置的 Windows 运行时区域，为运行器选取 `target/macos/adv-run`，为 Wine 选取 `target/yumeport-wine/wine11-sse-strip`。Hitode 发布页面上的 `Hitode.app` 是独立播放器。YumePort 的运行器选择器接受上述 `adv-run` 可执行文件或内含同一可执行文件的独立 `ADV.app`。[Hitode 下载](https://github.com/hitode-project/hitode/releases/tag/v0.3.0)

## 导入、设置与存档

- 在导入页选择游戏的 `.exe`，或选择仅含一个可用启动程序的文件夹。有多个 Windows 启动程序时，选择实际要运行的文件。
- 游戏详情可以设置文字编码、画布尺寸、音频、快进等待、Direct3D 9 Shader Model 3.0 和光盘。光盘按照添加顺序挂载至 D:、E:、F:、G:。可选 ISO、BIN、CUE、CCD、IMG、MDS、MDF 和 NRG。BIN/CUE、CCD/IMG 与 MDS/MDF 的配套文件要放在同一目录，优先选择描述文件 CUE、CCD 或 MDS。
- 每个游戏有独立的 Wine 前缀，并单独保存运行报告。游戏也可能按原版行为直接把存档写到 `.exe` 旁。使用备份时，选择实际的存档目录。
- 运行失败时，检查设置中的 Windows 运行日志和该游戏的报告。报告保存在本机，其中包含游戏路径。分享前可先检查内容。

## 功能范围

独立运行器提供可调整大小的 macOS 窗口、系统全屏（⌃⌘F）、键盘、鼠标和由 Windows 游戏提供的菜单。Anime4K 等升频、运行中画面与音量覆盖层、按键映射和替换字体属于 Hitode 播放器的内部接口。YumePort 当前使用本地存档快照，覆盖范围为用户选定的存档文件夹。[独立运行器源码](https://github.com/hitode-project/hitode/tree/v0.3.0/apps/adv-run)

## 验证开发构建

从 YumePort 仓库运行。将 `HITODE_SOURCE` 设置为上一步构建的 `hitode-0.3.0` 绝对路径。测试使用仓库内的原创 Win32 样本，两次打开窗口、退出并读取与更新存档。

```sh
TEST_RUNNER_YUMEPORT_HITODE_TEST_RUNNER="$HITODE_SOURCE/target/macos/adv-run" \
TEST_RUNNER_YUMEPORT_HITODE_TEST_WINE="$HITODE_SOURCE/target/yumeport-wine/wine11-sse-strip" \
xcodebuild -scheme YumePort -destination 'platform=macOS' \
  -only-testing:YumePortTests/HitodeLauncherTests test
```
