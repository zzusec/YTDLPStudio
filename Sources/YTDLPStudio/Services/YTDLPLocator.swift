import Foundation

public enum YTDLPLocator {
    public static var enrichedSearchPaths: [String] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        var paths = [
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "\(home)/.local/bin",
            "\(home)/bin",
            "/usr/bin",
            "/bin",
            "/usr/sbin",
            "/sbin"
        ]
        if let existing = ProcessInfo.processInfo.environment["PATH"] {
            for part in existing.split(separator: ":").map(String.init) where !paths.contains(part) {
                paths.append(part)
            }
        }
        return paths
    }

    public static var subprocessEnvironment: [String: String] {
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = enrichedSearchPaths.joined(separator: ":")
        env["PYTHONIOENCODING"] = "utf-8"
        env["LC_ALL"] = "en_US.UTF-8"
        return env
    }

    public static func findExecutable(named name: String) -> String? {
        let fm = FileManager.default
        for dir in enrichedSearchPaths {
            let candidate = (dir as NSString).appendingPathComponent(name)
            if fm.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }
        return nil
    }

    public static func locatePluginDirectory() -> String? {
        let fm = FileManager.default
        let markerSubpath = "douyin-nowm/yt_dlp_plugins/extractor/douyin_enhanced.py"

        // 1. App bundle Contents/Resources/yt_dlp_plugins
        if let resURL = Bundle.main.resourceURL {
            let bundled = resURL.appendingPathComponent("yt_dlp_plugins").path
            if fm.fileExists(atPath: (bundled as NSString).appendingPathComponent(markerSubpath)) {
                return bundled
            }
        }

        // 2. Relative to executable (e.g. .app/Contents/MacOS/../Resources/yt_dlp_plugins or repo checkout)
        let execURL = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
        var cursor = execURL.deletingLastPathComponent()
        for _ in 0..<6 {
            let candidates = [
                cursor.appendingPathComponent("Resources/yt_dlp_plugins").path,
                cursor.appendingPathComponent("Contents/Resources/yt_dlp_plugins").path
            ]
            for c in candidates where fm.fileExists(atPath: (c as NSString).appendingPathComponent(markerSubpath)) {
                return c
            }
            cursor.deleteLastPathComponent()
        }

        // 3. Current working directory fallback (useful during `swift test`)
        let cwdCandidate = URL(fileURLWithPath: fm.currentDirectoryPath)
            .appendingPathComponent("Resources/yt_dlp_plugins").path
        if fm.fileExists(atPath: (cwdCandidate as NSString).appendingPathComponent(markerSubpath)) {
            return cwdCandidate
        }

        // 4. Source file compile-time directory fallback for Xcode / SwiftPM tests
        let sourceRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // Services
            .deletingLastPathComponent() // YTDLPStudio
            .deletingLastPathComponent() // Sources
            .deletingLastPathComponent() // Repo root
            .appendingPathComponent("Resources/yt_dlp_plugins").path
        if fm.fileExists(atPath: (sourceRoot as NSString).appendingPathComponent(markerSubpath)) {
            return sourceRoot
        }

        return nil
    }

    public static func inspectPathsSync() -> RuntimeEnvironmentInfo {
        RuntimeEnvironmentInfo(
            ytdlpPath: findExecutable(named: "yt-dlp"),
            ytdlpVersion: nil,
            ffmpegPath: findExecutable(named: "ffmpeg"),
            ffmpegVersion: nil,
            pluginDirPath: locatePluginDirectory()
        )
    }

    public static func inspectEnvironment() async -> RuntimeEnvironmentInfo {
        let ytdlpPath = findExecutable(named: "yt-dlp")
        let ffmpegPath = findExecutable(named: "ffmpeg")
        let pluginDir = locatePluginDirectory()

        async let ytdlpVer = ytdlpPath != nil ? readFirstLine(executable: ytdlpPath!, args: ["--version"]) : nil
        async let ffmpegRaw = ffmpegPath != nil ? readFirstLine(executable: ffmpegPath!, args: ["-version"]) : nil

        let resolvedYtdlpVer = await ytdlpVer
        var resolvedFfmpegVer = await ffmpegRaw
        if let raw = resolvedFfmpegVer {
            // Extract concise version from "ffmpeg version 9.0.1 Copyright ..."
            let parts = raw.split(separator: " ")
            if parts.count >= 3 && parts[0] == "ffmpeg" && parts[1] == "version" {
                resolvedFfmpegVer = String(parts[2])
            }
        }

        return RuntimeEnvironmentInfo(
            ytdlpPath: ytdlpPath,
            ytdlpVersion: resolvedYtdlpVer,
            ffmpegPath: ffmpegPath,
            ffmpegVersion: resolvedFfmpegVer,
            pluginDirPath: pluginDir
        )
    }

    private static func readFirstLine(executable: String, args: [String]) async -> String? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: executable)
                proc.arguments = args
                proc.environment = subprocessEnvironment
                let pipe = Pipe()
                proc.standardOutput = pipe
                proc.standardError = Pipe()
                do {
                    try proc.run()
                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    proc.waitUntilExit()
                    let text = String(data: data, encoding: .utf8)?
                        .components(separatedBy: .newlines)
                        .first?
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    continuation.resume(returning: (text?.isEmpty == false) ? text : nil)
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}
