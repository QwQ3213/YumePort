# YumePort 项目目录

YumePort 是面向 macOS 的本地视觉小说启动器，首版支持吉里吉里（KRKR）游戏。项目以一个原生 SwiftUI App target 起步，用目录区分界面、游戏数据和运行时。下图包含规划中的目录，随对应功能落地创建。

## 目录树

```text
YumePort/
├── YumePort.xcodeproj/             Xcode 项目和构建目标
├── YumePort/                      macOS 应用 target
│   ├── App/                       应用入口、窗口和依赖装配
│   ├── Features/
│   │   ├── Library/               游戏导入、浏览和选中状态
│   │   ├── GameDetails/           启动、设置、元数据和存档操作
│   │   ├── Settings/              应用设置、运行时配置和更新查询
│   │   └── Statistics/            游玩时长和记录
│   ├── Models/                    游戏条目、运行会话等共用数据类型
│   ├── Services/
│   │   ├── Library/               本地目录导入、持久化和路径解析
│   │   ├── Runtime/               KRKR / Hitode 适配、进程启动和退出事件
│   │   ├── Playtime/              游玩会话记录和累计时长
│   │   └── Updates/               按需查询 GitHub 发布版本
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
- `Services/Runtime/` 接收游戏位置，按游戏入口启动对应运行器，并向调用方报告启动和退出。`Services/Playtime/` 基于实际启动成功的运行会话保存时长，详情页读取已有记录。启动失败和只浏览详情都不产生游玩记录。
- 游戏目录由用户选择。资料库记录并解析该位置，详情页展示能在 Finder 中定位的路径。用户的游戏文件、存档和游玩会话保存在本地，自有界面资源才放进应用资源目录。测试素材使用可再分发的样本。 [开发技能](../Skills/yumeport-development/SKILL.md)
