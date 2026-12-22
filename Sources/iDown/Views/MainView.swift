import AppKit
import SwiftUI

public struct MainView: View {
    @ObservedObject public var manager: DownloadManager
    @FocusState private var isURLFieldFocused: Bool

    public init(manager: DownloadManager) {
        self.manager = manager
    }

    private var trimmedInput: String {
        manager.inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var folderDisplayName: String {
        let name = URL(fileURLWithPath: manager.outputDirectory).lastPathComponent
        return name.isEmpty ? manager.outputDirectory : name
    }

    public var body: some View {
        VStack(spacing: 0) {
            topChromeBar

            VStack(alignment: .leading, spacing: 14) {
                omniComposer
                if manager.isInspectingPreview || manager.previewMetadata != nil || manager.previewError != nil {
                    inlinePreviewStrip
                }
                queueSection
            }
            .padding(.horizontal, 22)
            .padding(.top, 4)
            .padding(.bottom, 20)
        }
        .frame(minWidth: 660, idealWidth: 700, minHeight: 460, idealHeight: 520)
        .ignoresSafeArea(.container, edges: .top)
        .background(MagpiePalette.canvas.ignoresSafeArea())
        .background(WindowConfigurator())
        .onAppear {
            isURLFieldFocused = true
        }
        .task {
            await manager.refreshEnvironment()
        }
    }

    // MARK: - Top Minimal Chrome (Traffic-light aligned, zero divider)

    private var topChromeBar: some View {
        HStack(spacing: 8) {
            // Align right beside native macOS traffic lights on the exact same horizontal band
            Color.clear
                .frame(width: 76, height: 1)

            Text("iDown")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(MagpiePalette.ink)
                .tracking(-0.2)

            Spacer()

            statusPill
        }
        .frame(height: 38)
        .padding(.trailing, 22)
        .padding(.bottom, 4)
    }

    private var statusPill: some View {
        HStack(spacing: 5.5) {
            Circle()
                .fill(manager.environmentInfo.isReady ? MagpiePalette.readyGreen : Color.orange)
                .frame(width: 6, height: 6)

            Text(statusSummaryText)
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundStyle(MagpiePalette.muted)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 3.5)
        .background(
            Capsule(style: .continuous)
                .fill(MagpiePalette.pill.opacity(0.85))
        )
        .help(statusTooltipText)
    }

    private var statusSummaryText: String {
        guard manager.environmentInfo.isReady else {
            return "未检测到 yt-dlp"
        }
        if let ver = manager.environmentInfo.ytdlpVersion {
            return manager.environmentInfo.douyinPluginReady ? "yt-dlp \(ver) · 抖音无水印" : "yt-dlp \(ver)"
        }
        return "yt-dlp 就绪"
    }

    private var statusTooltipText: String {
        let ytdlp = manager.environmentInfo.ytdlpPath ?? "未安装"
        let ff = manager.environmentInfo.ffmpegVersion.map { "ffmpeg \($0)" } ?? "未检测到 ffmpeg"
        return "引擎: \(ytdlp) · \(ff)"
    }

    // MARK: - Magpie Omni-Composer (Single clean surface, pill chips underneath)

    private var omniComposer: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "link")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(isURLFieldFocused ? MagpiePalette.ink : MagpiePalette.faint)

                TextField(
                    "粘贴抖音分享口令或视频链接，回车直接下载…",
                    text: $manager.inputText
                )
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .foregroundStyle(MagpiePalette.ink)
                .focused($isURLFieldFocused)
                .onChange(of: manager.inputText) { newValue in
                    manager.handleInputChange(newValue)
                }
                .onSubmit {
                    if !trimmedInput.isEmpty && manager.environmentInfo.isReady {
                        manager.enqueueFromInput()
                    }
                }

                if !trimmedInput.isEmpty {
                    Button {
                        manager.inputText = ""
                        manager.handleInputChange("")
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(MagpiePalette.faint)
                    }
                    .buttonStyle(.plain)
                    .help("清空")

                    MagpieIconButton(
                        systemName: "sparkle.magnifyingglass",
                        helpText: "解析预览标题与封面",
                        action: { manager.previewInputURL() }
                    )
                    .disabled(manager.isInspectingPreview)

                    Button {
                        manager.enqueueFromInput()
                    } label: {
                        HStack(spacing: 4) {
                            Text("下载")
                            Image(systemName: "arrow.down")
                                .font(.system(size: 10.5, weight: .bold))
                        }
                    }
                    .buttonStyle(MagpiePrimaryButtonStyle())
                    .disabled(!manager.environmentInfo.isReady)
                } else {
                    Button {
                        manager.pasteFromClipboard()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "doc.on.clipboard")
                                .font(.system(size: 11))
                            Text("粘贴")
                        }
                    }
                    .buttonStyle(MagpiePillButtonStyle())
                }
            }
            .padding(.top, 2)

            if let hint = manager.extractedURLHint {
                Text(hint)
                    .font(.system(size: 11.5))
                    .foregroundStyle(MagpiePalette.muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .padding(.leading, 23)
            }

            Divider()
                .overlay(MagpiePalette.separator)

            HStack(spacing: 8) {
                qualityChip
                cookieChip

                Spacer()

                folderChip
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(MagpiePalette.surface)
                .shadow(color: Color.black.opacity(0.035), radius: 10, x: 0, y: 3)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(
                    isURLFieldFocused ? MagpiePalette.ink.opacity(0.28) : MagpiePalette.hairline,
                    lineWidth: 1
                )
        )
    }

    private var qualityChip: some View {
        MagpieMenuPill(
            icon: manager.selectedQuality.isAudioOnly ? "waveform" : "film",
            label: manager.selectedQuality.shortLabel,
            selection: manager.selectedQuality,
            options: QualityPreset.allCases.map { .init(value: $0, title: $0.title) },
            onSelect: { manager.selectedQuality = $0 }
        )
    }

    private var cookieChip: some View {
        MagpieMenuPill(
            icon: "key",
            label: cookieShortTitle,
            selection: manager.selectedCookieSource,
            options: CookieSource.allCases.map { .init(value: $0, title: $0.title) },
            onSelect: { source in
                if source == .customFile {
                    manager.chooseCustomCookieFile()
                } else {
                    manager.selectedCookieSource = source
                }
            }
        )
    }

    private var cookieShortTitle: String {
        switch manager.selectedCookieSource {
        case .none: return "免 Cookie"
        case .chrome: return "Chrome"
        case .safari: return "Safari"
        case .edge: return "Edge"
        case .firefox: return "Firefox"
        case .brave: return "Brave"
        case .customFile: return "cookies.txt"
        }
    }

    private var folderChip: some View {
        MagpieMenuPill(
            icon: "folder",
            label: folderDisplayName,
            selection: Optional<Int>.none,
            options: [
                .init(value: 0, title: "在访达中打开目录"),
                .init(value: 1, title: "更改保存目录…")
            ],
            onSelect: { choice in
                if choice == 0 {
                    manager.openOutputDirectory()
                } else {
                    manager.chooseOutputDirectory()
                }
            }
        )
        .help(manager.outputDirectory)
    }

    // MARK: - Inline Preview Strip

    @ViewBuilder
    private var inlinePreviewStrip: some View {
        if manager.isInspectingPreview {
            HStack(spacing: 9) {
                ProgressView()
                    .controlSize(.small)
                Text("正在解析视频信息…")
                    .font(.system(size: 12))
                    .foregroundStyle(MagpiePalette.muted)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(MagpiePalette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(MagpiePalette.hairline, lineWidth: 1)
            )
        } else if let err = manager.previewError {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.circle")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Color.red)
                Text(err)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.red.opacity(0.92))
                    .lineLimit(2)
                    .textSelection(.enabled)
                Spacer()
                Button {
                    manager.previewError = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(MagpiePalette.muted)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(MagpiePalette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Color.red.opacity(0.25), lineWidth: 1)
            )
        } else if let meta = manager.previewMetadata {
            HStack(spacing: 12) {
                if let thumb = meta.thumbnailURL, let url = URL(string: thumb) {
                    AsyncImage(url: url) { phase in
                        if case .success(let image) = phase {
                            image.resizable().scaledToFill()
                        } else {
                            MagpiePalette.pill
                        }
                    }
                    .frame(width: 72, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(meta.title)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(MagpiePalette.ink)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        SiteTagView(meta.siteBadge)
                        if let uploader = meta.uploader {
                            Text(uploader)
                                .font(.system(size: 11.5))
                                .foregroundStyle(MagpiePalette.muted)
                        }
                        if let dur = meta.formattedDuration {
                            Text("· \(dur)")
                                .font(.system(size: 11.5).monospacedDigit())
                                .foregroundStyle(MagpiePalette.faint)
                        }
                        if let res = meta.resolutionText {
                            Text("· \(res)")
                                .font(.system(size: 11.5).monospacedDigit())
                                .foregroundStyle(MagpiePalette.faint)
                        }
                    }
                }

                Spacer()

                Button("立即下载") {
                    manager.enqueueFromInput()
                }
                .buttonStyle(MagpiePrimaryButtonStyle())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(MagpiePalette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(MagpiePalette.hairline, lineWidth: 1)
            )
        }
    }

    // MARK: - Queue Section (Magpie Grouped Surface List)

    @ViewBuilder
    private var queueSection: some View {
        if manager.tasks.isEmpty {
            VStack(spacing: 8) {
                Spacer()
                Image(systemName: "arrow.down.circle")
                    .font(.system(size: 28, weight: .light))
                    .foregroundStyle(MagpiePalette.faint.opacity(0.75))

                Text("粘贴链接或抖音口令即可无水印保存")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(MagpiePalette.muted)

                Text("抖音 · Bilibili · YouTube · TikTok · 小红书 · X")
                    .font(.system(size: 11.5))
                    .foregroundStyle(MagpiePalette.faint)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("最近下载")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(MagpiePalette.muted)

                    Spacer()

                    if manager.tasks.contains(where: { !$0.status.isActive }) {
                        Button("清空记录") {
                            manager.clearFinishedTasks()
                        }
                        .font(.system(size: 11.5))
                        .foregroundStyle(MagpiePalette.muted)
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 2)

                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(manager.tasks.enumerated()), id: \.element.id) { index, task in
                            TaskRowView(
                                task: task,
                                showBottomDivider: index < manager.tasks.count - 1,
                                onCancel: { manager.cancelTask(task.id) },
                                onRetry: { manager.retryTask(task.id) },
                                onRemove: { manager.removeTask(task.id) },
                                onOpenFile: { manager.openSavedFile(task) },
                                onRevealInFinder: { manager.revealInFinder(task) }
                            )
                        }
                    }
                    .background(MagpiePalette.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(MagpiePalette.hairline, lineWidth: 1)
                    )
                }
            }
        }
    }
}
