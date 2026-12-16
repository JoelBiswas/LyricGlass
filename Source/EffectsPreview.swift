import SwiftUI

struct EffectsPreview: View {
    var levels = LyricEffectLevels()

    var limit: Double = 60
    var paused = false

    private static let phrases = [
        "Neon through the midnight",
        "Feel the floor give way",
        "We light up the skyline",
        "Watch the colors collide",
        "Hold on to the moment",
        "Until the morning breaks"
    ]
    static let phraseDuration = 2.8
    static let accentTime = 1.42

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / limit, paused: paused)) { context in
            Self.frame(at: context.date.timeIntervalSinceReferenceDate, levels: levels)
        }
    }

    static func frame(at time: Double, levels: LyricEffectLevels = LyricEffectLevels()) -> LyricStage {
        let loop = phraseDuration * Double(phrases.count)
        let pass = floor(time / loop)
        let cycle = time - pass * loop
        let index = min(phrases.count - 1, Int(cycle / phraseDuration))
        let age = cycle - Double(index) * phraseDuration
        let impact = age >= accentTime
            ? BassMotion(age: age - accentTime, strength: 0.90) : .still
        return LyricStage(current: phrases[index], next: phrases[(index + 1) % phrases.count], cue: index, age: age,
                          bass: impact, sceneTime: time,
                          previous: phrases[(index + phrases.count - 1) % phrases.count], levels: levels,
                          variationSeed: Int(pass),
                          parallaxEvent: ParallaxEvent(run: Int(pass), phrase: index, midPhrase: age >= accentTime),
                          bands: AudioBands(low: 0.5 + 0.48 * sin(cycle * 8),
                                            mid: 0.45 + 0.40 * cos(cycle * 11),
                                            high: 0.38 + 0.30 * sin(cycle * 17)))
    }
}
