import AppKit
import Foundation
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

struct iReelGUIApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var manager = DownloadManager()

    var body: some Scene {
        WindowGroup("iReel") {
            MainView(manager: manager)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("下载") {
                Button("从剪贴板粘贴链接") {
                    manager.pasteFromClipboard()
                }
                .keyboardShortcut("v", modifiers: [.command, .shift])

                Button("开始下载当前输入") {
                    manager.enqueueFromInput()
                }
                .keyboardShortcut(.return, modifiers: [.command])

                Divider()

                Button("打开保存目录") {
                    manager.openOutputDirectory()
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])
            }
        }
    }
}

@main
enum iReelEntrypoint {
    static func main() {
        let args = CommandLine.arguments
        if args.contains("--self-check") {
            Task {
                let env = await YTDLPLocator.inspectEnvironment()
                let payload: [String: Any] = [
                    "ready": env.isReady,
                    "ytdlpPath": env.ytdlpPath ?? "",
                    "ytdlpVersion": env.ytdlpVersion ?? "",
                    "ffmpegPath": env.ffmpegPath ?? "",
                    "ffmpegVersion": env.ffmpegVersion ?? "",
                    "pluginDirPath": env.pluginDirPath ?? "",
                    "douyinPluginReady": env.douyinPluginReady
                ]
                if let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]),
                   let str = String(data: data, encoding: .utf8) {
                    print(str)
                }
                Foundation.exit(env.isReady && env.douyinPluginReady ? 0 : 1)
            }
            dispatchMain()
        }

        if let dlIndex = args.firstIndex(of: "--e2e-download"), dlIndex + 1 < args.count {
            let rawInput = args[dlIndex + 1]
            var outDir = NSTemporaryDirectory()
            if let outIdx = args.firstIndex(of: "--output-dir"), outIdx + 1 < args.count {
                outDir = args[outIdx + 1]
            }
            Task {
                let urls = URLParser.extractURLs(from: rawInput)
                guard let targetURL = urls.first else {
                    fputs("ERROR: No valid URL extracted from input\n", stderr)
                    Foundation.exit(2)
                }
                let env = await YTDLPLocator.inspectEnvironment()
                let box = ActiveProcessBox()
                do {
                    let meta = try await YTDLPRunner.fetchMetadata(
                        url: targetURL,
                        env: env,
                        cookieSource: .none,
                        customCookieFilePath: nil,
                        processBox: box
                    )
                    let savedPath = try await YTDLPRunner.runDownload(
                        url: targetURL,
                        outputDirectory: outDir,
                        quality: .bestMP4,
                        preferredTitle: meta.title,
                        env: env,
                        cookieSource: .none,
                        customCookieFilePath: nil,
                        processBox: box,
                        onProgress: { _ in },
                        onStageChange: { _ in },
                        onLogLine: { _ in }
                    )
                    let result: [String: Any] = [
                        "extractedURL": targetURL,
                        "title": meta.title,
                        "siteBadge": meta.siteBadge,
                        "savedFilePath": savedPath
                    ]
                    let data = try JSONSerialization.data(withJSONObject: result, options: [.sortedKeys])
                    print(String(data: data, encoding: .utf8)!)
                    Foundation.exit(0)
                } catch {
                    fputs("ERROR: \(error.localizedDescription)\n", stderr)
                    Foundation.exit(1)
                }
            }
            dispatchMain()
        }

        iReelGUIApp.main()
    }
}
