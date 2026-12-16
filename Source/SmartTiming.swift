import Foundation

struct SmartTiming {
    var base: [LyricLine] = []
    var estimated = false
    var duration = 0.0
    var marks: [Int:Double] = [:]
    var manual: [Int:Double] = [:]

    static func tokens(_ s:String) -> [String] {
        s.lowercased().filter { $0 != "'" && $0 != "’" }
            .split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    static func weight(_ word:String) -> Double {
        let groups = word.lowercased().split { !"aeiouy".contains($0) }.count
        let count = groups == 0 ? min(8,word.count) : min(5,groups)
        return 0.55 + Double(count)*0.65 + (word.last.map { ",;:—.!?".contains($0) } == true ? 0.65 : 0)
    }

    static func valid(_ rows:[LyricLine], _ duration:Double) -> Bool {
        let sung = rows.filter { !$0.text.isEmpty }
        guard let last = sung.last, last.time.isFinite, last.time <= duration + 3 || duration <= 0 else { return false }
        return sung.count == 1 || last.time - sung[0].time > 0.15 * Double(sung.count-1)
    }

    static func estimate(_ text:String, duration:Double) -> [LyricLine] {
        var rows:[(String,Double)] = []
        var cursor = 0.0, gap = false
        for raw in text.components(separatedBy:"\n") {
            let line = raw.trimmingCharacters(in:.whitespacesAndNewlines)
            if line.isEmpty || (line.hasPrefix("[") && line.hasSuffix("]")) { gap = true; continue }
            if gap && !rows.isEmpty { cursor += 3 }
            gap = false
            rows.append((line,cursor))
            let units = line.split(whereSeparator:\.isWhitespace).map { weight(String($0)) }.reduce(0,+)
            cursor += 2 + min(25,units)
        }
        let length = duration > 0 ? duration : cursor * 0.32
        let intro = min(12,length*0.055)
        let span = length - intro - min(9,length*0.045)
        return rows.map { LyricLine(time:intro + span * $0.1/cursor,text:$0.0,fragments:[]) }
    }

    // Only accept a unique opening in the plausible playback window.
    func match(_ words:[String], at time:Double, predicted:[LyricLine]) -> Int? {
        guard words.count >= 4 else { return nil }
        var found:Int?
        for i in predicted.indices where abs(predicted[i].time-time) < (estimated ? 28 : 9) {
            let start = Self.tokens(predicted[i].text)
            guard start.count >= 2, start.first == words.first else { continue }
            var phrase = start
            if start.count < 4, i+1 < predicted.count { phrase += Self.tokens(predicted[i+1].text) }
            guard phrase.count >= 4, phrase.prefix(4).elementsEqual(words.prefix(4)) else { continue }
            if found != nil { return nil }
            found = i
        }
        return found
    }

    func resolved(learning:Bool) -> [LyricLine] {
        var copy = self
        if !learning { copy.marks = [:] }
        return copy.corrected()
    }

    func corrected() -> [LyricLine] {
        let anchors = marks.merging(manual) { _, user in user }.keys.sorted().filter { base.indices.contains($0) }
        guard !anchors.isEmpty else { return base }
        func delta(_ i:Int) -> Double { (manual[i] ?? marks[i]!) - base[i].time }
        let offsets = anchors.map(delta).sorted()
        let median = offsets[offsets.count/2]
        let consensus = offsets.filter { abs($0-median) < 0.42 }
        let shift = consensus.count >= 3 && consensus.count*2 > offsets.count
            ? consensus.reduce(0,+)/Double(consensus.count) : 0
        var result:[LyricLine] = []
        var k = 0
        for (i,row) in base.enumerated() {
            while k < anchors.count && anchors[k] < i { k += 1 }
            var d = shift
            if k < anchors.count && anchors[k] == i {
                d = delta(i)
            } else if estimated {
                let left = k > 0 ? anchors[k-1] : nil
                let right = k < anchors.count ? anchors[k] : nil
                let a = left.map { base[$0].time } ?? 0
                let b = right.map { base[$0].time } ?? max(duration,base.last!.time+2)
                let x = (row.time-a)/max(0.001,b-a)
                d = (left.map(delta) ?? 0)*(1-x) + (right.map(delta) ?? 0)*x
            } else if k < anchors.count {
                d = min(d,delta(anchors[k]) + (base[anchors[k]].time-row.time)*0.85)
            }
            let t = max((result.last?.time ?? -100) + 0.01,row.time+d)
            result.append(LyricLine(time:t,text:row.text,fragments:row.fragments))
        }
        return result
    }
}
