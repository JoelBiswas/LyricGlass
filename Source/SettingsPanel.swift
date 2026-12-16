import SwiftUI
import AppKit

private let ice = Color(rgb:0x79F2F4)
private let muted = Color(rgb:0xAFB6C8)
private let hairline = Color.white.opacity(0.17)
private let panelGradient = LinearGradient(colors:[Color(rgb:0x111E2B),Color(rgb:0x141323)],startPoint:.topLeading,endPoint:.bottomTrailing)
private func condensed(_ size:Double) -> Font { .custom("HelveticaNeue-CondensedBold",size:size) }

private struct GlassButton:ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(condensed(15)).foregroundStyle(primary ? ice : .white)
            .padding(.horizontal,5).padding(.vertical,5).contentShape(Rectangle())
            .opacity(enabled ? configuration.isPressed ? 0.55 : 1 : 0.36)
    }
}

private final class GlassCell:NSSliderCell {
    override func drawBar(inside rect:NSRect,flipped:Bool) {
        let knob = knobRect(flipped:flipped)
        let bar = CGRect(x:rect.minX,y:knob.midY-4,width:rect.width,height:8)
        NSColor.white.withAlphaComponent(0.13).setFill()
        bar.fill()
        let ratio = (doubleValue-minValue)/(maxValue-minValue)
        NSColor(srgbRed:0.64,green:0.85,blue:0.88,alpha:0.88).setFill()
        CGRect(x:bar.minX,y:bar.minY,width:bar.width*ratio,height:8).fill()
    }
    override func drawKnob(_ rect:NSRect) {
        let bar = drawingRect(forBounds:controlView?.bounds ?? rect)
        let ratio = (doubleValue-minValue)/(maxValue-minValue)
        let x = bar.minX+2+(bar.width-4)*ratio
        (isHighlighted ? NSColor(ice) : .white).setFill()
        CGRect(x:x-1.5,y:rect.midY-7,width:3,height:14).fill()
    }
}
private struct GlassSlider: NSViewRepresentable {
    let label:String
    @Binding var value:Double
    var maximum = 2.0
    var step = 0.05
    final class Coordinator:NSObject {
        var parent:GlassSlider
        init(_ parent:GlassSlider) { self.parent = parent }
        @objc func slide(_ sender:NSSlider) {
            let input = sender.doubleValue
            let snapped = min(parent.maximum,max(0,(input/parent.step).rounded()*parent.step))
            if abs(snapped-parent.value)>0.00001 { parent.value = snapped }
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context:Context) -> NSSlider {
        let slider = NSSlider()
        slider.cell = GlassCell()
        slider.isVertical = false
        slider.controlSize = .small
        slider.minValue = 0
        slider.maxValue = maximum
        slider.numberOfTickMarks = Int((maximum/step).rounded()) + 1
        slider.allowsTickMarkValuesOnly = true
        slider.isContinuous = true
        slider.target = context.coordinator
        slider.action = #selector(Coordinator.slide(_:))
        slider.setContentHuggingPriority(.defaultLow,for:.horizontal)
        slider.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
        return slider
    }
    func updateNSView(_ slider:NSSlider,context:Context) {
        context.coordinator.parent = self
        slider.setAccessibilityLabel(label)
        slider.setAccessibilityValueDescription("\(Int((value*100).rounded())) percent")
        if abs(slider.doubleValue-value)>0.00001 { slider.doubleValue = value }
    }
}


private enum PanelSection:String,CaseIterable {
    case general="General", effects="Visual", letters="Letters", stage="Stage", colors="Colors"
    var first:String {
        switch self {
        case .general:return "Motion"
        case .effects:return "rgb"
        case .letters:return "rotation"
        case .stage:return "ink"
        case .colors:return "Palette"
        }
    }
}

private final class Selection:ObservableObject {
    @Published var item = "rgb"
    @Published var play:Date?
    private var stop:Task<Void,Never>?
    @MainActor func preview() {
        stop?.cancel()
        guard play == nil else { play=nil; return }
        play = Date()
        stop = Task { [weak self] in
            try? await Task.sleep(nanoseconds:3_600_000_000)
            if !Task.isCancelled { self?.play=nil }
        }
    }
}

private struct Soundscape:View {
    var art = false
    var accent = ice
    var body:some View {
        Canvas { ctx,size in
            let w=size.width,h=size.height
            let field=Path(CGRect(origin:.zero,size:size))
            ctx.fill(field,with:.color(Color(rgb:art ? 0x090C19 : 0x090C12)))
            func light(_ x:Double,_ y:Double,_ color:Color,_ strength:Double,_ width:Double) {
                ctx.fill(field,with:.radialGradient(Gradient(colors:[color.opacity(strength),.clear]),
                    center:CGPoint(x:w*x,y:h*y),startRadius:0,endRadius:w*width))
            }
            light(0.94,0.08,Color(rgb:0x8265EE),art ? 0.55 : 0.17,0.55)
            light(0.15,0.98,accent,art ? 0.52 : 0.085,0.57)
            light(0.60,0.60,accent,art ? 0.23 : 0.04,0.36)
            let count = art ? 54 : 64
            for i in 0..<count {
                let z=Double(i)/Double(count)
                var line=Path()
                for j in 0...140 {
                    let x=Double(j)/140
                    let a=sin(7.6*x+z*3.1)
                    let b=cos(11*x-z*2.2)
                    let y=art ? 0.50+0.23*a+0.14*b+(z-0.5)*0.42 :
                        0.91+0.12*a+0.11*b+(z-0.5)*0.30
                    let point=CGPoint(x:x*w,y:y*h)
                    if j==0 { line.move(to:point) } else { line.addLine(to:point) }
                }
                ctx.stroke(line,with:.linearGradient(Gradient(colors:[accent.opacity(art ? 0.55:0.14),.clear,Color(rgb:0xAA87FF).opacity(art ? 0.74:0.25)]),startPoint:.zero,endPoint:CGPoint(x:w,y:0)),lineWidth:art ? 0.65:0.45)
            }
        }.allowsHitTesting(false)
    }
}

private struct MiniStage:View {
    let levels:LyricEffectLevels
    let start:Date
    var body:some View {
        TimelineView(.animation(minimumInterval:1/24.0)) { context in
            let t=max(0,context.date.timeIntervalSince(start))
            let i=Int(t/1.8)
            let age=t.truncatingRemainder(dividingBy:1.8)
            let hit=age>0.9
            LyricStage(current:i%2==0 ? "After hours" : "Echoes", next:nil, cue:i,age:age,
                bass:hit ? BassMotion(age:age-0.9,strength:0.9) : .still,sceneTime:t,
                previous:"Echoes",levels:levels,variationSeed:9,
                parallaxEvent:ParallaxEvent(run:1,phrase:i,midPhrase:hit),
                bands:AudioBands(low:0.5+0.44*sin(8*t),mid:0.4+0.37*cos(10*t),high:0.4+0.33*sin(17*t)))
        }
    }
}

struct LyricEffectSettingsView:View {
    @AppStorage("onlineSongFeatures") private var online=true
    @AppStorage("renderMode") private var performance = RenderMode.automatic.rawValue
    @SceneStorage("glassSettingsSection") private var section = PanelSection.effects.rawValue
    @StateObject private var selection = Selection()
    @ObservedObject var settings:LyricEffectSettings
    private var current:PanelSection { PanelSection(rawValue:section) ?? .effects }
    private var effect:LyricEffect? { LyricEffect(rawValue:selection.item) }
    private var presetName:String { settings.name ?? (settings.generatedInfo == nil ? settings.preset.rawValue : "Generated") }
    var body:some View {
        VStack(spacing:0) {
            header
            hairline.frame(height:1)
            HStack(alignment:.top,spacing:0) {
                ScrollView {
                    VStack(alignment:.leading,spacing:18) { content }
                        .padding(.trailing,14).padding(.bottom,8)
                }.frame(width:503).id(section)
                hairline.frame(width:1)
                detail.padding(.leading,26)
            }.padding(.vertical,22)
            hairline.frame(height:1)
            footer
        }
        .padding(.horizontal,32)
        .frame(width:944,height:610)
        .background(Soundscape())
        .font(.system(size:14))
        .foregroundStyle(Color(rgb:0xEDF2F8))
        .tint(ice).preferredColorScheme(.dark)
        .navigationTitle("LyricGlass")
        .onAppear { selection.item=current.first }
        .onDisappear { selection.play=nil }
        .onChange(of:section) { _ in selection.item=current.first }
        .onChange(of:performance) { _ in NotificationCenter.default.post(name:.glassPowerChanged,object:nil) }
            .sheet(isPresented:$settings.naming) {
                VStack(alignment:.leading,spacing:14) {
                    Text("Save preset").font(.title2.bold())
                    TextField("Preset name",text:$settings.title)
                        .textFieldStyle(.roundedBorder)
                    Text(settings.title.isEmpty || settings.validName(settings.title)
                         ? "Includes effects, motion, colors and display toggles."
                         : "Enter a unique name up to 48 characters.")
                        .foregroundStyle(.secondary)
                    HStack {
                        Spacer()
                        Button("Cancel") { settings.naming = false }.keyboardShortcut(.cancelAction)
                        Button("Save") {
                            settings.store(settings.title)
                            settings.naming = false
                        }.disabled(!settings.validName(settings.title)).buttonStyle(GlassButton(primary:true)).keyboardShortcut(.defaultAction)
                    }
                }.padding(24).frame(width:390).background(panelGradient).preferredColorScheme(.dark)
            }
            .alert("Delete “\(settings.name ?? "")”?",isPresented:$settings.deleting) {
                Button("Cancel",role:.cancel) {}
                Button("Delete",role:.destructive) { settings.deleteSelected() }
            }
    }
    private func cycle(_ delta:Int) {
        let items=PanelSection.allCases
        let index=items.firstIndex(of:current) ?? 0
        section=items[(index+delta+items.count)%items.count].rawValue
    }
    private func key(_ text:String)->some View {
        Text(text).font(.system(size:11,weight:.bold,design:.monospaced))
            .padding(.horizontal,6).frame(height:19)
            .overlay(RoundedRectangle(cornerRadius:3).stroke(.white.opacity(0.52)))
    }
    private var header:some View {
        HStack(spacing:25) {
            Text("SETTINGS").font(condensed(28)).tracking(0.9)
            Spacer()
            Button { cycle(-1) } label:{key("Q")}.keyboardShortcut("q",modifiers:[]).accessibilityLabel("Previous section")
            ForEach(PanelSection.allCases,id:\.self) { item in
                let on = current==item
                Button { section=item.rawValue } label:{
                    Text(item.rawValue.uppercased()).tracking(1.2).font(condensed(17))
                        .foregroundStyle(on ? ice:muted)
                        .frame(height:66).contentShape(Rectangle())
                        .overlay(alignment:.bottom){ if on { ice.frame(height:2).shadow(color:ice,radius:5) } }
                }.accessibilityAddTraits(on ? .isSelected:[])
            }
            Button { cycle(1) } label:{key("E")}.keyboardShortcut("e",modifiers:[]).accessibilityLabel("Next section")
        }.buttonStyle(.plain).padding(.top,8)
    }
    private var presetMenu:some View {
        Menu {
            ForEach(LyricPreset.allCases,id:\.self) { p in Button(p.rawValue) { settings.select(p) } }
            if !settings.saved.isEmpty {
                Section("My Presets") {
                    ForEach(settings.saved.keys.sorted(),id:\.self) { name in
                        Button(name) { settings.recall(name) }
                    }
                }
            }
        } label:{
            HStack(spacing:9) {
                Text("PRESET").font(condensed(14)).tracking(1).foregroundStyle(muted)
                Text(presetName).font(.system(size:15,weight:.semibold)).lineLimit(1).truncationMode(.middle)
                Image(systemName:"chevron.down").font(.caption.bold()).foregroundStyle(ice)
            }.contentShape(Rectangle())
        }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize(horizontal:false,vertical:true)
    }
    private var footer:some View {
        HStack(spacing:18) {
            presetMenu.frame(maxWidth:225,alignment:.leading)
            if settings.name != nil {
                Button { settings.deleting=true } label:{Image(systemName:"trash")}.accessibilityLabel("Delete preset")
            }
            Spacer(minLength:4)
            Button("RESET",action:settings.reset).help("Restore Hype defaults")
            Button("MAX OUT",action:settings.maxOut)
            Button {settings.title=""; settings.naming=true} label:{
                Label("SAVE AS NEW",systemImage:"plus")
            }.foregroundStyle(ice).buttonStyle(GlassButton(primary:true))
            Button { NSApp.keyWindow?.performClose(nil) } label:{ HStack { key("ESC");Text("BACK") } }
                .keyboardShortcut(.cancelAction)
        }.buttonStyle(GlassButton()).frame(height:60)
    }
    private var detail:some View {
        VStack(alignment:.leading,spacing:15) {
            Text(effect?.title ?? selection.item).font(condensed(25)).lineLimit(1).minimumScaleFactor(0.76)
            Button { selection.preview() } label:{
                ZStack {
                    if let start = selection.play {
                        MiniStage(levels:settings.displayLevels,start:start)
                    } else {
                        Soundscape(art:true,accent:settings.displayLevels.accent(0))
                        ZStack {
                            ForEach([-1,1,0],id:\.self) { n in
                                Text("ECHO").font(.custom("Impact",size:84)).italic()
                                    .foregroundStyle(n == 0 ? Color.white : n < 0 ? .cyan : .pink)
                                    .offset(x:CGFloat(n)*max(0,settings.levels[.rgb])*4)
                            }
                        }.rotationEffect(.degrees(-6)).shadow(color:.black.opacity(0.3),radius:6)
                    }
                }
                .frame(height:185).clipped()
                .overlay(alignment:.bottomLeading) {
                    Label(selection.play == nil ? "PLAY PREVIEW":"STOP",systemImage:selection.play == nil ? "play.fill":"stop.fill")
                        .font(condensed(12)).tracking(1.1).padding(.horizontal,9).padding(.vertical,6).background(.black.opacity(0.70))
                }.overlay(Rectangle().strokeBorder(hairline))
            }.buttonStyle(.plain).accessibilityLabel(selection.play==nil ? "Play preview":"Stop preview")
            Text(helpText).foregroundStyle(Color(rgb:0xC5CDDB)).lineSpacing(4)
                .fixedSize(horizontal:false,vertical:true)
            Spacer()
            HStack(spacing:4) {
                ForEach(Array(settings.displayLevels.palette.enumerated()),id:\.offset) { _,rgb in
                    Color(rgb:rgb).frame(height:5)
                }
            }.accessibilityHidden(true)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    private var helpText:String {
        if let effect { return effect.explanation }
        switch selection.item {
        case "Online song data":return "When you click the wand, look up genre by title and artist on Apple’s catalog. For Spotify tracks, send the track ID to ReccoBeats for audio features. Audio and lyrics stay on this Mac during analysis."
        case "Power usage":return "Automatic targets 30 fps on battery, 60 when plugged in and 24 in Low Power Mode. Battery Saver targets 24 fps. Smooth targets 60."
        case "Randomize each hit":return "Vary effect strengths slightly each time a phrase or accent lands. Turn this off for consistent intensity."
        case "Show next lyric line":return "Show the next available line above the progress bar while synced lyrics play."
        case "Side visualizers":return "Show audio levels along both edges. Turn on the waveform in the player for live audio. The center ring stays independent."
        case "Palette":return "Choose a single background color or cycle through up to ten. Cover matching uses the current album artwork when available."
        default:return "Set how much the camera moves when a phrase arrives or the bass hits. Lower it for a steadier view."
        }
    }
    private func heading(_ title:String) -> some View {
        HStack(spacing:12) {
            Text(title.uppercased()).tracking(1.4).font(condensed(14)).foregroundStyle(muted)
            hairline.frame(height:1)
        }.frame(height:26)
    }
    private func row<V:View>(_ id:String,@ViewBuilder controls:()->V) -> some View {
        let selected = selection.item==id
        return HStack(spacing:12) {
            Text(LyricEffect(rawValue:id)?.title ?? id).frame(width:197,alignment:.leading)
            controls()
        }.frame(maxWidth:.infinity).frame(height:30).padding(.horizontal,12)
         .foregroundStyle(selected ? ice:Color(rgb:0xDAE1ED))
         .background(selected ? ice.opacity(0.10) : .clear)
         .overlay(alignment:.leading) { if selected { ice.frame(width:3) } }
         .contentShape(Rectangle())
         .onHover { inside in if inside { selection.item=id } }
         .simultaneousGesture(TapGesture().onEnded { selection.item=id })
    }
    private func level(_ id:String,_ binding:Binding<Double>,maximum:Double=2) -> some View {
        row(id) {
            GlassSlider(label:LyricEffect(rawValue:id)?.title ?? id,value:binding,maximum:maximum,step:maximum==1 ? 0.01:0.05).frame(height:22)
            Text("\(Int((binding.wrappedValue*100).rounded()))%").monospacedDigit().frame(width:46,alignment:.trailing)
        }
    }
    private func option(_ label:String,_ value:Binding<Bool>)->some View {
        row(label) {
            Spacer()
            Toggle(label,isOn:value).labelsHidden().toggleStyle(.checkbox).accessibilityLabel(label)
        }
    }
    private func group(_ title:String,_ effects:[LyricEffect]) -> some View {
        VStack(alignment:.leading,spacing:0) {
            heading(title).padding(.bottom,4)
            ForEach(effects) { e in
                level(e.rawValue,Binding(get:{settings.levels[e]},set:{selection.item=e.rawValue;settings.set($0,for:e)}))
            }
        }
    }
    @ViewBuilder private var content:some View {
        switch current {
        case .general:
            VStack(alignment:.leading,spacing:5) {
                heading("Playback")
                level("Motion",Binding(get:{settings.levels.motion},set:{ v in settings.change { $0.motion=v } }),maximum:1)
                option("Randomize each hit",Binding(get:{settings.levels.randomize},set:settings.setRandomization))
                option("Show next lyric line",Binding(get:{settings.levels.nextLine},set:{ v in settings.change { $0.nextLine=v } }))
                option("Side visualizers",Binding(get:{settings.levels[.rails]>0},set:settings.setSides))
                heading("Magic wand").padding(.top,12)
                option("Online song data",$online)
                if let info=settings.generatedInfo {
                    Text(info).font(.callout).foregroundStyle(ice).fixedSize(horizontal:false,vertical:true).padding(.horizontal,12)
                } else {
                    Text("Use the wand in the player to generate a mix. Enable the waveform for live analysis.").font(.callout).foregroundStyle(muted).padding(.horizontal,12)
                }
                heading("Performance").padding(.top,18)
                row("Power usage") {
                    Spacer()
                    Picker("Power usage",selection:$performance){
                        ForEach(RenderMode.allCases,id:\.self) { Text($0.rawValue).tag($0.rawValue) }
                    }.labelsHidden().frame(width:175)
                }
            }
        case .effects:
            group("Phrase entrances and accents",Array(LyricEffect.allCases.prefix(13)))
        case .letters:
            group("Shape and spacing", [.rotation, .baseline, .size, .width, .weight, .slant, .spacing, .caps, .fonts, .ransom, .tilt, .hand])
            group("Color and texture", [.glow, .chromatic, .tint, .opacity, .stroke, .distress, .metal, .shadow, .neon, .fragment])
            group("Motion", [.vibration, .wave, .stagger, .recoil, .scramble, .elastic, .float, .domino, .depth, .glitch, .corruption, .audio, .emphasis, .magnetic])
        case .stage:
            group("Stage", [.ink, .smear, .prism, .scatter, .silhouette, .rails])
            Label("Enable the waveform button in the player for live audio levels.",systemImage:"waveform")
                .foregroundStyle(muted).font(.callout)
        case .colors: PaletteEditor(settings:settings)
        }
    }
}
private struct PaletteEditor: View {
    @ObservedObject var settings: LyricEffectSettings
    private var colors: [Int] { settings.levels.palette }
    private func swatch(_ i:Int) -> Binding<Color> {
        Binding(get: { Color(rgb:colors.indices.contains(i) ? colors[i] : 0) },
                set: { value in
            guard colors.indices.contains(i) else { return }
            var edited = colors
            edited[i] = value.packed
            settings.setPalette(edited)
        })
    }
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Text("Use album cover colors")
                Spacer()
                Toggle("Use album cover colors",isOn:Binding(get:{settings.levels.useArtwork},set:{ enabled in
                settings.change { $0.useArtwork = enabled }
            })).labelsHidden()
            }.padding(.horizontal,12).frame(height:30)
            if settings.levels.useArtwork {
                if settings.artwork.isEmpty {
                    Text("No cover colors available. Using the palette below.").foregroundStyle(.secondary)
                } else {
                    HStack {
                        ForEach(settings.artwork.indices,id:\.self) { i in
                            Circle().fill(Color(rgb:settings.artwork[i])).frame(width:24,height:24)
                        }
                        Button("Keep these colors") { settings.setPalette(settings.artwork) }
                    }
                }
            }
            Divider()
            HStack {
                Text("Background palette").font(.headline)
                Spacer()
                Button("+ ADD COLOR") { settings.setPalette(colors + [0x69CFFF]) }.disabled(colors.count>=10)
            }
            HStack(spacing:8) {
                ForEach(colors.indices,id:\.self) { i in
                    VStack {
                        ColorPicker("Color \(i+1)",selection:swatch(i),supportsOpacity:false)
                            .labelsHidden().frame(width:38,height:32)
                        Button {
                            var edited = colors
                            guard edited.indices.contains(i) else { return }
                            edited.remove(at:i)
                            settings.setPalette(edited)
                        } label: { Image(systemName:"minus.circle") }
                            .buttonStyle(.plain).disabled(colors.count==1).help("Remove color")
                    }
                }
            }
            Text("Click a swatch to edit it. Changing the palette turns off cover matching.").foregroundStyle(muted)
            HStack(spacing:0) {
                ForEach(settings.displayLevels.palette.indices,id:\.self) { i in
                    let color = settings.displayLevels.accent(i)
                    LinearGradient(colors:[color.opacity(0.72),color.opacity(0.08)],startPoint:.top,endPoint:.bottom)
                }
            }.frame(height:86).background(.black).clipShape(RoundedRectangle(cornerRadius:0))
            Spacer()
        }.toggleStyle(.checkbox).buttonStyle(GlassButton()).padding(.vertical,4)
    }
}

private extension LyricEffect {
    var explanation:String {
        switch self {
        case .rgb:return "Pull red and cyan copies of the lyric apart on each hit. Raise the level for a wider split before the letters snap back together."
        case .slices:return "Shift horizontal strips of the phrase sideways for a brief glitch."
        case .echo:return "Leave fading copies behind the moving lyric. Higher values stretch the trail."
        case .underline:return "Draw a streak of light beneath the phrase as it arrives."
        case .ripple:return "Send rings out from the center and bend the background as they pass."
        case .whip:return "Sweep the phrase in from the side with a trail of motion blur."
        case .outline:return "Trace the edges of the letters before filling them in."
        case .slam:return "Push the lyric toward the viewer and tilt it in perspective as it lands."
        case .breakup:return "Break the outgoing lyric into fragments that scatter on impact."
        case .reversal:return "Give the moving background a short backward kick."
        case .warp:return "Stretch the middle of the phrase for a curved lens effect."
        case .inversion:return "Flip colors across a horizontal band on impact. Lower this if flashes feel too strong."
        case .lightning:return "Flash branching bolts behind the lyric on mid-phrase accents and bass hits."
        case .rotation:return "Turn individual letters slightly clockwise or counterclockwise."
        case .baseline:return "Shift letters above and below the line they normally sit on."
        case .size:return "Vary the height and size of neighboring letters."
        case .width:return "Make individual characters narrower or wider."
        case .weight:return "Vary the thickness of the strokes from letter to letter."
        case .slant:return "Lean individual letters forward or backward."
        case .spacing:return "Vary the gaps between characters."
        case .caps:return "Switch some letters between uppercase and lowercase."
        case .fonts:return "Mix extra typefaces into a single phrase."
        case .ransom:return "Place individual characters on small cutout shapes in the accent color."
        case .tilt:return "Skew the shape of each letter to give it a different viewing angle."
        case .hand:return "Bend the outlines slightly for a less uniform, handwritten look."
        case .glow:return "Add a soft halo around individual characters."
        case .chromatic:return "Add red and cyan fringes to individual letter edges."
        case .tint:return "Replace white with the current accent color on selected letters."
        case .opacity:return "Vary the transparency of individual letters."
        case .stroke:return "Show more letters as hollow outlines."
        case .distress:return "Cut small scratches across the letter shapes."
        case .metal:return "Add reflective highlights inside the letters."
        case .shadow:return "Move the dark shadow away from each character."
        case .neon:return "Let individual characters flicker like an aging neon sign."
        case .fragment:return "Offset a narrow strip from individual characters."
        case .vibration:return "Make each character shake independently of the camera."
        case .wave:return "Move the letters up and down in a rolling wave."
        case .stagger:return "Delay some letters slightly as a phrase enters."
        case .recoil:return "Make characters bounce back individually after an accent."
        case .scramble:return "Scatter letters briefly before they settle into place."
        case .elastic:return "Stretch and compress characters as they land."
        case .float:return "Let letters drift gently between accents."
        case .domino:return "Rotate characters in sequence as the phrase arrives."
        case .depth:return "Vary letter scale over time to suggest movement toward and away from you."
        case .glitch:return "Jolt occasional letters out of position."
        case .corruption:return "Interrupt individual characters with short digital artifacts."
        case .audio:return "Scale letters with the low, middle and high frequencies. Enable the player’s waveform button for live audio."
        case .emphasis:return "Give individual letters an extra punch on accented beats."
        case .magnetic:return "Pull displaced letters toward the center of the phrase."
        case .ink:return "Soften the edges of the lettering with a spreading glow on impact."
        case .smear:return "Drag strips of the previous image across the new phrase."
        case .prism:return "Cut the image into angular shards with colored edges."
        case .scatter:return "Spread characters apart as the phrase assembles."
        case .silhouette:return "Place an oversized, translucent copy of the lyric behind the main text."
        case .rails:return "Set how far the audio bars reach in from both sides. Turn on the waveform button in the player to use live sound."
        }
    }
}
