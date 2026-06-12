import Foundation

/// Cloud generation path — calls the backend, which calls Gemini
/// (`POST /api/v1/itineraries/generate`).
struct RemoteItineraryGenerator: ItineraryGenerating {
    private let client: APIClient

    init(client: APIClient) {
        self.client = client
    }

    func generate(_ request: GenerationRequest) async throws -> Itinerary {
        let response: ItineraryResponseDTO = try await client.post(
            "api/v1/itineraries/generate",
            body: DTOMapping.requestDTO(request)
        )
        return try DTOMapping.itinerary(from: response.days)
    }
}
