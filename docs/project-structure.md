# YumePort 项目目录

YumePort 是面向 macOS 的本地视觉小说启动器，首版支持吉里吉里（KRKR）游戏。项目以一个原生 SwiftUI App target 起步，用目录区分界面、游戏数据和运行时。下图包含规划中的目录，随对应功能落地创建。

## GitHub 参考项目

| 项目 | 仓库里的组织方式 | YumePort 采用的做法 |
| --- | --- | --- |
| IINA | `iina.xcodeproj` 和 `iina/` 位于根目录，应用资源在 `iina/Assets.xcassets`，外部依赖另放在 `deps/`。 [IINA 仓库](https://github.com/iina/iina) | 应用代码及自有资源放在 app 目录，运行时依赖独立维护。 |
| Maccy | 根目录有 `MaccyTests/` 和 `MaccyUITests/`，`Maccy/` 内有 `Views/`、`Models/` 和资源。 [Maccy 仓库](https://github.com/p0deje/Maccy) · [应用目录](https://github.com/p0deje/Maccy/tree/master/Maccy) | 测试和 app target 并列。应用内部按具体功能放页面，共用的数据类型放 `Models/`。 |
| Whisky | `Whisky/` 包含视图和应用资源，和有独立 `Package.swift` 的 `WhiskyKit/` 并列。该仓库已归档。 [Whisky 仓库](https://github.com/Whisky-App/Whisky) · [WhiskyKit](https://github.com/Whisky-App/Whisky/tree/main/WhiskyKit) | 游戏启动和进程管理有单独的边界。首版先放在 `Services/Runtime/`，出现独立复用需求时再考虑拆成 Swift Package。 |

## 目录树

```text
YumePort/
├── YumePort.xcodeproj/             Xcode 项目和构建目标
├── YumePort/                      macOS 应用 target
│   ├── App/                       应用入口、窗口和依赖装配
│   ├── Features/
│   │   ├── Library/               游戏导入、浏览和选中状态
│   │   └── GameDetails/           启动、累计游玩时间和本地路径
│   ├── Models/                    游戏条目、运行会话等共用数据类型
│   ├── Services/
│   │   ├── Library/               本地目录导入、持久化和路径解析
│   │   ├── Runtime/               KRKR 适配、进程启动和退出事件
│   │   └── Playtime/              游玩会话记录和累计时长
│   ├── DesignSystem/
│   │   └── Components/            跨界面共用的 SwiftUI 控件
│   └── Resources/                 资源目录、Assets.xcassets、Localizable.xcstrings
├── YumePortTests/                  导入、运行会话与时长汇总的测试
├── YumePortUITests/               界面具备可测试流程后创建
├── docs/                          架构和工程说明
│   └── project-structure.md       本文件
├── Skills/                        项目技能和入口索引
├── AGENTS.md                      Agent 入口与协作规范
└── README.md                      项目入口
```

## 文件放置约定

- 某个页面专用的视图和状态和该页面一起放在 `Features/` 下。多个页面共同使用的控件放进 `DesignSystem/Components/`。更换视觉方案应只涉及视图、状态呈现和样式。
- `Services/Runtime/` 接收游戏位置，负责启动 KRKR 并向调用方报告启动和退出。`Services/Playtime/` 基于实际启动成功的运行会话保存时长，详情页读取已有记录。启动失败和只浏览详情都不产生游玩记录。
- 游戏目录由用户选择。资料库记录并解析该位置，详情页展示能在 Finder 中定位的路径。用户的游戏文件、存档和游玩会话保存在本地，自有界面资源才放进应用资源目录。测试素材使用可再分发的样本。 [开发技能](../Skills/yumeport-development/SKILL.md)

## SwiftPieces 接入

主界面采用原生 SwiftUI。按需求挑选 SwiftPieces 的单文件组件并适配 macOS，复用组件放在 `DesignSystem/Components/`。可以先在游戏库的字母分组列表评估 `IndexScrubber`。上游组件依赖 `UIKit` 的动态颜色与字母索引，移植时需要换成 macOS 的颜色和分组来源，并验证鼠标、键盘及辅助功能。游戏库的大图、封面浏览和详情页属于 YumePort 的界面设计。 [SwiftPieces 接入指南](https://swiftpieces.com/docs/installation) · [Index Scrubber 源码](https://github.com/Saivion/SwiftPieces/blob/main/registry/swift/navigation/IndexScrubber.swift)
