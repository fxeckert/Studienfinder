import Foundation

/// Netzwerkzugriff des Katalogs: nur `GET` auf öffentliche, für alle Nutzer identische Dateien.
///
/// `URLSession` mit `ephemeral`-Konfiguration, ohne Cookies, ohne URL-Cache und ohne zusätzliche Header.
/// Anfragen enthalten keine Nutzer- oder Profildaten.
enum CatalogTransport {
    /// Lädt eine Datei, höchstens `limit` Bytes. Eine längere Antwort wird abgebrochen (`Failure.tooLarge`), bevor
    /// sie vollständig im Speicher liegt – Signatur und Prüfsummen schützen die Echtheit, nicht die Verfügbarkeit.
    typealias Fetch = @Sendable (_ url: URL, _ limit: Int) async throws(Failure) -> Data

    enum Failure: Error, Sendable, Equatable {
        /// Server hat mit einem HTTP-Status ungleich 200 geantwortet.
        case http(Int)
        /// Antwort ist größer als erlaubt (angekündigt per `Content-Length` oder beim Empfang überschritten).
        case tooLarge
        /// Keine Verbindung, Zeitüberschreitung, Abbruch …
        case transport(String)

        var description: String {
            switch self {
            case .http(let status): "HTTP \(status)"
            case .tooLarge: "Antwort zu groß"
            case .transport(let detail): detail
            }
        }
    }

    /// - Parameter protocolClasses: nur für Tests (Attrappen-`URLProtocol`); `nil` = Systemstandard.
    static func urlSession(protocolClasses: [AnyClass]? = nil) -> Fetch {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCache = nil
        configuration.urlCredentialStorage = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 120
        configuration.waitsForConnectivity = false
        if let protocolClasses {
            configuration.protocolClasses = protocolClasses
        }
        let session = URLSession(configuration: configuration)

        return { url, limit async throws(Failure) -> Data in
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.httpShouldHandleCookies = false
            let bytes: URLSession.AsyncBytes
            let response: URLResponse
            do {
                (bytes, response) = try await session.bytes(for: request)
            } catch {
                throw Self.failure(for: error)
            }
            guard let http = response as? HTTPURLResponse else {
                bytes.task.cancel()
                throw .transport("keine HTTP-Antwort")
            }
            guard http.statusCode == 200 else {
                bytes.task.cancel()
                throw .http(http.statusCode)
            }
            // Angekündigte Größe zuerst prüfen; -1 = unbekannt (dann zählt nur, was ankommt).
            if response.expectedContentLength > Int64(limit) {
                bytes.task.cancel()
                throw .tooLarge
            }
            var data = Data()
            data.reserveCapacity(Int(clamping: max(0, min(response.expectedContentLength, Int64(limit)))))
            do {
                for try await byte in bytes {
                    guard data.count < limit else {
                        bytes.task.cancel()
                        throw Failure.tooLarge
                    }
                    data.append(byte)
                }
            } catch {
                throw Self.failure(for: error)
            }
            return data
        }
    }

    private static func failure(for error: any Error) -> Failure {
        switch error {
        case let failure as Failure: failure
        case let error as URLError: .transport("URLError \(error.code.rawValue)")
        default: .transport(String(describing: type(of: error)))
        }
    }
}
