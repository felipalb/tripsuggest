import Foundation

/// Thin, intention-revealing wrappers over the trip repository. ViewModels
/// depend on these (not on the repository) so persistence policy changes
/// never touch Presentation.
struct SaveTripUseCase: Sendable {
    private let repository: TripRepositoryProtocol

    init(repository: TripRepositoryProtocol) {
        self.repository = repository
    }

    func execute(
        request: GenerationRequest,
        result: GeneratedResult,
        idempotencyKey: String
    ) async throws -> Trip {
        try await repository.save(
            request: request, result: result, idempotencyKey: idempotencyKey
        )
    }
}

struct FetchTripsUseCase: Sendable {
    private let repository: TripRepositoryProtocol

    init(repository: TripRepositoryProtocol) {
        self.repository = repository
    }

    func list() async throws -> [TripSummary] {
        try await repository.list()
    }

    func get(id: String) async throws -> Trip {
        try await repository.get(id: id)
    }
}

struct DeleteTripUseCase: Sendable {
    private let repository: TripRepositoryProtocol

    init(repository: TripRepositoryProtocol) {
        self.repository = repository
    }

    func execute(id: String) async throws {
        try await repository.delete(id: id)
    }
}
