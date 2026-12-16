import SwiftUI
import AppKit

enum DockArtwork {
    static let image: NSImage? = {
        guard let url = Bundle.main.url(forResource: "DockIcon", withExtension: "png"),
              let icon = NSImage(contentsOf: url), icon.isValid else { return NSImage(named: "LyricGlass") }
        return icon
    }()
}

private struct StageButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .frame(width: 29, height: 30)
            .background(Color.white.opacity(configuration.isPressed ? 0.16 : 0), in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
    }
}

struct PlayerHeader: View {
    @ObservedObject var player: PlaybackModel
    @Binding var showList: Bool
    @Binding var lyricLead: Double
    @AppStorage("timingOverlay") private var diagnostics = false
    @AppStorage("adaptiveEntrance") private var adaptive = true
    private let cyan = Color(red: 0.32, green: 0.91, blue: 1)

    private func control(_ symbol: String, _ title: String, selected: Bool = false,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .foregroundStyle(selected ? cyan : Color(white: 0.87))
        }
        .help(title)
        .accessibilityLabel(title)
    }

    var body: some View {
        HStack(spacing: 9) {
            if let icon = DockArtwork.image {
                Image(nsImage: icon).resizable().frame(width: 37, height: 37)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(player.previewEffects ? "Effects Preview" : player.song?.title ?? "LyricGlass")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .lineLimit(1)
                if let song = player.song, !player.previewEffects {
                    Text("\(song.artist)  ·  \(song.player.isBrowser ? "YouTube Music · " : "")\(song.player.rawValue)")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color(white: 0.69))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 1) {
                control(player.previewEffects ? "xmark" : "play.rectangle",
                        player.previewEffects ? "Close preview" : "Preview effects", selected: player.previewEffects) {
                    player.previewEffects.toggle()
                }
                if !player.previewEffects && !player.lines.isEmpty {
                    control(showList ? "film" : "list.bullet", showList ? "Show lyric video" : "Show scrolling lyrics",
                            selected: showList) { showList.toggle() }
                    Menu {
                        Text(player.timingInfo)
                        Toggle("Animation Compensation",isOn:$adaptive)
                        Toggle("Timing Diagnostics in Video",isOn:$diagnostics)
                        if #available(macOS 14.2, *) {
                            Button(player.learning ? "Stop Learning" : "Learn from English Vocals (System Audio)") { player.toggleLearning() }
                            if !player.speechStatus.isEmpty { Text(player.speechStatus) }
                        }
                        Divider()
                        Text("This recording • \(Int((player.adjustment * 1000).rounded())) ms lead")
                        ForEach([0.05,0.5], id:\.self) { step in
                            Button("Show \(Int(step*1000)) ms Earlier") { player.adjustment = min(15,player.adjustment+step) }
                            Button("Show \(Int(step*1000)) ms Later") { player.adjustment = max(-15,player.adjustment-step) }
                        }
                        Button("Reset This Recording") { player.clearTiming() }
                        Text("Double-click a line in list view as it starts")
                        Menu("All Songs • \(Int((lyricLead*1000).rounded())) ms lead") {
                            Button("50 ms Earlier") { lyricLead = min(1,lyricLead+0.05) }
                            Button("50 ms Later") { lyricLead = max(-1,lyricLead-0.05) }
                            Button("Reset") { lyricLead = 0.12 }
                        }
                    } label: {
                        Image(systemName: "timer").frame(width: 24)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("Adjust lyric timing")
                    .accessibilityLabel("Adjust lyric timing")
                }
                if player.missingLyrics && !player.previewEffects {
                    control("arrow.clockwise", "Retry lyrics", selected: false, action: player.retry)
                }
                if #available(macOS 14.2, *) {
                    control("waveform", player.bassEnabled ? "Disable system audio capture" : "Enable system audio capture",
                            selected: player.bassEnabled, action: player.toggleBass)
                }
                if #available(macOS 14, *) {
                    SettingsLink { Image(systemName: "slider.horizontal.3") }
                        .help("Visual effects settings")
                        .accessibilityLabel("Visual effects settings")
                }
                control(player.showPin ? "pin.fill" : "pin", player.showPin ? "Unpin" : "Keep on top",
                        selected: player.showPin) {
                    guard let window = player.playerWindow.window else { return }
                    player.showPin.toggle()
                    if !window.styleMask.contains(.fullScreen) {
                        window.level = player.showPin ? .floating : .normal
                    }
                }
                Divider().frame(height: 17).padding(.horizontal, 4)
                control("arrow.up.left.and.arrow.down.right", "Enter full screen", selected: true) {
                    guard let window = player.playerWindow.window else { return }
                    window.level = .normal
                    window.toggleFullScreen(nil)
                }
            }
            .buttonStyle(StageButtonStyle())
            .padding(4)
            .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.09)))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(LinearGradient(colors: [Color(red: 0.028, green: 0.084, blue: 0.12),
                                             Color(red: 0.045, green: 0.043, blue: 0.085),
                                             Color(red: 0.092, green: 0.051, blue: 0.13)],
                                   startPoint: .leading, endPoint: .trailing))
        .overlay(alignment: .bottom) {
            LinearGradient(colors: [cyan.opacity(0.54), .purple.opacity(0.6), .pink.opacity(0.38)],
                           startPoint: .leading, endPoint: .trailing).frame(height: 1)
        }
    }
}
