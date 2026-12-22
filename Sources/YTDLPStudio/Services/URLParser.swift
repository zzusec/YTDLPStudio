import Foundation

public enum URLParser {
    private static let urlPattern = #"https?://[A-Za-z0-9._~:/?#\[\]@!$&'()*+,;=%-]+"#
    private static let trailingTrimSet = CharacterSet(charactersIn: ".,;!?'\">】）》」』，。；！？、")

    /// Extracts one or more clean HTTP(S) URLs from mixed share copy (e.g. Douyin / Xiaohongshu / Bilibili share text).
    public static func extractURLs(from rawText: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: urlPattern, options: [.caseInsensitive]) else {
            return []
        }
        let nsRange = NSRange(rawText.startIndex..<rawText.endIndex, in: rawText)
        let matches = regex.matches(in: rawText, options: [], range: nsRange)

        var seen = Set<String>()
        var results: [String] = []

        for match in matches {
            guard let range = Range(match.range, in: rawText) else { continue }
            var candidate = String(rawText[range])
            candidate = trimTrailingPunctuation(candidate)

            guard let parsed = URL(string: candidate),
                  let host = parsed.host,
                  host.contains(".") else {
                continue
            }

            if !seen.contains(candidate) {
                seen.insert(candidate)
                results.append(candidate)
            }
        }
        return results
    }

    private static func trimTrailingPunctuation(_ input: String) -> String {
        var str = input
        while let last = str.unicodeScalars.last {
            if trailingTrimSet.contains(last) {
                str.unicodeScalars.removeLast()
                continue
            }
            if last == ")" {
                let opens = str.filter { $0 == "(" }.count
                let closes = str.filter { $0 == ")" }.count
                if closes > opens {
                    str.removeLast()
                    continue
                }
            }
            if last == "]" {
                let opens = str.filter { $0 == "[" }.count
                let closes = str.filter { $0 == "]" }.count
                if closes > opens {
                    str.removeLast()
                    continue
                }
            }
            break
        }
        return str
    }

    public static func detectSiteBadge(for urlString: String) -> String {
        guard let host = URL(string: urlString)?.host?.lowercased() else {
            return "网页视频"
        }
        if host.contains("douyin.com") || host.contains("iesdouyin.com") {
            return "抖音 · 无水印"
        }
        if host.contains("tiktok.com") {
            return "TikTok"
        }
        if host.contains("bilibili.com") || host.contains("b23.tv") {
            return "Bilibili"
        }
        if host.contains("youtube.com") || host.contains("youtu.be") {
            return "YouTube"
        }
        if host.contains("xiaohongshu.com") || host.contains("xhslink.com") {
            return "小红书"
        }
        if host == "x.com" || host.hasSuffix(".x.com") || host.contains("twitter.com") {
            return "X / Twitter"
        }
        if host.contains("instagram.com") {
            return "Instagram"
        }
        if host.contains("weibo.com") || host.contains("weibo.cn") {
            return "微博"
        }
        let stripped = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        return stripped
    }
}
