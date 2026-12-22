# Changelog

## [0.3.0] - 2026-12-22

### Changed
- 品牌正式定名 **iReel**（Bundle ID `com.zzusec.ireel`，应用包 `/Applications/iReel.app`，仓库迁移至 `zzusec/iReel`）。
- 安装脚本自动迁移旧版历史下载记录并将旧版应用包移入废纸篓。

## [0.2.1] - 2026-12-22

### Added
- 正式开源发布（MIT License），完善中英文开源说明文档与 Universal Release 安装包构建。
- 构建脚本新增 `strip -x` 剥离本地编译调试路径符号，清理测试样本路径。

## [0.2.0] - 2026-12-22

### Changed
- 界面全面重构为 Magpie 极简视觉风格：隐藏冗余系统标题栏实现沉浸一体化顶栏、采用温润微冷中性色板（`#F6F6F8` / `#111113`）与墨黑胶囊主按钮。
- 合并输入与参数区为单一悬浮输入舱（Omni-Composer），以扁平药丸菜单胶囊替代传统系统下拉框。
- 下载任务重构为圆角分组精细列表（缩略图内嵌时长角标、轻盈图标操作与 `⋯` 菜单、支持双击播放与悬停微高亮），同步升级极简黑曜石应用图标。

## [0.1.0] - 2026-12-22

### Added
- 初始发布 macOS 原生图形化桌面应用（`arm64` + `x86_64` Universal Binary）。
- 内置 `yt-dlp` 抖音无水印增强插件（`douyin-nowm`），支持 `v.douyin.com` 短链、`douyin.com/video`、`modal_id` 链接与口令文本免 Cookie 无水印下载。
