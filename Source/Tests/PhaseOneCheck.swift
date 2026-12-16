import Foundation
@main struct PhaseOneCheck {
 static func main() {
    let rows = (1...9).map { LyricLine(time:Double($0*4),text:"First three words, then another phrase",fragments:[]) }
    let t = SmartTiming(base:rows,duration:45,marks:[0:5,1:9,2:13])
    precondition(t.resolved(learning:false).map(\.time) == rows.map(\.time))
    precondition(t.resolved(learning:true)[5].time == 25)
    var marked = t
    marked.manual[5] = 24.3
    precondition(marked.resolved(learning:false)[5].time == 24.3)
    let cues = LyricLine.cues(for:rows)
    for tick in 0...40000 {
        let time = Double(tick)/1000
        precondition(LyricCue.frame(cues,time:time,motion:0,rate:1).index == LyricCue.activeIndex(in:cues,at:time))
    }
    for gap in [0.01,0.05,0.2,3.0] {
        let rapid = (0..<60).map { LyricCue(time:Double($0)*gap,text:"Example",line:$0) }
        for rate in [0.5,1,2,4] {
            var last = -1.0
            for i in rapid.indices {
                let cut = rapid[i].time-LyricCue.entranceDelta(rapid,i,motion:1,rate:rate)
                precondition(cut > last)
                precondition(LyricCue.frame(rapid,time:cut,motion:1,rate:rate).index == i)
                last = cut
            }
        }
    }
    let at = LyricClock.sampleInstant(sentMS:99920,received:12,wall:100,fallback:12)
    precondition(abs(at-11.92)<0.0001)
    precondition(LyricClock.sampleInstant(sentMS:nil,received:12,wall:100,fallback:11.98) == 11.98)
    let clock = LyricClock(sample:20,instant:at,rate:1)
    precondition(abs(clock.position(at:12)-20.08)<0.0001)
    precondition(clock.synchronized(to:LyricClock(sample:1,instant:11,rate:1)).sample == 20)
    let pause = clock.synchronized(to:LyricClock(sample:21,instant:13,rate:0))
    precondition(pause.position(at:15)==21)
    precondition(pause.synchronized(to:LyricClock(sample:4,instant:16,rate:1)).position(at:17)==5)
    print("Phase 1 checks passed")
 }
}
