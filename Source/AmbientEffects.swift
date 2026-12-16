import SwiftUI

struct AmbientGlitch {
    var rewind = 0.0
    var x = 0.0
    var y = 0.0
    var rotation = 0.0

    static func sample(time: Double, seed: Int) -> Self {
        let slot = floor(time / 3.4)
        let stamp = Int(slot)
        guard random(stamp, seed, 0) < 0.70 else { return Self() }
        let start = slot * 3.4 + 0.35 + random(stamp, seed, 1) * 2.62
        let age = time - start
        guard age >= 0, age < 0.22 else { return Self() }

        let falloff = pow(1 - age / 0.22, 1.6)
        let amplitude = 0.70 + random(stamp, seed, 2) * 0.30
        let direction = random(stamp, seed, 3) > 0.5 ? 1.0 : -1.0
        let jitter = cos(age * 119) * direction * falloff * amplitude
        return Self(rewind: (0.18 + amplitude * 0.09) * falloff,
                    x: 10 * jitter, y: 5 * sin(age * 141 + 0.5) * falloff,
                    rotation: 1.35 * jitter)
    }

    fileprivate static func random(_ event: Int, _ seed: Int, _ salt: Int) -> Double {
        var hash = Hasher()
        hash.combine(event)
        hash.combine(seed)
        hash.combine(salt)
        return Double(UInt64(truncatingIfNeeded: hash.finalize()) >> 11) / 9_007_199_254_740_992
    }
}

struct LyricLightning: View {
    let intensity: Double
    let accent: Color
    let seed: Int

    var body: some View {
        Canvas { context, size in
            let power = min(2, max(0, intensity))
            guard power > 0.01 else { return }
            for side in 0..<2 {
                let startX = side == 0 ? -0.02 : 1.02
                let endX = side == 0 ? 0.38 : 0.62
                let startY = side == 0 ? 0.08 : 0.89
                let endY = side == 0 ? 0.45 : 0.57
                let points = (0...8).map { index -> CGPoint in
                    let t = Double(index) / 8
                    let noise = AmbientGlitch.random(seed, side, index) - 0.5
                    return CGPoint(x: (startX + (endX - startX) * t) * size.width,
                                   y: (startY + (endY - startY) * t + noise * 0.20) * size.height)
                }
                var bolt = Path()
                bolt.addLines(points)
                for index in [2, 4, 6] {
                    let fork = points[index]
                    let sign = index == 4 ? -1.0 : 1.0
                    let dx = (side == 0 ? 1.0 : -1.0) * size.width * 0.08
                    let dy = size.height * 0.15 * sign
                    bolt.addLines([fork, CGPoint(x: fork.x + dx * 0.45, y: fork.y + dy * 0.38),
                                   CGPoint(x: fork.x + dx, y: fork.y + dy)])
                }
                var bloom = context
                bloom.addFilter(.blur(radius: 5 + power * 5))
                bloom.stroke(bolt, with: .color(accent.opacity(min(0.9, power))), lineWidth: 9 + power * 5)
                context.stroke(bolt, with: .color(accent.opacity(min(0.95, power * 1.25))),
                               style: StrokeStyle(lineWidth: 2 + power * 3, lineJoin: .round))
                context.stroke(bolt, with: .color(.white.opacity(min(0.91, power))),
                               style: StrokeStyle(lineWidth: 0.8 + power * 1.35, lineJoin: .round))
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct LyricEdgeBloom: View {
    let color: Color
    let boost: Double

    var body: some View {
        Canvas { context, size in
            let reach = min(size.width, size.height) * 0.20
            let alpha = min(0.66, 0.43 + 0.19 * boost)
            let gradient = Gradient(stops: [
                .init(color: color.opacity(alpha), location: 0),
                .init(color: color.opacity(alpha * 0.31), location: 0.30),
                .init(color: .clear, location: 1)
            ])
            for edge in 0..<4 {
                let horizontal = edge < 2
                let far = edge.isMultiple(of: 2) == false
                let start = horizontal ? CGPoint(x: 0, y: far ? size.height : 0)
                    : CGPoint(x: far ? size.width : 0, y: 0)
                let delta = far ? -reach : reach
                let end = horizontal ? CGPoint(x: 0, y: start.y + delta)
                    : CGPoint(x: start.x + delta, y: 0)
                let strip = horizontal
                    ? CGRect(x: 0, y: min(start.y, end.y), width: size.width, height: reach)
                    : CGRect(x: min(start.x, end.x), y: 0, width: reach, height: size.height)
                context.fill(Path(strip), with: .linearGradient(gradient, startPoint: start, endPoint: end))
            }
        }
        .blendMode(.screen)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}
