import Foundation
import NaturalLanguage

public enum TitleCondenser {
    private static let fillerPrefixes = [
        "今天给大家分享一个", "今天给大家分享", "给大家分享一个", "给大家分享",
        "今天教大家如何", "今天教大家怎么", "今天教大家", "手把手教你如何", "手把手教你",
        "家人们谁懂啊", "姐妹们谁懂啊", "兄弟们谁懂啊", "一起来看看", "快来看看", "来看看"
    ]

    private static let stopWords: Set<String> = [
        "的", "了", "着", "过", "吗", "呢", "吧", "啊", "呀", "哦", "哈", "嘛", "呗",
        "我", "你", "他", "她", "它", "我们", "你们", "他们", "大家", "自己", "咱们",
        "这", "那", "这个", "那个", "这些", "那些", "这里", "那里",
        "是", "有", "在", "把", "被", "让", "给", "和", "与", "跟", "及", "或", "而", "但", "却",
        "就", "都", "也", "还", "又", "再", "很", "太", "更", "最", "非常", "特别", "真的", "真是",
        "可以", "能够", "应该", "需要", "想要", "我想", "教你", "如何", "怎么", "怎样", "什么", "为什么",
        "一个", "一些", "一下", "一起", "一定", "一直", "已经", "如果", "因为", "所以", "虽然", "但是"
    ]

    /// Condenses a verbose video description/title into a crisp keyword phrase (<= 20 Chinese characters).
    public static func condense(_ rawTitle: String, fallbackID: String = "视频", maxHanzi: Int = 20) -> String {
        let limit = max(6, maxHanzi)

        // 1. Collect hashtags as backup keywords before stripping them
        let hashtags = extractHashtags(from: rawTitle)

        // 2. Strip URLs, @mentions, #hashtags, and normalize whitespace
        var cleaned = rawTitle
        cleaned = replaceRegex(#"https?://\S+"#, in: cleaned, with: " ")
        cleaned = replaceRegex(#"#[^\s#@，。！？、；：,.!?;:]+"#, in: cleaned, with: " ")
        cleaned = replaceRegex(#"@[^\s#@，。！？、；：,.!?;:]+"#, in: cleaned, with: " ")
        cleaned = replaceRegex(#"\s+"#, in: cleaned, with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let containsCJK = hasCJKCharacters(cleaned) || hashtags.contains(where: hasCJKCharacters)
        let effectiveMaxCount = containsCJK ? limit : (limit * 2 - 4)

        // If body is empty (hashtag-only post), build title from top hashtags
        if cleaned.isEmpty {
            let joinedTags = joinWithinLimit(hashtags, separator: "·", limit: effectiveMaxCount)
            return joinedTags.isEmpty ? String(fallbackID.prefix(limit)) : joinedTags
        }

        // If already concise enough after stripping hashtags/@mentions, clean edge punctuation and return
        let trimmedWhole = trimEdgePunctuation(cleaned)
        if !trimmedWhole.isEmpty && trimmedWhole.count <= effectiveMaxCount {
            return trimmedWhole
        }

        // 3. Extract leading bracketed topic if present: 【主题】 or 《主题》
        var topicPrefix: String?
        if let matchTopic = firstBracketTopic(in: trimmedWhole) {
            let topic = trimEdgePunctuation(matchTopic.topic)
            if topic.count >= 4 && topic.count <= effectiveMaxCount {
                return topic
            } else if topic.count >= 2 && topic.count < 4 {
                topicPrefix = topic
                cleaned = trimEdgePunctuation(matchTopic.remainder)
            }
        }

        // 4. Split into semantic clauses by punctuation
        let rawClauses = cleaned
            .components(separatedBy: CharacterSet(charactersIn: "，,。！？!?；;：:｜|—~\n\r"))
            .map { stripFillerPrefix(trimEdgePunctuation($0)) }
            .filter { !$0.isEmpty }

        if let firstClause = rawClauses.first {
            var candidate = firstClause
            if let prefix = topicPrefix, !candidate.hasPrefix(prefix) {
                let combined = "\(prefix)·\(candidate)"
                if combined.count <= effectiveMaxCount {
                    candidate = combined
                }
            }

            if candidate.count <= effectiveMaxCount {
                // If the first clause is very short (< 6 chars), try appending the next concise clause
                if candidate.count < 6 && rawClauses.count > 1 {
                    let second = rawClauses[1]
                    let merged = "\(candidate)·\(second)"
                    if merged.count <= effectiveMaxCount {
                        return merged
                    }
                }
                return candidate
            }

            // First clause itself exceeds 20 chars -> distill keywords via NaturalLanguage tokenizer/tagger
            return distillLongClause(candidate, limit: effectiveMaxCount)
        }

        return distillLongClause(trimmedWhole, limit: effectiveMaxCount)
    }

    /// Distills an overly long single clause by keeping content words on clean word boundaries.
    private static func distillLongClause(_ text: String, limit: Int) -> String {
        guard text.count > limit else { return text }

        let tagger = NLTagger(tagSchemes: [.lexicalClass])
        tagger.string = text
        let fullRange = text.startIndex..<text.endIndex

        var tokens: [(word: String, isContentWord: Bool)] = []
        tagger.enumerateTags(
            in: fullRange,
            unit: .word,
            scheme: .lexicalClass,
            options: [.omitWhitespace, .omitPunctuation]
        ) { tag, tokenRange in
            let word = String(text[tokenRange])
            guard !word.isEmpty else { return true }
            let lower = word.lowercased()
            let isStop = stopWords.contains(lower)
            let isLexicalStop = (tag == .particle || tag == .preposition || tag == .conjunction || tag == .pronoun || tag == .determiner || tag == .interjection)
            tokens.append((word: word, isContentWord: !isStop && !isLexicalStop))
            return true
        }

        // Pass 1: Build from content keywords on word boundaries
        let hasSpaces = !hasCJKCharacters(text)
        let joiner = hasSpaces ? " " : ""
        var keywordResult = ""
        for item in tokens where item.isContentWord {
            let next = keywordResult.isEmpty ? item.word : (keywordResult + joiner + item.word)
            if next.count <= limit {
                keywordResult = next
            } else {
                break
            }
        }

        if keywordResult.count >= min(6, limit) {
            return keywordResult
        }

        // Pass 2: Word-boundary truncation of all tokens
        var boundaryResult = ""
        for item in tokens {
            let next = boundaryResult.isEmpty ? item.word : (boundaryResult + joiner + item.word)
            if next.count <= limit {
                boundaryResult = next
            } else {
                break
            }
        }

        if !boundaryResult.isEmpty {
            return boundaryResult
        }

        return String(text.prefix(limit))
    }

    public static func sanitizeFilename(_ title: String) -> String {
        let illegal = CharacterSet(charactersIn: "/\\:*?\"<>|\0\n\r\t")
        let parts = title.components(separatedBy: illegal)
        var joined = parts.joined(separator: " ")
        joined = replaceRegex(#"\s+"#, in: joined, with: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: " ."))
        return joined.isEmpty ? "视频" : joined
    }

    /// Produces a collision-safe yt-dlp `-o` template using the condensed short title.
    public static func buildOutputTemplate(
        preferredTitle: String?,
        outputDirectory: String,
        expectedExtensions: [String] = ["mp4", "m4a", "mp3", "webm", "mkv"]
    ) -> String {
        guard let preferredTitle, !preferredTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return (outputDirectory as NSString).appendingPathComponent("%(title).40B.%(ext)s")
        }

        let base = sanitizeFilename(condense(preferredTitle, maxHanzi: 20))
        let fm = FileManager.default

        func existsAnyExtension(for stem: String) -> Bool {
            for ext in expectedExtensions {
                let path = (outputDirectory as NSString).appendingPathComponent("\(stem).\(ext)")
                if fm.fileExists(atPath: path) {
                    return true
                }
            }
            return false
        }

        if !existsAnyExtension(for: base) {
            return (outputDirectory as NSString).appendingPathComponent("\(base).%(ext)s")
        }

        for index in 2...999 {
            let suffix = "-\(index)"
            let maxStemLen = max(4, 20 - suffix.count)
            let trimmedStem = hasCJKCharacters(base) ? String(base.prefix(maxStemLen)) : base
            let candidateStem = "\(trimmedStem)\(suffix)"
            if !existsAnyExtension(for: candidateStem) {
                return (outputDirectory as NSString).appendingPathComponent("\(candidateStem).%(ext)s")
            }
        }

        return (outputDirectory as NSString).appendingPathComponent("\(base).%(ext)s")
    }

    // MARK: - Helpers

    private static func extractHashtags(from text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: #"#([^\s#@，。！？、；：,.!?;:]+)"#) else {
            return []
        }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        var seen = Set<String>()
        var tags: [String] = []
        for m in regex.matches(in: text, range: nsRange) {
            if m.numberOfRanges > 1, let r = Range(m.range(at: 1), in: text) {
                let tag = trimEdgePunctuation(String(text[r]))
                if !tag.isEmpty && !seen.contains(tag) {
                    seen.insert(tag)
                    tags.append(tag)
                }
            }
        }
        return tags
    }

    private static func firstBracketTopic(in text: String) -> (topic: String, remainder: String)? {
        let pairs: [(Character, Character)] = [("【", "】"), ("《", "》"), ("[", "]")]
        guard let first = text.first else { return nil }
        for (open, close) in pairs where first == open {
            if let closeIdx = text.firstIndex(of: close), closeIdx > text.startIndex {
                let topicStart = text.index(after: text.startIndex)
                let topic = String(text[topicStart..<closeIdx])
                let afterClose = text.index(after: closeIdx)
                let rem = String(text[afterClose...])
                return (topic, rem)
            }
        }
        return nil
    }

    private static func stripFillerPrefix(_ clause: String) -> String {
        for prefix in fillerPrefixes where clause.hasPrefix(prefix) {
            let stripped = trimEdgePunctuation(String(clause.dropFirst(prefix.count)))
            if stripped.count >= 4 {
                return stripped
            }
        }
        return clause
    }

    private static func joinWithinLimit(_ items: [String], separator: String, limit: Int) -> String {
        var acc = ""
        for item in items where !item.isEmpty {
            let candidate = acc.isEmpty ? item : "\(acc)\(separator)\(item)"
            if candidate.count <= limit {
                acc = candidate
            } else if acc.isEmpty {
                return String(item.prefix(limit))
            } else {
                break
            }
        }
        return acc
    }

    private static func trimEdgePunctuation(_ text: String) -> String {
        let punct = CharacterSet.whitespacesAndNewlines
            .union(.punctuationCharacters)
            .union(.symbols)
        return text.trimmingCharacters(in: punct)
    }

    private static func hasCJKCharacters(_ text: String) -> Bool {
        for scalar in text.unicodeScalars {
            if (0x4E00...0x9FFF).contains(scalar.value) || (0x3400...0x4DBF).contains(scalar.value) {
                return true
            }
        }
        return false
    }

    private static func replaceRegex(_ pattern: String, in text: String, with template: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.stringByReplacingMatches(in: text, range: range, withTemplate: template)
    }
}
