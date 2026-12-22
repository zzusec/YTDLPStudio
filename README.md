# YTDLPStudio

基于 `yt-dlp` 与 `ffmpeg` 构建的 macOS 原生图形化视频下载桌面应用（SwiftUI Universal Binary），内置**抖音免 Cookie 无水印增强插件**，支持直接粘贴抖音分享口令以及 YouTube、Bilibili、TikTok、小红书、X/Twitter 等 1700+ 视频站点下载。

## 核心特性

- **抖音口令与无水印直连**：直接粘贴抖音分享文案（自动提取 `v.douyin.com` 短链、`douyin.com/video/...`、`modal_id` 弹窗链），默认免登录提取高清无水印 H.264 MP4 视频流。
- **全网多平台支持**：完整复用本机 `yt-dlp` + `ffmpeg` 能力，支持最佳兼容 MP4（H.264 + AAC，可直接用 QuickTime 播放或微信发送）、1080p、720p、4K 原画及仅提取音频（M4A / MP3）。
- **浏览器 Cookie 按需挂载**：一键切换读取 Chrome、Safari、Edge、Firefox、Brave 或自定义 `cookies.txt` 以访问会员或登录受限视频。
- **实时队列与历史持久化**：并发任务调度、实时速度/百分比/剩余时间展示、内联日志查看、一键调用播放器或访达定位文件。

## 本地编译与安装

```bash
# 运行冒烟与回归测试
bash scripts/regression-test.sh
bash scripts/smoke-test.sh

# 编译 Universal .app 并安装至 /Applications/YTDLPStudio.app
bash scripts/install-local.sh --open
```
