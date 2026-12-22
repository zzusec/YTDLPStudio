import Foundation
import XCTest
@testable import YTDLPStudio

final class YTDLPStudioTests: XCTestCase {
    func testExtractURLFromDouyinShareCopy() {
        let shareCopy = "7.43 复制打开抖音，看看【杨超越工作室的作品】这个夏日和小羊一起遇见白色幻想 https://v.douyin.com/iY8aBcD/ 08/22 e@O.kp :8pm"
        let urls = URLParser.extractURLs(from: shareCopy)
        XCTAssertEqual(urls, ["https://v.douyin.com/iY8aBcD/"])
    }

    func testExtractMultipleURLsAndTrimPunctuation() {
        let raw = """
        第一条：【视频标题】https://www.douyin.com/video/6982497745948921092，
        第二条：(https://www.bilibili.com/video/BV1xx411c7mD)
        重复条：https://www.douyin.com/video/6982497745948921092。
        """
        let urls = URLParser.extractURLs(from: raw)
        XCTAssertEqual(urls, [
            "https://www.douyin.com/video/6982497745948921092",
            "https://www.bilibili.com/video/BV1xx411c7mD"
        ])
    }

    func testDetectSiteBadges() {
        XCTAssertEqual(URLParser.detectSiteBadge(for: "https://v.douyin.com/abc123/"), "抖音 · 无水印")
        XCTAssertEqual(URLParser.detectSiteBadge(for: "https://www.iesdouyin.com/share/video/123/"), "抖音 · 无水印")
        XCTAssertEqual(URLParser.detectSiteBadge(for: "https://www.youtube.com/watch?v=dQw4w9WgXcQ"), "YouTube")
        XCTAssertEqual(URLParser.detectSiteBadge(for: "https://b23.tv/xyz"), "Bilibili")
        XCTAssertEqual(URLParser.detectSiteBadge(for: "https://www.xiaohongshu.com/explore/123"), "小红书")
    }

    func testBuildDownloadArgumentsIncludesNoSimulateAndPluginDir() {
        let args = YTDLPRunner.buildDownloadArguments(
            url: "https://www.douyin.com/video/6982497745948921092",
            outputDirectory: "/Users/hx10/Downloads",
            quality: .bestMP4,
            pluginDir: "/Applications/YTDLPStudio.app/Contents/Resources/yt_dlp_plugins",
            ffmpegPath: "/opt/homebrew/bin/ffmpeg",
            cookieSource: .chrome,
            customCookieFilePath: nil
        )
        XCTAssertTrue(args.contains("--no-simulate"), "--print requires --no-simulate to actually download")
        XCTAssertTrue(args.contains("--plugin-dirs"))
        XCTAssertTrue(args.contains("/Applications/YTDLPStudio.app/Contents/Resources/yt_dlp_plugins"))
        XCTAssertTrue(args.contains("--cookies-from-browser"))
        XCTAssertTrue(args.contains("chrome"))
        XCTAssertTrue(args.contains("--merge-output-format"))
        XCTAssertTrue(args.contains("mp4"))
    }

    func testBuildAudioOnlyArguments() {
        let args = YTDLPRunner.buildDownloadArguments(
            url: "https://youtu.be/test",
            outputDirectory: "/tmp",
            quality: .audioMP3,
            pluginDir: nil,
            ffmpegPath: nil,
            cookieSource: .none,
            customCookieFilePath: nil
        )
        XCTAssertTrue(args.contains("-x"))
        XCTAssertTrue(args.contains("--audio-format"))
        XCTAssertTrue(args.contains("mp3"))
        XCTAssertFalse(args.contains("--merge-output-format"))
    }

    func testParseProgressLine() {
        let line = "__YTDLP_PROG__| 46.8%|   2.65MiB|NA|   8.12MiB/s|00:01"
        let parsed = YTDLPRunner.parseProgressLine(line)
        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed?.percent ?? 0, 46.8, accuracy: 0.01)
        XCTAssertEqual(parsed?.totalSizeText, "2.65MiB")
        XCTAssertEqual(parsed?.speedText, "8.12MiB/s")
        XCTAssertEqual(parsed?.etaText, "剩余 00:01")
    }

    func testParseMetadataJSON() throws {
        let sample = """
        {
          "id": "6982497745948921092",
          "title": "测试抖音标题",
          "uploader": "测试作者",
          "duration": 42.4,
          "thumbnail": "http://p3.douyinpic.com/cover.jpeg",
          "webpage_url": "https://www.douyin.com/video/6982497745948921092",
          "width": 1080,
          "height": 1920
        }
        """.data(using: .utf8)!

        let meta = try YTDLPRunner.parseMetadataJSON(sample, fallbackURL: "https://v.douyin.com/xxx")
        XCTAssertEqual(meta.id, "6982497745948921092")
        XCTAssertEqual(meta.title, "测试抖音标题")
        XCTAssertEqual(meta.uploader, "测试作者")
        XCTAssertEqual(meta.formattedDuration, "00:42")
        XCTAssertEqual(meta.thumbnailURL, "https://p3.douyinpic.com/cover.jpeg")
        XCTAssertEqual(meta.siteBadge, "抖音 · 无水印")
        XCTAssertEqual(meta.resolutionText, "1080×1920")
    }

    func testLocatorFindsBundledSourcePluginAndYtdlp() async {
        let env = await YTDLPLocator.inspectEnvironment()
        XCTAssertTrue(env.isReady, "Expected yt-dlp binary on host")
        XCTAssertTrue(env.douyinPluginReady, "Expected bundled Douyin plugin to be located")
    }
}
