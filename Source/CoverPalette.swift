import AppKit
import ImageIO

struct CoverRequest: Hashable {
    let song: Song?
    let url: String?
    let enabled: Bool
}

enum CoverPalette {
    // Album artwork is untrusted. Accept only provider image hosts and never follow redirects.
    private final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }
    static func permitted(_ url:URL) -> Bool {
        guard url.scheme == "https", let host = url.host?.lowercased(), url.user == nil, url.password == nil,
              url.port == nil || url.port == 443 else { return false }
        return ["scdn.co","spotifycdn.com","googleusercontent.com","ytimg.com","ggpht.com"].contains { host == $0 || host.hasSuffix("." + $0) }
    }
    @MainActor static func fetch(_ request: CoverRequest) async -> [Int] {
        guard let song = request.song, request.enabled else { return [] }
        var address = request.url
        if !song.player.isBrowser {
            let field = song.player == .music ? "raw data of artwork 1 of current track" : "artwork url of current track"
            let script = NSAppleScript(source:"""
            with timeout of 2 seconds
                tell application id "\(song.player.bundleID)" to return \(field)
            end timeout
            """)
            guard let result = script?.executeAndReturnError(nil) else { return [] }
            if song.player == .music {
                let bytes = result.data
                return await Task.detached(priority:.utility) { extract(bytes) }.value
            }
            address = result.stringValue
        }
        guard let address, let url = URL(string:address), permitted(url) else { return [] }
        do {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForResource = 9
            let session = URLSession(configuration:config,delegate:NoRedirect(),delegateQueue:nil)
            defer { session.invalidateAndCancel() }
            let (bytes,response) = try await session.data(from:url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return [] }
            return await Task.detached(priority:.utility) { extract(bytes) }.value
        } catch { return [] }
    }

    static func extract(_ bytes:Data) -> [Int] {
        guard bytes.count <= 16_000_000, let source = CGImageSourceCreateWithData(bytes as CFData,nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source,0,[
                kCGImageSourceCreateThumbnailFromImageAlways:true,
                kCGImageSourceThumbnailMaxPixelSize:64] as CFDictionary) else { return [] }
        var pixels = [UInt8](repeating:0,count:64*64*4)
        let ok = pixels.withUnsafeMutableBytes { p -> Bool in
            guard let ctx = CGContext(data:p.baseAddress,width:64,height:64,bitsPerComponent:8,bytesPerRow:256,
                space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(image,in:CGRect(x:0,y:0,width:64,height:64))
            return true
        }
        guard ok else { return [] }
        var bins = [Int:(count:Int,r:Int,g:Int,b:Int)]()
        for i in stride(from:0,to:pixels.count,by:4) where pixels[i+3]>200 {
            let r = Int(pixels[i]), g = Int(pixels[i+1]), b = Int(pixels[i+2])
            let key = (r>>5)*64 + (g>>5)*8 + (b>>5)
            let old = bins[key] ?? (0,0,0,0)
            bins[key] = (old.0+1,old.1+r,old.2+g,old.3+b)
        }
        var options = [(score:Int,r:Int,g:Int,b:Int)]()
        for bin in bins.values where bin.count >= 8 {
            let r = bin.r/bin.count, g = bin.g/bin.count, b = bin.b/bin.count
            let peak = max(r,g,b)
            let saturation = peak-min(r,g,b)
            let score = bin.count * (30+saturation) * (peak < 40 ? 1 : 6)
            let gain = min(3.0, max(1.0,170.0/Double(max(peak,1))))
            options.append((score,Int(Double(r)*gain),Int(Double(g)*gain),Int(Double(b)*gain)))
        }
        var result = [Int]()
        for x in options.sorted(by:{$0.score > $1.score}) {
            guard max(x.r,x.g,x.b)>40 else { continue }
            let distinct = result.allSatisfy { rgb in
                let red = x.r - (rgb>>16), green = x.g - (rgb>>8 & 255), blue = x.b - (rgb & 255)
                return red*red + green*green + blue*blue > 70*70
            }
            if distinct { result.append(x.r*65536+x.g*256+x.b) }
            if result.count == 5 { break }
        }
        return result.isEmpty && !bins.isEmpty ? [0x888888] : result
    }
}
