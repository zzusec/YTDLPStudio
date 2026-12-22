import SwiftUI

public struct MainView: View {
    @ObservedObject public var manager: DownloadManager
    @FocusState private var isURLFieldFocused: Bool

    public init(manager: DownloadManager) {
        self.manager = manager
    }

    public var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()

            VStack(alignment: .leading, spacing: 14) {
                composerCard
                if manager.isInspectingPreview || manager.previewMetadata != nil || manager.previewError != nil {
                    previewBanner
                }
                taskListHeader
                taskListContent
            }
            .padding(18)
        }
        .frame(minWidth: 760, minHeight: 560)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            isURLFieldFocused = true
        }
        .task {
            await manager.refreshEnvironment()
        }
    }

    private var headerBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                Text("YTDLPStudio")
                    .font(.system(size: 15, weight: .semibold))
                Text("抖音无水印 · 全网视频下载")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            environmentCapsule
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 11)
        .background(.bar)
    }

    private var environmentCapsule: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(manager.environmentInfo.isReady ? Color.green : Color.orange)
                .frame(width: 7, height: 7)

            if manager.environmentInfo.isReady {
                Text("yt-dlp \(manager.environmentInfo.ytdlpVersion ?? "已就绪")")
                    .font(.system(size: 11.5).monospacedDigit())
                    .foregroundStyle(.secondary)
            } else {
                Text("未检测到 yt-dlp")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.orange)
            }

            if let ffVer = manager.environmentInfo.ffmpegVersion {
                Text("· ffmpeg \(ffVer)")
                    .font(.system(size: 11.5).monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            if manager.environmentInfo.douyinPluginReady {
                Text("· 抖音增强已启用")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(Color.primary.opacity(0.05))
        .clipShape(Capsule())
    }

    private var composerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "link")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)

                    TextField(
                        "粘贴抖音分享口令（自动提取网址）或 YouTube / B站 / TikTok 视频链接…",
                        text: $manager.inputText
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5))
                    .focused($isURLFieldFocused)
                    .onChange(of: manager.inputText) { newValue in
                        manager.handleInputChange(newValue)
                    }
                    .onSubmit {
                        manager.enqueueFromInput()
                    }

                    if !manager.inputText.isEmpty {
                        Button {
                            manager.inputText = ""
                            manager.handleInputChange("")
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.plain)
                        .help("清空输入")
                    }
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(
                            isURLFieldFocused ? Color.accentColor.opacity(0.65) : Color.primary.opacity(0.14),
                            lineWidth: 1
                        )
                )

                Button {
                    manager.pasteFromClipboard()
                } label: {
                    Label("粘贴", systemImage: "doc.on.clipboard")
                }
                .buttonStyle(TactileButtonStyle(kind: .secondary))

                Button {
                    manager.previewInputURL()
                } label: {
                    Label("解析预览", systemImage: "magnifyingglass")
                }
                .buttonStyle(TactileButtonStyle(kind: .secondary))
                .disabled(manager.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || manager.isInspectingPreview)

                Button {
                    manager.enqueueFromInput()
                } label: {
                    Label("立即下载", systemImage: "arrow.down.to.line")
                }
                .buttonStyle(TactileButtonStyle(kind: .primary))
                .disabled(manager.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !manager.environmentInfo.isReady)
            }

            if let hint = manager.extractedURLHint {
                HStack(spacing: 5) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.accentColor)
                    Text(hint)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            HStack(spacing: 16) {
                HStack(spacing: 6) {
                    Text("画质格式")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Picker("", selection: $manager.selectedQuality) {
                        ForEach(QualityPreset.allCases) { preset in
                            Text(preset.title).tag(preset)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 175)
                }

                HStack(spacing: 6) {
                    Text("Cookie")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Picker("", selection: $manager.selectedCookieSource) {
                        ForEach(CookieSource.allCases) { source in
                            Text(source.title).tag(source)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 195)
                    .onChange(of: manager.selectedCookieSource) { newVal in
                        if newVal == .customFile && manager.customCookieFilePath == nil {
                            manager.chooseCustomCookieFile()
                        }
                    }

                    if manager.selectedCookieSource == .customFile {
                        Button("选择文件…") {
                            manager.chooseCustomCookieFile()
                        }
                        .buttonStyle(TactileButtonStyle(kind: .subtle))
                    }
                }

                Spacer()

                HStack(spacing: 6) {
                    Image(systemName: "folder")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Text(manager.outputDirectory)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.head)
                        .frame(maxWidth: 190, alignment: .trailing)
                        .help(manager.outputDirectory)

                    Button("更改…") {
                        manager.chooseOutputDirectory()
                    }
                    .buttonStyle(TactileButtonStyle(kind: .subtle))

                    Button {
                        manager.openOutputDirectory()
                    } label: {
                        Image(systemName: "arrow.up.forward.app")
                            .font(.system(size: 11.5))
                    }
                    .buttonStyle(TactileButtonStyle(kind: .subtle))
                    .help("在访达中打开保存目录")
                }
            }
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
        )
    }

    @ViewBuilder
    private var previewBanner: some View {
        if manager.isInspectingPreview {
            HStack(spacing: 10) {
                ProgressView()
                    .controlSize(.small)
                Text("正在解析视频标题、封面与可用流信息…")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(12)
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        } else if let err = manager.previewError {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                Text(err)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
                Spacer()
                Button {
                    manager.previewError = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
            }
            .padding(12)
            .background(Color.red.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        } else if let meta = manager.previewMetadata {
            HStack(spacing: 12) {
                if let thumb = meta.thumbnailURL, let url = URL(string: thumb) {
                    AsyncImage(url: url) { phase in
                        if case .success(let image) = phase {
                            image.resizable().scaledToFill()
                        } else {
                            Color.primary.opacity(0.06)
                        }
                    }
                    .frame(width: 80, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        SiteBadgeView(meta.siteBadge)
                        if let uploader = meta.uploader {
                            Text(uploader)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                        if let dur = meta.formattedDuration {
                            Text("· \(dur)")
                                .font(.system(size: 12).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        if let res = meta.resolutionText {
                            Text("· \(res)")
                                .font(.system(size: 12).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text(meta.title)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                }

                Spacer()

                Button("加入下载") {
                    manager.enqueueFromInput()
                }
                .buttonStyle(TactileButtonStyle(kind: .primary))
            }
            .padding(12)
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(Color.accentColor.opacity(0.35), lineWidth: 1)
            )
        }
    }

    private var taskListHeader: some View {
        HStack {
            Text("下载队列 (\(manager.tasks.count))")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)

            Spacer()

            if manager.tasks.contains(where: { !$0.status.isActive }) {
                Button("清理已结束任务") {
                    manager.clearFinishedTasks()
                }
                .buttonStyle(TactileButtonStyle(kind: .subtle))
            }
        }
    }

    @ViewBuilder
    private var taskListContent: some View {
        if manager.tasks.isEmpty {
            VStack(spacing: 10) {
                Spacer()
                Image(systemName: "square.and.arrow.down.on.square")
                    .font(.system(size: 32, weight: .regular))
                    .foregroundStyle(.tertiary)
                Text("复制视频分享链接，一键无水印保存")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
                Text("直接粘贴抖音口令文本（含 v.douyin.com 短链）即可自动提取并无水印下载；同时支持 YouTube、Bilibili、TikTok、小红书等 1700+ 站点。")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 460)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.primary.opacity(0.02))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        } else {
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(manager.tasks) { task in
                        TaskRowView(
                            task: task,
                            onCancel: { manager.cancelTask(task.id) },
                            onRetry: { manager.retryTask(task.id) },
                            onRemove: { manager.removeTask(task.id) },
                            onOpenFile: { manager.openSavedFile(task) },
                            onRevealInFinder: { manager.revealInFinder(task) }
                        )
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }
}
