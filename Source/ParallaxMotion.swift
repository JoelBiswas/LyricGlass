import Foundation

struct ParallaxEvent: Equatable {
    var run: Int = 0
    var phrase: Int? = nil
    var midPhrase = false
    var liveHit: Int? = nil

    func startsTurn(after previous: Self) -> Bool {
        run != previous.run || phrase != previous.phrase
            || (midPhrase && !previous.midPhrase)
            || (liveHit != nil && liveHit != previous.liveHit)
    }
}

struct ParallaxLayer {
    let pattern: ParallaxPattern
    let heading: Int
    let speed: Double
    let scale: Double
    let origin: CGPoint

    func position(after duration: Double) -> CGPoint {
        let angle = Double(heading) * .pi / 8
        return CGPoint(x: origin.x + cos(angle) * speed * duration,
                       y: origin.y + sin(angle) * speed * duration)
    }
}

struct ParallaxScene {
    let start: Double
    let layers: [ParallaxLayer]

    static let fallback = ParallaxScene(start: 0, layers: [
        ParallaxLayer(pattern: .scanBands, heading: 8, speed: 42, scale: 1.18, origin: .zero),
        ParallaxLayer(pattern: .diamonds, heading: 4, speed: 92, scale: 0.86, origin: .zero),
        ParallaxLayer(pattern: .dashField, heading: 15, speed: 170, scale: 0.66, origin: .zero)
    ])

    static func shuffled<R: RandomNumberGenerator>(
        at time: Double, after previous: Self? = nil, using random: inout R
    ) -> Self {
        let excluded = Set(previous?.layers.map(\.pattern) ?? [])
        let patterns = ParallaxPattern.allCases.filter { !excluded.contains($0) }.shuffled(using: &random)
        let scales = [0.56...0.79, 0.89...1.09, 1.18...1.58]
        let speedRanges = [28...82, 67...143, 112...238]
        var usedScales: Set<Int> = []
        var usedHeadings: Set<Int> = []
        var layers: [ParallaxLayer] = []
        for index in 0..<3 {
            let incoming = previous?.layers[index]
            let elapsed = max(0, time - (previous?.start ?? time))
            let headings = (0..<16).filter { direction in
                guard !usedHeadings.contains(direction) else { return false }
                guard let earlier = incoming?.heading else { return true }
                let difference = abs(direction - earlier)
                return min(difference, 16 - difference) >= 3
            }
            let direction = headings.randomElement(using: &random) ?? 0
            let speed = speedRanges[index].filter { abs(Double($0) - (incoming?.speed ?? 0)) >= 12 }
                .randomElement(using: &random) ?? speedRanges[index].lowerBound
            let scaleBand = scales.indices.filter { band in
                !usedScales.contains(band) && incoming.map { !scales[band].contains($0.scale) } != false
            }.randomElement(using: &random) ?? scales.indices.first { !usedScales.contains($0) } ?? 0
            usedScales.insert(scaleBand)
            usedHeadings.insert(direction)
            var scale = Double.random(in: scales[scaleBand], using: &random)
            if let incoming, abs(scale - incoming.scale) < 0.10 {
                scale = abs(scales[scaleBand].upperBound - incoming.scale)
                    > abs(scales[scaleBand].lowerBound - incoming.scale)
                    ? scales[scaleBand].upperBound : scales[scaleBand].lowerBound
            }
            layers.append(ParallaxLayer(pattern: patterns[index], heading: direction, speed: Double(speed),
                                        scale: scale, origin: incoming?.position(after: elapsed) ?? .zero))
        }
        return Self(start: time, layers: layers)
    }
}
