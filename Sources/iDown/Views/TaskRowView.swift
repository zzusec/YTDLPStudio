import AppKit
import SwiftUI

public struct TaskRowView: View {
    public let task: DownloadTaskItem
    public let showBottomDivider: Bool
    public let onCancel: () -> Void
    public let onRetry: () -> Void
    public let onRemove: () -> Void
    public let onOpenFile: () -> Void
    public let onRevealInFinder: () -> Void

    @State private var isHovering = false
    @State private var showLogs = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 13) {
                thumbnailView

                VStack(alignment: .leading, spacing: 5) {
                    Text(task.displayTitle)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(MagpiePalette.ink)
                        .lineLimit(1)
                        .truncationMode(.tail)

                    if task.status.isActive {
                        activeProgressRow
                    } else if task.status == .failed, let err = task.errorMessage {
                        Text(err)
                            .font(.system(size: 11.5))
                            .foregroundStyle(Color.red.opacity(0.9))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    } else {
                        metadataSubtitleRow
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                trailingActions
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(isHovering ? MagpiePalette.rowHover : Color.clear)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                if task.status == .completed {
                    onOpenFile()
                }
            }
            .onHover { hovering in
                withAnimation(AppMotion.quickFade) {
                    isHovering = hovering
                }
            }

            if showLogs && !task.recentLogs.isEmpty {
                logDrawer
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
            }

            if showBottomDivider {
                Divider()
                    .overlay(MagpiePalette.separator)
                    .padding(.leading, 113)
            }
        }
    }

    private var thumbnailView: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(MagpiePalette.pill)

            if let thumbStr = task.metadata?.thumbnailURL, let url = URL(string: thumbStr) {
                AsyncImage(url: url) { phase in
                    if case .success(let image) = phase {
                        image
                            .resizable()
                            .scaledToFill()
                            .frame(width: 86, height: 50)
                            .clipped()
                    } else {
                        placeholderGlyph
                    }
                }
                .frame(width: 86, height: 50)
            } else {
                placeholderGlyph
            }

            if let dur = task.metadata?.formattedDuration {
                Text(dur)
                    .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 4.5)
                    .padding(.vertical, 1.5)
                    .background(Color.black.opacity(0.62))
                    .clipShape(RoundedRectangle(cornerRadius: 3.5, style: .continuous))
                    .padding(4)
            }
        }
        .frame(width: 86, height: 50)
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(MagpiePalette.hairline, lineWidth: 0.5)
        )
    }

    private var placeholderGlyph: some View {
        Image(systemName: task.quality.isAudioOnly ? "waveform" : "play.rectangle")
            .font(.system(size: 16, weight: .regular))
            .foregroundStyle(MagpiePalette.faint)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var metadataSubtitleRow: some View {
        HStack(spacing: 6) {
            SiteTagView(task.metadata?.siteBadge ?? URLParser.detectSiteBadge(for: task.sourceURL))

            if let uploader = task.metadata?.uploader, !uploader.isEmpty {
                Text(uploader)
                    .font(.system(size: 11.5))
                    .foregroundStyle(MagpiePalette.muted)
                    .lineLimit(1)
                Text("·")
                    .font(.system(size: 11.5))
                    .foregroundStyle(MagpiePalette.faint)
            }

            Text(task.quality.shortLabel)
                .font(.system(size: 11.5))
                .foregroundStyle(MagpiePalette.muted)

            if !task.sizeText.isEmpty {
                Text("· \(task.sizeText)")
                    .font(.system(size: 11.5).monospacedDigit())
                    .foregroundStyle(MagpiePalette.faint)
            }

            if task.status == .cancelled {
                Text("· 已取消")
                    .font(.system(size: 11.5))
                    .foregroundStyle(MagpiePalette.faint)
            }
        }
    }

    private var activeProgressRow: some View {
        HStack(spacing: 10) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(MagpiePalette.pill)
                    Capsule(style: .continuous)
                        .fill(MagpiePalette.ink)
                        .frame(width: max(4, geo.size.width * CGFloat(min(max(task.progress, 0), 100) / 100.0)))
                }
            }
            .frame(width: 120, height: 4)

            Text(task.status == .fetchingInfo ? "解析中…" : (task.status == .processing ? "合并中…" : String(format: "%.0f%%", task.progress)))
                .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                .foregroundStyle(MagpiePalette.muted)

            if !task.speedText.isEmpty {
                Text(task.speedText)
                    .font(.system(size: 11.5).monospacedDigit())
                    .foregroundStyle(MagpiePalette.faint)
            }

            if !task.etaText.isEmpty {
                Text(task.etaText)
                    .font(.system(size: 11.5).monospacedDigit())
                    .foregroundStyle(MagpiePalette.faint)
            }
        }
    }

    @ViewBuilder
    private var trailingActions: some View {
        HStack(spacing: 2) {
            if task.status == .completed {
                MagpieIconButton(
                    systemName: "play.fill",
                    helpText: task.quality.isAudioOnly ? "播放音频" : "播放视频",
                    action: onOpenFile
                )
                MagpieIconButton(
                    systemName: "folder",
                    helpText: "在访达中显示",
                    action: onRevealInFinder
                )
            } else if task.status == .failed || task.status == .cancelled {
                MagpieIconButton(
                    systemName: "arrow.clockwise",
                    helpText: "重试下载",
                    action: onRetry
                )
            } else if task.status.isActive {
                MagpieIconButton(
                    systemName: "xmark",
                    helpText: "取消下载",
                    action: onCancel
                )
            }

            Menu {
                if let saved = task.savedFilePath {
                    Button("复制文件路径") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(saved, forType: .string)
                    }
                }
                Button("复制原始链接") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(task.sourceURL, forType: .string)
                }
                if !task.recentLogs.isEmpty {
                    Button(showLogs ? "收起运行日志" : "查看运行日志") {
                        withAnimation(reduceMotion ? AppMotion.quickFade : AppMotion.snappySpring) {
                            showLogs.toggle()
                        }
                    }
                }
                if !task.status.isActive {
                    Divider()
                    Button("重新下载") {
                        onRetry()
                    }
                    Button("移除记录", role: .destructive) {
                        onRemove()
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(MagpiePalette.muted)
                    .frame(width: 28, height: 28)
                    .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .frame(width: 28, height: 28)
        }
    }

    private var logDrawer: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(task.recentLogs.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(MagpiePalette.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
            }
            .padding(9)
        }
        .frame(maxHeight: 110)
        .background(MagpiePalette.canvas)
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(MagpiePalette.hairline, lineWidth: 0.5)
        )
    }
}
