import Foundation

/// Typed API error mapped from the backend envelope (FR-009).
struct APIError: Error, Equatable, Decodable {
    let code: String
    let message: String

    static func transport(_ description: String) -> APIError {
        APIError(code: "transport_error", message: description)
    }
}

/// Minimal async HTTP client for the TripSuggest backend. Owns the base URL,
/// device-identity header, snake_case coding, and envelope decoding — nothing
/// above this layer touches URLSession.
struct APIClient: Sendable {
    private let baseURL: URL
    private let deviceID: String
    private let session: URLSession

    init(baseURL: URL, deviceID: String, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.deviceID = deviceID
        self.session = session
    }

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom(Self.decodeFlexibleDate)
        return decoder
    }()

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    /// Backend emits `2026-07-10` (dates) and `2026-06-11T18:00:00` /
    /// `...Z` (datetimes); accept all three.
    @Sendable
    private static func decodeFlexibleDate(_ decoder: Decoder) throws -> Date {
        let raw = try decoder.singleValueContainer().decode(String.self)
        let isoFractional = ISO8601DateFormatter()
        isoFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let iso = ISO8601DateFormatter()
        for formatter in [isoFractional, iso] {
            if let date = formatter.date(from: raw) { return date }
            if let date = formatter.date(from: raw + "Z") { return date }
        }
        let dayFormatter = DateFormatter()
        dayFormatter.locale = Locale(identifier: "en_US_POSIX")
        dayFormatter.timeZone = TimeZone(identifier: "UTC")
        for format in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd"] {
            dayFormatter.dateFormat = format
            if let date = dayFormatter.date(from: raw) { return date }
        }
        throw DecodingError.dataCorrupted(.init(
            codingPath: decoder.codingPath,
            debugDescription: "Unparseable date: \(raw)"
        ))
    }

    func get<Response: Decodable>(_ path: String) async throws -> Response {
        try await request(path: path, method: "GET", body: Optional<Int>.none)
    }

    func post<Body: Encodable, Response: Decodable>(
        _ path: String, body: Body, idempotencyKey: String? = nil
    ) async throws -> Response {
        try await request(
            path: path, method: "POST", body: body, idempotencyKey: idempotencyKey
        )
    }

    func delete(_ path: String) async throws {
        let _: EmptyResponse = try await request(
            path: path, method: "DELETE", body: Optional<Int>.none
        )
    }

    private struct EmptyResponse: Decodable {
        init() {}
        init(from decoder: Decoder) throws {}
    }

    private func request<Body: Encodable, Response: Decodable>(
        path: String,
        method: String,
        body: Body?,
        idempotencyKey: String? = nil
    ) async throws -> Response {
        var urlRequest = URLRequest(url: baseURL.appendingPathComponent(path))
        urlRequest.httpMethod = method
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue(deviceID, forHTTPHeaderField: "X-Device-ID")
        if let idempotencyKey {
            urlRequest.setValue(idempotencyKey, forHTTPHeaderField: "X-Idempotency-Key")
        }
        if let body {
            urlRequest.httpBody = try Self.encoder.encode(body)
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: urlRequest)
        } catch {
            throw APIError.transport(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw APIError.transport("resposta inválida do servidor")
        }
        guard (200..<300).contains(http.statusCode) else {
            if let envelope = try? Self.decoder.decode(APIError.self, from: data) {
                throw envelope
            }
            throw APIError.transport("HTTP \(http.statusCode)")
        }
        if Response.self == EmptyResponse.self, data.isEmpty {
            return EmptyResponse() as! Response
        }
        return try Self.decoder.decode(Response.self, from: data)
    }
}
