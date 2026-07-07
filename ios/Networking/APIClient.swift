import Foundation

enum APIConfig {
    /// Local FastAPI server (simulator). Update host for physical device testing.
    static let baseURL = URL(string: "http://127.0.0.1:8000")!
    static let apiV1 = baseURL.appendingPathComponent("api/v1")
}

protocol APIClientProtocol {
    func request<T: Decodable>(_ endpoint: URLRequest) async throws -> T
    func post<Body: Encodable, Response: Decodable>(
        path: String,
        body: Body,
        bearerToken: String?
    ) async throws -> Response
    func get<Response: Decodable>(path: String, bearerToken: String?) async throws -> Response
}

final class APIClient: APIClientProtocol {
    private let session: URLSession
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(session: URLSession = .shared) {
        self.session = session
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        encoder.keyEncodingStrategy = .convertToSnakeCase
    }

    func request<T: Decodable>(_ endpoint: URLRequest) async throws -> T {
        let (data, response) = try await session.data(for: endpoint)
        try validate(response: response, data: data)
        return try decoder.decode(T.self, from: data)
    }

    func post<Body: Encodable, Response: Decodable>(
        path: String,
        body: Body,
        bearerToken: String? = nil
    ) async throws -> Response {
        var request = URLRequest(url: APIConfig.apiV1.appending(path: path))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let bearerToken {
            request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try encoder.encode(body)
        return try await self.request(request)
    }

    func get<Response: Decodable>(path: String, bearerToken: String? = nil) async throws -> Response {
        var request = URLRequest(url: APIConfig.apiV1.appending(path: path))
        request.httpMethod = "GET"
        if let bearerToken {
            request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        }
        return try await self.request(request)
    }

    private func validate(response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else { return }
        guard (200 ... 299).contains(http.statusCode) else {
            throw APIClientError.httpError(statusCode: http.statusCode)
        }
    }
}

enum APIClientError: Error {
    case httpError(statusCode: Int)
    case invalidRole
}
