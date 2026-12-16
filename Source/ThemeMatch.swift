import SwiftUI

enum ThemeMatch {
    static func shuffled(excluding current: LyricPreset) -> LyricPreset {
        LyricPreset.themes.filter { $0 != current }.randomElement() ?? .hype
    }
}

private final class ThemeFeedback:ObservableObject {
    @Published var text:String?
    @Published var busy=false
    var request:Task<Void,Never>?
    func cancel() {
        request?.cancel()
        hide?.cancel()
        text=nil
        busy=false
    }
    private var hide:Task<Void,Never>?
    @MainActor func show(_ title:String) {
        hide?.cancel()
        text=title
        hide=Task { [weak self] in
            try? await Task.sleep(nanoseconds:3_200_000_000)
            if !Task.isCancelled { self?.text=nil }
        }
    }
}

struct ThemeButtons:View {
    @ObservedObject var settings:LyricEffectSettings
    let available: Bool
    @AppStorage("onlineSongFeatures") private var online=true
    let match: (Bool) async -> ThemeRecipe?
    @StateObject private var feedback = ThemeFeedback()

    private func control(_ symbol:String,_ title:String,_ color:Color,enabled:Bool = true,
                         action:@escaping () -> Void) -> some View {
        Button {
            action()
        } label: {
            Image(systemName:symbol)
                .font(.system(size:14,weight:.semibold))
                .foregroundStyle(color)
                .frame(width:32,height:32)
                .background(color.opacity(0.085),in:RoundedRectangle(cornerRadius:9))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled).opacity(enabled ? 1 : 0.4)
        .accessibilityLabel(title).help(enabled ? title : "Play a song to match its theme")
    }

    var body:some View {
        HStack(spacing:4) {
            control("shuffle","Shuffle theme",Color(rgb:0x52E8FF)) {
                feedback.cancel()
                let p=ThemeMatch.shuffled(excluding:settings.preset)
                settings.select(p)
                feedback.show(p.rawValue)
            }
            control(feedback.busy ? "hourglass":"wand.and.stars",feedback.busy ? "Cancel analysis":"Generate effects for this song",Color(rgb:0xCBB2FF),enabled:available) {
                if feedback.busy { feedback.cancel(); return }
                let revision=settings.revision
                feedback.cancel()
                feedback.busy=true
                feedback.text="Analyzing song…"
                feedback.request=Task { @MainActor in
                    let recipe=await match(online)
                    guard !Task.isCancelled else {return}
                    feedback.busy=false
                    guard let recipe, settings.revision==revision else {feedback.text=nil;return}
                    settings.apply(recipe)
                    feedback.show("Generated · "+recipe.summary)
                }
            }
        }
        .onDisappear { feedback.cancel() }
        .onChange(of:online) { _ in feedback.cancel() }
        .padding(4)
        .background(LinearGradient(colors:[Color(rgb:0x092130),Color(rgb:0x21112C)],startPoint:.topLeading,endPoint:.bottomTrailing)
            .opacity(0.87),in:RoundedRectangle(cornerRadius:13))
        .overlay(RoundedRectangle(cornerRadius:13).stroke(.white.opacity(0.16)))
        .overlay(alignment:.topTrailing) {
            if let text=feedback.text {
                Text(text).font(.system(size:12,weight:.semibold,design:.rounded))
                    .foregroundStyle(.white).padding(.horizontal,11).padding(.vertical,6)
                    .background(.black.opacity(0.78),in:Capsule())
                    .lineLimit(1).minimumScaleFactor(0.72).frame(width:360,alignment:.trailing).fixedSize().offset(y:-34).allowsHitTesting(false)
            }
        }
        .padding(.trailing,15).padding(.bottom,15)
    }
}
