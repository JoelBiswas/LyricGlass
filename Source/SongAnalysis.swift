import Foundation
import AppKit
import NaturalLanguage

struct SongFeatures: Decodable {
    var tempo: Double?
    var valence: Double?
    var energy: Double?
    var danceability: Double?
    var acousticness: Double?
    var instrumentalness: Double?
    var speechiness: Double?
    var loudness: Double?
    var liveness: Double?
}

struct SongCatalog {
    var genre: String?
    var features = SongFeatures()
    var source = ""
    struct AppleResults: Decodable {
        struct Track: Decodable {
            let trackName,artistName,primaryGenreName:String?
            let trackTimeMillis:Int?
        }
        let results:[Track]
    }
    struct ReccoResults: Decodable { let content:[SongFeatures] }

    static func genreMatch(_ matches:AppleResults, song:Song) -> String? {
        func normalize(_ s:String) -> String {
            s.folding(options:[.caseInsensitive,.diacriticInsensitive],locale:Locale(identifier:"en_US_POSIX"))
                .filter { $0.isLetter || $0.isNumber }
        }
        let title=normalize(song.title),artist=normalize(song.artist)
        guard !title.isEmpty,!artist.isEmpty else { return nil }
        return matches.results.first {
            guard let name=$0.trackName,let by=$0.artistName,let ms=$0.trackTimeMillis else {return false}
            return normalize(name)==title && normalize(by)==artist && abs(Double(ms)/1000-song.duration)<4
        }?.primaryGenreName
    }
    static func spotifyID(_ id:String)->String? {
        let value=id.hasPrefix("spotify:track:") ? String(id.dropFirst(14)) : id
        guard value.count==22,value.allSatisfy({$0.isASCII && ($0.isNumber || $0.isLetter)}) else {return nil}
        return value
    }
    private static func query<T:Decodable>(_ base:String,_ params:[String:String],_ type:T.Type) async -> T? {
        guard var comp=URLComponents(string:base) else {return nil}
        comp.queryItems=params.map { URLQueryItem(name:$0.key,value:$0.value) }
        guard let url=comp.url else {return nil}
        let config=URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource=4
        let session=URLSession(configuration:config)
        defer { session.invalidateAndCancel() }
        guard let (data,response)=try? await session.data(from:url),
              (response as? HTTPURLResponse)?.statusCode==200 else {return nil}
        return try? JSONDecoder().decode(type,from:data)
    }
    static func fetch(_ song:Song,online:Bool) async -> SongCatalog {
        var info=SongCatalog()
        if song.player == .music {
            info = await MainActor.run {
                let code="""
                with timeout of 1 second
                    tell application id "com.apple.Music"
                        set t to current track
                        return {persistent ID of t, genre of t, bpm of t}
                    end tell
                end timeout
                """
                var local=SongCatalog()
                if let data=NSAppleScript(source:code)?.executeAndReturnError(nil),
                   data.atIndex(1)?.stringValue==song.id {
                    if let style=data.atIndex(2)?.stringValue,!style.isEmpty {local.genre=style}
                    if let tempo=data.atIndex(3)?.int32Value,(35...250).contains(tempo) {local.features.tempo=Double(tempo);local.source="Music"}
                }
                return local
            }
        }
        guard online,!Task.isCancelled else { return info }
        let needsGenre = info.genre == nil && !song.title.isEmpty && !song.artist.isEmpty
        async let genres:AppleResults? = needsGenre ? query("https://itunes.apple.com/search",
            ["entity":"song","term":song.title+" "+song.artist,"limit":"10"],AppleResults.self) : nil
        if song.player == .spotify,let id=spotifyID(song.id),
           let page=await query("https://api.reccobeats.com/v1/audio-features",["ids":id],ReccoResults.self),
           let row=page.content.first {
            info.features=row
            info.source="ReccoBeats"
        }
        if let page=await genres { info.genre=genreMatch(page,song:song) }
        return info
    }
}

// Keep a bounded rhythm envelope, never raw samples. BandMeter emits 24 samples per second.
struct ThemeMeter {
    private var previous=AudioBands()
    private var envelope=[Double](repeating:0,count:432)
    private var cursor=0
    private(set) var frames=0
    private(set) var low=0.0,mid=0.0,high=0.0,hits=0.0,variation=0.0
    mutating func sample(_ b:AudioBands) {
        let onset=max(0,b.low-previous.low)+0.60*max(0,b.mid-previous.mid)+0.35*max(0,b.high-previous.high)
        previous=b
        envelope[cursor]=onset
        cursor=(cursor+1)%envelope.count
        frames=min(envelope.count,frames+1)
        let w=1/Double(min(192,frames))
        low+=(b.low-low)*w
        mid+=(b.mid-mid)*w
        high+=(b.high-high)*w
        variation+=(onset-variation)*w
        hits*=1-w
    }
    mutating func beat(){ hits+=24/Double(max(1,min(192,frames))) }
    var bpm:Double? {
        guard frames>=144 else {return nil}
        let start=(cursor+envelope.count-frames)%envelope.count
        let x=(0..<frames).map { envelope[(start+$0)%envelope.count] }
        let mean=x.reduce(0,+)/Double(frames)
        guard mean>0.001 else {return nil}
        let y=x.map{$0-mean}
        func correlation(_ lag:Int)->Double {
            var sum=0.0,a=0.0,b=0.0
            for i in lag..<frames {
                let u=y[i],v=y[i-lag]
                sum+=u*v;a+=u*u;b+=v*v
            }
            return sum/max(1e-9,sqrt(a*b))
        }
        let corr=(0...54).map(correlation)
        var best=0.0,period=0.0
        for lag in 7...26 where corr[lag]>=corr[lag-1] && corr[lag]>=corr[lag+1] {
            let bonus=max(corr[lag*2],corr[lag*2-1],corr[lag*2+1])
            let score=corr[lag]+0.35*max(0,bonus)
            if score>best+0.035 {
                let l=corr[lag-1],m=corr[lag],r=corr[lag+1]
                let offset=(r-l)/(2*max(1e-9,2*m-l-r))
                best=score;period=Double(lag)+offset
            }
        }
        return best>0.36 ? (1440/period).rounded() : nil
    }
}

struct ThemeRecipe {
    let levels:LyricEffectLevels
    let summary:String
    let details:String
}

enum SongDesigner {
    static func clamp(_ x:Double)->Double {min(1,max(0,x))}
    static func sentiment(_ lyrics:String) -> Double? {
        guard !lyrics.isEmpty else { return nil }
        let tagger=NLTagger(tagSchemes:[.sentimentScore])
        let excerpt=String(lyrics.prefix(4000))
        tagger.string=excerpt
        var scores=[Double]()
        tagger.enumerateTags(in:excerpt.startIndex..<excerpt.endIndex,unit:.sentence,scheme:.sentimentScore) { tag,_ in
            if let tag,let score=Double(tag.rawValue),score.isFinite { scores.append(score) }
            return scores.count<60
        }
        return scores.isEmpty ? nil : clamp(0.5+scores.reduce(0,+)/Double(scores.count)*0.5)
    }

    static func make(song:Song,catalog:SongCatalog,meter:ThemeMeter,lyrics:String,
                     instrumental:Bool,preferences:LyricEffectLevels)->ThemeRecipe {
        let f=catalog.features
        let words=lyrics.lowercased().split{!$0.isLetter}.map(String.init)
        let text=Set(words + song.title.lowercased().split{!$0.isLetter}.map(String.init))
        let style=" "+[catalog.genre ?? "",song.title,song.album].joined(separator:" ").lowercased()
            .split{!$0.isLetter && !$0.isNumber}.joined(separator:" ")+" "
        func has(_ terms:String)->Bool { terms.split(separator:"|").contains {style.contains(" "+$0+" ")} }
        func count(_ terms:String)->Double {Double(terms.split(separator:" ").filter{text.contains(String($0))}.count)}
        let gentle=has("acoustic|unplugged|classical|piano|folk|ambient|sleep|lo fi|lofi|jazz|singer songwriter")
        let heavy=has("metal|punk|hardcore|phonk|rock|rage|drum bass|dnb|dubstep")
        let club=has("dance|house|pop|disco|techno|edm|electronic|funk|reggaeton|afrobeats")
        let urban=has("rap|hip hop|trap|drill|808")
        let soft=has("r b|soul|dream|chill|ballad|soundtrack")
        let density=clamp(Double(words.count)/max(1,song.duration)/3.8)
        let sampled=meter.frames>=36 && meter.low+meter.mid+meter.high>0.035
        let bpm=f.tempo.flatMap{(35...260).contains($0) ? $0:nil} ?? (sampled ? meter.bpm:nil)
        let pace=bpm.map{clamp(($0-60)/122)} ?? clamp((gentle ? 0.14 : heavy ? 0.6 : club ? 0.5 : 0.28)+density*0.30)
        let dark=count("tears cry pain goodbye lonely broken heartbreak lost alone sad miss sorrow hurt dead rain")
        let bright=count("joy dance summer happy smile love shine beautiful sunshine party alive fun light")
        let moodHint=clamp(0.50+(bright-dark)*0.095+(club ? 0.10:0)-(heavy ? 0.10:0))
        let language=f.valence == nil ? sentiment(lyrics):nil
        let val=clamp(f.valence ?? (language.map{0.45*$0+0.55*moodHint} ?? moodHint))
        let base=gentle ? 0.20 : heavy ? 0.90 : club ? 0.72 : urban ? 0.68 : soft ? 0.39 : 0.48
        let measured=clamp(0.54*meter.low+0.54*meter.mid+0.4*meter.high+meter.variation*0.95)
        let guess=clamp(base*0.67+pace*0.19+density*0.14+(val-0.5)*0.25)
        let loud=clamp(((f.loudness ?? -10)+30)/27)
        let energy=clamp(f.energy ?? (sampled ? 0.68*measured+0.32*guess : guess))
        let acoustic=clamp(f.acousticness ?? (gentle ? 0.91 : soft ? 0.54 : club || heavy ? 0.08 : 0.36))
        let dance=clamp(f.danceability ?? (sampled ? 0.27+meter.hits*0.21 : club ? 0.86 : urban ? 0.74 : 0.24+pace*0.48))
        let voice=clamp(f.speechiness ?? (urban ? 0.67 : density*0.6))
        let space=clamp(instrumental ? 1 : f.instrumentalness ?? (words.isEmpty ? 0.32:0.08))
        let bass=clamp(sampled ? meter.low*0.74+meter.hits*0.14 : energy*0.54+dance*0.26+(urban ? 0.24:0))
        let air=sampled ? clamp(meter.high*1.3) : clamp(0.22+pace*0.5+val*0.23)
        let punch=clamp((energy*0.64+bass*0.36)*(1-0.55*acoustic))
        let grit=clamp(punch*(heavy ? 1.28 : urban ? 0.94 : 0.55)*(1.32-val*0.6))
        let shimmer=clamp(0.12+val*0.30+air*0.35+space*0.21)
        let drift=clamp((1-punch)*0.74+space*0.22+(soft ? 0.18:0))
        let legible=1-0.55*max(density,voice)
        let drive=clamp(0.45*punch+0.22*energy+0.18*pace+0.10*dance+0.05*(f.loudness == nil ? energy:loud))
        // Stable, small differences between recordings with similar measured profiles.
        var seed:UInt64=1469598103934665603
        for byte in (song.artist+"|"+song.title+"|"+song.album).utf8 {seed=(seed ^ UInt64(byte)) &* 1099511628211}
        func unit()->Double {
            seed=seed &* 6364136223846793005 &+ 1
            return Double(seed>>11)/9007199254740992
        }
        let hue=(0.68+val*0.43+0.14*grit+0.18*unit()-0.18*acoustic).truncatingRemainder(dividingBy:1)
        let colorCount=2+Int((drive*3.5).rounded())
        let colors=(0..<colorCount).map { index -> Int in
            let step=Double((index+1)/2)*(index%2==0 ? 1 : -1)
            let h=(1+hue+step*(0.045+dance*0.09)+unit()*0.028).truncatingRemainder(dividingBy:1)
            let c=NSColor(srgbRed:0,green:0,blue:0,alpha:1)
            let rgb=NSColor(calibratedHue:h,saturation:0.36+0.58*punch,brightness:0.67+0.28*shimmer,alpha:1).usingColorSpace(.sRGB) ?? c
            return Int(rgb.redComponent*255)*65536+Int(rgb.greenComponent*255)*256+Int(rgb.blueComponent*255)
        }
        var result=LyricEffectLevels(motion:clamp(0.035+drive*drive*1.21+drive*0.24),values:[:],
            randomize:drive>0.28 || dance>0.62,palette:colors,useArtwork:preferences.useArtwork,nextLine:preferences.nextLine)
        func amount(_ effect:LyricEffect)->Double {
            switch effect {
            case .rgb:return (grit+0.26*shimmer)*legible*1.68
            case .slices:return grit*pace*2.1*legible
            case .echo:return (0.30*drift+0.8*punch+space*0.28)*legible
            case .underline:return dance*0.53+voice*0.17
            case .ripple:return bass*1.3+space*0.30
            case .whip:return pace*drive*1.38
            case .outline:return shimmer*0.68+grit*0.20
            case .slam:return punch*1.63
            case .breakup:return grit*1.31+air*punch*0.34
            case .reversal:return bass*punch*1.9
            case .warp:return 0.16*drift+0.91*punch*dance
            case .inversion:return max(0,punch-0.62)*grit*2.3
            case .lightning:return max(0,punch-0.27)*2.22
            case .rotation:return (0.11*acoustic+0.48*grit)*legible
            case .baseline:return (0.12*acoustic+dance*0.23)*legible
            case .size:return (0.12+0.32*drive)*legible
            case .width:return (0.09+0.33*grit)*legible
            case .weight:return 0.13+0.5*punch
            case .slant:return dance*0.24+voice*0.16
            case .spacing:return 0.11+drift*0.17
            case .caps:return grit*legible*0.32
            case .fonts:return (0.08+grit*0.41)*legible
            case .ransom:return max(0,grit-0.29)*legible*0.76
            case .tilt:return punch*0.43
            case .hand:return acoustic*0.52
            case .glow:return shimmer*0.9+drift*0.31
            case .chromatic:return grit*0.95+air*0.12
            case .tint:return val*0.38+shimmer*0.26
            case .opacity:return drift*legible*0.31
            case .stroke:return (0.16+energy*0.22)*legible
            case .distress:return grit*0.81+acoustic*0.08
            case .metal:return air*(1-acoustic)*0.66
            case .shadow:return 0.25+(1-val)*0.49
            case .neon:return dance*air*(1-acoustic)
            case .fragment:return grit*0.74*legible
            case .vibration:return grit*pace*0.51*legible
            case .wave:return drift*0.46+dance*val*0.44
            case .stagger:return (1-pace)*0.29+dance*0.23
            case .recoil:return bass*1.58
            case .scramble:return grit*0.41*legible
            case .elastic:return dance*energy*0.95
            case .float:return drift*0.76
            case .domino:return dance*0.45*legible
            case .depth:return space*0.62+drift*0.45+0.15
            case .glitch:return grit*air*legible
            case .corruption:return grit*grit*legible*0.75
            case .audio:return 0.17+energy*0.52+bass*0.57
            case .emphasis:return 0.18+voice*0.42+punch*0.81
            case .magnetic:return 0.15+pace*dance*0.54
            case .ink:return 0.11+(1-val)*0.42+acoustic*0.25
            case .smear:return grit*pace*1.25
            case .prism:return shimmer*energy*1.16
            case .scatter:return grit*0.68*legible
            case .silhouette:return (1-val)*0.62+space*0.41+clamp(f.liveness ?? 0.17)*0.34
            case .rails:return (bass*0.97+energy*0.65+dance*0.44)*(1-acoustic*0.66)
            }
        }
        for e in LyricEffect.allCases {
            let x=amount(e)*(0.91+unit()*0.18)
            result.values[e.rawValue]=min(2,max(0,(x*20).rounded()/20))
        }
        let tempo=bpm.map{(f.tempo == nil ? "≈":"")+String(Int($0.rounded()))+" BPM"} ?? "Tempo unknown"
        let genre=catalog.genre ?? (gentle ? "Acoustic" : heavy ? "Heavy" : club ? "Dance" : urban ? "Hip-hop" : soft ? "Mellow" : nil)
        let styleLabel=genre.map{catalog.genre == nil ? "≈"+$0:$0}
        let energyLabel="Energy " + (f.energy == nil ? "≈":"") + "\(Int((energy*100).rounded()))%"
        let summary=[styleLabel,bpm==nil ? nil:tempo,energyLabel].compactMap{$0}.joined(separator:" · ")
        let moodLabel="Valence " + (f.valence == nil ? "≈":"") + "\(Int((val*100).rounded()))%"
        let grooveLabel="Danceability " + (f.danceability == nil ? "≈":"") + "\(Int((dance*100).rounded()))%"
        let details=[tempo,styleLabel ?? "Genre unknown",energyLabel,moodLabel,grooveLabel,catalog.source,sampled ? "Live levels":""].filter{!$0.isEmpty}.joined(separator:" · ")
        let limited = !sampled && catalog.genre == nil && f.energy == nil && bpm == nil && words.isEmpty
        return ThemeRecipe(levels:result,summary:limited ? "Limited data · Try again with audio" : summary,
                           details:limited ? "Limited data. Enable the waveform and play at least 6 seconds, then try again. " + details : details)
    }
}
