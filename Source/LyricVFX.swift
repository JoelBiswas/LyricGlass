import SwiftUI

enum LyricEffect: String, CaseIterable, Identifiable {
    case rgb, slices, echo, underline, ripple, whip, outline, slam, breakup, reversal, warp, inversion, lightning

    case rotation, baseline, size, width, weight, slant, spacing, caps, fonts, ransom, tilt, hand, glow, chromatic, tint, opacity, stroke, distress, metal, shadow, neon, fragment, vibration, wave, stagger, recoil, scramble, elastic, float, domino, depth, glitch, corruption, audio, emphasis, magnetic, ink, smear, prism, scatter, silhouette, rails

    var id: String { rawValue }

    var title: String {
        switch self {
        case .rgb: return "Directional RGB split"
        case .slices: return "Slice glitch"
        case .echo: return "Echo trail"
        case .underline: return "Kinetic underline"
        case .ripple: return "Bass ripple"
        case .whip: return "Whip pan and blur"
        case .outline: return "Outline-to-solid"
        case .slam: return "Perspective slam"
        case .breakup: return "Particle breakup"
        case .reversal: return "Parallax reversal"
        case .warp: return "Lens warp"
        case .inversion: return "Color inversion"
        case .lightning: return "Mid-line lightning"
        case .rotation: return "Rotation jitter"
        case .baseline: return "Baseline displacement"
        case .size: return "Size variation"
        case .width: return "Width variation"
        case .weight: return "Weight variation"
        case .slant: return "Italic variation"
        case .spacing: return "Kerning variation"
        case .caps: return "Mixed capitalization"
        case .fonts: return "Mixed fonts"
        case .ransom: return "Ransom-note typography"
        case .tilt: return "Perspective distortion"
        case .hand: return "Handwritten distortion"
        case .glow: return "Individual glow"
        case .chromatic: return "Chromatic aberration"
        case .tint: return "Color accents"
        case .opacity: return "Opacity variation"
        case .stroke: return "Outline variation"
        case .distress: return "Distressed texture"
        case .metal: return "Metallic reflections"
        case .shadow: return "Shadow displacement"
        case .neon: return "Neon malfunction"
        case .fragment: return "Letter fragmentation"
        case .vibration: return "Independent vibration"
        case .wave: return "Wave displacement"
        case .stagger: return "Staggered entrance"
        case .recoil: return "Staggered recoil"
        case .scramble: return "Character scrambling"
        case .elastic: return "Elastic typography"
        case .float: return "Floating letters"
        case .domino: return "Domino rotation"
        case .depth: return "Depth oscillation"
        case .glitch: return "Random letter glitch"
        case .corruption: return "Digital corruption"
        case .audio: return "Audio-reactive scaling"
        case .emphasis: return "Kinetic emphasis"
        case .magnetic: return "Magnetic attraction"
        case .ink: return "Ink bleed"
        case .smear: return "Datamosh smear"
        case .prism: return "Prism shards"
        case .scatter: return "Magnetic scramble"
        case .silhouette: return "Beat-synced silhouettes"
        case .rails: return "Spectrum rails"
        }
    }

    var defaultLevel: Double {
        switch self {
        case .rgb, .slices: return 1.10
        case .echo: return 1.15
        case .underline, .ripple, .slam: return 0.20
        case .whip, .warp: return 0.35
        case .outline, .reversal: return 0.30
        case .breakup: return 0.25
        case .inversion: return 2.00
        case .lightning: return 1.25
        case .caps, .fonts, .ransom, .scramble, .glitch, .corruption: return 0.15
        case .rails, .silhouette, .ink, .prism, .smear, .scatter: return 0.45
        default: return 0.30
        }
    }
}

enum LyricPreset: String, CaseIterable {
    case hype = "Hype"
    case calm = "Calm"
    case cinematic = "Cinematic"
    case glitch = "Glitch"
    case bass = "Bass Drop"
    case minimal = "Minimal"
    case sad = "Sad Songs"
    case dream = "Dream Pop"
    case synth = "Synthwave"
    case fire = "Inferno"
    case acoustic = "Acoustic"
    case noir = "Noir"
    case lofi = "Lo-Fi"
    case midnight = "Midnight R&B"
    case disco = "Disco"
    case phonk = "Phonk"
    case punk = "Punk"
    case starlight = "Starlight"
    case tropical = "Tropical"
    case dnb = "Drum & Bass"
    case custom = "Custom"

    var palette: [Int] {
        switch self {
        case .hype, .custom: return [0x1FD1FF,0xFF4082,0xAB5CFF,0xFFA32E,0x38FF94,0x668AFF]
        case .calm: return [0x79CFC5,0x8BAFC8,0xA9BEDB]
        case .cinematic: return [0xF8BF77,0x329CB4,0xD77854,0x6C86B8]
        case .glitch: return [0x00F7FF,0xFF168B,0x9DFF2A]
        case .bass: return [0xFF3939,0xFF8933,0xAA34FF,0xE21D71]
        case .minimal: return [0xB4BFCE]
        case .sad: return [0x415D96,0x6787B1,0x726493,0x465886]
        case .dream: return [0xCE96FF,0xFFACCF,0x7DCFFF,0xA392FF]
        case .synth: return [0xFF239C,0x692FFF,0x23EFFF,0xFA617C]
        case .fire: return [0xFF301A,0xFF8912,0xFFB630,0xDA182C]
        case .acoustic: return [0xDEAE70,0xA6B784,0xC68160]
        case .lofi: return [0xC79378, 0xA993CA, 0x7DAA98]
        case .midnight: return [0x5832A8, 0xAF4487, 0x344FAB, 0xDA6687]
        case .disco: return [0xFF44A5, 0xFFC441, 0x53F2D1, 0x8A63FF]
        case .phonk: return [0xA728FF, 0xFF1A4E, 0x652AF7, 0xE449FF]
        case .punk: return [0xE6FF38, 0xFF3278, 0xFF602F]
        case .starlight: return [0x98ACFF, 0xAADCFB, 0xD5BCFF, 0x7CB5DE]
        case .tropical: return [0x17E7BC, 0xFF8461, 0xFFDA75, 0x24BAF2]
        case .dnb: return [0x00F5D4, 0x008DFF, 0xDBFA45]
        case .noir: return [0xD5D5D5,0x777777,0xA3A3A3]
        }
    }

    var motion: Double {
        switch self {
        case .calm: return 0.12
        case .cinematic: return 0.40
        case .minimal: return 0
        case .sad: return 0.16
        case .dream: return 0.32
        case .synth: return 0.74
        case .acoustic: return 0.10
        case .lofi: return 0.18
        case .midnight: return 0.36
        case .disco: return 0.69
        case .phonk: return 0.97
        case .punk: return 0.9
        case .starlight: return 0.28
        case .tropical: return 0.53
        case .dnb: return 0.94
        case .noir: return 0.34
        case .glitch: return 0.85
        default: return 1
        }
    }

    static var themes: [Self] { allCases.filter { $0 != .custom } }

    var railStrength: Double {
        switch self {
        case .minimal, .acoustic: return 0
        case .calm: return 0.15
        case .sad: return 0.20
        case .noir: return 0.35
        case .dream: return 0.50
        case .cinematic: return 0.60
        case .glitch: return 0.95
        case .synth: return 1.10
        case .fire: return 1.45
        case .bass: return 1.80
        case .hype, .custom: return LyricEffect.rails.defaultLevel
        case .lofi: return 0.3
        case .midnight: return 0.8
        case .disco: return 1.2
        case .phonk: return 1.95
        case .punk: return 1.35
        case .starlight: return 0.45
        case .tropical: return 0.9
        case .dnb: return 1.65
        }
    }

    func value(for effect: LyricEffect) -> Double {
        if effect == .rails { return railStrength }
        switch self {
        case .hype, .custom: return effect.defaultLevel
        case .lofi:
            switch effect {
            case .ink, .shadow, .float: return 0.42
            case .wave, .opacity, .hand, .stagger, .glow: return 0.23
            case .chromatic, .tilt, .spacing, .baseline: return 0.1
            default: return 0
            }
        case .midnight:
            switch effect {
            case .glow, .shadow, .silhouette: return 0.75
            case .audio, .float, .wave, .echo, .depth: return 0.5
            case .slant, .tint, .elastic, .stagger, .ripple, .recoil: return 0.25
            default: return 0
            }
        case .disco:
            switch effect {
            case .metal, .prism, .glow, .audio: return 1
            case .elastic, .emphasis, .wave, .ripple, .stagger: return 0.65
            case .tilt, .outline, .tint, .float, .recoil, .size: return 0.35
            default: return 0
            }
        case .phonk:
            switch effect {
            case .recoil, .audio, .reversal, .slices: return 1.75
            case .slam, .fragment, .rgb, .lightning: return 1.45
            case .smear, .distress, .ink, .glitch, .weight, .silhouette: return 0.8
            case .whip, .warp, .vibration, .corruption: return 0.35
            default: return 0
            }
        case .punk:
            switch effect {
            case .ransom, .distress, .breakup, .rotation: return 1.4
            case .fonts, .slam, .scatter, .weight, .emphasis: return 1.05
            case .baseline, .tilt, .hand, .caps, .recoil, .shadow, .glitch, .audio: return 0.65
            case .spacing, .slices, .stagger: return 0.3
            default: return 0
            }
        case .starlight:
            switch effect {
            case .depth, .glow, .float: return 0.7
            case .prism, .ripple, .echo, .tint, .wave: return 0.4
            case .audio, .outline, .elastic, .opacity: return 0.15
            default: return 0
            }
        case .tropical:
            switch effect {
            case .wave, .elastic, .tint: return 0.8
            case .float, .audio, .stagger, .ripple, .emphasis, .glow: return 0.55
            case .whip, .slant, .rotation, .underline, .recoil: return 0.25
            default: return 0
            }
        case .dnb:
            switch effect {
            case .whip, .audio, .recoil, .reversal: return 1.5
            case .slices, .echo, .emphasis, .ripple: return 1.1
            case .rgb, .tilt, .stagger, .underline, .lightning, .glitch: return 0.65
            case .shadow, .elastic, .smear, .depth: return 0.3
            default: return 0
            }
        case .minimal: return effect == .shadow ? 0.10 : 0
        case .calm:
            switch effect {
            case .glow, .shadow: return 0.24
            case .float, .wave, .tint, .stagger, .ink: return 0.15
            case .echo, .underline, .depth: return 0.10
            default: return 0
            }
        case .cinematic:
            switch effect {
            case .silhouette, .ink: return 0.85
            case .depth, .glow, .echo, .prism: return 0.55
            case .shadow, .float, .slam, .outline, .audio: return 0.35
            case .whip, .stagger, .tint, .ripple: return 0.20
            default: return 0
            }
        case .sad:
            switch effect {
            case .echo, .shadow, .silhouette: return 0.48
            case .float, .depth, .wave, .glow: return 0.23
            case .opacity, .ripple, .stagger, .ink: return 0.12
            default: return 0
            }
        case .dream:
            switch effect {
            case .glow, .echo, .float, .wave: return 0.85
            case .depth, .ripple, .tint, .ink, .silhouette: return 0.50
            case .chromatic, .stagger, .elastic, .audio, .warp: return 0.22
            default: return 0
            }
        case .synth:
            switch effect {
            case .neon, .glow, .outline, .chromatic: return 1.10
            case .echo, .rgb, .ripple, .reversal, .audio: return 0.80
            case .prism, .slam, .tilt, .depth, .tint, .metal, .wave, .lightning: return 0.40
            default: return 0
            }
        case .fire:
            switch effect {
            case .lightning, .recoil, .breakup, .slam: return 1.75
            case .emphasis, .glow, .audio, .ripple, .reversal: return 1.15
            case .shadow, .ink, .distress, .whip, .elastic, .fragment: return 0.68
            case .vibration, .rotation, .tilt, .warp, .stagger: return 0.22
            default: return 0
            }
        case .acoustic:
            switch effect {
            case .hand, .shadow, .ink: return 0.4
            case .stagger, .float, .weight, .spacing, .baseline, .slant: return 0.12
            default: return 0
            }
        case .noir:
            switch effect {
            case .shadow, .silhouette, .ink, .outline: return 0.95
            case .distress, .opacity, .stagger, .slam, .whip, .depth: return 0.27
            default: return 0
            }
        case .glitch:
            switch effect {
            case .slices, .rgb, .smear: return 1.75
            case .glitch, .corruption, .scramble, .chromatic: return 1.15
            case .fragment, .warp, .echo, .prism: return 0.85
            case .inversion: return 0.40
            case .lightning, .float, .hand, .wave, .metal, .ransom: return 0
            default: return effect.defaultLevel * 0.5
            }
        case .bass:
            switch effect {
            case .ripple, .audio, .recoil: return 1.80
            case .slam, .lightning, .emphasis, .reversal: return 1.35
            case .elastic, .glow, .silhouette: return 0.80
            case .inversion, .scramble, .corruption, .caps, .ransom, .fonts, .slices, .smear, .glitch: return 0
            default: return effect.defaultLevel * 0.5
            }
        }
    }
}

struct LyricEffectLevels: Codable {
    var motion = 1.0
    var values: [String: Double] = [:]
    var randomize = true
    var palette = LyricPreset.hype.palette
    var useArtwork = false
    var nextLine = true

    func accent(_ index: Int) -> Color {
        let colors = palette.isEmpty ? LyricPreset.hype.palette : palette
        return Color(rgb: colors[index % colors.count])
    }

    subscript(_ effect: LyricEffect) -> Double {
        let level = values[effect.rawValue] ?? effect.defaultLevel
        return level.isFinite ? min(2, max(0, level)) : effect.defaultLevel
    }
}

final class LyricEffectSettings: ObservableObject {
    @Published private(set) var levels: LyricEffectLevels
    private let defaults: UserDefaults
    @Published private(set) var generatedInfo:String?
    private(set) var revision = 0
    @Published private(set) var preset: LyricPreset
    @Published private(set) var saved: [String:LyricEffectLevels]
    @Published private(set) var name: String?
    @Published var naming = false
    @Published var deleting = false
    @Published var title = ""
    @Published var artwork: [Int] = []

    var displayLevels: LyricEffectLevels {
        var live = levels
        if live.useArtwork && !artwork.isEmpty { live.palette = artwork }
        return live
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let values = defaults.dictionary(forKey: "lyricEffectLevels") as? [String:Double] ?? [:]
        let existing = LyricEffectLevels(values: values)
        let original = LyricEffect.allCases.allSatisfy { abs(existing[$0] - $0.defaultLevel) < 0.00001 }
        let choice = defaults.string(forKey: "lyricPreset").flatMap(LyricPreset.init(rawValue:)) ?? (original ? .hype : .custom)
        let bank = (try? JSONDecoder().decode([String:LyricEffectLevels].self, from: defaults.data(forKey:"savedLooks") ?? Data())) ?? [:]
        saved = bank
        let title = defaults.string(forKey:"activeLook")
        let selected = title.flatMap { bank[$0] }
        name = selected == nil ? nil : title
        preset = choice
        if choice == .custom, selected == nil, let label=defaults.string(forKey:"generatedInfo"),
           let data=defaults.data(forKey:"generatedValues"),let recipe=try? JSONDecoder().decode(LyricEffectLevels.self,from:data) {
            levels=recipe
            generatedInfo=label
        } else { levels = selected ?? Self.makeLevels(choice, defaults) }
        defaults.set(levels.nextLine, forKey:"showNextLyric")
    }

    private static func makeLevels(_ p: LyricPreset, _ d: UserDefaults) -> LyricEffectLevels {
        if p == .custom, let data = d.data(forKey:"draftLook"),
           let draft = try? JSONDecoder().decode(LyricEffectLevels.self, from:data) { return draft }
        let custom = d.dictionary(forKey:"lyricEffectLevels") as? [String:Double] ?? [:]
        return LyricEffectLevels(motion:p == .custom ? d.object(forKey:"customLyricMotion") as? Double ?? 1 : p.motion,
            values:p == .custom ? custom : Dictionary(uniqueKeysWithValues:LyricEffect.allCases.map { ($0.rawValue,p.value(for:$0)) }),
            randomize:d.object(forKey:"randomizeLyricEffects") as? Bool ?? true,
            palette:p.palette, useArtwork:d.bool(forKey:"albumColors"), nextLine:d.object(forKey:"showNextLyric") as? Bool ?? true)
    }

    private func activate(_ value: LyricEffectLevels, _ p: LyricPreset, _ title: String? = nil) {
        revision &+= 1
        generatedInfo=nil
        defaults.removeObject(forKey:"generatedInfo")
        defaults.removeObject(forKey:"generatedValues")
        levels = value
        preset = p
        name = title
        defaults.set(title,forKey:"activeLook")
        defaults.set(p.rawValue,forKey:"lyricPreset")
        defaults.set(value.randomize,forKey:"randomizeLyricEffects")
        defaults.set(value.nextLine,forKey:"showNextLyric")
        defaults.set(value.useArtwork,forKey:"albumColors")
    }
    func apply(_ recipe: ThemeRecipe) {
        activate(recipe.levels,.custom)
        generatedInfo=recipe.details
        defaults.set(recipe.details,forKey:"generatedInfo")
        defaults.set(try? JSONEncoder().encode(recipe.levels),forKey:"generatedValues")
    }
    func select(_ choice: LyricPreset) { activate(Self.makeLevels(choice, defaults),choice) }
    func recall(_ title: String) {
        if let v = saved[title] { activate(v,.custom,title) }
    }
    func validName(_ title: String) -> Bool {
        let clean = title.trimmingCharacters(in:.whitespacesAndNewlines)
        return (1...48).contains(clean.count) && !(LyricPreset.allCases.map(\.rawValue) + Array(saved.keys)).contains { $0.localizedCaseInsensitiveCompare(clean) == .orderedSame }
    }
    func store(_ title: String) {
        guard validName(title) else { return }
        let clean = title.trimmingCharacters(in:.whitespacesAndNewlines)
        saved[clean] = levels
        defaults.set(try? JSONEncoder().encode(saved),forKey:"savedLooks")
        recall(clean)
    }
    func deleteSelected() {
        guard let name else { return }
        saved.removeValue(forKey:name)
        defaults.set(try? JSONEncoder().encode(saved),forKey:"savedLooks")
        save(levels)
    }
    func change(_ mutate: (inout LyricEffectLevels)->Void) {
        var v = levels
        mutate(&v)
        guard !v.palette.isEmpty else { return }
        save(v)
    }
    func setPalette(_ colors: [Int]) { change { $0.palette = colors; $0.useArtwork = false } }

    func set(_ value: Double, for effect: LyricEffect) {
        var updated = levels
        updated.values[effect.rawValue] = value.isFinite ? min(2, max(0, value)) : effect.defaultLevel
        save(updated)
    }

    func setSides(_ enabled: Bool) {
        let key = "lastSideIntensity"
        if !enabled && levels[.rails] > 0 { defaults.set(levels[.rails], forKey: key) }
        let saved = defaults.object(forKey: key) as? Double ?? LyricEffect.rails.defaultLevel
        set(enabled ? saved : 0, for: .rails)
    }

    func setRandomization(_ enabled: Bool) { change { $0.randomize = enabled } }
    func reset() { select(.hype) }
    func maxOut() {
        change { v in
            v.motion = 1
            for e in LyricEffect.allCases { v.values[e.rawValue] = 2 }
        }
    }
    private func save(_ updated: LyricEffectLevels) {
        defaults.set(try? JSONEncoder().encode(updated),forKey:"draftLook")
        activate(updated,.custom)
    }
}

extension Color {
    init(rgb: Int) {
        self.init(red: Double(rgb >> 16 & 255)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
    }
    var packed: Int {
        let c = NSColor(self).usingColorSpace(.sRGB) ?? .white
        func byte(_ x: CGFloat) -> Int { Int((min(1,max(0,x))*255).rounded()) }
        return (byte(c.redComponent)<<16) | (byte(c.greenComponent)<<8) | byte(c.blueComponent)
    }
}

struct LyricVFXFrame {
    let age: Double
    let strength: Double
    let seed: Int
    let levels: LyricEffectLevels

    var variationSeed: Int = 0

    func intensity(_ effect: LyricEffect) -> Double {
        let base = levels[effect]
        guard levels.randomize, base > 0 else { return base }

        // Hash the event and effect, never the frame time, so a hit keeps one value.
        var hasher = Hasher()
        hasher.combine(variationSeed)
        hasher.combine(seed)
        hasher.combine(effect)
        let bits = UInt64(truncatingIfNeeded: hasher.finalize()) >> 11
        let unit = Double(bits) / 9_007_199_254_740_992
        let low = base * 0.88
        let high = min(2, base * 1.12)
        return low + (high - low) * unit
    }

    func amount(_ effect: LyricEffect, duration: Double = 0.36) -> Double {
        let envelope = pow(max(0, 1 - age / duration), 1.65)
        return intensity(effect) * strength * envelope
    }
}

enum GlyphLayer: Hashable { case main, red, cyan, accent, old }

struct LyricGlyphEffects<Glyphs: View>: View {
    let frame: LyricVFXFrame
    let accent: Color
    @ViewBuilder var glyphs: () -> Glyphs

    var body: some View {
        Canvas { context, size in
            guard let main = context.resolveSymbol(id: GlyphLayer.main) else { return }
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            if frame.age >= 0.55 || frame.strength == 0 {
                context.draw(main,at:center)
                return
            }
            let direction: Double = frame.seed.isMultiple(of: 2) ? 1 : -1
            let whip = frame.amount(.whip, duration: 0.25)
            let echo = frame.amount(.echo, duration: 0.48)
            let split = frame.amount(.rgb, duration: 0.28)
            let outline = frame.amount(.outline, duration: 0.28)
            let warp = frame.amount(.warp, duration: 0.31)
            let slices = frame.amount(.slices, duration: 0.25)
            let breakup = frame.amount(.breakup, duration: 0.46)
            let target = CGPoint(x: center.x + direction * whip * 58, y: center.y)
            let glyphWidth = min(size.width * 0.92, main.size.width)
            let glyphHeight = min(size.height * 0.90, main.size.height)

            let smear = frame.amount(.smear, duration: 0.43)
            let prism = frame.amount(.prism, duration: 0.55)
            if smear > 0.01 {
                let source = context.resolveSymbol(id: GlyphLayer.old) ?? main
                for row in 0..<8 {
                    var strip = context
                    let y = size.height * Double(row + 1) / 10
                    strip.clip(to: Path(CGRect(x: 0, y: y, width: size.width, height: size.height / 19)))
                    strip.opacity = min(0.65, smear * 0.63)
                    strip.translateBy(x: center.x + sin(Double(row) * 15) * smear * 83, y: center.y)
                    strip.scaleBy(x: 1 + smear * 1.8, y: 1)
                    strip.draw(source, at: .zero)
                }
            }
            if prism > 0.01 {
                for index in 0..<6 {
                    let x = size.width * Double(index) / 6
                    var shard = context
                    let mask = Path { path in
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x + size.width * 0.16, y: size.height))
                        path.addLine(to: CGPoint(x: x + size.width * 0.12, y: size.height * 0.21))
                        path.closeSubpath()
                    }
                    shard.clip(to: mask)
                    shard.opacity = min(0.78, prism)
                    let channel = context.resolveSymbol(id: index.isMultiple(of: 2) ? GlyphLayer.cyan : .red)
                    shard.draw(channel ?? main, at: CGPoint(x: center.x + prism * 42, y: center.y - prism * 24))
                    shard.stroke(mask, with: .color(accent), lineWidth: 2)
                }
            }
            if echo > 0.015, let ghost = context.resolveSymbol(id: GlyphLayer.accent) {
                for index in (1...4).reversed() {
                    var trail = context
                    trail.opacity = min(0.68, echo * 0.32 / sqrt(Double(index)))
                    trail.draw(ghost, at: CGPoint(x: target.x - direction * echo * 23 * Double(index),
                                                  y: target.y + echo * 6 * Double(index)))
                }
            }
            if whip > 0.02 {
                var dragged = context
                dragged.addFilter(.blur(radius: whip * 9))
                dragged.opacity = min(0.75, whip * 0.44)
                if let exiting = context.resolveSymbol(id: GlyphLayer.old) {
                    dragged.draw(exiting, at: CGPoint(x: center.x - direction * (25 + frame.age * 550),
                                                      y: center.y + whip * 12))
                } else {
                    dragged.draw(main, at: CGPoint(x: target.x - direction * whip * 40, y: center.y))
                }
            }
            if split > 0.015 {
                for (id, side) in [(GlyphLayer.red, -1.0), (.cyan, 1.0)] {
                    guard let channel = context.resolveSymbol(id: id) else { continue }
                    var colored = context
                    colored.blendMode = .screen
                    colored.opacity = min(0.90, split * 0.72)
                    colored.draw(channel, at: CGPoint(x: target.x + direction * side * split * 31,
                                                       y: target.y + side * split * 10))
                }
            }
            if breakup > 0.018 {
                let source = context.resolveSymbol(id: GlyphLayer.old) ?? main
                fragments(context, symbol: source, center: center, force: breakup, direction: direction)
            }
            if outline > 0.018, let edge = context.resolveSymbol(id: GlyphLayer.accent) {
                var stroke = context
                stroke.opacity = min(0.90, outline * 0.65)
                for index in 0..<8 {
                    let angle = Double(index) * .pi / 4
                    let width = 1.3 + 2.4 * outline
                    stroke.draw(edge, at: CGPoint(x: target.x + cos(angle) * width,
                                                  y: target.y + sin(angle) * width))
                }
                // Fill sweeps across the outlined lyric during the first frames.
                var shaded = context
                shaded.addFilter(.colorMultiply(Color(white: max(0.08, 1 - outline * 0.85))))
                shaded.draw(main, at: target)
            }

            let traveled = min(1, frame.age / max(0.05, 0.068 * frame.intensity(.outline)))
            let fill = outline > 0.018 ? max(0.12, traveled) : 1
            if max(slices, warp) > 0.015 {
                for index in 0..<9 {
                    var ribbon = context
                    let height = size.height / 9
                    ribbon.clip(to: Path(CGRect(x: 0, y: Double(index) * height,
                                                width: size.width * fill, height: height + 0.5)))
                    let lane = Double(index - 4) / 4
                    let shift = sin(Double(index * 13 + frame.seed) + frame.age * 110)
                    let stretch = 1 + warp * exp(-lane * lane * 3) * 0.26
                    let displacement = shift * slices * 36 + warp * lane * lane * direction * 18
                    ribbon.translateBy(x: target.x + displacement, y: target.y)
                    ribbon.scaleBy(x: stretch, y: 1)
                    ribbon.draw(main, at: .zero)
                }
            } else {
                var ink = context
                if fill < 1 {
                    ink.clip(to: Path(CGRect(x: 0, y: 0, width: size.width * fill, height: size.height)))
                }
                ink.draw(main, at: target)
            }

            let underline = frame.amount(.underline, duration: 0.50)
            if underline > 0.02 {
                let width = glyphWidth * min(1.04, 0.28 + frame.age * 8.2)
                let start = target.x - glyphWidth * 0.5
                let end = start + width + underline * 22
                let y = target.y + min(glyphHeight * 0.46, size.height * 0.33)
                let line = Path { path in
                    path.move(to: CGPoint(x: start, y: y + 3))
                    path.addLine(to: CGPoint(x: end, y: y - 3))
                }
                var bloom = context
                bloom.addFilter(.blur(radius: 5))
                bloom.stroke(line, with: .color(accent.opacity(min(0.85, underline))), lineWidth: 10)
                context.stroke(line, with: .color(accent.opacity(min(1, underline * 1.5))),
                               style: StrokeStyle(lineWidth: 2 + underline * 3, lineCap: .round))
            }
        } symbols: { glyphs() }
        .accessibilityHidden(true)
    }

    private func fragments(_ context: GraphicsContext, symbol: GraphicsContext.ResolvedSymbol,
                           center: CGPoint, force: Double, direction: Double) {
        let width = symbol.size.width / 8
        let height = symbol.size.height / 4
        for index in 0..<32 {
            let column = index % 8
            let row = index / 8
            let offsetX = (Double(column) - 3.5) * width
            let offsetY = (Double(row) - 1.5) * height
            let travel = min(1, frame.age * 2.8 + 0.13)
            let dx = -direction * travel * (23 + Double(index * 13 % 112)) + offsetX * travel
            let dy = offsetY * travel * 1.1 + Double((index * 17) % 31 - 15) * travel
            var piece = context
            piece.opacity = min(0.76, force * 0.46)
            piece.translateBy(x: dx, y: dy)
            piece.clip(to: Path(CGRect(x: center.x + offsetX - width / 2, y: center.y + offsetY - height / 2,
                                       width: max(1, width - 2), height: max(1, height - 2))))
            piece.draw(symbol, at: center)
        }
    }
}

