import Foundation
import XCTest
@testable import iReel

final class iReelTests: XCTestCase {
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
            outputDirectory: "/tmp/Downloads",
            quality: .bestMP4,
            pluginDir: "/Applications/iReel.app/Contents/Resources/yt_dlp_plugins",
            ffmpegPath: "/opt/homebrew/bin/ffmpeg",
            cookieSource: .chrome,
            customCookieFilePath: nil
        )
        XCTAssertTrue(args.contains("--no-simulate"), "--print requires --no-simulate to actually download")
        XCTAssertTrue(args.contains("--plugin-dirs"))
        XCTAssertTrue(args.contains("/Applications/iReel.app/Contents/Resources/yt_dlp_plugins"))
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

    func testCondenseLongDouyinTitleWithin20Chars() {
        let verbose = "冬至的第一条祝福，我想送给你冬至大如年，人间小团圆。冬至已至，愿这个冬天，身寒有衣穿，心寒有人暖。所念之人皆平安，所想之事皆顺意。愿你冬至欢愉，常乐常安。#冬至 #祝福 @君叙"
        let condensed = TitleCondenser.condense(verbose, maxHanzi: 20)
        XCTAssertEqual(condensed, "冬至的第一条祝福")
        XCTAssertLessThanOrEqual(condensed.count, 20)
    }

    func testCondenseUnpunctuatedLongSentenceExtractsKeywordsWithin20Chars() {
        let unpunctuated = "手把手教你如何在苹果电脑上面免费快速无水印保存高清短视频完整实用教程分享"
        let condensed = TitleCondenser.condense(unpunctuated, maxHanzi: 20)
        XCTAssertFalse(condensed.isEmpty)
        XCTAssertLessThanOrEqual(condensed.count, 20)
        XCTAssertFalse(condensed.contains("如何"))
    }

    func testCondenseHashtagOnlyPost() {
        let tagsOnly = "#冬至快乐 #人间小团圆 #治愈系风景 #日常记录 #温暖过冬"
        let condensed = TitleCondenser.condense(tagsOnly, maxHanzi: 20)
        XCTAssertEqual(condensed, "冬至快乐·人间小团圆·治愈系风景")
        XCTAssertLessThanOrEqual(condensed.count, 20)
    }

    func testCollisionSafeOutputTemplate() throws {
        let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("ireel-tpl-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let first = TitleCondenser.buildOutputTemplate(preferredTitle: "冬至的第一条祝福", outputDirectory: tmp.path)
        XCTAssertEqual(first, tmp.appendingPathComponent("冬至的第一条祝福.%(ext)s").path)

        try Data().write(to: tmp.appendingPathComponent("冬至的第一条祝福.mp4"))
        let second = TitleCondenser.buildOutputTemplate(preferredTitle: "冬至的第一条祝福", outputDirectory: tmp.path)
        XCTAssertEqual(second, tmp.appendingPathComponent("冬至的第一条祝福-2.%(ext)s").path)
    }
}
