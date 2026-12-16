import SwiftUI

struct LyricParallax: View {
    let accent: Color
    let time: Double
    let event: ParallaxEvent
    let moving: Bool
    let kick: Double
    let hit: BassMotion
    var ripple = 0.0
    var rippleProgress = 0.0
    var rewind = 0.0
    var motion = 1.0
    @StateObject private var travel = ParallaxTravel()

    private final class ParallaxTravel: ObservableObject {
        struct Mix {
            let current: ParallaxScene
            let previous: ParallaxScene?
        }

        @Published var mix = Mix(current: .fallback, previous: nil)
        var event = ParallaxEvent()
        private var random = SystemRandomNumberGenerator()

        func start(event: ParallaxEvent, at time: Double) {
            self.event = event
            mix = Mix(current: .shuffled(at: time, using: &random), previous: nil)
        }

        func update(event: ParallaxEvent, at time: Double) {
            let earlier = self.event
            self.event = event
            guard event.startsTurn(after: earlier) else { return }
            let previous = mix.current
            mix = Mix(current: .shuffled(at: time, after: previous, using: &random), previous: previous)
        }
    }

    private struct MotionSample: Equatable {
        let event: ParallaxEvent
        let time: Double

        static func == (left: Self, right: Self) -> Bool {
            left.event == right.event
        }
    }

    var body: some View {
        let mix = travel.mix
        let elapsed = max(0, time - mix.current.start)
        let progress = moving && mix.previous != nil ? min(1, elapsed / 0.15) : 1
        let blend = progress * progress * (3 - 2 * progress)
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }
            let step = min(size.width, size.height)
            let illumination = CGPoint(x: size.width * 0.55, y: size.height * 0.45)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                Gradient(colors: [accent.opacity(0.20), .clear]), center: illumination,
                startRadius: 4, endRadius: step * 0.80))

            if let previous = mix.previous, blend < 1 {
                draw(previous, in: context, size: size, opacity: 1 - blend)
            }
            draw(mix.current, in: context, size: size, opacity: blend)
        }
        .opacity(0.18 + 0.82 * motion)
        .onAppear { travel.start(event: event, at: time) }
        .onChange(of: MotionSample(event: event, time: time)) { sample in
            travel.update(event: sample.event, at: sample.time)
        }
    }

    private func draw(_ scene: ParallaxScene, in context: GraphicsContext, size: CGSize, opacity: Double) {
        guard opacity > 0 else { return }
        let depth = min(size.width, size.height)
        let elapsed = moving ? max(0, time - scene.start) : 0
        let density = [0.34, 0.27, 0.24]
        let contrast = [0.18, 0.26, 0.24]
        let movement = [-0.78, -0.40, 0.37]
        let color = accent.packed
        for (index, layer) in scene.layers.enumerated() {
            let tile = max(43, depth * density[index] * layer.scale)
            let position = moving ? layer.position(after: elapsed - rewind) : .zero
            let shift = movement[index]
            let x = wrap(position.x + hit.x * shift + kick * (28 + Double(index) * 12), period: tile)
            let y = wrap(position.y + hit.y * shift - kick * (19 + Double(index) * 9), period: tile)
            let alpha = min(0.78, (contrast[index] + hit.intensity * 0.14) * opacity)
            guard let texture = PatternTiles.image(layer.pattern,tile:tile,color:color) else { continue }
            let image = Image(decorative:texture,scale:1)
            let scale = tile / CGFloat(texture.width)
            var plane = context
            plane.opacity = alpha
            if ripple < 0.005 {
                plane.fill(Path(CGRect(origin:.zero,size:size)),
                           with:.tiledImage(image,origin:CGPoint(x:x,y:y),scale:scale))
                continue
            }
            // Only a ripple needs individual row displacement.
            for row in -2...Int(ceil(size.height / tile)) + 1 {
                let screenY = Double(row) * tile + y
                let center = size.height * 0.5
                let distance = abs(screenY - center) - center * rippleProgress * 1.7
                let wave = sin(distance / 16) * exp(-abs(distance) / 67) * ripple
                let distortion = wave * (13 + Double(index) * 7)
                let top = screenY + distortion
                guard top < size.height, top + tile > 0 else { continue }
                let origin = CGPoint(x:x + distortion * 0.22,y:top)
                plane.fill(Path(CGRect(x:0,y:top,width:size.width,height:tile)),
                           with:.tiledImage(image,origin:origin,scale:scale))
            }
        }
    }

    private func wrap(_ value: Double, period: Double) -> Double {
        value - floor(value / period) * period
    }
}

// Rasterize the repeating motif once per scale and color, not once per tile per frame.
final class PatternTiles {
    static let cache: NSCache<NSString, CGImage> = {
        let cache = NSCache<NSString, CGImage>()
        cache.totalCostLimit = 16 * 1024 * 1024
        cache.countLimit = 32
        return cache
    }()

    static func image(_ pattern: ParallaxPattern, tile: Double, color: Int) -> CGImage? {
        let pixels = min(768,max(32,Int((tile*2).rounded())))
        let key = "\(pattern.rawValue)/\(pixels)/\(color)" as NSString
        if let entry = cache.object(forKey:key) { return entry }
        guard let ctx = CGContext(data:nil,width:pixels,height:pixels,bitsPerComponent:8,bytesPerRow:pixels*4,
                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let ink = CGColor(red:CGFloat((color>>16)&255)/255,green:CGFloat((color>>8)&255)/255,
                          blue:CGFloat(color&255)/255,alpha:1)
        ctx.setFillColor(ink)
        ctx.setStrokeColor(ink)
        ctx.translateBy(x:0,y:CGFloat(pixels))
        ctx.scaleBy(x:CGFloat(pixels),y:-CGFloat(pixels))
        ctx.setLineWidth(min(3.3,max(0.9,tile*0.013))/tile)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        let motif = pattern.tile.cgPath
        // Wrap edge strokes onto the opposite edge to avoid seams.
        for row in -1...1 {
            for col in -1...1 {
                ctx.saveGState()
                ctx.translateBy(x:CGFloat(col),y:CGFloat(row))
                ctx.addPath(motif)
                ctx.drawPath(using:pattern.fill ? .fill : .stroke)
                ctx.restoreGState()
            }
        }
        guard let image = ctx.makeImage() else { return nil }
        cache.setObject(image,forKey:key,cost:pixels*pixels*4)
        return image
    }
}
