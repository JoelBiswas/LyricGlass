import Foundation
import Network

struct BrowserSnapshot: Decodable {
    let id: String
    let title: String
    let artist: String
    let album: String
    let duration: Double
    let position: Double
    let playing: Bool
    let rate: Double?
    var sampledAt: Double? = nil
    var artwork: String? = nil

    var isValid: Bool {
        !title.isEmpty && !artist.isEmpty && duration.isFinite && duration > 0
            && duration < 86_400 && position.isFinite && position >= 0
    }
}

struct ZenUpdate: Decodable {
    let session: UUID
    let track: BrowserSnapshot?
}

final class ZenBridge {
    private let listener: NWListener
    private let queue = DispatchQueue(label: "local.lyricglass.zen")
    private static let maxRequestSize = 16_384

    init() throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: 39427)
        listener = try NWListener(using: parameters)
    }

    func start(onUpdate: @escaping (ZenUpdate) -> Void, onFailure: @escaping () -> Void) {
        listener.stateUpdateHandler = { state in
            if case .failed = state { onFailure() }
        }
        listener.newConnectionHandler = { [weak self] connection in
            guard let self else { connection.cancel(); return }
            connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + 3) { connection.cancel() }
            Self.receive(connection, buffer: Data(), onUpdate: onUpdate)
        }
        listener.start(queue: queue)
    }

    private static func receive(
        _ connection: NWConnection, buffer: Data, onUpdate: @escaping (ZenUpdate) -> Void
    ) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: maxRequestSize) { chunk, _, complete, error in
            var request = buffer
            if let chunk { request.append(chunk) }
            guard error == nil, request.count <= maxRequestSize else {
                connection.cancel()
                return
            }
            let separator = Data([13, 10, 13, 10])
            if let boundary = request.range(of: separator) {
                let header = String(decoding: request[..<boundary.lowerBound], as: UTF8.self)
                let lines = header.components(separatedBy: "\r\n")
                guard lines.first == "POST /playback HTTP/1.1" else {
                    respond(connection, status: "405 Method Not Allowed")
                    return
                }
                var headers: [String: String] = [:]
                for line in lines.dropFirst() {
                    guard let colon = line.firstIndex(of: ":") else { continue }
                    headers[line[..<colon].lowercased()] = line[line.index(after: colon)...]
                        .trimmingCharacters(in: .whitespaces)
                }
                let origin = headers["origin"]
                guard headers["host"] == "127.0.0.1:39427",
                      headers["x-lyricglass"] == "1",
                      origin == nil || origin?.hasPrefix("moz-extension://") == true,
                      let length = headers["content-length"].flatMap(Int.init),
                      length > 0, length <= 12_000 else {
                    respond(connection, status: "400 Bad Request")
                    return
                }
                let body = request[boundary.upperBound...]
                if body.count >= length {
                    guard let update = try? JSONDecoder().decode(ZenUpdate.self, from: Data(body.prefix(length))),
                          update.track?.isValid != false else {
                        respond(connection, status: "400 Bad Request")
                        return
                    }
                    onUpdate(update)
                    respond(connection, status: "204 No Content")
                    return
                }
            }
            if complete { connection.cancel() }
            else { receive(connection, buffer: request, onUpdate: onUpdate) }
        }
    }

    private static func respond(_ connection: NWConnection, status: String) {
        let response = Data("HTTP/1.1 \(status)\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".utf8)
        connection.send(content: response, completion: .contentProcessed { _ in connection.cancel() })
    }

    deinit { listener.cancel() }
}
