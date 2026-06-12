import Foundation
import Observation

/// Home screen — saved trips list (US2).
@MainActor
@Observable
final class TripListViewModel {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(message: String)
    }

    private(set) var phase: Phase = .loading
    private(set) var trips: [TripSummary] = []

    private let fetchUseCase: FetchTripsUseCase
    private let deleteUseCase: DeleteTripUseCase

    init(fetchUseCase: FetchTripsUseCase, deleteUseCase: DeleteTripUseCase) {
        self.fetchUseCase = fetchUseCase
        self.deleteUseCase = deleteUseCase
    }

    func load() async {
        if trips.isEmpty { phase = .loading }
        do {
            trips = try await fetchUseCase.list()
            phase = .loaded
        } catch {
            phase = .failed(
                message: "Não foi possível carregar suas viagens. O servidor está acessível?"
            )
        }
    }

    func loadTrip(id: String) async throws -> Trip {
        try await fetchUseCase.get(id: id)
    }

    func delete(id: String) async {
        let backup = trips
        trips.removeAll { $0.id == id }
        do {
            try await deleteUseCase.execute(id: id)
        } catch {
            trips = backup  // revert optimistic removal
        }
    }
}
