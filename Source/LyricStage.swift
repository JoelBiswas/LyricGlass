import AppKit
import SwiftUI

enum LyricImpact: Int, CaseIterable {
    case punch, snap, split, drop, surge, whip

    init(cue: Int) {
        self = Self.allCases[(cue + cue / Self.allCases.count) % Self.allCases.count]
    }

    var accent: Color {
        switch self {
        case .punch: return Color(red: 0.12, green: 0.82, blue: 1)
        case .snap: return Color(red: 1, green: 0.25, blue: 0.51)
        case .split: return Color(red: 0.67, green: 0.36, blue: 1)
        case .drop: return Color(red: 1, green: 0.64, blue: 0.20)
        case .surge: return Color(red: 0.38, green: 1, blue: 0.58)
        case .whip: return Color(red: 0.40, green: 0.54, blue: 1)
        }
    }
}

private enum LyricTypeface: Int, CaseIterable {
    case impact, avenir, georgia, futura, helvetica

    init(cue: Int) { self = Self.allCases[cue % Self.allCases.count] }

    var name: String {
        switch self {
        case .impact: return "Impact"
        case .avenir: return "AvenirNext-Heavy"
        case .georgia: return "Georgia-BoldItalic"
        case .futura: return "Futura-CondensedExtraBold"
        case .helvetica: return "HelveticaNeue-Bold"
        }
    }

    var uppercase: Bool { self == .impact || self == .futura }

    var tracking: CGFloat {
        switch self {
        case .impact: return 0.015
        case .avenir: return -0.036
        case .georgia: return -0.024
        case .futura: return 0.010
        case .helvetica: return -0.027
        }
    }

    static let available = Set(allCases.map(\.name).filter { NSFont(name: $0, size: 24) != nil })

    func font(size: CGFloat) -> Font {
        if Self.available.contains(name) { return .custom(name, size: size, relativeTo: .title) }
        switch self {
        case .impact, .futura: return .system(size: size, weight: .black).width(.condensed)
        case .georgia: return .system(size: size, weight: .bold, design: .serif).italic()
        case .avenir: return .system(size: size, weight: .heavy, design: .rounded)
        case .helvetica: return .system(size: size, weight: .bold)
        }
    }
}

struct LyricStage: View {
    @AppStorage("showNextLyric") private var showNextLyric = true
    let current: String?
    let next: String?
    let cue: Int?
    let age: Double
    var calm: Bool = false
    var bass: BassMotion = .still
    var sceneTime: Double = 0
    var previous: String? = nil
    var levels = LyricEffectLevels()
    var variationSeed = 0
    var parallaxEvent = ParallaxEvent()
    var playbackMoving = true
    var bands = AudioBands()
    var instrumental = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            stage(size: geometry.size, age: reduceMotion || calm ? 1 : age)
        }
        .clipped()
    }

    private func stage(size: CGSize, age: Double) -> some View {
        let impact = LyricImpact(cue: cue ?? 0)
        let typeface = LyricTypeface(cue: cue ?? 0)
        let frame = LyricEntrance(age: age, impact: impact)
        let motion = levels.motion
        let accent = levels.accent(cue ?? 0)
        let beat = reduceMotion || calm ? BassMotion.still : BassMotion(age: bass.age, strength: bass.strength * motion, eventID: bass.eventID)
        let subdued = reduceMotion || calm
        let midPhrase = beat.intensity > frame.energy
        let fx = LyricVFXFrame(age: midPhrase ? beat.age : age,
                               strength: subdued ? 0 : midPhrase ? beat.strength : 1,
                               seed: (cue ?? 0) * 2 + (midPhrase ? 1 : 0), levels: levels,
                               variationSeed: variationSeed ^ (midPhrase ? beat.eventID : 0))
        let channelsActive = fx.strength > 0 && fx.age < 0.55
        let fontSize = max(29, min(size.width * 0.105, size.height * 0.21, 116))
        let ripple = fx.amount(.ripple, duration: 0.52)
        let reverse = fx.amount(.reversal, duration: 0.42)
        let parallaxKick = reverse * sin(min(1, fx.age / 0.17) * .pi)
        let scale = fx.amount(.slam, duration: 0.27)
        let inversion = fx.amount(.inversion, duration: 0.15)
        let lightning = midPhrase ? fx.amount(.lightning, duration: 0.31) : 0
        let glitch = motion > 0.5 && !subdued && playbackMoving && (instrumental || current?.isEmpty == false)
            ? AmbientGlitch.sample(time: sceneTime, seed: variationSeed) : AmbientGlitch()

        return ZStack {
            Color.black.overlay(accent.opacity(0.068))
            RadialGradient(colors: [accent.opacity(0.13 + frame.energy * 0.15 * motion), .clear],
                           center: .center, startRadius: 10, endRadius: max(size.width, size.height) * 0.57)
            if let current, !current.isEmpty, levels[.silhouette] > 0 {
                Text(current.uppercased())
                    .font(.system(size: fontSize * 1.94, weight: .black))
                    .lineLimit(2)
                    .minimumScaleFactor(0.45)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(accent)
                    .opacity(min(0.38, levels[.silhouette] * (0.15 + beat.intensity * 0.27)))
                    .scaleEffect(1.24 + beat.intensity * 0.20)
                    .offset(x: subdued ? 0 : sin(sceneTime * 0.45) * size.width * 0.12)
                    .accessibilityHidden(true)
            }
            if motion > 0 {
                LyricParallax(accent: accent, time: sceneTime,
                          event: parallaxEvent, moving: !subdued, kick: parallaxKick, hit: beat,
                          ripple: ripple, rippleProgress: min(1, fx.age / 0.52), rewind: glitch.rewind, motion: motion)
                .accessibilityHidden(true)
            }
            if !subdued && levels[.rails] > 0 {
                SpectrumRails(bands: bands, accent: accent, level: levels[.rails])
            }
            if ripple > 0.01 {
                ForEach(0..<2) { index in
                    let progress = min(1, fx.age / (0.45 + Double(index) * 0.13))
                    Circle()
                        .strokeBorder(accent.opacity(min(0.85, ripple * 0.58)),
                                      lineWidth: 2 + ripple * 6)
                        .frame(width: min(size.width, size.height) * (0.22 + progress * 1.8))
                        .accessibilityHidden(true)
                }
            }
            atmosphere(accent: accent, frame: frame, impact: impact)
                .opacity(motion)
                .accessibilityHidden(true)

            if lightning > 0.01 {
                LyricLightning(intensity: lightning, accent: accent,
                               seed: fx.seed ^ variationSeed ^ beat.eventID)
            }

            if instrumental {
                let diameter = min(size.width * 0.80, size.height * 0.84)
                LyricGlyphEffects(frame: fx, accent: accent) {
                    ForEach(channelsActive ? [GlyphLayer.main, .red, .cyan, .accent] : [GlyphLayer.main], id: \.self) { layer in
                        OrbitSpectrum(bands: bands, time: subdued ? 0 : sceneTime,
                                      tint: layer == .red ? .pink : layer == .cyan ? .cyan : layer == .accent ? accent : .white)
                            .frame(width: diameter, height: diameter)
                            .tag(layer)
                    }
                }
                .frame(width: diameter, height: diameter)
                .shadow(color: accent.opacity(0.88), radius: 7 + 12 * beat.intensity)
                .scaleEffect(1 + scale * 0.18)
                .offset(x: glitch.x, y: glitch.y)
                .accessibilityLabel("Instrumental audio visualizer")
            } else if let current {
                let words = current.isEmpty ? "♪" : current
                let width = size.width * 0.85
                let height = size.height * 0.65
                LyricGlyphEffects(frame: fx, accent: accent) {
                    LetterArt(text: typeface.uppercase ? words.localizedUppercase : words,
                              face: typeface.name, fontSize: fontSize,
                              seed: variationSeed &+ (cue ?? 0) &* 7919,
                              levels: levels, accent: accent, time: sceneTime, age: age,
                              hit: beat.intensity, bands: bands, moving: !subdued && playbackMoving)
                        .frame(width: width, height: height)
                        .tag(GlyphLayer.main)
                    if channelsActive {
                        lyricSymbol(words, size: fontSize, typeface: typeface, width: width, height: height,
                                    color: .pink, layer: .red)
                        lyricSymbol(words, size: fontSize, typeface: typeface, width: width, height: height,
                                    color: .cyan, layer: .cyan)
                        lyricSymbol(words, size: fontSize, typeface: typeface, width: width, height: height,
                                    color: accent, layer: .accent)
                        if !midPhrase, let previous, !previous.isEmpty {
                            lyricSymbol(previous, size: fontSize, typeface: LyricTypeface(cue: max(0, (cue ?? 0) - 1)),
                                        width: width, height: height, color: accent, layer: .old)
                        }
                    }
                }
                .frame(width: width, height: height)
                .shadow(color: accent.opacity(0.38 + beat.intensity * 0.42),
                        radius: 9 + 18 * frame.energy + 18 * beat.intensity)
                .scaleEffect(x: 1 + motion * (frame.scale * frame.stretch - 1),
                             y: 1 + motion * (frame.scale / frame.stretch - 1))
                .scaleEffect(1 + scale * 0.34, anchor: .center)
                .rotation3DEffect(.degrees(scale * (fx.seed.isMultiple(of: 2) ? 21 : -21)),
                                  axis: (x: 0.68, y: 0.36, z: 0), perspective: 0.58)
                .rotationEffect(.degrees(frame.rotation * motion + glitch.rotation))
                .offset(x: frame.x * motion + glitch.x, y: frame.y * motion + glitch.y)
                .opacity(1 - motion * (1 - frame.opacity))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(words)
            }

            if inversion > 0.015 {
                Rectangle()
                    .fill(.linearGradient(colors: [.clear, Color.white.opacity(min(0.72, inversion * 0.65)), .clear],
                                          startPoint: .top, endPoint: .bottom))
                    .frame(height: size.height * (0.23 + min(0.27, inversion * 0.20)))
                    .blendMode(.difference)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }


        }
        .frame(width: size.width, height: size.height)
        .compositingGroup()
        .scaleEffect(1 + beat.intensity * 0.14)
        .rotationEffect(.degrees(beat.rotation))
        .offset(x: beat.x, y: beat.y)
        .overlay {
            LyricEdgeBloom(color: accent, boost: max(frame.energy * motion, beat.intensity))
        }
        .overlay(alignment: .bottom) {
            if showNextLyric, let next, !next.isEmpty {
                Text(next)
                    .font(.system(size: min(21, max(14, size.width * 0.027)), weight: .semibold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.90))
                    .lineLimit(3)
                    .minimumScaleFactor(0.68)
                    .shadow(color: .black, radius: 3)
                    .padding(.horizontal, 26)
                    .rotationEffect(.degrees(beat.rotation * 0.25 + frame.rotation * 0.10 * motion))
                    .offset(x: beat.x * 0.48 + frame.x * 0.15 * motion,
                            y: beat.y * 0.32 + frame.y * 0.08 * motion)
                    .padding(.vertical, 18)
                    .frame(maxWidth: .infinity)
                    .background(LinearGradient(colors: [.clear, .black.opacity(0.60)],
                                               startPoint: .top, endPoint: .bottom))
                    .accessibilityLabel("Next line: \(next)")
            }
        }
    }

    private func lyricSymbol(_ text: String, size: CGFloat, typeface: LyricTypeface,
                             width: CGFloat, height: CGFloat, color: Color, layer: GlyphLayer) -> some View {
        Text(typeface.uppercase ? text.localizedUppercase : text)
            .font(typeface.font(size: size))
            .tracking(size * typeface.tracking)
            .multilineTextAlignment(.center)
            .lineLimit(5)
            .minimumScaleFactor(0.27)
            .allowsTightening(true)
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .frame(width: width, height: height)
            .tag(layer)
    }

    private func atmosphere(accent: Color, frame: LyricEntrance, impact: LyricImpact) -> some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2 + frame.x, y: size.height / 2 + frame.y)
            let radius = min(size.width, size.height)

            for index in 0..<3 {
                let spread = radius * (0.31 + Double(index) * 0.13 + (1 - frame.energy) * 0.09)
                let rect = CGRect(x: center.x - spread, y: center.y - spread,
                                  width: spread * 2, height: spread * 2)
                let rings: Path
                switch impact {
                case .punch, .surge:
                    rings = Path(ellipseIn: rect)
                case .snap, .split:
                    rings = Path { path in
                        path.move(to: CGPoint(x: center.x, y: rect.minY))
                        path.addLine(to: CGPoint(x: rect.maxX, y: center.y))
                        path.addLine(to: CGPoint(x: center.x, y: rect.maxY))
                        path.addLine(to: CGPoint(x: rect.minX, y: center.y))
                        path.closeSubpath()
                    }
                case .drop, .whip:
                    let height = spread * (impact == .drop ? 0.44 : -0.44)
                    rings = Path { path in
                        path.move(to: CGPoint(x: 0, y: center.y + height))
                        path.addLine(to: CGPoint(x: size.width, y: center.y - height))
                    }
                }
                context.stroke(rings, with: .color(accent.opacity(0.04 + frame.energy * 0.25)),
                               lineWidth: 1 + frame.energy * 1.6)
            }

            for index in 0..<42 {
                let angle = Double(index) * 2.39996
                let distance = radius * (0.27 + Double((index * 31) % 37) / 110
                                            + (1 - frame.energy) * 0.18)
                let x = center.x + cos(angle) * distance
                let y = center.y + sin(angle) * distance
                let length = 0.8 + frame.energy * Double(4 + index % 8)
                var streak = Path()
                streak.move(to: CGPoint(x: x, y: y))
                streak.addLine(to: CGPoint(x: x + cos(angle) * length, y: y + sin(angle) * length))
                context.stroke(streak, with: .color(accent.opacity(0.13 + frame.energy * 0.60)),
                               lineWidth: index.isMultiple(of: 5) ? 2 : 1)
            }
        }
    }
}

struct LyricEntrance {
    let energy: Double
    let scale: Double
    let stretch: Double
    let rotation: Double
    let x: Double
    let y: Double
    let opacity: Double
    let colorSplit: Double

    init(age: Double, impact: LyricImpact) {
        let time = max(0, age)
        let recoil = pow(max(0, 1 - time / 0.27), 2.4)
        energy = pow(max(0, 1 - time / 0.38), 2)
        let shake = energy * min(1, time / 0.023)
        let overshoot = sin(min(1, time / 0.21) * .pi)
        let jitterX = sin(time * 136) * shake * 16
        let jitterY = cos(time * 171) * shake * 11

        switch impact {
        case .punch:
            (scale, stretch, rotation, x, y) = (1 - recoil * 0.24 + overshoot * 0.21, 1,
                                                shake * 1.8, jitterX, jitterY + recoil * 22)
        case .snap:
            (scale, stretch, rotation, x, y) = (1 + recoil * 0.19, 1 + recoil * 0.58,
                                                recoil * -7, jitterX - 55 * recoil, jitterY)
        case .split:
            (scale, stretch, rotation, x, y) = (1 + overshoot * 0.09, 1 - recoil * 0.22,
                                                sin(time * 107) * shake * 7, jitterX * 1.7, jitterY)
        case .drop:
            (scale, stretch, rotation, x, y) = (1 - recoil * 0.13, 1 - recoil * 0.22,
                                                shake * 3, jitterX, jitterY - 80 * recoil)
        case .surge:
            (scale, stretch, rotation, x, y) = (1 + recoil * 0.55 - overshoot * 0.04, 1,
                                                shake * -2, jitterX, jitterY)
        case .whip:
            (scale, stretch, rotation, x, y) = (1 + overshoot * 0.12, 1 + recoil * 0.25,
                                                recoil * 11, jitterX + recoil * 90, jitterY + recoil * 20)
        }
        opacity = 0.68 + 0.32 * min(1, time / 0.055)
        colorSplit = energy * (impact == .split ? 34 : 13)
    }
}

struct BassMotion {
    static let still = BassMotion(age: 1, strength: 0)

    let intensity: Double
    let x: Double
    let y: Double
    let rotation: Double
    let age: Double
    let strength: Double
    let eventID: Int

    init(age: Double, strength: Double, eventID: Int = 0) {
        let time = max(0, age)
        self.age = time
        self.eventID = eventID
        self.strength = min(1, max(0, strength))
        intensity = self.strength * pow(max(0, 1 - time / 0.34), 1.65)
        x = cos(time * 134) * intensity * 49
        y = sin(time * 163 + 0.4) * intensity * 34
        rotation = cos(time * 119) * intensity * 5.8
    }
}
