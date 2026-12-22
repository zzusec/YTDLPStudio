import Foundation

public enum QualityPreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case bestMP4 = "best_mp4"
    case hd1080 = "hd_1080"
    case hd720 = "hd_720"
    case bestNative = "best_native"
    case audioM4A = "audio_m4a"
    case audioMP3 = "audio_mp3"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .bestMP4: return "最佳画质 (MP4 兼容)"
        case .hd1080: return "1080p 高清 (MP4)"
        case .hd720: return "720p 标清 (MP4)"
        case .bestNative: return "最高原画 (4K / HDR)"
        case .audioM4A: return "仅提取音频 (M4A)"
        case .audioMP3: return "仅提取音频 (MP3)"
        }
    }

    public var shortLabel: String {
        switch self {
        case .bestMP4: return "最佳 MP4"
        case .hd1080: return "1080p"
        case .hd720: return "720p"
        case .bestNative: return "原画"
        case .audioM4A: return "音频 M4A"
        case .audioMP3: return "音频 MP3"
        }
    }

    public var isAudioOnly: Bool {
        switch self {
        case .audioM4A, .audioMP3: return true
        default: return false
        }
    }

    public var formatSelector: String {
        switch self {
        case .bestMP4:
            return "bv*[vcodec^=avc1]+ba[acodec^=mp4a]/bv*[ext=mp4]+ba[ext=m4a]/b[ext=mp4]/bv*+ba/b"
        case .hd1080:
            return "bv*[height<=1080][vcodec^=avc1]+ba[acodec^=mp4a]/bv*[height<=1080]+ba/b[height<=1080]/b"
        case .hd720:
            return "bv*[height<=720][vcodec^=avc1]+ba[acodec^=mp4a]/bv*[height<=720]+ba/b[height<=720]/b"
        case .bestNative:
            return "bv*+ba/b"
        case .audioM4A:
            return "ba[ext=m4a]/ba/b"
        case .audioMP3:
            return "ba/b"
        }
    }

    public var audioFormat: String? {
        switch self {
        case .audioM4A: return "m4a"
        case .audioMP3: return "mp3"
        default: return nil
        }
    }
}

public enum CookieSource: String, CaseIterable, Codable, Identifiable, Sendable {
    case none = "none"
    case chrome = "chrome"
    case safari = "safari"
    case edge = "edge"
    case firefox = "firefox"
    case brave = "brave"
    case customFile = "custom_file"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .none: return "免 Cookie (抖音自动无水印)"
        case .chrome: return "Chrome 浏览器"
        case .safari: return "Safari 浏览器"
        case .edge: return "Edge 浏览器"
        case .firefox: return "Firefox 浏览器"
        case .brave: return "Brave 浏览器"
        case .customFile: return "自定义 cookies.txt"
        }
    }

    public var browserArgument: String? {
        switch self {
        case .chrome, .safari, .edge, .firefox, .brave:
            return rawValue
        case .none, .customFile:
            return nil
        }
    }
}

public enum TaskStatus: String, Codable, Sendable {
    case queued
    case fetchingInfo
    case downloading
    case processing
    case completed
    case failed
    case cancelled

    public var label: String {
        switch self {
        case .queued: return "排队中"
        case .fetchingInfo: return "解析视频信息…"
        case .downloading: return "下载中"
        case .processing: return "音视频封装中…"
        case .completed: return "已完成"
        case .failed: return "下载失败"
        case .cancelled: return "已取消"
        }
    }

    public var isActive: Bool {
        switch self {
        case .queued, .fetchingInfo, .downloading, .processing:
            return true
        case .completed, .failed, .cancelled:
            return false
        }
    }
}

public struct VideoMetadata: Codable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var uploader: String?
    public var durationSeconds: Double?
    public var thumbnailURL: String?
    public var webpageURL: String?
    public var siteBadge: String
    public var resolutionText: String?

    public init(
        id: String,
        title: String,
        uploader: String? = nil,
        durationSeconds: Double? = nil,
        thumbnailURL: String? = nil,
        webpageURL: String? = nil,
        siteBadge: String,
        resolutionText: String? = nil
    ) {
        self.id = id
        self.title = title
        self.uploader = uploader
        self.durationSeconds = durationSeconds
        self.thumbnailURL = thumbnailURL
        self.webpageURL = webpageURL
        self.siteBadge = siteBadge
        self.resolutionText = resolutionText
    }

    public var formattedDuration: String? {
        guard let sec = durationSeconds, sec > 0, sec.isFinite else { return nil }
        let total = Int(sec.rounded())
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }
}

public struct ProgressUpdate: Equatable, Sendable {
    public var percent: Double
    public var totalSizeText: String
    public var speedText: String
    public var etaText: String

    public init(percent: Double, totalSizeText: String, speedText: String, etaText: String) {
        self.percent = percent
        self.totalSizeText = totalSizeText
        self.speedText = speedText
        self.etaText = etaText
    }
}

public struct DownloadTaskItem: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var sourceURL: String
    public var createdAt: Date
    public var quality: QualityPreset
    public var cookieSource: CookieSource
    public var customCookieFilePath: String?
    public var outputDirectory: String
    public var status: TaskStatus
    public var progress: Double
    public var speedText: String
    public var etaText: String
    public var sizeText: String
    public var metadata: VideoMetadata?
    public var savedFilePath: String?
    public var errorMessage: String?
    public var recentLogs: [String]

    public init(
        id: UUID = UUID(),
        sourceURL: String,
        createdAt: Date = Date(),
        quality: QualityPreset,
        cookieSource: CookieSource,
        customCookieFilePath: String? = nil,
        outputDirectory: String,
        status: TaskStatus = .queued,
        progress: Double = 0,
        speedText: String = "",
        etaText: String = "",
        sizeText: String = "",
        metadata: VideoMetadata? = nil,
        savedFilePath: String? = nil,
        errorMessage: String? = nil,
        recentLogs: [String] = []
    ) {
        self.id = id
        self.sourceURL = sourceURL
        self.createdAt = createdAt
        self.quality = quality
        self.cookieSource = cookieSource
        self.customCookieFilePath = customCookieFilePath
        self.outputDirectory = outputDirectory
        self.status = status
        self.progress = progress
        self.speedText = speedText
        self.etaText = etaText
        self.sizeText = sizeText
        self.metadata = metadata
        self.savedFilePath = savedFilePath
        self.errorMessage = errorMessage
        self.recentLogs = recentLogs
    }

    public var displayTitle: String {
        if let title = metadata?.title, !title.isEmpty {
            return title
        }
        if let saved = savedFilePath, !saved.isEmpty {
            return URL(fileURLWithPath: saved).deletingPathExtension().lastPathComponent
        }
        return sourceURL
    }
}

public struct RuntimeEnvironmentInfo: Equatable, Sendable {
    public var ytdlpPath: String?
    public var ytdlpVersion: String?
    public var ffmpegPath: String?
    public var ffmpegVersion: String?
    public var pluginDirPath: String?

    public var isReady: Bool {
        ytdlpPath != nil
    }

    public var douyinPluginReady: Bool {
        guard let dir = pluginDirPath else { return false }
        let script = URL(fileURLWithPath: dir)
            .appendingPathComponent("douyin-nowm/yt_dlp_plugins/extractor/douyin_enhanced.py")
            .path
        return FileManager.default.fileExists(atPath: script)
    }
}
