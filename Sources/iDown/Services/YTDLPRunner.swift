import Foundation

public enum YTDLPRunnerError: LocalizedError {
    case binaryNotFound
    case cancelled
    case executionFailed(String)
    case invalidMetadataJSON

    public var errorDescription: String? {
        switch self {
        case .binaryNotFound:
            return "未检测到 yt-dlp，请确认已通过 Homebrew 安装 (/opt/homebrew/bin/yt-dlp)"
        case .cancelled:
            return "下载已取消"
        case .executionFailed(let detail):
            return detail
        case .invalidMetadataJSON:
            return "无法解析视频元数据 JSON"
        }
    }
}

public final class ActiveProcessBox: @unchecked Sendable {
    private let lock = NSLock()
    private var process: Process?
    private var isCancelledFlag = false

    public init() {}

    public var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return isCancelledFlag
    }

    public func attach(_ proc: Process) {
        lock.lock()
        let shouldTerminate = isCancelledFlag
        self.process = proc
        lock.unlock()
        if shouldTerminate && proc.isRunning {
            proc.terminate()
        }
    }

    public func cancel() {
        lock.lock()
        isCancelledFlag = true
        let proc = process
        lock.unlock()
        if let proc, proc.isRunning {
            proc.terminate()
        }
    }
}

public enum YTDLPRunner {
    public static let progressPrefix = "__YTDLP_PROG__|"
    public static let filepathPrefix = "__YTDLP_FILE__|"

    public static func buildCommonArguments(
        pluginDir: String?,
        ffmpegPath: String?,
        cookieSource: CookieSource,
        customCookieFilePath: String?
    ) -> [String] {
        var args = [
            "--no-update",
            "--no-colors",
            "--no-playlist"
        ]
        if let pluginDir, !pluginDir.isEmpty {
            args.append(contentsOf: ["--plugin-dirs", pluginDir])
        }
        if let ffmpegPath, !ffmpegPath.isEmpty {
            let ffmpegDir = (ffmpegPath as NSString).deletingLastPathComponent
            args.append(contentsOf: ["--ffmpeg-location", ffmpegDir])
        }
        if let browser = cookieSource.browserArgument {
            args.append(contentsOf: ["--cookies-from-browser", browser])
        } else if cookieSource == .customFile,
                  let path = customCookieFilePath,
                  !path.isEmpty {
            args.append(contentsOf: ["--cookies", path])
        }
        return args
    }

    public static func buildMetadataArguments(
        url: String,
        pluginDir: String?,
        ffmpegPath: String?,
        cookieSource: CookieSource,
        customCookieFilePath: String?
    ) -> [String] {
        var args = buildCommonArguments(
            pluginDir: pluginDir,
            ffmpegPath: ffmpegPath,
            cookieSource: cookieSource,
            customCookieFilePath: customCookieFilePath
        )
        args.append(contentsOf: ["--dump-single-json", "--no-download", url])
        return args
    }

    public static func buildDownloadArguments(
        url: String,
        outputDirectory: String,
        quality: QualityPreset,
        preferredTitle: String? = nil,
        pluginDir: String?,
        ffmpegPath: String?,
        cookieSource: CookieSource,
        customCookieFilePath: String?
    ) -> [String] {
        var args = buildCommonArguments(
            pluginDir: pluginDir,
            ffmpegPath: ffmpegPath,
            cookieSource: cookieSource,
            customCookieFilePath: customCookieFilePath
        )

        args.append(contentsOf: [
            "--newline",
            "--no-simulate",
            "--progress-template",
            "download:\(progressPrefix)%(progress._percent_str)s|%(progress._total_bytes_str)s|%(progress._total_bytes_estimate_str)s|%(progress._speed_str)s|%(progress._eta_str)s",
            "--print",
            "after_move:\(filepathPrefix)%(filepath)s",
            "-f",
            quality.formatSelector
        ])

        if quality.isAudioOnly, let audioFmt = quality.audioFormat {
            args.append(contentsOf: [
                "-x",
                "--audio-format", audioFmt,
                "--audio-quality", "0"
            ])
        } else {
            args.append(contentsOf: [
                "--merge-output-format", "mp4"
            ])
        }

        let template = TitleCondenser.buildOutputTemplate(
            preferredTitle: preferredTitle,
            outputDirectory: outputDirectory
        )
        args.append(contentsOf: ["-o", template, url])
        return args
    }

    public static func parseProgressLine(_ line: String) -> ProgressUpdate? {
        guard line.hasPrefix(progressPrefix) else { return nil }
        let payload = String(line.dropFirst(progressPrefix.count))
        let fields = payload.components(separatedBy: "|")
        guard fields.count >= 5 else { return nil }

        let rawPercent = fields[0]
            .replacingOccurrences(of: "%", with: "")
            .trimmingCharacters(in: .whitespaces)
        let percentVal = min(max(Double(rawPercent) ?? 0.0, 0.0), 100.0)

        let exactBytes = sanitizeMetricField(fields[1])
        let estBytes = sanitizeMetricField(fields[2])
        let sizeText = !exactBytes.isEmpty ? exactBytes : estBytes
        let speedText = sanitizeMetricField(fields[3])
        let etaRaw = sanitizeMetricField(fields[4])
        let etaText = etaRaw.isEmpty ? "" : "剩余 \(etaRaw)"

        return ProgressUpdate(
            percent: percentVal,
            totalSizeText: sizeText,
            speedText: speedText,
            etaText: etaText
        )
    }

    private static func sanitizeMetricField(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty || trimmed == "NA" || trimmed.localizedCaseInsensitiveContains("unknown") {
            return ""
        }
        return trimmed
    }

    public static func parseMetadataJSON(_ data: Data, fallbackURL: String) throws -> VideoMetadata {
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw YTDLPRunnerError.invalidMetadataJSON
        }
        let id = (obj["id"] as? String) ?? UUID().uuidString
        let extractorKey = (obj["extractor_key"] as? String)?.lowercased() ?? ""
        let rawTitleField = ((obj["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines))
            .flatMap { $0.isEmpty ? nil : $0 }
        let rawDescField = ((obj["description"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines))
            .flatMap { $0.isEmpty ? nil : $0 }
        let sourceTitle = (extractorKey.contains("douyin") ? (rawDescField ?? rawTitleField) : (rawTitleField ?? rawDescField))
        let title = sourceTitle.map { TitleCondenser.condense($0, fallbackID: id, maxHanzi: 20) } ?? fallbackURL
        let uploader = (obj["uploader"] as? String) ?? (obj["channel"] as? String)
        let duration = (obj["duration"] as? Double) ?? (obj["duration"] as? Int).map(Double.init)

        var thumb = obj["thumbnail"] as? String
        if thumb == nil, let thumbs = obj["thumbnails"] as? [[String: Any]] {
            thumb = thumbs.last?["url"] as? String ?? thumbs.first?["url"] as? String
        }
        if let t = thumb, t.hasPrefix("http://") {
            thumb = "https://" + t.dropFirst("http://".count)
        }

        let webpageURL = (obj["webpage_url"] as? String) ?? fallbackURL
        let badge = URLParser.detectSiteBadge(for: webpageURL)

        var resolutionText: String?
        if let w = obj["width"] as? Int, let h = obj["height"] as? Int, w > 0, h > 0 {
            resolutionText = "\(w)×\(h)"
        }

        return VideoMetadata(
            id: id,
            title: title,
            uploader: uploader,
            durationSeconds: duration,
            thumbnailURL: thumb,
            webpageURL: webpageURL,
            siteBadge: badge,
            resolutionText: resolutionText
        )
    }

    public static func fetchMetadata(
        url: String,
        env: RuntimeEnvironmentInfo,
        cookieSource: CookieSource,
        customCookieFilePath: String?,
        processBox: ActiveProcessBox? = nil
    ) async throws -> VideoMetadata {
        guard let ytdlpPath = env.ytdlpPath else {
            throw YTDLPRunnerError.binaryNotFound
        }
        let args = buildMetadataArguments(
            url: url,
            pluginDir: env.pluginDirPath,
            ffmpegPath: env.ffmpegPath,
            cookieSource: cookieSource,
            customCookieFilePath: customCookieFilePath
        )

        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: ytdlpPath)
                proc.arguments = args
                proc.environment = YTDLPLocator.subprocessEnvironment

                let outPipe = Pipe()
                let errPipe = Pipe()
                proc.standardOutput = outPipe
                proc.standardError = errPipe

                processBox?.attach(proc)

                do {
                    try proc.run()
                    let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                    let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                    proc.waitUntilExit()

                    if processBox?.isCancelled == true {
                        continuation.resume(throwing: YTDLPRunnerError.cancelled)
                        return
                    }

                    if proc.terminationStatus != 0 {
                        let errStr = String(data: errData, encoding: .utf8) ?? ""
                        continuation.resume(throwing: YTDLPRunnerError.executionFailed(extractFriendlyError(from: errStr)))
                        return
                    }

                    let meta = try parseMetadataJSON(outData, fallbackURL: url)
                    continuation.resume(returning: meta)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    public static func runDownload(
        url: String,
        outputDirectory: String,
        quality: QualityPreset,
        preferredTitle: String? = nil,
        env: RuntimeEnvironmentInfo,
        cookieSource: CookieSource,
        customCookieFilePath: String?,
        processBox: ActiveProcessBox,
        onProgress: @escaping @Sendable (ProgressUpdate) -> Void,
        onStageChange: @escaping @Sendable (TaskStatus) -> Void,
        onLogLine: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        guard let ytdlpPath = env.ytdlpPath else {
            throw YTDLPRunnerError.binaryNotFound
        }

        try FileManager.default.createDirectory(
            atPath: outputDirectory,
            withIntermediateDirectories: true
        )

        let args = buildDownloadArguments(
            url: url,
            outputDirectory: outputDirectory,
            quality: quality,
            preferredTitle: preferredTitle,
            pluginDir: env.pluginDirPath,
            ffmpegPath: env.ffmpegPath,
            cookieSource: cookieSource,
            customCookieFilePath: customCookieFilePath
        )

        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: ytdlpPath)
                proc.arguments = args
                proc.environment = YTDLPLocator.subprocessEnvironment

                let outPipe = Pipe()
                let errPipe = Pipe()
                proc.standardOutput = outPipe
                proc.standardError = errPipe

                let stateLock = NSLock()
                var outRemainder = Data()
                var errRemainder = Data()
                var capturedFilePath: String?
                var errorLines: [String] = []

                func handleLine(_ rawLine: String, isError: Bool) {
                    let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !line.isEmpty else { return }

                    if let prog = parseProgressLine(line) {
                        onProgress(prog)
                        return
                    }
                    if line.hasPrefix(filepathPrefix) {
                        let path = String(line.dropFirst(filepathPrefix.count))
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        stateLock.lock()
                        capturedFilePath = path
                        stateLock.unlock()
                        onLogLine("已保存文件: \(path)")
                        return
                    }
                    if line.hasPrefix("[Merger]") || line.hasPrefix("[ExtractAudio]") || line.hasPrefix("[Fixup") {
                        onStageChange(.processing)
                    }
                    if isError || line.hasPrefix("ERROR:") {
                        stateLock.lock()
                        errorLines.append(line)
                        stateLock.unlock()
                    }
                    onLogLine(line)
                }

                func consumeChunk(_ data: Data, remainder: inout Data, isError: Bool) {
                    remainder.append(data)
                    let delimiters: Set<UInt8> = [0x0A, 0x0D] // \n and \r
                    while let idx = remainder.firstIndex(where: { delimiters.contains($0) }) {
                        let slice = remainder.subdata(in: 0..<idx)
                        remainder.removeSubrange(0...idx)
                        if let line = String(data: slice, encoding: .utf8), !line.isEmpty {
                            handleLine(line, isError: isError)
                        }
                    }
                }

                outPipe.fileHandleForReading.readabilityHandler = { handle in
                    let chunk = handle.availableData
                    guard !chunk.isEmpty else { return }
                    stateLock.lock()
                    var rem = outRemainder
                    stateLock.unlock()
                    consumeChunk(chunk, remainder: &rem, isError: false)
                    stateLock.lock()
                    outRemainder = rem
                    stateLock.unlock()
                }

                errPipe.fileHandleForReading.readabilityHandler = { handle in
                    let chunk = handle.availableData
                    guard !chunk.isEmpty else { return }
                    stateLock.lock()
                    var rem = errRemainder
                    stateLock.unlock()
                    consumeChunk(chunk, remainder: &rem, isError: true)
                    stateLock.lock()
                    errRemainder = rem
                    stateLock.unlock()
                }

                processBox.attach(proc)

                do {
                    try proc.run()
                    proc.waitUntilExit()

                    outPipe.fileHandleForReading.readabilityHandler = nil
                    errPipe.fileHandleForReading.readabilityHandler = nil

                    let trailingOut = outPipe.fileHandleForReading.readDataToEndOfFile()
                    let trailingErr = errPipe.fileHandleForReading.readDataToEndOfFile()

                    stateLock.lock()
                    outRemainder.append(trailingOut)
                    if let tail = String(data: outRemainder, encoding: .utf8) {
                        for l in tail.components(separatedBy: .newlines) {
                            stateLock.unlock()
                            handleLine(l, isError: false)
                            stateLock.lock()
                        }
                    }
                    errRemainder.append(trailingErr)
                    if let tailErr = String(data: errRemainder, encoding: .utf8) {
                        for l in tailErr.components(separatedBy: .newlines) {
                            stateLock.unlock()
                            handleLine(l, isError: true)
                            stateLock.lock()
                        }
                    }
                    let finalPath = capturedFilePath
                    let collectedErrors = errorLines.joined(separator: "\n")
                    stateLock.unlock()

                    if processBox.isCancelled {
                        continuation.resume(throwing: YTDLPRunnerError.cancelled)
                        return
                    }

                    if proc.terminationStatus != 0 {
                        let friendly = extractFriendlyError(from: collectedErrors)
                        continuation.resume(throwing: YTDLPRunnerError.executionFailed(friendly))
                        return
                    }

                    continuation.resume(returning: finalPath ?? outputDirectory)
                } catch {
                    outPipe.fileHandleForReading.readabilityHandler = nil
                    errPipe.fileHandleForReading.readabilityHandler = nil
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    public static func extractFriendlyError(from stderrText: String) -> String {
        let lines = stderrText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        if let errorLine = lines.last(where: { $0.hasPrefix("ERROR:") }) {
            let cleaned = errorLine.replacingOccurrences(of: "ERROR:", with: "")
                .trimmingCharacters(in: .whitespaces)
            if cleaned.localizedCaseInsensitiveContains("Fresh cookies") {
                return "站点要求校验浏览器 Cookie，请在顶部将「Cookie 来源」切换为已登录的浏览器后重试"
            }
            if cleaned.localizedCaseInsensitiveContains("Operation not permitted") && cleaned.localizedCaseInsensitiveContains("Safari") {
                return "读取 Safari Cookie 需要为本应用授予「完全磁盘访问权限」，或改用 Chrome / Edge Cookie"
            }
            return cleaned
        }

        if let last = lines.last {
            return last
        }
        return "yt-dlp 进程返回非零退出码，请展开任务日志查看详情"
    }
}
