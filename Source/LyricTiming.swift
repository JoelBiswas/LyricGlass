import Foundation

struct LyricClock {
    var sample = 0.0
    var instant = ProcessInfo.processInfo.systemUptime
    var rate = 0.0

    // Convert the browser's wall-clock timestamp once, then use monotonic time.
    static func sampleInstant(sentMS: Double?, received: Double, wall: Double, fallback:Double) -> Double {
        guard let sentMS else { return fallback }
        let delay = wall - sentMS / 1000
        guard delay >= 0, delay <= 1 else { return fallback }
        return received - delay
    }

    func position(at now: Double) -> Double {
        sample + max(0, min(now - instant, 1.25)) * rate
    }

    func synchronized(to next: LyricClock) -> LyricClock {
        guard next.instant >= instant else { return self }
        let predicted = position(at: next.instant)
        let error = next.sample - predicted
        guard rate == next.rate, rate > 0, abs(error) < 0.10 else { return next }
        // Filter small timing noise. Larger differences are treated as seeks.
        return LyricClock(sample: predicted + error * (abs(error) < 0.025 ? 0.25 : 0.65), instant: next.instant, rate: next.rate)
    }
}

struct LyricCue {
    let time: Double
    let text: String
    let line: Int
    var emphasisTime: Double? = nil

    // Trim the nominal 120 ms lead for fast entrances. Limit any change to
    // one third of the gap on either side so two quick cuts cannot cross.
    static func entranceDelta(_ cues:[LyricCue], _ i:Int, motion:Double, rate:Double) -> Double {
        guard motion > 0, rate > 0, !cues[i].text.isEmpty else { return 0 }
        let impact = (i + i / 6) % 6
        let lead = [0.075,0.105,0.120,0.130,0.110,0.145][impact]
        let before = i > 0 ? cues[i].time-cues[i-1].time : 1
        let after = i+1 < cues.count ? cues[i+1].time-cues[i].time : 1
        let limit = max(0,min(before,after)/3)
        return min(limit,max(-limit,(lead-0.12)*min(1,motion)*rate))
    }

    static func frame(_ cues:[LyricCue], time:Double, motion:Double, rate:Double) -> (index:Int?,delta:Double) {
        var lo = 0, hi = cues.count
        while lo < hi {
            let i = (lo+hi)/2
            if cues[i].time - entranceDelta(cues,i,motion:motion,rate:rate) <= time { lo = i+1 }
            else { hi = i }
        }
        guard lo > 0 else { return (nil,0) }
        return (lo-1,entranceDelta(cues,lo-1,motion:motion,rate:rate))
    }

    static func activeIndex(in cues: [LyricCue], at position: Double) -> Int? {
        var lower = 0
        var upper = cues.count
        while lower < upper {
            let middle = lower + (upper - lower) / 2
            if cues[middle].time <= position { lower = middle + 1 }
            else { upper = middle }
        }
        return lower > 0 ? lower - 1 : nil
    }
}

struct LyricLine {
    struct Fragment {
        let offset: Double
        let text: String
    }

    let time: Double
    let text: String
    let fragments: [Fragment]

    static func upcoming(in lines: [LyricLine], after current: Int?) -> String? {
        let start = (current ?? -1) + 1
        guard lines.indices.contains(start) else { return nil }
        return lines[start...].first { !$0.text.isEmpty }?.text
    }

    static func parse(_ lrc: String) -> [LyricLine] {
        let stamp = /\[(\d+):(\d{2})(?:[.:](\d+))?\]/
        let inline = /<(\d+):(\d{2})(?:[.:](\d+))?>/
        let offsetTag = /\[offset:([+-]?\d+)\]/
        let offset = lrc.firstMatch(of: offsetTag).flatMap { Double($0.1) } ?? 0

        func seconds(_ minutes: Substring, _ seconds: Substring, _ fraction: Substring?) -> Double {
            (Double(minutes) ?? 0) * 60 + (Double(seconds) ?? 0) +
                (fraction.flatMap { Double("0." + $0) } ?? 0)
        }

        return lrc.split(whereSeparator: \.isNewline).flatMap { row -> [LyricLine] in
            var remaining = row[...]
            var times: [Double] = []
            while let match = remaining.prefixMatch(of: stamp) {
                times.append(seconds(match.1, match.2, match.3))
                remaining = remaining[match.range.upperBound...]
            }
            guard let start = times.first else { return [] }
            let tags = Array(remaining.matches(of: inline))
            var fragments: [Fragment] = []
            if let first = tags.first {
                let prefix = remaining[..<first.range.lowerBound].trimmingCharacters(in: .whitespaces)
                if !prefix.isEmpty { fragments.append(Fragment(offset: 0, text: prefix)) }
                for (index, tag) in tags.enumerated() {
                    let end = index + 1 < tags.count ? tags[index + 1].range.lowerBound : remaining.endIndex
                    let part = remaining[tag.range.upperBound..<end].trimmingCharacters(in: .whitespaces)
                    if !part.isEmpty {
                        let elapsed = seconds(tag.1, tag.2, tag.3) - start
                        fragments.append(Fragment(offset: max(0, elapsed), text: part))
                    }
                }
            }
            let text = remaining.replacing(inline, with: "").trimmingCharacters(in: .whitespaces)
            return times.map { LyricLine(time: $0 - offset / 1000, text: text, fragments: fragments) }
        }.sorted { $0.time < $1.time }
    }

    static func cues(for lines: [LyricLine]) -> [LyricCue] {
        var result: [LyricCue] = []
        for (index, line) in lines.enumerated() {
            let next = index + 1 < lines.count ? lines[index + 1].time : line.time + 4
            guard next > line.time else { continue }
            if line.text.isEmpty {
                result.append(LyricCue(time: line.time, text: "", line: index))
                continue
            }

            let words: [String]
            let offsets: [Double]
            let groups: [Range<Int>]
            if !line.fragments.isEmpty {
                let fragments = line.fragments.filter { line.time + $0.offset < next }
                words = fragments.map(\.text)
                offsets = fragments.map(\.offset)
                groups = phraseRanges(words, offsets: offsets)
            } else {
                words = line.text.split(whereSeparator: \.isWhitespace).map(String.init)
                let spokenSpan = min(next - line.time, max(0.36, Double(words.count) * 0.43))
                let weights = words.map { Double(min(9, max(2, $0.count)) + 2) }
                let totalWeight = weights.reduce(0, +)
                var consumed = 0.0
                offsets = weights.map { weight in
                    let start = spokenSpan * consumed / totalWeight
                    consumed += weight
                    return start
                }
                groups = phraseRanges(words)
            }

            for (groupIndex, group) in groups.enumerated() {
                let start = line.time + offsets[group.lowerBound]
                let end = groupIndex + 1 < groups.count
                    ? line.time + offsets[groups[groupIndex + 1].lowerBound] : next
                let emphasis = group.count >= 3 ? line.time + offsets[group.upperBound - 2] : start
                let accentTime = emphasis - start >= 0.48 && end - emphasis >= 0.18 ? emphasis : nil
                result.append(LyricCue(time: start, text: phraseText(words[group]),
                                       line: index, emphasisTime: accentTime))
            }
        }
        return result.sorted { $0.time < $1.time }
    }

    private static func phraseText(_ words: ArraySlice<String>) -> String {
        words.joined(separator: " ").replacing(/[,:;—]+$/, with: "")
    }

    private static func phraseRanges(_ words: [String], offsets: [Double] = []) -> [Range<Int>] {
        guard !words.isEmpty else { return [] }
        let gaps = zip(offsets, offsets.dropFirst()).map { $1 - $0 }
        let typicalGaps = gaps.filter { $0 > 0 && $0 < 1.2 }.sorted()
        let cadence = typicalGaps.isEmpty ? 0.28 : typicalGaps[(typicalGaps.count - 1) / 2]
        let pause = max(0.48, cadence * 1.95)
        let conjunctions: Set<String> = ["but", "and", "yet", "so", "then", "cause", "because"]
        let subjects: Set<String> = ["i", "you", "she", "he", "we", "they", "it", "this", "that"]
        let clauseLeads: Set<String> = ["just", "still", "always", "never", "don't", "can't", "won't",
                                         "am", "is", "are", "was", "were", "be", "been", "have", "has",
                                         "had", "will", "would", "could", "should", "can", "do", "did",
                                         "does", "want", "wanna", "wan", "got", "gotta"]
        let subordinate: Set<String> = ["that", "when", "if", "while", "as", "like", "though", "since",
                                         "know", "think", "said", "say", "hope", "wish", "tell"]
        var start = 0
        var ranges: [Range<Int>] = []

        for boundary in words.indices.dropFirst() {
            let previous = words[boundary - 1]
            let punctuation = previous.last.map { ",;:!?—.".contains($0) } == true
            let vocalGap = gaps.indices.contains(boundary - 1) && gaps[boundary - 1] >= pause
            let clause = boundary - start >= 4 && words.count - boundary >= 4
                && conjunctions.contains(words[boundary].lowercased())
                && subjects.contains(words[boundary + 1].lowercased())
            let newSubject = boundary - start >= 4 && words.count - boundary >= 3
                && subjects.contains(words[boundary].lowercased())
                && clauseLeads.contains(words[boundary + 1].lowercased())
                && !subordinate.contains(previous.lowercased())
                && !conjunctions.contains(previous.lowercased())
            let sentenceEnd = previous.last.map { ".!?".contains($0) } == true
            guard punctuation || vocalGap || clause || newSubject,
                  sentenceEnd || (boundary - start >= 2 && words.count - boundary >= 2) else { continue }
            ranges.append(start..<boundary)
            start = boundary
        }
        ranges.append(start..<words.count)
        return ranges
    }
}
