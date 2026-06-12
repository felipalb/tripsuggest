import Foundation

/// Trips persisted by the backend (MySQL). Conforms to the Domain seam.
struct RemoteTripRepository: TripRepositoryProtocol {
    private let client: APIClient

    init(client: APIClient) {
        self.client = client
    }

    func save(
        request: GenerationRequest,
        result: GeneratedResult,
        idempotencyKey: String
    ) async throws -> Trip {
        let dto: TripDTO = try await client.post(
            "api/v1/trips",
            body: DTOMapping.tripCreateDTO(request: request, result: result),
            idempotencyKey: idempotencyKey
        )
        return try DTOMapping.trip(dto)
    }

    func list() async throws -> [TripSummary] {
        let response: TripListResponseDTO = try await client.get("api/v1/trips")
        return try response.trips.map(DTOMapping.tripSummary)
    }

    func get(id: String) async throws -> Trip {
        let dto: TripDTO = try await client.get("api/v1/trips/\(id)")
        return try DTOMapping.trip(dto)
    }

    func delete(id: String) async throws {
        try await client.delete("api/v1/trips/\(id)")
    }
}
