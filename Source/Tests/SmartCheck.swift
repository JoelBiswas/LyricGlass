import Foundation
@main struct Test {
 static func main() {
    let rows = (1...10).map { LyricLine(time:Double($0*4),text:"line \($0) here again",fragments:[]) }
    var t = SmartTiming(base:rows,duration:50)
    precondition(t.corrected().map(\.time) == rows.map(\.time))
    t.marks = [0:5,1:9,2:13,5:23.7]
    let shifted = t.corrected()
    precondition(shifted[3].time == 17 && shifted[5].time == 23.7 && shifted[8].time == 37)
    t.marks = [2:11.7]
    precondition(t.corrected()[3].time == 16 && t.corrected()[2].time == 11.7)
    let plain = SmartTiming.estimate("[Verse]\nHere I go now\nTwo words\n\nHere I go now\nLine four starts here",duration:28)
    precondition(plain.count == 4 && plain.last!.time < 28)
    t = SmartTiming(base:plain,estimated:true,duration:28)
    precondition(t.match(["here","i","go","now"],at:10,predicted:plain) == nil)
    precondition(t.match(["line","four","starts","here"],at:20,predicted:plain) == 3)
    t.manual = [0:4,2:18]
    let times = t.corrected().map(\.time)
    precondition(times[0] == 4 && times[2] == 18 && times[1] > 4 && times[1] < 18 && times[3] < 28)
    precondition(!SmartTiming.valid(LyricLine.parse("[00:00]a\n[00:00]b"),28))
    precondition(!LyricLine.cues(for:plain).isEmpty)
    print("Smart timing checks passed")
 }
}
