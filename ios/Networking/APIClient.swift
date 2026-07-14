import Foundation

struct MultipartFile {
    let filename: String
    let mimeType: String
    let data: Data
}

enum APIClientError: Error {
    case httpError(statusCode: Int, message: String?)
    case invalidRole
    case decodingFailed(String)
    case transport(String)
    case backendUnavailable(String)

    var userMessage: String? {
        switch self {
        case .httpError(_, let message):
            return message
        case .decodingFailed(let message), .transport(let message), .backendUnavailable(let message):
            return message
        case .invalidRole:
            return "Account role is not supported."
        }
    }
}

protocol APIClientProtocol {
    func request<T: Decodable>(_ endpoint: URLRequest) async throws -> T
    func post<Body: Encodable, Response: Decodable>(
        path: String,
        body: Body,
        bearerToken: String?
    ) async throws -> Response
    func get<Response: Decodable>(path: String, bearerToken: String?) async throws -> Response
    func patch<Body: Encodable, Response: Decodable>(
        path: String,
        body: Body,
        bearerToken: String?
    ) async throws -> Response
    func delete<Response: Decodable>(path: String, bearerToken: String?) async throws -> Response
    func postMultipart<Response: Decodable>(
        path: String,
        fields: [String: String],
        fileField: String,
        file: MultipartFile,
        bearerToken: String?
    ) async throws -> Response
}

final class APIClient: APIClientProtocol {
    private let session: URLSession
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 60
            config.timeoutIntervalForResource = 120
            // Local dev backend is LAN-only; waiting for "internet" can block requests.
            config.waitsForConnectivity = false
            self.session = URLSession(configuration: config)
        }
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        encoder.keyEncodingStrategy = .convertToSnakeCase
    }

    private func apiV1Base() async throws -> URL {
        let base = try await BackendDiscovery.shared.baseURL()
        return base.appendingPathComponent("api").appendingPathComponent("v1")
    }

    /// Builds API URLs without percent-encoding `?` in query strings.
    /// `URL.appending(path:)` treats `?` as a path character and breaks `meetings?limit=20`.
    private func makeURL(base: URL, path: String) -> URL {
        let trimmed = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let raw = base.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            + "/"
            + trimmed
        guard let url = URL(string: raw) else {
            return base.appendingPathComponent(trimmed)
        }
        return url
    }

    func request<T: Decodable>(_ endpoint: URLRequest) async throws -> T {
        let data = try await performData(for: endpoint)
        do {
            return try decoder.decode(T.self, from: data)
        } catch let error as DecodingError {
            throw APIClientError.decodingFailed(error.localizedDescription)
        }
    }

    func post<Body: Encodable, Response: Decodable>(
        path: String,
        body: Body,
        bearerToken: String? = nil
    ) async throws -> Response {
        try await performWithRetry(
            baseResolver: { try await self.apiV1Base() },
            requestBuilder: { base in
            var request = URLRequest(url: self.makeURL(base: base, path: path))
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            if let bearerToken {
                request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
            }
            request.httpBody = try self.encoder.encode(body)
            return try await self.performData(for: request)
            }
        )
    }

    func get<Response: Decodable>(path: String, bearerToken: String? = nil) async throws -> Response {
        try await performWithRetry(
            baseResolver: { try await self.apiV1Base() },
            requestBuilder: { base in
            var request = URLRequest(url: self.makeURL(base: base, path: path))
            request.httpMethod = "GET"
            if let bearerToken {
                request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
            }
            return try await self.performData(for: request)
            }
        )
    }

    func patch<Body: Encodable, Response: Decodable>(
        path: String,
        body: Body,
        bearerToken: String? = nil
    ) async throws -> Response {
        try await performWithRetry(
            baseResolver: { try await self.apiV1Base() },
            requestBuilder: { base in
            var request = URLRequest(url: self.makeURL(base: base, path: path))
            request.httpMethod = "PATCH"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            if let bearerToken {
                request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
            }
            request.httpBody = try self.encoder.encode(body)
            return try await self.performData(for: request)
            }
        )
    }

    func delete<Response: Decodable>(path: String, bearerToken: String? = nil) async throws -> Response {
        try await performWithRetry(
            baseResolver: { try await self.apiV1Base() },
            requestBuilder: { base in
            var request = URLRequest(url: self.makeURL(base: base, path: path))
            request.httpMethod = "DELETE"
            if let bearerToken {
                request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
            }
            return try await self.performData(for: request)
            }
        )
    }

    func postMultipart<Response: Decodable>(
        path: String,
        fields: [String: String],
        fileField: String,
        file: MultipartFile,
        bearerToken: String? = nil
    ) async throws -> Response {
        try await performWithRetry(
            baseResolver: { try await self.apiV1Base() },
            requestBuilder: { base in
            let boundary = "Boundary-\(UUID().uuidString)"
            var request = URLRequest(url: self.makeURL(base: base, path: path))
            request.httpMethod = "POST"
            request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
            if let bearerToken {
                request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
            }
            request.timeoutInterval = 90
            let body = self.multipartBody(
                boundary: boundary,
                fields: fields,
                fileField: fileField,
                file: file
            )
            return try await self.performUpload(for: request, body: body)
            },
            maxAttempts: 4
        )
    }

    /// Last resolved uploads base for relative selfie paths.
    static func uploadsBaseURL() -> URL? {
        UserDefaults.standard.string(forKey: "geonexis.apiBaseURL").flatMap(URL.init(string:))
    }

    static func mediaURL(for path: String?) -> URL? {
        guard let path, !path.isEmpty else { return nil }
        if path.hasPrefix("http://") || path.hasPrefix("https://") {
            return URL(string: path)
        }
        guard let base = uploadsBaseURL() else { return nil }
        let normalizedPath = path.hasPrefix("/") ? path : "/\(path)"
        let baseString = base.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return URL(string: "\(baseString)\(normalizedPath)")
    }

    private func performWithRetry<Response: Decodable>(
        baseResolver: () async throws -> URL,
        requestBuilder: (URL) async throws -> Data,
        maxAttempts: Int = 2
    ) async throws -> Response {
        var lastTransportError: APIClientError?

        for attempt in 0 ..< maxAttempts {
            if attempt > 0 {
                let delayNs = UInt64(500_000_000 * attempt)
                try await Task.sleep(nanoseconds: delayNs)
                await BackendDiscovery.shared.invalidateCache()
            }

            do {
                let base = try await baseResolver()
                let data = try await requestBuilder(base)
                return try decoder.decode(Response.self, from: data)
            } catch let error as APIClientError {
                switch error {
                case .transport:
                    lastTransportError = error
                    if attempt < maxAttempts - 1 {
                        continue
                    }
                    throw error
                default:
                    throw error
                }
            } catch let error as DecodingError {
                throw APIClientError.decodingFailed(error.localizedDescription)
            } catch let error as BackendDiscoveryError {
                throw APIClientError.backendUnavailable(error.localizedDescription)
            } catch {
                let transportError = APIClientError.transport(Self.transportMessage(for: error))
                lastTransportError = transportError
                if Self.isRetryableTransportError(error), attempt < maxAttempts - 1 {
                    continue
                }
                throw transportError
            }
        }

        throw lastTransportError ?? APIClientError.transport("Request failed.")
    }

    private func performData(for request: URLRequest) async throws -> Data {
        try await validateResponse {
            try await session.data(for: request)
        }
    }

    private func performUpload(for request: URLRequest, body: Data) async throws -> Data {
        try await validateResponse {
            try await session.upload(for: request, from: body)
        }
    }

    private func validateResponse(
        data: () async throws -> (Data, URLResponse)
    ) async throws -> Data {
        let (payload, response): (Data, URLResponse)
        do {
            (payload, response) = try await data()
        } catch {
            throw APIClientError.transport(Self.transportMessage(for: error))
        }

        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.transport("Invalid server response.")
        }
        guard (200 ... 299).contains(http.statusCode) else {
            throw APIClientError.httpError(statusCode: http.statusCode, message: Self.parseErrorMessage(from: payload))
        }
        return payload
    }

    private static func isRetryableTransportError(_ error: Error) -> Bool {
        let nsError = error as NSError
        guard nsError.domain == NSURLErrorDomain else { return false }
        return [-1005, -1001, -1009, -1004, -1020].contains(nsError.code)
    }

    private static func transportMessage(for error: Error) -> String {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain {
            switch nsError.code {
            case -1005:
                return "Connection lost while uploading. Stay on the same Wi‑Fi and try again."
            case -1009:
                return "Cannot reach the backend. Use the same Wi‑Fi as your Mac, allow Local Network for Geonexis in Settings, and ensure the backend is running."
            case -1001:
                return "Request timed out. Connect iPhone to the same Wi‑Fi/hotspot as your Mac (\(APIEndpoints.lanHost)), rebuild the app after IP changes, and ensure the backend is running."
            default:
                break
            }
        }
        return error.localizedDescription
    }

    private static func parseErrorMessage(from data: Data) -> String? {
        struct ErrorEnvelope: Decodable {
            let detail: DetailValue?

            enum DetailValue: Decodable {
                case text(String)
                case items([ValidationItem])

                struct ValidationItem: Decodable {
                    let msg: String
                }

                init(from decoder: Decoder) throws {
                    let container = try decoder.singleValueContainer()
                    if let text = try? container.decode(String.self) {
                        self = .text(text)
                        return
                    }
                    let items = try container.decode([ValidationItem].self)
                    self = .items(items)
                }

                var message: String? {
                    switch self {
                    case .text(let text):
                        return text
                    case .items(let items):
                        return items.first?.msg
                    }
                }
            }
        }

        guard let envelope = try? JSONDecoder().decode(ErrorEnvelope.self, from: data) else {
            return nil
        }
        return envelope.detail?.message
    }

    private func multipartBody(
        boundary: String,
        fields: [String: String],
        fileField: String,
        file: MultipartFile
    ) -> Data {
        var body = Data()
        let line = "\r\n"

        for (key, value) in fields {
            body.append("--\(boundary)\(line)".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"\(key)\"\(line)\(line)".data(using: .utf8)!)
            body.append("\(value)\(line)".data(using: .utf8)!)
        }

        body.append("--\(boundary)\(line)".data(using: .utf8)!)
        body.append(
            "Content-Disposition: form-data; name=\"\(fileField)\"; filename=\"\(file.filename)\"\(line)"
                .data(using: .utf8)!
        )
        body.append("Content-Type: \(file.mimeType)\(line)\(line)".data(using: .utf8)!)
        body.append(file.data)
        body.append(line.data(using: .utf8)!)
        body.append("--\(boundary)--\(line)".data(using: .utf8)!)
        return body
    }
}
