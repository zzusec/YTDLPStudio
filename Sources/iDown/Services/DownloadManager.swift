import AppKit
import Foundation
import SwiftUI

@MainActor
public final class DownloadManager: ObservableObject {
    @Published public var inputText: String = ""
    @Published public var extractedURLHint: String?
    @Published public var selectedQuality: QualityPreset {
        didSet { UserDefaults.standard.set(selectedQuality.rawValue, forKey: "ytdlp.quality") }
    }
    @Published public var selectedCookieSource: CookieSource {
        didSet { UserDefaults.standard.set(selectedCookieSource.rawValue, forKey: "ytdlp.cookieSource") }
    }
    @Published public var customCookieFilePath: String? {
        didSet { UserDefaults.standard.set(customCookieFilePath, forKey: "ytdlp.customCookieFile") }
    }
    @Published public var outputDirectory: String {
        didSet { UserDefaults.standard.set(outputDirectory, forKey: "ytdlp.outputDir") }
    }

    @Published public var environmentInfo = RuntimeEnvironmentInfo()
    @Published public var isInspectingPreview = false
    @Published public var previewMetadata: VideoMetadata?
    @Published public var previewError: String?
    @Published public var tasks: [DownloadTaskItem] = []

    private var activeProcessBoxes: [UUID: ActiveProcessBox] = [:]
    private let maxConcurrentDownloads = 3
    private var runningCount = 0
    private var previewProcessBox: ActiveProcessBox?

    private var historyFileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        let dir = base.appendingPathComponent("iDown", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let target = dir.appendingPathComponent("tasks.json")
        if !FileManager.default.fileExists(atPath: target.path) {
            for oldName in ["iReel/tasks.json", "YTDLPStudio/tasks.json"] {
                let legacy = base.appendingPathComponent(oldName)
                if FileManager.default.fileExists(atPath: legacy.path) {
                    try? FileManager.default.copyItem(at: legacy, to: target)
                    break
                }
            }
        }
        return target
    }

    public init() {
        let savedQuality = UserDefaults.standard.string(forKey: "ytdlp.quality")
            .flatMap(QualityPreset.init(rawValue:)) ?? .bestMP4
        let savedCookie = UserDefaults.standard.string(forKey: "ytdlp.cookieSource")
            .flatMap(CookieSource.init(rawValue:)) ?? .none
        let defaultDownloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first?.path
            ?? (NSHomeDirectory() as NSString).appendingPathComponent("Downloads")
        let savedDir = UserDefaults.standard.string(forKey: "ytdlp.outputDir") ?? defaultDownloads

        self.selectedQuality = savedQuality
        self.selectedCookieSource = savedCookie
        self.customCookieFilePath = UserDefaults.standard.string(forKey: "ytdlp.customCookieFile")
        self.outputDirectory = savedDir
        self.environmentInfo = YTDLPLocator.inspectPathsSync()

        loadHistory()
    }

    public func refreshEnvironment() async {
        environmentInfo = await YTDLPLocator.inspectEnvironment()
    }

    public func handleInputChange(_ newValue: String) {
        let urls = URLParser.extractURLs(from: newValue)
        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if let first = urls.first, first != trimmed {
            if urls.count == 1 {
                extractedURLHint = "已从分享口令识别链接：\(first)"
            } else {
                extractedURLHint = "已从文本识别 \(urls.count) 条视频链接"
            }
        } else {
            extractedURLHint = nil
        }
        if trimmed.isEmpty {
            previewMetadata = nil
            previewError = nil
        }
    }

    public func pasteFromClipboard() {
        guard let str = NSPasteboard.general.string(forType: .string),
              !str.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        inputText = str
        handleInputChange(str)
    }

    public func chooseOutputDirectory() {
        let panel = NSOpenPanel()
        panel.title = "选择视频保存目录"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: outputDirectory)
        if panel.runModal() == .OK, let url = panel.url {
            outputDirectory = url.path
        }
    }

    public func chooseCustomCookieFile() {
        let panel = NSOpenPanel()
        panel.title = "选择 Netscape 格式 cookies.txt 文件"
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            customCookieFilePath = url.path
            selectedCookieSource = .customFile
        } else if customCookieFilePath == nil {
            selectedCookieSource = .none
        }
    }

    public func openOutputDirectory() {
        NSWorkspace.shared.open(URL(fileURLWithPath: outputDirectory))
    }

    public func previewInputURL() {
        let urls = URLParser.extractURLs(from: inputText)
        guard let firstURL = urls.first else {
            previewError = "未识别到有效的 http/https 视频链接，请粘贴抖音分享口令或视频网址"
            previewMetadata = nil
            return
        }

        previewProcessBox?.cancel()
        let box = ActiveProcessBox()
        previewProcessBox = box
        isInspectingPreview = true
        previewError = nil
        previewMetadata = nil

        let cookie = selectedCookieSource
        let cookieFile = customCookieFilePath

        Task {
            if !environmentInfo.isReady {
                await refreshEnvironment()
            }
            let env = environmentInfo
            do {
                let meta = try await YTDLPRunner.fetchMetadata(
                    url: firstURL,
                    env: env,
                    cookieSource: cookie,
                    customCookieFilePath: cookieFile,
                    processBox: box
                )
                if !box.isCancelled {
                    self.previewMetadata = meta
                    self.isInspectingPreview = false
                }
            } catch {
                if !box.isCancelled {
                    self.previewError = error.localizedDescription
                    self.isInspectingPreview = false
                }
            }
        }
    }

    public func enqueueFromInput() {
        let urls = URLParser.extractURLs(from: inputText)
        guard !urls.isEmpty else {
            previewError = "请输入或粘贴包含 http/https 的视频链接或抖音分享口令"
            return
        }

        previewError = nil
        let matchedPreview = previewMetadata

        for (index, url) in urls.enumerated() {
            var initialMeta: VideoMetadata?
            if index == 0, let meta = matchedPreview {
                initialMeta = meta
            } else {
                initialMeta = VideoMetadata(
                    id: UUID().uuidString,
                    title: "",
                    siteBadge: URLParser.detectSiteBadge(for: url)
                )
            }

            let item = DownloadTaskItem(
                sourceURL: url,
                quality: selectedQuality,
                cookieSource: selectedCookieSource,
                customCookieFilePath: customCookieFilePath,
                outputDirectory: outputDirectory,
                status: .queued,
                metadata: initialMeta
            )
            tasks.insert(item, at: 0)
        }

        inputText = ""
        extractedURLHint = nil
        previewMetadata = nil
        saveHistory()
        pumpQueue()
    }

    public func cancelTask(_ id: UUID) {
        if let box = activeProcessBoxes[id] {
            box.cancel()
        }
        if let idx = tasks.firstIndex(where: { $0.id == id }) {
            if tasks[idx].status == .queued {
                tasks[idx].status = .cancelled
                saveHistory()
            }
        }
    }

    public func retryTask(_ id: UUID) {
        guard let idx = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[idx].status = .queued
        tasks[idx].progress = 0
        tasks[idx].speedText = ""
        tasks[idx].etaText = ""
        tasks[idx].errorMessage = nil
        tasks[idx].cookieSource = selectedCookieSource
        tasks[idx].customCookieFilePath = customCookieFilePath
        tasks[idx].quality = selectedQuality
        saveHistory()
        pumpQueue()
    }

    public func removeTask(_ id: UUID) {
        cancelTask(id)
        tasks.removeAll { $0.id == id }
        saveHistory()
    }

    public func clearFinishedTasks() {
        tasks.removeAll { !$0.status.isActive }
        saveHistory()
    }

    public func openSavedFile(_ task: DownloadTaskItem) {
        guard let path = task.savedFilePath, FileManager.default.fileExists(atPath: path) else {
            openOutputDirectory()
            return
        }
        NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }

    public func revealInFinder(_ task: DownloadTaskItem) {
        if let path = task.savedFilePath, FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        } else {
            openOutputDirectory()
        }
    }

    private func pumpQueue() {
        while runningCount < maxConcurrentDownloads {
            guard let nextIndex = tasks.lastIndex(where: { $0.status == .queued }) else {
                break
            }
            let taskID = tasks[nextIndex].id
            runningCount += 1
            tasks[nextIndex].status = .fetchingInfo
            Task {
                await executeTask(taskID)
            }
        }
    }

    private func executeTask(_ id: UUID) async {
        defer {
            activeProcessBoxes.removeValue(forKey: id)
            runningCount = max(0, runningCount - 1)
            saveHistory()
            pumpQueue()
        }

        if !environmentInfo.isReady {
            await refreshEnvironment()
        }
        guard let idx = tasks.firstIndex(where: { $0.id == id }) else { return }
        let snapshot = tasks[idx]
        let box = ActiveProcessBox()
        activeProcessBoxes[id] = box
        let env = environmentInfo

        // Step 1: Fetch metadata if title is not yet resolved
        if snapshot.metadata?.title.isEmpty ?? true {
            if let meta = try? await YTDLPRunner.fetchMetadata(
                url: snapshot.sourceURL,
                env: env,
                cookieSource: snapshot.cookieSource,
                customCookieFilePath: snapshot.customCookieFilePath,
                processBox: box
            ) {
                if let i = tasks.firstIndex(where: { $0.id == id }) {
                    tasks[i].metadata = meta
                }
            }
        }

        if box.isCancelled {
            if let i = tasks.firstIndex(where: { $0.id == id }) {
                tasks[i].status = .cancelled
            }
            return
        }

        if let i = tasks.firstIndex(where: { $0.id == id }) {
            tasks[i].status = .downloading
        }

        let resolvedTitle = tasks.first(where: { $0.id == id })?.metadata?.title

        do {
            let savedPath = try await YTDLPRunner.runDownload(
                url: snapshot.sourceURL,
                outputDirectory: snapshot.outputDirectory,
                quality: snapshot.quality,
                preferredTitle: resolvedTitle,
                env: env,
                cookieSource: snapshot.cookieSource,
                customCookieFilePath: snapshot.customCookieFilePath,
                processBox: box,
                onProgress: { [weak self] prog in
                    Task { @MainActor [weak self] in
                        guard let self, let i = self.tasks.firstIndex(where: { $0.id == id }) else { return }
                        if self.tasks[i].status != .processing {
                            self.tasks[i].status = .downloading
                        }
                        self.tasks[i].progress = prog.percent
                        if !prog.totalSizeText.isEmpty {
                            self.tasks[i].sizeText = prog.totalSizeText
                        }
                        self.tasks[i].speedText = prog.speedText
                        self.tasks[i].etaText = prog.etaText
                    }
                },
                onStageChange: { [weak self] stage in
                    Task { @MainActor [weak self] in
                        guard let self, let i = self.tasks.firstIndex(where: { $0.id == id }) else { return }
                        self.tasks[i].status = stage
                    }
                },
                onLogLine: { [weak self] line in
                    Task { @MainActor [weak self] in
                        guard let self, let i = self.tasks.firstIndex(where: { $0.id == id }) else { return }
                        self.tasks[i].recentLogs.append(line)
                        if self.tasks[i].recentLogs.count > 60 {
                            self.tasks[i].recentLogs.removeFirst(self.tasks[i].recentLogs.count - 60)
                        }
                    }
                }
            )

            if let i = tasks.firstIndex(where: { $0.id == id }) {
                tasks[i].status = .completed
                tasks[i].progress = 100.0
                tasks[i].speedText = ""
                tasks[i].etaText = ""
                tasks[i].savedFilePath = savedPath
            }
        } catch YTDLPRunnerError.cancelled {
            if let i = tasks.firstIndex(where: { $0.id == id }) {
                tasks[i].status = .cancelled
                tasks[i].speedText = ""
                tasks[i].etaText = ""
            }
        } catch {
            if let i = tasks.firstIndex(where: { $0.id == id }) {
                tasks[i].status = box.isCancelled ? .cancelled : .failed
                tasks[i].errorMessage = box.isCancelled ? nil : error.localizedDescription
                tasks[i].speedText = ""
                tasks[i].etaText = ""
            }
        }
    }

    private func loadHistory() {
        guard let data = try? Data(contentsOf: historyFileURL),
              var decoded = try? JSONDecoder().decode([DownloadTaskItem].self, from: data) else {
            return
        }
        for i in decoded.indices {
            if decoded[i].status.isActive {
                decoded[i].status = .cancelled
                decoded[i].speedText = ""
                decoded[i].etaText = ""
            }
            if let oldTitle = decoded[i].metadata?.title, oldTitle.count > 20 {
                decoded[i].metadata?.title = TitleCondenser.condense(oldTitle, maxHanzi: 20)
            }
        }
        tasks = decoded
    }

    private func saveHistory() {
        let trimmed = Array(tasks.prefix(100))
        if let data = try? JSONEncoder().encode(trimmed) {
            try? data.write(to: historyFileURL, options: .atomic)
        }
    }
}
