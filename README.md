# AuraPick

优雅简洁的 iOS 27 Liquid Glass 风格随机结果生成器。

## 主要功能

- **自定义可选项**：自由添加、批量导入、点击重命名、排序和删除任意可选项。
- **灵活随机规则**：自由设定每次随机抽取的数量，并可切换「允许重复 / 不重复」。
- **状态持久保存**：每次抽取结果、可选项与参数设置实时持久化，彻底关闭 App 后重新打开依然保持上次状态。
- **多随机方案管理**：支持创建多个自定义命名、图标与主题色方案，顶部胶囊栏一键切换。
- **灵活启动模式**：可为任意方案设为「默认启动方案」每次打开自动进入；未设置默认时，每次启动自动恢复上次关闭时使用的方案。
- **iOS 27 液态玻璃美学**：自适应浅色 / 深色模式与原生 Liquid Glass 质感，完美适配 iPhone 14 Plus 刘海屏与全系 iPhone 安全区域。

## 自动构建与下载

每次推送至 `main` 分支后，GitHub Actions 会自动在 macOS 环境中通过 XcodeGen 编译 `arm64` IPA，并在 IPA 的 `Info.plist` 中写入 `CFBundleShortVersionString` 与 `CFBundleVersion` 版本号，自动发布到本仓库的 [Releases](https://github.com/NaUuuu/AuraPick/releases)。
