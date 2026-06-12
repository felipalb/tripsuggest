import Foundation

/// Persisted-trip boundary. Data-layer implementation: `RemoteTripRepository`
/// (backend + MySQL). Saves are idempotent — callers pass a stable key per
/// save intent so retries never duplicate rows.
protocol TripRepositoryProtocol: Sendable {
    func save(
        request: GenerationRequest,
        result: GeneratedResult,
        idempotencyKey: String
    ) async throws -> Trip

    func list() async throws -> [TripSummary]
    func get(id: String) async throws -> Trip
    func delete(id: String) async throws
}
