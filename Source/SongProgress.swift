import SwiftUI

struct SongProgress: View {
    let elapsed: Double
    let duration: Double

    var progress: Double {
        guard duration.isFinite, duration > 0, elapsed.isFinite else { return 0 }
        return min(1, max(0, elapsed / duration))
    }

    static func timestamp(_ value: Double) -> String {
        let seconds = value.isFinite ? Int(min(86_400_000, max(0, value))) : 0
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    var body: some View {
        GeometryReader { geometry in
            Capsule()
                .fill(.white.opacity(0.90))
                .frame(width: geometry.size.width * progress, height: 2)
                .shadow(color: .white.opacity(0.85), radius: 2)
                .shadow(color: .white.opacity(0.55), radius: 6)
        }
        .frame(height: 2)
        .padding(.bottom, 4)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Song progress")
        .accessibilityValue("\(Self.timestamp(elapsed)) of \(Self.timestamp(duration))")
    }
}
