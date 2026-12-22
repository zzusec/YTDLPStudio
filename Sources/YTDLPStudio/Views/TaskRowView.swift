import SwiftUI

public struct TaskRowView: View {
    public let task: DownloadTaskItem
    public let onCancel: () -> Void
    public let onRetry: () -> Void
    public let onRemove: () -> Void
    public let onOpenFile: () -> Void
    public let onRevealInFinder: () -> Void

    @State private var showLogs = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                thumbnailBox

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        SiteBadgeView(task.metadata?.siteBadge ?? URLParser.detectSiteBadge(for: task.sourceURL))

                        Text(task.quality.shortLabel)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.primary.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))

                        if let uploader = task.metadata?.uploader, !uploader.isEmpty {
                            Text("· \(uploader)")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        if let dur = task.metadata?.formattedDuration {
                            Text("· \(dur)")
                                .font(.system(size: 12).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }

                        Spacer()
                        statusBadge
                    }

                    Text(task.displayTitle)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .textSelection(.enabled)

                    if task.status.isActive {
                        progressSection
                    } else if task.status == .failed, let err = task.errorMessage {
                        HStack(spacing: 5) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.red)
                            Text(err)
                                .font(.system(size: 12))
                                .foregroundStyle(.red)
                                .lineLimit(2)
                                .textSelection(.enabled)
                        }
                    } else if task.status == .completed, let savedPath = task.savedFilePath {
                        Text(savedPath)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                    }

                    actionRow
                }
            }

            if showLogs && !task.recentLogs.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(task.recentLogs.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                    }
                    .padding(8)
                }
                .frame(maxHeight: 120)
                .background(Color(nsColor: .textBackgroundColor).opacity(0.7))
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )
            }
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private var thumbnailBox: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.primary.opacity(0.06))

            if let thumbStr = task.metadata?.thumbnailURL, let url = URL(string: thumbStr) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        placeholderIcon
                    }
                }
            } else {
                placeholderIcon
            }
        }
        .frame(width: 96, height: 64)
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        )
    }

    private var placeholderIcon: some View {
        Image(systemName: task.quality.isAudioOnly ? "waveform" : "film")
            .font(.system(size: 20, weight: .medium))
            .foregroundStyle(.tertiary)
    }

    private var progressSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            ProgressView(value: task.progress, total: 100.0)
                .progressViewStyle(.linear)

            HStack(spacing: 10) {
                Text(String(format: "%.1f%%", task.progress))
                    .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(.primary)

                if !task.sizeText.isEmpty {
                    Text(task.sizeText)
                        .font(.system(size: 11.5).monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                if !task.speedText.isEmpty {
                    Text(task.speedText)
                        .font(.system(size: 11.5).monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                if !task.etaText.isEmpty {
                    Text(task.etaText)
                        .font(.system(size: 11.5).monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }
        }
    }

    @ViewBuilder
    private var statusBadge: some View {
        switch task.status {
        case .completed:
            Label("已完成", systemImage: "checkmark.circle.fill")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.green)
        case .failed:
            Label("失败", systemImage: "xmark.circle.fill")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.red)
        case .cancelled:
            Text("已取消")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
        default:
            Text(task.status.label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Color.accentColor)
        }
    }

    private var actionRow: some View {
        HStack(spacing: 8) {
            if task.status == .completed {
                Button(action: onOpenFile) {
                    Label(task.quality.isAudioOnly ? "播放音频" : "播放视频", systemImage: "play.fill")
                }
                .buttonStyle(TactileButtonStyle(kind: .subtle))

                Button(action: onRevealInFinder) {
                    Label("在访达中显示", systemImage: "folder")
                }
                .buttonStyle(TactileButtonStyle(kind: .subtle))
            }

            if task.status == .failed || task.status == .cancelled {
                Button(action: onRetry) {
                    Label("重试", systemImage: "arrow.clockwise")
                }
                .buttonStyle(TactileButtonStyle(kind: .subtle))
            }

            if task.status.isActive {
                Button(action: onCancel) {
                    Label("取消", systemImage: "stop.fill")
                }
                .buttonStyle(TactileButtonStyle(kind: .subtle))
            }

            if !task.recentLogs.isEmpty {
                Button {
                    withAnimation(reduceMotion ? AppMotion.quickFade : AppMotion.snappySpring) {
                        showLogs.toggle()
                    }
                } label: {
                    Label(showLogs ? "收起日志" : "日志", systemImage: "terminal")
                }
                .buttonStyle(TactileButtonStyle(kind: .subtle))
            }

            Spacer()

            if !task.status.isActive {
                Button(action: onRemove) {
                    Image(systemName: "trash")
                        .font(.system(size: 11.5))
                }
                .buttonStyle(TactileButtonStyle(kind: .subtle))
                .help("从列表移除记录")
            }
        }
    }
}
