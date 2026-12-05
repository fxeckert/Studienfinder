import Foundation
import Testing
@testable import Catalog

@Suite("CatalogTransport: Größenlimit beim Herunterladen")
struct TransportTests {
    private let fetch = CatalogTransport.urlSession(protocolClasses: [StubURLProtocol.self])
    private static let limit = 256 * 1024

    @Test("Antwort innerhalb des Limits wird vollständig geliefert")
    func smallResponse() async throws {
        let data = try await fetch(StubURLProtocol.url("small"), Self.limit)
        #expect(data == StubURLProtocol.smallBody)
    }

    @Test("Angekündigte Größe über dem Limit → tooLarge, ohne den Inhalt zu laden")
    func declaredLengthTooLarge() async {
        await #expect(throws: CatalogTransport.Failure.tooLarge) {
            try await fetch(StubURLProtocol.url("declared"), Self.limit)
        }
    }

    @Test("Endlose Antwort ohne Größenangabe → Abbruch nach dem Limit")
    func streamedResponseTooLarge() async {
        await #expect(throws: CatalogTransport.Failure.tooLarge) {
            try await fetch(StubURLProtocol.url("stream"), Self.limit)
        }
    }

    @Test("Genau das Limit ist erlaubt")
    func exactlyAtLimit() async throws {
        let data = try await fetch(StubURLProtocol.url("stream"), StubURLProtocol.streamTotal)
        #expect(data.count == StubURLProtocol.streamTotal)
    }

    @Test("HTTP-Fehler bleibt HTTP-Fehler")
    func httpError() async {
        await #expect(throws: CatalogTransport.Failure.http(404)) {
            try await fetch(StubURLProtocol.url("missing"), Self.limit)
        }
    }
}

/// Attrappe für `URLSession`: liefert je Pfad eine feste Antwort, ohne Netzwerk.
final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    static let smallBody = Data("klein".utf8)
    static let chunk = Data(repeating: 0x41, count: 64 * 1024)
    static let streamChunks = 16
    static var streamTotal: Int { chunk.count * streamChunks }

    static func url(_ path: String) -> URL {
        URL(string: "https://stub.example.test/\(path)")!
    }

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host() == "stub.example.test" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client, let url = request.url else { return }
        switch url.lastPathComponent {
        case "small":
            respond(client, url: url, status: 200, length: Self.smallBody.count)
            client.urlProtocol(self, didLoad: Self.smallBody)
        case "declared":
            // Kündigt 10 MiB an; der Inhalt darf gar nicht erst angefordert werden.
            respond(client, url: url, status: 200, length: 10 << 20)
            client.urlProtocol(self, didLoad: Self.chunk)
        case "stream":
            // Ohne Content-Length (wie eine absichtlich endlose Antwort), in Stücken.
            respond(client, url: url, status: 200, length: nil)
            for _ in 0..<Self.streamChunks {
                client.urlProtocol(self, didLoad: Self.chunk)
            }
        default:
            respond(client, url: url, status: 404, length: 0)
        }
        client.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    private func respond(_ client: any URLProtocolClient, url: URL, status: Int, length: Int?) {
        var headers = ["Content-Type": "application/octet-stream"]
        if let length { headers["Content-Length"] = String(length) }
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers) else { return }
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    }
}
