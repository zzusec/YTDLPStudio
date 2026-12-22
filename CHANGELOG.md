# Changelog

## [0.4.0] - 2026-12-22

### Changed
- 应用与仓库正式更名为 **iDown**（本地目录 `/Users/hx10/iDown`、应用包 `/Applications/iDown.app`、Bundle ID `com.zzusec.idown`、GitHub 仓库 `zzusec/idown`），与 `iSnip` 保持一致的命名风格，并自动迁移历史任务记录。

## [0.3.1] - 2026-12-22

### Added
- 新增智能短标题与关键词提炼引擎（`TitleCondenser`）：自动剥离 `#话题`、`@提及` 与口水寒暄前缀，结合自然语义分句与 `NaturalLanguage` 词性分词提取核心关键词，确保界面展示标题与保存落盘文件名不超过 20 个汉字，并支持重名文件自动防撞编号。

## [0.2.0] - 2026-12-22

### Changed
- 界面全面重构为 Magpie 极简视觉风格：隐藏冗余系统标题栏实现沉浸一体化顶栏、单一悬浮输入舱（Omni-Composer）、扁平药丸菜单胶囊与圆角分组精细列表。

## [0.1.0] - 2026-12-22

### Added
- 初始发布 macOS 原生图形化桌面应用（`arm64` + `x86_64` Universal Binary），内置 `yt-dlp` 抖音无水印增强插件。
