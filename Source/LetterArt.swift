import AppKit
import SwiftUI
import CoreText

struct AudioBands {
    var low = 0.0
    var mid = 0.0
    var high = 0.0

    func level(_ index: Int) -> Double {
        switch index % 3 {
        case 0: return low
        case 1: return mid
        default: return high
        }
    }
}

struct BandMeter {
    private let lowCut: Double
    private let highCut: Double
    private let count: Int
    private var low = 0.0
    private var upper = 0.0
    private var sum = AudioBands()
    private var n = 0

    init(rate: Double) {
        lowCut = 1 - exp(-2 * .pi * 180 / rate)
        highCut = 1 - exp(-2 * .pi * 2700 / rate)
        count = max(1, Int(rate / 24))
    }

    mutating func push(_ sample: Float) -> AudioBands? {
        guard sample.isFinite else { return nil }
        let x = Double(sample)
        low += lowCut * (x - low)
        upper += highCut * (x - upper)
        sum.low += low * low
        sum.mid += (upper - low) * (upper - low)
        sum.high += (x - upper) * (x - upper)
        n += 1
        guard n >= count else { return nil }
        let scale = 1 / Double(n)
        let result = AudioBands(low: min(1, sqrt(sum.low * scale) * 5),
                                mid: min(1, sqrt(sum.mid * scale) * 7),
                                high: min(1, sqrt(sum.high * scale) * 12))
        sum = AudioBands()
        n = 0
        return result
    }
}

private final class LetterLayout {
    struct Glyph {
        let path: Path
        let position: CGPoint
        let seed: Int
        let card: Bool
    }
    let glyphs: [Glyph]
    let em: Double
    let useNativeText: Bool
    static let cache = NSCache<NSString, LetterLayout>()

    static func layout(_ text: String, face: String, size: CGSize, fontSize: Double,
                       seed: Int, levels: LyricEffectLevels) -> LetterLayout {
        let keys: [LyricEffect] = [.caps, .fonts, .ransom, .spacing, .hand]
        let key = "\(face)|\(size)|\(fontSize)|\(seed)|\(keys.map { levels[$0] })|\(text)" as NSString
        if let existing = cache.object(forKey: key) { return existing }
        let result = LetterLayout(text, face: face, size: size, fontSize: fontSize, seed: seed, levels: levels)
        cache.countLimit = 32
        cache.setObject(result, forKey: key)
        return result
    }

    static func noise(_ seed: Int, _ salt: Int) -> Double {
        var hash = Hasher()
        hash.combine(seed)
        hash.combine(salt)
        return Double(UInt64(truncatingIfNeeded: hash.finalize()) >> 11) / 9_007_199_254_740_992
    }

    init(_ text: String, face: String, size: CGSize, fontSize: Double, seed: Int, levels: LyricEffectLevels) {
        let attributed = NSMutableAttributedString()
        var cards = Set<Int>()
        let alternatives = ["AvenirNext-Heavy", "Georgia-BoldItalic", "Impact", "HelveticaNeue-Bold"]
        let base = NSFont(name: face, size: fontSize) ?? NSFont.boldSystemFont(ofSize: fontSize)
        for (index, char) in text.enumerated() {
            let id = seed &+ index
            let card = Self.noise(id, 1) < levels[.ransom] * 0.23 && char.isLetter
            let mixed = Self.noise(id, 2) < levels[.fonts] * 0.36 || card
            let variant = alternatives[index % alternatives.count]
            let font = mixed ? NSFont(name: variant, size: fontSize) ?? base : base
            var word = String(char)
            if char.isLetter && Self.noise(id, 3) < levels[.caps] * 0.25 {
                word = char.isUppercase ? word.lowercased() : word.uppercased()
            }
            if card { cards.insert(attributed.length) }
            let spacing = fontSize * (0.025 + (Self.noise(id, 4) - 0.5) * levels[.spacing] * 0.10)
            attributed.append(NSAttributedString(string: word, attributes: [.font: font, .kern: spacing]))
        }
        let setter = CTFramesetterCreateWithAttributedString(attributed)
        var factor = 1.0
        let maxWidth = max(1, size.width * 0.92)
        let maxHeight = max(1, size.height * 0.87)
        var frame: CTFrame
        repeat {
            let bounds = CGRect(x: 0, y: 0, width: maxWidth / factor, height: maxHeight / factor)
            frame = CTFramesetterCreateFrame(setter, CFRange(), CGPath(rect: bounds, transform: nil), nil)
            if CTFrameGetVisibleStringRange(frame).length >= attributed.length || factor <= 0.16 { break }
            factor *= 0.92
        } while true
        let lines = CTFrameGetLines(frame) as! [CTLine]
        var origins = [CGPoint](repeating: .zero, count: lines.count)
        if !lines.isEmpty { CTFrameGetLineOrigins(frame, CFRange(), &origins) }
        var output: [Glyph] = []
        var fallback = CTFrameGetVisibleStringRange(frame).length < attributed.length
        let center = ((origins.first?.y ?? 0) + (origins.last?.y ?? 0)) / 2
        for (lineIndex, line) in lines.enumerated() {
            let lineWidth = CTLineGetTypographicBounds(line, nil, nil, nil) - CTLineGetTrailingWhitespaceWidth(line)
            for run in CTLineGetGlyphRuns(line) as! [CTRun] {
                let attrs = CTRunGetAttributes(run) as NSDictionary
                guard let font = attrs[kCTFontAttributeName] else { continue }
                for i in 0..<CTRunGetGlyphCount(run) {
                    var glyph = CGGlyph()
                    var point = CGPoint.zero
                    var offset = CFIndex()
                    let range = CFRange(location: i, length: 1)
                    CTRunGetGlyphs(run, range, &glyph)
                    CTRunGetPositions(run, range, &point)
                    CTRunGetStringIndices(run, range, &offset)
                    guard let outline = CTFontCreatePathForGlyph(font as! CTFont, glyph, nil),
                          !outline.isEmpty else {
                        if offset >= 0 && offset < attributed.length {
                            let character = (attributed.string as NSString).substring(with: NSRange(location: offset, length: 1))
                            if !character.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { fallback = true }
                        }
                        continue
                    }
                    let box = outline.boundingBoxOfPath
                    let x = size.width / 2 + (point.x + box.midX - lineWidth / 2) * factor
                    let y = size.height / 2 + (center - origins[lineIndex].y + fontSize * 0.35 - box.midY - point.y) * factor
                    let transform = CGAffineTransform(scaleX: factor, y: -factor).translatedBy(x: -box.midX, y: -box.midY)
                    let centered = Path(outline).applying(transform)
                    let id = seed &+ offset
                    let amount = levels[.hand] * fontSize * factor * 0.012
                    var warped = Path()
                    func bend(_ point: CGPoint) -> CGPoint {
                        CGPoint(x: point.x + sin(point.y * 0.24 + Double(offset)) * amount,
                                y: point.y + cos(point.x * 0.20 + Double(offset)) * amount)
                    }
                    centered.forEach { element in
                        switch element {
                        case .move(let p): warped.move(to: bend(p))
                        case .line(let p): warped.addLine(to: bend(p))
                        case .quadCurve(let p, let c): warped.addQuadCurve(to: bend(p), control: bend(c))
                        case .curve(let p, let a, let b): warped.addCurve(to: bend(p), control1: bend(a), control2: bend(b))
                        case .closeSubpath: warped.closeSubpath()
                        }
                    }
                    output.append(Glyph(path: warped, position: CGPoint(x: x, y: y), seed: id, card: cards.contains(offset)))
                }
            }
        }
        useNativeText = fallback
        glyphs = output
        em = factor * fontSize
    }
}

struct LetterArt: View {
    let text: String
    let face: String
    let fontSize: Double
    let seed: Int
    let levels: LyricEffectLevels
    let accent: Color
    let time: Double
    let age: Double
    let hit: Double
    let bands: AudioBands
    let moving: Bool

    var body: some View {
        Canvas { context, size in
            let layout = LetterLayout.layout(text, face: face, size: size, fontSize: fontSize, seed: seed, levels: levels)
            if layout.useNativeText {
                let native = Text(text).font(.custom(face, size: layout.em)).foregroundColor(.white)
                context.draw(native, in: CGRect(origin: .zero, size: size))
                return
            }
            for (index, glyph) in layout.glyphs.enumerated() {
                paint(glyph, index: index, em: layout.em, in: context)
            }
        }
    }

    private func paint(_ glyph: LetterLayout.Glyph, index: Int, em: Double, in context: GraphicsContext) {
        func random(_ salt: Int) -> Double { LetterLayout.noise(glyph.seed, salt) }
        func signed(_ salt: Int) -> Double { random(salt) * 2 - 1 }
        let l = levels
        let t = moving ? time : 0
        let phase = random(5) * 6.28
        let n = Double(index)
        let delay = min(0.16, n * 0.012) * l[.stagger]
        let arrival = moving ? max(0, 1 - max(0, age - delay) / 0.28) : 0
        let vibration = sin(t * (23 + random(6) * 23) + phase)
        let sway = sin(t * 2.1 + phase)
        let energy = moving ? hit : 0
        let jitter = moving && random(Int(t * 9) + 101) < l[.glitch] * 0.054
        let burst = energy * l[.scatter] + arrival * l[.magnetic]
        let flicker = moving && random(Int(t * 7) + 899) < l[.neon] * 0.045
        let base = signed(7) * l[.baseline] * 0.08
        var x = signed(8) * burst * 0.30
        var y = base + signed(9) * burst * 0.29
        if moving {
            x += vibration * l[.vibration] * 0.024 + sway * l[.float] * 0.045
            y += sin(t * 3.7 - n * 0.58) * l[.wave] * 0.078
            y += cos(t * 1.8 + phase) * l[.float] * 0.062
            y += energy * sin(n * 0.85 - t * 22) * l[.recoil] * 0.18
            y += arrival * l[.stagger] * 0.24
        }
        if jitter { x += signed(10) * l[.glitch] * 0.17 }
        var ink = context
        ink.translateBy(x: glyph.position.x + em * x, y: glyph.position.y + em * y)
        var angle = signed(11) * l[.rotation] * 7
        angle += moving ? sin(t * 4 - n * 0.55) * l[.domino] * 5 : 0
        angle += signed(12) * burst * 24
        if glyph.card { angle += signed(13) * l[.ransom] * 12 }
        ink.rotate(by: .degrees(angle))
        let pulse = moving ? bands.level(index) * l[.audio] * 0.19 + sway * l[.depth] * 0.05 : 0
        let emphasis = energy * l[.emphasis] * (0.09 + random(14) * 0.16)
        let scale = 1 + signed(15) * l[.size] * 0.085 + pulse + emphasis
        let stretch = moving ? sin(t * 19 + phase) * (arrival + energy) * l[.elastic] * 0.15 : 0
        let width = 1 + signed(16) * l[.width] * 0.10 - l[.tilt] * random(17) * 0.08
        ink.scaleBy(x: scale * width * (1 + stretch), y: scale / max(0.5, 1 + stretch))
        ink.concatenate(CGAffineTransform(a: 1, b: signed(18) * l[.tilt] * 0.12,
                                          c: signed(19) * l[.slant] * 0.16, d: 1, tx: 0, ty: 0))
        ink.opacity = max(0.28, 1 - l[.opacity] * random(20) * 0.16 - (flicker ? 0.5 : 0))
        if moving && age < delay { ink.opacity *= 0.16 }
        let path = glyph.path
        let box = path.boundingRect
        if glyph.card {
            ink.fill(Path(box.insetBy(dx: -em * 0.04, dy: -em * 0.06)), with: .color(accent.opacity(0.68)))
        }
        if arrival > 0 && random(21) < l[.scramble] * arrival * 1.25 {
            ink.draw(Text(["#", "%", "?", "+"][index % 4]).font(.system(size: em * 0.73, weight: .black))
                .foregroundColor(.white), at: .zero)
            return
        }
        if l[.shadow] > 0 {
            let offset = em * l[.shadow] * 0.069
            ink.fill(path.applying(.init(translationX: signed(22) * offset, y: offset)), with: .color(.black.opacity(0.58)))
        }
        if l[.chromatic] > 0 {
            let split = em * (0.02 + random(23) * 0.035) * l[.chromatic]
            ink.fill(path.applying(.init(translationX: split, y: 0)), with: .color(.cyan.opacity(0.54)))
            ink.fill(path.applying(.init(translationX: -split, y: 0)), with: .color(.pink.opacity(0.56)))
        }
        let bleed = (arrival + energy) * l[.ink]
        if bleed > 0.01 || l[.glow] * random(24) > 0.18 {
            var halo = ink
            halo.addFilter(.blur(radius: min(18, em * (0.07 + bleed * 0.12))))
            halo.stroke(path, with: .color(accent.opacity(min(0.9, l[.glow] * random(24) + bleed))),
                        lineWidth: 1 + em * bleed * 0.16)
        }
        let color: Color = random(25) < l[.tint] * 0.27 ? accent : .white
        let outlined = random(26) < l[.stroke] * 0.22
        if !outlined {
            ink.fill(path, with: .color(color))
        }
        let thickness = outlined ? 0.035 : l[.weight] * random(27) * 0.041
        if thickness > 0 { ink.stroke(path, with: .color(color), lineWidth: em * thickness) }
        var clipped = ink
        clipped.clip(to: path)
        if l[.metal] > 0 {
            let top = CGPoint(x: box.minX, y: box.minY + random(28) * box.height * 0.24)
            let bottom = CGPoint(x: box.maxX, y: box.maxY)
            let gradient = Gradient(colors: [.clear, .black.opacity(min(0.6, l[.metal] * 0.43)), .white.opacity(0.17), .clear])
            clipped.fill(Path(box), with: .linearGradient(gradient, startPoint: top, endPoint: bottom))
        }
        if l[.distress] > 0 {
            for mark in 0..<Int(ceil(l[.distress] * 7)) {
                let scratch = CGRect(x: box.minX + random(41 + mark) * box.width,
                                     y: box.minY + random(61 + mark) * box.height,
                                     width: em * 0.09, height: em * 0.016)
                clipped.fill(Path(scratch), with: .color(.black.opacity(min(0.8, l[.distress]))))
            }
        }
        let corrupted = moving && random(Int(t * 6) + 505) < l[.corruption] * 0.10
        if corrupted || random(32) < l[.fragment] * 0.39 {
            let force = corrupted ? l[.corruption] : l[.fragment]
            let strip = CGRect(x: box.minX, y: box.minY + box.height * random(33),
                               width: box.width, height: em * (corrupted ? 0.095 : 0.045))
            clipped.fill(Path(strip), with: .color(.black.opacity(0.60)))
            var fragment = ink
            fragment.clip(to: Path(strip))
            fragment.translateBy(x: em * force * 0.17, y: 0)
            fragment.fill(path, with: .color(accent))
        }
    }
}

struct SpectrumRails: View {
    let bands: AudioBands
    let accent: Color
    let level: Double

    var body: some View {
        Canvas { context, size in
            guard bands.low > 0 || bands.mid > 0 || bands.high > 0 else { return }
            let step = size.height / 36
            for row in 0..<36 {
                let energy = bands.level(row / 12)
                let width = size.width * 0.08 * energy * level * (0.65 + 0.35 * cos(Double(row) * 1.9))
                for x in [0.0, size.width - width] {
                    let bar = CGRect(x: x, y: Double(row) * step, width: width, height: step * 0.55)
                    context.fill(Path(bar), with: .color(accent.opacity(0.76)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct OrbitSpectrum: View {
    let bands: AudioBands
    let time: Double
    let tint: Color

    var body: some View {
        Canvas { context, size in
            let d = min(size.width, size.height)
            context.translateBy(x: d / 2, y: d / 2)
            let bass = min(1, max(0, bands.low))
            let radius = d * (0.215 + 0.04 * bass)
            let ring = CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)
            context.stroke(Path(ellipseIn: ring), with: .color(tint.opacity(0.75)), lineWidth: d * 0.003)
            var bars = Path()
            for i in 0..<144 {
                let a = Double(i) * .pi / 72
                let position = abs(sin(a)) * 2
                let blend = position - floor(position)
                let first = bands.level(Int(position))
                let energy = first + blend * (bands.level(Int(position) + 1) - first)
                let wave = 0.55 + 0.28 * sin(9*a + time*3) + 0.17 * cos(23*a - time*5)
                let height = d * (0.012 + wave * (0.048 + 0.15 * min(1, max(0, energy))))
                let bar = CGRect(x: -d*0.003, y: radius + d*0.012, width: d*0.006, height: height)
                bars.addPath(Path(roundedRect: bar, cornerRadius: d*0.003),transform:CGAffineTransform(rotationAngle:a))
            }
            context.fill(bars,with:.color(tint))
        }
    }
}
