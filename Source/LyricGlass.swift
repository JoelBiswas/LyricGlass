import CryptoKit
import Speech
import AppKit
import SwiftUI

enum Player: String, CaseIterable {
    case music = "Apple Music", spotify = "Spotify"

    case safari = "Safari", chrome = "Chrome", brave = "Brave", edge = "Edge", zen = "Zen"

    var bundleID: String {
        switch self {
        case .music: return "com.apple.Music"
        case .spotify: return "com.spotify.client"
        case .safari: return "com.apple.Safari"
        case .chrome: return "com.google.Chrome"
        case .brave: return "com.brave.Browser"
        case .edge: return "com.microsoft.edgemac"
        case .zen: return "app.zen-browser.zen"
        }
    }

    var isBrowser: Bool { self != .music && self != .spotify }

    private static let browserProbe = """
    (() => {
        if (location.origin !== 'https://music.youtube.com') return '';
        const media = [...document.querySelectorAll('video, audio')].filter(
            item => !item.ended && Number.isFinite(item.duration) && item.duration > 0
                && Number.isFinite(item.currentTime)
        );
        const item = media.find(item => !item.paused) ?? media.find(item => item.currentTime > 0);
        if (!item || document.querySelector('#movie_player.ad-showing')) return '';
        const metadata = navigator.mediaSession?.metadata;
        const bar = document.querySelector('ytmusic-player-bar');
        const title = (metadata?.title || bar?.querySelector('.title')?.textContent || '').trim();
        const artist = (metadata?.artist || bar?.querySelector('.byline a')?.textContent || '').trim();
        if (!title || !artist) return '';
        const id = new URLSearchParams(location.search).get('v') || title;
        const artwork = metadata?.artwork?.at(-1)?.src || bar?.querySelector('img')?.src;
        return JSON.stringify({id, title, artist, artwork, album: metadata?.album ?? '',
            duration: item.duration, position: item.currentTime, sampledAt: Date.now(), playing: !item.paused && !item.seeking && item.readyState >= 3, rate: item.playbackRate});
    })()
    """

    private var browserScript: String {
        let probe = Self.browserProbe
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: " ")
        let command = self == .safari
            ? "do JavaScript jsCode in tab tabNumber of window windowNumber"
            : "execute tab tabNumber of window windowNumber javascript jsCode"
        return """
        set jsCode to "\(probe)"
        set snapshots to {}
        with timeout of 2 seconds
            tell application id "\(bundleID)"
                repeat with windowNumber from 1 to (count windows)
                    repeat with tabNumber from 1 to (count tabs of window windowNumber)
                        try
                            set pageURL to URL of tab tabNumber of window windowNumber
                            if pageURL starts with "https://music.youtube.com/" then
                                set snapshot to \(command)
                                if snapshot is not missing value and snapshot is not "" then
                                    set end of snapshots to snapshot
                                end if
                            end if
                        on error errorText number errorNumber
                            if errorNumber is not -1728 and errorNumber is not -1719 then ¬
                                error errorText number errorNumber
                        end try
                    end repeat
                end repeat
            end tell
        end timeout
        return snapshots
        """
    }

    var script: String {
        if isBrowser { return browserScript }
        let seconds = self == .music ? "duration of t" : "(duration of t) / 1000"
        let identifier = self == .music ? "persistent ID of t" : "id of t"
        return """
        with timeout of 2 seconds
            tell application id "\(bundleID)"
                set playback to player state
                if playback is not playing and playback is not paused then return {}
                set t to current track
                return {name of t, artist of t, album of t, \(seconds), player position, playback is playing, \(identifier)}
            end tell
        end timeout
        """
    }
}

struct Song: Hashable {
    let player: Player
    let id: String
    let title: String
    let artist: String
    let album: String
    let duration: Double
}

struct Playback {
    let song: Song
    let position: Double
    let playing: Bool
    var rate = 1.0
    var instant = ProcessInfo.processInfo.systemUptime

    var artwork: String? = nil
    var clock: LyricClock {
        LyricClock(sample: position, instant: instant, rate: playing ? rate : 0)
    }
}

struct Lyrics: Decodable {
    let instrumental: Bool
    let trackName: String?
    let artistName: String?
    let duration: Double?
    let plainLyrics: String?
    let syncedLyrics: String?
}

enum LyricsError: Error {
    case unavailable
    case throttled(Int)
}

@MainActor
final class PlaybackModel: ObservableObject {
    @Published var song: Song?
    @Published var artwork: String?
    @Published private(set) var clock = LyricClock()
    private(set) var effectRun = 0
    @Published private(set) var instrumental = false
    @Published private(set) var missingLyrics = false
    var showSpectrum: Bool { instrumental || missingLyrics }
    @Published private(set) var lines: [LyricLine] = []
    private(set) var cues: [LyricCue] = []
    @Published var plain: String?
    @Published var status = "Play a song in Apple Music, Spotify, or YouTube Music."
    @Published var showPin = false
    @Published var fullScreen = false
    @Published var previewEffects = false {
        didSet {
            if previewEffects { suspendCapture() }
            else { reconcileCapture() }
        }
    }
    private(set) var bassHit: (instant: Double, strength: Double)?
    private(set) var bands = AudioBands()
    private var meter = ThemeMeter()

    private var cachedAnalysis:(Song,SongCatalog)?
    func generateTheme(preferences:LyricEffectLevels,online:Bool) async -> ThemeRecipe? {
        guard let current=song else { return nil }
        let catalog:SongCatalog
        if online,let cached=cachedAnalysis,cached.0 == current {
            catalog=cached.1
        } else {
            catalog=await SongCatalog.fetch(current,online:online)
            guard !Task.isCancelled,current==song else {return nil}
            if online && (catalog.genre != nil || catalog.features.tempo != nil) { cachedAnalysis=(current,catalog) }
        }
        let sample=meter
        let text=plain ?? lines.map(\.text).joined(separator:"\n")
        let noVocals=instrumental
        let recipe=await Task.detached(priority:.userInitiated) {
            SongDesigner.make(song:current,catalog:catalog,meter:sample,lyrics:text,instrumental:noVocals,preferences:preferences)
        }.value
        return current==song && !Task.isCancelled ? recipe:nil
    }
    @Published var bassError = false
    @Published private(set) var bassEnabled = false
    private var stopBass: (() -> Void)?
    private var scripts: [Player: NSAppleScript] = [:]
    private var denied: Set<Player> = []
    private var browserScriptBlocked: Set<Player> = []
    private var lookup: Task<Void, Never>?
    let playerWindow = PlayerWindowReference()
    @Published private(set) var visible = true
    @Published private(set) var frameLimit = RenderMode.currentLimit()
    private var nextPowerCheck = 0.0
    private var started = false
    private var timer: Timer?
    private var audioIdleTimer: Timer?
    private var generation = 0

    func updatePower() {
        let limit = RenderMode.currentLimit()
        if frameLimit != limit { frameLimit = limit }
        nextPowerCheck = ProcessInfo.processInfo.systemUptime + 15
    }

    func setVisible(_ flag: Bool) {
        guard flag != visible else { return }
        visible = flag
        timer?.invalidate()
        timer = nil
        if flag {
            updatePower()
            if started { refresh() }
        } else {
            suspendCapture()
        }
    }

    private func scheduleRefresh() {
        timer?.invalidate()
        guard visible else { return }
        let interval = clock.rate > 0 ? (song?.player == .zen ? 1.0 : 0.50) : (song == nil ? 1.5 : 0.90)
        let next = Timer(timeInterval:interval,repeats:false) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        next.fireDate = Date(timeIntervalSinceNow:interval)
        next.tolerance = interval * 0.10
        RunLoop.main.add(next,forMode:.common)
        timer = next
    }
    private var retryAfter = Date.distantPast
    private var zenBridge: ZenBridge?
    private var zenTracks: [UUID: (track: BrowserSnapshot, received: Double)] = [:]
    private var zenBridgeFailed = false

    func start() {
        guard !started else { return }
        started = true
        do {
            let bridge = try ZenBridge()
            zenBridge = bridge
            bridge.start(onUpdate: { [weak self] update in
                Task { @MainActor in
                    self?.receiveZen(update)
                }
            }, onFailure: { [weak self] in
                Task { @MainActor in self?.zenBridgeFailed = true }
            })
        } catch {
            zenBridgeFailed = true
        }
        refresh()
    }

    private let listener = VocalListener()
    private var timing = SmartTiming()
    private var timingKey = ""
    @Published var adjustment = 0.0 {
        didSet { if !timingKey.isEmpty { UserDefaults.standard.set(adjustment,forKey:timingKey+"lead") } }
    }
    @Published var learning = false {
        didSet { if learning != oldValue && !timingKey.isEmpty { applyTiming() } }
    }
    private(set) var clockError = 0.0
    private(set) var sampleDelay = 0.0
    @Published var speechStatus = ""
    var timingInfo:String {
        let count = Set(timing.manual.keys).union(learning ? Set(timing.marks.keys) : []).count
        return (timing.estimated ? "Estimated" : "Timestamped") + " · \(count) matched lines"
    }

    func toggleLearning() {
        if learning {
            learning = false
            suspendCapture()
            reconcileCapture()
            return
        }
        SFSpeechRecognizer.requestAuthorization { [weak self] auth in
            DispatchQueue.main.async {
                guard let self else { return }
                guard auth == .authorized, self.listener.available else {
                    self.speechStatus = "On-device English recognition unavailable or denied"
                    return
                }
                self.speechStatus = ""
                self.learning = true
                self.suspendCapture()
                self.bassEnabled = true
                self.reconcileCapture()
            }
        }
    }

    private func listen(_ samples:[Float], _ hz:Double, _ uptime:Double) {
        guard learning, !lines.isEmpty, clock.rate > 0, uptime >= clock.instant - 0.08 else { return }
        listener.append(samples,hz:hz,position:clock.position(at:uptime),speed:clock.rate) { [weak self] segments in
            guard let self else { return }
            let words = segments.flatMap { text,time in SmartTiming.tokens(text).map { ($0,time) } }
            var changed = false
            for i in words.indices where i+3 < words.count {
                let t = words[i].1
                guard words[i+3].1 > t, words[i+3].1-t < 4,
                      let index = self.timing.match(words[i...i+3].map { $0.0 },at:t,predicted:self.lines),
                      self.timing.manual[index] == nil, self.timing.marks[index] == nil,
                      self.timing.marks.allSatisfy({ $0.key < index ? $0.value < t : $0.value > t }) else { continue }
                self.timing.marks[index] = t
                changed = true
            }
            if changed { self.applyTiming(live:true) }
        }
    }

    func markLine(_ index:Int) {
        guard lines.indices.contains(index) else { return }
        let t = max(0,clock.position(at:ProcessInfo.processInfo.systemUptime) + adjustment)
        timing.manual = timing.manual.filter { $0.key < index ? $0.value < t : $0.value > t }
        timing.manual[index] = t
        timing.marks = timing.marks.filter { $0.key < index ? $0.value < t : $0.key > index && $0.value > t }
        applyTiming()
    }

    func clearTiming() {
        listener.stop()
        timing.manual = [:]
        timing.marks = [:]
        adjustment = 0
        applyTiming()
    }

    private func applyTiming(live:Bool = false) {
        let defaults = UserDefaults.standard
        defaults.set(try? JSONEncoder().encode([timing.marks,timing.manual]),forKey:timingKey)
        var next = timing.resolved(learning:learning)
        if live {
            let now = clock.position(at:ProcessInfo.processInfo.systemUptime) + adjustment + 0.25
            for i in next.indices {
                if lines[i].time <= now { next[i] = lines[i] }
                else {
                    let floor = max(now, i > 0 ? next[i-1].time+0.02 : 0)
                    if next[i].time < floor { next[i] = LyricLine(time:floor,text:next[i].text,fragments:next[i].fragments) }
                }
            }
        }
        cues = LyricLine.cues(for:next)
        lines = next
    }

    private func installTiming(_ parsed:[LyricLine], song:Song) {
        let estimate = !SmartTiming.valid(parsed,song.duration)
        let text = plain ?? parsed.map(\.text).joined(separator:"\n")
        let source = estimate ? SmartTiming.estimate(text,duration:song.duration) : parsed
        timing = SmartTiming(base:source,estimated:estimate,duration:song.duration)
        let identity = [song.artist,song.title,String(song.duration.rounded())] + source.map { "\($0.time)|\($0.text)" }
        timingKey = "sync." + Data(SHA256.hash(data:Data(identity.joined(separator:"\n").utf8))).base64EncodedString()
        let defaults = UserDefaults.standard
        adjustment = defaults.double(forKey:timingKey+"lead")
        if let data = defaults.data(forKey:timingKey),
           let pair = try? JSONDecoder().decode([[Int:Double]].self,from:data), pair.count == 2 {
            timing.marks = pair[0]
            timing.manual = pair[1]
        }
        applyTiming()
    }

    func toggleBass() {
        bassEnabled.toggle()
        if !bassEnabled { learning = false }
        if bassEnabled && visible && !previewEffects { startCapture(); reconcileCapture() }
        else { suspendCapture() }
    }

    private func suspendCapture() {
        audioIdleTimer?.invalidate()
        audioIdleTimer = nil
        listener.stop()
        generation &+= 1
        stopBass?()
        stopBass = nil
        bassHit = nil
        bands = AudioBands()
        meter = ThemeMeter()
    }

    private func reconcileCapture() {
        guard bassEnabled else { return }
        if visible && !previewEffects && clock.rate > 0 {
            audioIdleTimer?.invalidate()
            audioIdleTimer = nil
            if stopBass == nil { startCapture() }
        } else if stopBass != nil && audioIdleTimer == nil {
            audioIdleTimer = Timer.scheduledTimer(withTimeInterval:3,repeats:false) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.audioIdleTimer = nil
                    if !self.visible || self.clock.rate == 0 { self.suspendCapture() }
                }
            }
        }
    }

    private func startCapture() {
        guard stopBass == nil else { return }
        let token = generation
        guard #available(macOS 14.2, *) else { return }
        let capture = BassCapture()
        do {
            let voice: (([Float],Double,Double)->Void)? = learning ? { [weak self] data,hz,time in
                guard let self, self.generation == token else { return }
                self.listen(data,hz,time)
            } : nil
            try capture.start(onVoice:voice,onBands: { [weak self] values in
                guard let self, self.generation == token, self.bassEnabled else { return }
                self.bands = values
                if self.clock.rate > 0 { self.meter.sample(values) }
            }) { [weak self] time, strength in
                guard let self, self.generation == token, self.bassEnabled, self.clock.rate > 0 else { return }
                self.meter.beat()
                self.bassHit = (time, strength)
            }
            stopBass = { capture.stop() }
        } catch {
            learning = false
            bassEnabled = false
            bassError = true
        }
    }

    private func receiveZen(_ update: ZenUpdate) {
        let received = ProcessInfo.processInfo.systemUptime
        let instant = LyricClock.sampleInstant(sentMS:update.track?.sampledAt,received:received,
            wall:Date().timeIntervalSince1970,fallback:received)
        if let previous = zenTracks[update.session], previous.received > instant { return }
        zenTracks[update.session] = update.track.map { ($0, instant) }
        guard visible else { return }
        guard let track = update.track else {
            if song?.player == .zen { refresh() }
            return
        }
        let playback = browserPlayback(track, player: .zen, instant: instant)
        if song == playback.song {
            updateClock(playback.clock)
            reconcileCapture()
        } else if track.playing && (song?.player == .zen || clock.rate == 0) { refresh() }
    }

    private func playback(for player: Player) -> [Playback] {
        if player == .zen {
            let cutoff = ProcessInfo.processInfo.systemUptime - 5
            zenTracks = zenTracks.filter { $0.value.received > cutoff }
            return zenTracks.values.sorted { $0.received > $1.received }
                .map { browserPlayback($0.track, player: .zen, instant: $0.received) }
        }

        guard !denied.contains(player), !browserScriptBlocked.contains(player),
              !NSRunningApplication.runningApplications(withBundleIdentifier: player.bundleID).isEmpty
        else { return [] }
        if scripts[player] == nil {
            scripts[player] = NSAppleScript(source: player.script)
        }
        let began = ProcessInfo.processInfo.systemUptime
        var error: NSDictionary?
        guard let result = scripts[player]?.executeAndReturnError(&error), error == nil else {
            let code = (error?[NSAppleScript.errorNumber] as? NSNumber)?.intValue
            let message = (error?[NSAppleScript.errorMessage] as? String ?? "").lowercased()
            if code == -1743 {
                denied.insert(player)
            } else if player.isBrowser && message.contains("javascript") && message.contains("apple") {
                browserScriptBlocked.insert(player)
            }
            return []
        }

        let ended = ProcessInfo.processInfo.systemUptime
        let midpoint = ended - min(0.125,(ended-began)/2)
        if player.isBrowser {
            guard result.numberOfItems > 0 else { return [] }
            return (1...result.numberOfItems).compactMap { index in
                guard let json = result.atIndex(index)?.stringValue,
                      let snapshot = try? JSONDecoder().decode(BrowserSnapshot.self, from: Data(json.utf8)),
                      snapshot.isValid else { return nil }
                let instant = LyricClock.sampleInstant(sentMS:snapshot.sampledAt,received:ended,
                    wall:Date().timeIntervalSince1970,fallback:midpoint)
                return browserPlayback(snapshot, player: player, instant:instant)
            }
        }

        guard result.numberOfItems == 7 else { return [] }
        guard let title = result.atIndex(1)?.stringValue, !title.isEmpty,
              let artist = result.atIndex(2)?.stringValue,
              let album = result.atIndex(3)?.stringValue,
              let duration = result.atIndex(4)?.stringValue.flatMap({ Double($0) }),
              let elapsed = result.atIndex(5)?.stringValue.flatMap({ Double($0) })
        else { return [] }
        let id = result.atIndex(7)?.stringValue ?? ""
        let song = Song(player: player, id: id, title: title, artist: artist, album: album, duration: duration)
        return [Playback(song: song, position: elapsed, playing: result.atIndex(6)?.booleanValue == true, instant:midpoint)]
    }

    private func browserPlayback(_ snapshot: BrowserSnapshot, player: Player,
                                 instant: Double = ProcessInfo.processInfo.systemUptime) -> Playback {
        let song = Song(player: player, id: snapshot.id, title: snapshot.title,
                        artist: snapshot.artist, album: snapshot.album,
                        duration: snapshot.duration.rounded())
        return Playback(song: song, position: snapshot.position, playing: snapshot.playing,
                        rate: min(16, max(0, snapshot.rate ?? 1)), instant: instant, artwork:snapshot.artwork)
    }

    private func updateClock(_ sample: LyricClock) {
        guard sample.instant >= clock.instant else { return }
        clockError = sample.sample-clock.position(at:sample.instant)
        sampleDelay = max(0,ProcessInfo.processInfo.systemUptime-sample.instant)
        if sample.rate == 0 && clock.rate == 0 && abs(sample.sample - clock.sample) < 0.005 { return }
        if abs(sample.sample - clock.position(at: sample.instant)) > 0.45 {
            effectRun &+= 1
        }
        if sample.rate != clock.rate || abs(sample.sample-clock.position(at:sample.instant)) > 0.45 {
            listener.stop()
            if !timing.marks.isEmpty { applyTiming() }
        }
        clock = clock.synchronized(to: sample)
    }

    private func refresh() {
        guard visible else { return }
        defer { reconcileCapture(); scheduleRefresh() }
        if ProcessInfo.processInfo.systemUptime >= nextPowerCheck { updatePower() }
        // The already-playing song wins the selection rule, so no other app needs querying.
        let preferred = song?.player
        var candidates = preferred.map { playback(for:$0) } ?? []
        if !candidates.contains(where: { $0.playing && $0.song == song }) {
            for source in Player.allCases where source != preferred {
                candidates += playback(for:source)
            }
        }
        let current = candidates.first { $0.playing && $0.song == song }
            ?? candidates.first { $0.playing }
            ?? candidates.first { $0.song == song }
            ?? candidates.first
        if let current {
            // A Zen update is already applied when it arrives. Never reapply an old sample.
            if current.song != song {
                effectRun &+= 1
                clockError = 0
                sampleDelay = max(0,ProcessInfo.processInfo.systemUptime-current.instant)
                clock = current.clock
            } else if current.instant > clock.instant {
                updateClock(current.clock)
            }
        } else if song != nil || clock.rate != 0 {
            clock = LyricClock()
        }
        if artwork != current?.artwork { artwork = current?.artwork }
        if song != current?.song {
            cachedAnalysis=nil
            meter = ThemeMeter()
            bassHit = nil
            bands = AudioBands()
            song = current?.song
            loadLyrics()
        }
        if current == nil {
            let idleStatus: String
            if !denied.isEmpty {
                idleStatus = "Allow player or browser access in System Settings → Privacy & Security → Automation, then click Retry."
            } else if !browserScriptBlocked.isEmpty {
                idleStatus = "Enable Allow JavaScript from Apple Events in your browser’s developer menu, then click Retry."
            } else if zenBridgeFailed {
                idleStatus = "The Zen connection couldn’t start. Reopen LyricGlass to try again."
            } else {
                idleStatus = "Play a song in Apple Music, Spotify, or YouTube Music."
            }
            if status != idleStatus { status = idleStatus }
        }
    }

    func retry() {
        denied.removeAll()
        browserScriptBlocked.removeAll()
        refresh()
        if lookup == nil, song != nil { loadLyrics() }
    }

    private func loadLyrics() {
        lookup?.cancel()
        lookup = nil
        instrumental = false
        missingLyrics = false
        cues = []
        listener.stop()
        timing = SmartTiming()
        timingKey = ""
        adjustment = 0
        lines = []
        plain = nil
        guard let song else { return }
        instrumental = song.title.range(of: #"(?i)(?:^|[\(\[]|[-–—] )instrumental(?: version| mix)?(?:$|[)\]])"#, options: .regularExpression) != nil
        guard Date() >= retryAfter else {
            status = "Lyrics service is busy. Try again in \(max(1, Int(ceil(retryAfter.timeIntervalSinceNow)))) seconds."
            return
        }
        status = "Finding lyrics…"
        lookup = Task {
            defer { if !Task.isCancelled { lookup = nil } }
            do {
                let result = try await Self.fetch(song)
                try Task.checkCancellation()
                let parsed = LyricLine.parse(result?.syncedLyrics ?? "")
                let marker = (result?.plainLyrics ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                instrumental = instrumental || result?.instrumental == true ||
                    ["[instrumental]", "(instrumental)", "instrumental"].contains(marker) ||
                    (!parsed.isEmpty && parsed.allSatisfy { ["", "[instrumental]", "(instrumental)", "♪"].contains($0.text.lowercased()) })
                if instrumental { return }
                plain = result?.plainLyrics?.trimmingCharacters(in: .whitespacesAndNewlines)
                if plain?.isEmpty == true { plain = nil }
                installTiming(parsed,song:song)
                missingLyrics = lines.isEmpty
            } catch LyricsError.throttled(let seconds) {
                guard !Task.isCancelled else { return }
                retryAfter = Date().addingTimeInterval(Double(seconds))
                status = "Lyrics service is busy. Try again in \(seconds) seconds."
            } catch {
                guard !Task.isCancelled else { return }
                status = "Couldn’t reach the lyrics service. Check your connection and click Retry."
            }
        }
    }

    private static func fetch(_ song: Song) async throws -> Lyrics? {
        var url = URLComponents(string: "https://lrclib.net/api/get")!
        url.queryItems = [
            URLQueryItem(name: "track_name", value: song.title),
            URLQueryItem(name: "artist_name", value: song.artist),
            URLQueryItem(name: "duration", value: String(Int(song.duration.rounded())))
        ]
        if !song.album.isEmpty { url.queryItems?.append(URLQueryItem(name: "album_name", value: song.album)) }
        let direct = try await requestLyrics(url).map { try JSONDecoder().decode(Lyrics.self,from:$0) }
        func timed(_ item:Lyrics) -> Bool {
            SmartTiming.valid(LyricLine.parse(item.syncedLyrics ?? ""),song.duration)
        }
        if let direct, direct.instrumental == true || timed(direct) { return direct }
        do {
            try await Task.sleep(nanoseconds: 250_000_000)
            url.path = "/api/search"
            url.queryItems = [
                URLQueryItem(name: "track_name", value: song.title),
                URLQueryItem(name: "artist_name", value: song.artist)
            ]
            guard let data = try await requestLyrics(url) else { return direct }
            let matches = try JSONDecoder().decode([Lyrics].self, from: data)
            let expected = Set(SmartTiming.tokens(direct?.plainLyrics ?? ""))
            let choices = matches.filter { match in
                guard let title = match.trackName, let artist = match.artistName,
                      let duration = match.duration else { return false }
                return title.caseInsensitiveCompare(song.title) == .orderedSame
                    && artist.caseInsensitiveCompare(song.artist) == .orderedSame
                    && abs(duration - song.duration) <= 3
            }.sorted { abs(($0.duration ?? 0)-song.duration) < abs(($1.duration ?? 0)-song.duration) }
            for item in choices where timed(item) {
                let actual = Set(SmartTiming.tokens(LyricLine.parse(item.syncedLyrics ?? "").map(\.text).joined(separator:" ")))
                if expected.isEmpty || expected.intersection(actual).count * 5 >= expected.union(actual).count * 4 { return item }
            }
            return direct ?? choices.first
        } catch {
            if let direct { return direct }
            throw error
        }
    }

    private static func requestLyrics(_ components: URLComponents) async throws -> Data? {
        // URLComponents leaves literal plus signs unescaped, but form decoders treat them as spaces.
        var url = components
        url.percentEncodedQuery = url.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        var request = URLRequest(url: url.url!, timeoutInterval: url.path.hasSuffix("search") ? 5 : 15)
        request.setValue("LyricGlass/1.28 (macOS desktop lyrics viewer)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw LyricsError.unavailable }
        switch response.statusCode {
        case 200: return data
        case 404: return nil
        case 429:
            let delay = max(1, Int(response.value(forHTTPHeaderField: "Retry-After") ?? "") ?? 60)
            throw LyricsError.throttled(delay)
        default: throw LyricsError.unavailable
        }
    }
}

struct LyricsView: View {
    @ObservedObject var effectSettings: LyricEffectSettings
    @StateObject private var player = PlaybackModel()
    @AppStorage("showLyricList") private var showList = false


    @AppStorage("timingOverlay") private var diagnostics = false
    @AppStorage("adaptiveEntrance") private var adaptive = true
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("lyricLead") private var lyricLead = 0.12

    private var coverRequest: CoverRequest {
        CoverRequest(song:player.song,url:player.artwork,enabled:effectSettings.levels.useArtwork)
    }

    private var position: Double {
        player.clock.position(at: ProcessInfo.processInfo.systemUptime) + lyricLead + player.adjustment
    }

    private var activeLine: Int? {
        player.lines.lastIndex { $0.time <= position }
    }

    private func stageShake(cue: LyricCue?, time: Double, uptime: Double) -> BassMotion {
        guard player.clock.rate > 0 else { return .still }
        let live = player.bassHit.map {
            BassMotion(age: uptime - $0.instant, strength: 0.35 + 0.65 * $0.strength,
                       eventID: Int(truncatingIfNeeded: $0.instant.bitPattern))
        } ?? .still
        guard let accent = cue?.emphasisTime, time >= accent else { return live }
        if let hit = player.bassHit, uptime - hit.instant < 0.38 { return live }
        return BassMotion(age: (time - accent) / player.clock.rate, strength: 0.85)
    }

    private var showsStage: Bool {
        player.showSpectrum || (!player.lines.isEmpty && !showList)
    }

    private var video: some View {
        TimelineView(.animation(minimumInterval: 1.0 / player.frameLimit, paused: !player.visible || player.clock.rate == 0)) { context in
            let uptime = ProcessInfo.processInfo.systemUptime
            let time = player.clock.position(at: uptime) + lyricLead + player.adjustment
            let frame = LyricCue.frame(player.cues,time:time,
                motion:adaptive && !reduced ? effectSettings.levels.motion : 0,rate:player.clock.rate)
            let index = frame.index
            let cue = index.map { player.cues[$0] }
            let upcoming = LyricLine.upcoming(in: player.lines, after: cue?.line)
            LyricStage(
                current: cue?.text,
                next: upcoming,
                cue: player.showSpectrum ? Int(max(0, time) / 6) : index,
                age: player.clock.rate > 0 ? cue.map { max(0,time + frame.delta - $0.time) / player.clock.rate } ?? 1 : 1,
                bass: stageShake(cue: cue, time: time, uptime: uptime),
                sceneTime: time,
                previous: index.flatMap { $0 > 0 ? player.cues[$0 - 1].text : nil },
                levels: effectSettings.displayLevels,
                variationSeed: player.effectRun,
                parallaxEvent: ParallaxEvent(run: player.effectRun, phrase: index,
                                             midPhrase: cue?.emphasisTime.map { time >= $0 } ?? false,
                                             liveHit: player.bassHit.map {
                                                 Int(truncatingIfNeeded: $0.instant.bitPattern)
                                             }),
                playbackMoving: player.clock.rate > 0,
                bands: player.clock.rate > 0 ? player.bands : AudioBands(),
                instrumental: player.showSpectrum
            )
            .overlay(alignment:.topLeading) {
                if diagnostics {
                    VStack(alignment:.leading,spacing:3) {
                        Text(player.timingInfo)
                        Text(String(format:"Player %.3f s   Sample delay %.0f ms",time-lyricLead-player.adjustment,player.sampleDelay*1000))
                        Text(String(format:"Clock error %+.0f ms   Lead %+.0f ms",player.clockError*1000,(lyricLead+player.adjustment+frame.delta)*1000))
                        if let cue, let index {
                            Text(String(format:"Cue %.3f s   %@ %+.0f ms",cue.time,String(describing:LyricImpact(cue:index)),frame.delta*1000))
                        }
                    }.font(.system(size:11,design:.monospaced)).foregroundStyle(.white)
                        .padding(9).background(.black.opacity(0.8)).padding(12).allowsHitTesting(false)
                }
            }
            .overlay(alignment:.bottom) {
                if let duration = player.song?.duration, duration.isFinite, duration > 0 {
                    SongProgress(elapsed:time-lyricLead-player.adjustment,duration:duration)
                }
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !player.fullScreen {
                PlayerHeader(player: player, showList: $showList, lyricLead: $lyricLead)
            }
            if player.previewEffects {
                EffectsPreview(levels: effectSettings.displayLevels, limit: player.frameLimit, paused: !player.visible)
            } else if showsStage {
                video.id(player.song)
            } else if !player.lines.isEmpty {
                ScrollViewReader { scroll in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            ForEach(player.lines.indices, id: \.self) { index in
                                Text(player.lines[index].text.isEmpty ? "♪" : player.lines[index].text)
                                    .font(.system(size: 23, weight: index == activeLine ? .bold : .medium))
                                    .foregroundStyle(index == activeLine ? Color.white : Color(white: 0.68))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                                    .onTapGesture(count:2) { player.markLine(index) }
                                    .help("Double-click when this line starts to sync it")
                                    .id(index)
                            }
                        }
                        .padding(24)
                    }
                    .onAppear { if let activeLine { scroll.scrollTo(activeLine, anchor: .center) } }
                    .onChange(of: activeLine) { index in
                        if let index { withAnimation(.easeOut(duration: 0.22)) { scroll.scrollTo(index, anchor: .center) } }
                        else { scroll.scrollTo(0, anchor: .top) }
                    }
                }
                .id(player.song?.id)
            } else if let plain = player.plain {
                ScrollView {
                    Text(plain)
                        .font(.system(size: 21, weight: .medium))
                        .lineSpacing(7)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(24)
                }
                .id(player.song?.id)
            } else {
                VStack(spacing: 16) {
                    Image(systemName: "music.note")
                        .font(.system(size: 34))
                        .foregroundStyle(.mint)
                    Text(player.status)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                    if player.status != "Finding lyrics…" {
                        Button("Retry", action: player.retry)
                    }
                }
                .padding(26)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 430, minHeight: 290)
        .background(PlayerWindowProbe(reference: player.playerWindow))
        .background(Color(red: 0.09, green: 0.10, blue: 0.12))
        .preferredColorScheme(.dark)
        .task(id:coverRequest) {
            let request = coverRequest
            effectSettings.artwork = []
            guard request.enabled, request.song != nil else { return }
            let colors = await CoverPalette.fetch(request)
            if !Task.isCancelled && request == coverRequest { effectSettings.artwork = colors }
        }
        .overlay(alignment: .bottom) {
            if !showsStage, !player.previewEffects, let song = player.song, song.duration.isFinite, song.duration > 0 {
                TimelineView(.animation(minimumInterval: 1.0 / 10, paused: !player.visible || player.clock.rate == 0)) { _ in
                    SongProgress(elapsed: player.clock.position(at: ProcessInfo.processInfo.systemUptime),
                                 duration: song.duration)
                }
            }
        }
        .overlay(alignment:.bottomTrailing) {
            ThemeButtons(settings:effectSettings,available:player.song != nil) { online in
                await player.generateTheme(preferences:effectSettings.levels,online:online)
            }.id(player.song)
        }
        .overlay(alignment: .topTrailing) {
            if player.fullScreen {
                HStack(spacing: 8) {
                    if player.missingLyrics {
                        Button(action: player.retry) { Image(systemName: "arrow.clockwise").frame(width: 36, height: 36) }
                            .help("Retry lyrics").accessibilityLabel("Retry lyrics")
                    }
                    if #available(macOS 14.2, *) {
                        Button(action: player.toggleBass) {
                            Image(systemName: "waveform")
                                .foregroundStyle(player.bassEnabled ? Color.mint : Color.white)
                                .frame(width: 36, height: 36)
                                .background(.black.opacity(0.55), in: Circle())
                                .overlay(Circle().stroke(.white.opacity(0.22)))
                        }
                        .help(player.bassEnabled ? "Disable system audio capture" : "Enable system audio capture")
                        .accessibilityLabel(player.bassEnabled ? "Disable system audio capture" : "Enable system audio capture")
                    }
                    Button {
                    guard let window = player.playerWindow.window, window.styleMask.contains(.fullScreen) else { return }
                    window.toggleFullScreen(nil)
                } label: {
                    Image(systemName: "arrow.down.right.and.arrow.up.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(.black.opacity(0.55), in: Circle())
                        .overlay(Circle().stroke(.white.opacity(0.22)))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Exit full screen")
                .accessibilityLabel("Exit full screen")
                }
                .buttonStyle(.plain)
                .padding(18)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didEnterFullScreenNotification)) { note in
            guard player.playerWindow.source(of: note) != nil else { return }
            player.fullScreen = true
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didExitFullScreenNotification)) { note in
            guard let window = player.playerWindow.source(of: note) else { return }
            player.fullScreen = false
            window.level = player.showPin ? .floating : .normal
        }
        .onReceive(NotificationCenter.default.publisher(for:NSWindow.didChangeOcclusionStateNotification)) { note in
            guard let window = player.playerWindow.source(of: note) else { return }
            player.setVisible(window.occlusionState.contains(.visible))
        }
        .onReceive(NotificationCenter.default.publisher(for:.glassPowerChanged)) { _ in player.updatePower() }
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didHideNotification)) { _ in
            player.setVisible(false)
        }
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didUnhideNotification)) { _ in
            if player.playerWindow.window?.occlusionState.contains(.visible) == true {
                player.setVisible(true)
            }
        }
        .onDisappear { player.setVisible(false) }
        .onAppear {
            player.setVisible(true)
            player.fullScreen = player.playerWindow.window?.styleMask.contains(.fullScreen) == true
            if let icon = DockArtwork.image {
                NSApp.applicationIconImage = icon
                NSApp.dockTile.display()
            }
            player.start()
        }
        .alert("Bass-reactive shake is unavailable", isPresented: $player.bassError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Check that LyricGlass has system audio recording permission in System Settings, then try again.")
        }
    }
}

@main
struct LyricGlassApp: App {
    @StateObject private var effectSettings = LyricEffectSettings()

    var body: some Scene {
        Window("LyricGlass", id: "lyrics") { LyricsView(effectSettings: effectSettings) }
            .defaultSize(width: 680, height: 500)
        Settings { LyricEffectSettingsView(settings: effectSettings) }
    }
}
