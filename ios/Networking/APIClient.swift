import Foundation

protocol APIClientProtocol {
    func request<T: Decodable>(_ endpoint: URLRequest) async throws -> T
}

final class APIClient: APIClientProtocol {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func request<T: Decodable>(_ endpoint: URLRequest) async throws -> T {
        // TODO: Add request signing, token refresh, retries, and decoding strategy.
        let (data, _) = try await session.data(for: endpoint)
        return try JSONDecoder().decode(T.self, from: data)
    }
}
