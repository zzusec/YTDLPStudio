# iDown

Minimalist native macOS video downloader powered by [`yt-dlp`](https://github.com/yt-dlp/yt-dlp) & `ffmpeg`, with a built-in **watermark-free Douyin short-link extractor plugin**. Built with Swift & SwiftUI (`arm64` + `x86_64` Universal Binary).

基于 `yt-dlp` 与 `ffmpeg` 构建的极简原生 macOS 视频下载桌面应用（SwiftUI 通用二进制），内置**抖音免 Cookie 无水印增强解析插件**，同时支持 YouTube、Bilibili、TikTok、小红书、X/Twitter 等 1700+ 站点。

---

## 核心特性 / Features

- **抖音口令即粘即下（免登录无水印）**：直接粘贴整段抖音分享口令文本（自动提取 `v.douyin.com` 短链、`douyin.com/video/...`、`modal_id` 弹窗链接），内置 `yt-dlp` 插件自动解析高清无水印 H.264 MP4 视频流，解决原版 `yt-dlp` 直连 `403 / Fresh cookies needed` 的痛点。
- **智能短标题与干净文件名（`<= 20` 汉字）**：自动剥离 `#话题标签`、`@提及` 与口水寒暄词，通过语义断句与系统 `NaturalLanguage` 分词浓缩核心关键词作为视频标题与保存文件名。
- **全平台 `yt-dlp` 能力覆盖**：完整调用本机 `yt-dlp` + `ffmpeg`，支持最佳兼容 MP4（优先 `avc1 + mp4a`，QuickTime / 剪映 / 微信开箱即用）、1080p、720p、4K 原画以及仅提取音频（M4A / MP3）。
- **极简无打扰交互**：沉浸式一体化无框顶栏、单一悬浮输入舱（Omni-Composer）、扁平药丸菜单胶囊、精细分组列表（支持双击直接播放、一键在访达中定位、内联运行日志查看），自适应浅色与深色模式。
- **按需挂载浏览器 Cookie**：一键切换读取 Chrome、Safari、Edge、Firefox、Brave 或自定义 `cookies.txt` 以访问会员或登录受限内容。

## 环境准备 / Prerequisites

需在 macOS 13.0+ 上预先通过 Homebrew 安装 `yt-dlp` 与 `ffmpeg`：

```bash
brew install yt-dlp ffmpeg
```

## 安装使用 / Installation

### 方式一：下载预编译安装包
前往 [GitHub Releases](https://github.com/zzusec/idown/releases) 下载最新 `idown-macos-universal-v*.dmg`（或 `.zip`），拖入 `/Applications` 即可运行。若首次打开提示未公证，执行：

```bash
xattr -cr /Applications/iDown.app
```

### 方式二：从源码编译安装

```bash
git clone https://github.com/zzusec/idown.git
cd idown

# 运行单元、回归与冒烟测试
bash scripts/regression-test.sh
bash scripts/smoke-test.sh

# 编译 Universal Binary 并安装至 /Applications/iDown.app
bash scripts/install-local.sh --open
```

## 开源协议 / License

[MIT License](./LICENSE)
