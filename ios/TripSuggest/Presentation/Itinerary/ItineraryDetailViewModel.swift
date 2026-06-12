import Foundation
import Observation

/// Displays a generated (unsaved) or persisted itinerary; owns the save
/// action (US2). The idempotency key is fixed at init so retry taps replay
/// the same save instead of duplicating rows.
@MainActor
@Observable
final class ItineraryDetailViewModel {
    enum SaveState: Equatable {
        case idle
        case saving
        case saved
        case failed(message: String)
        /// Trip came from persistence — saving is not offered.
        case notApplicable
    }

    let destination: String
    let itinerary: Itinerary
    let source: GenerationSource
    private(set) var saveState: SaveState

    private let request: GenerationRequest?
    private let saveUseCase: SaveTripUseCase?
    private let idempotencyKey = UUID().uuidString.lowercased()

    /// Freshly generated itinerary — savable.
    init(
        request: GenerationRequest,
        result: GeneratedResult,
        saveUseCase: SaveTripUseCase
    ) {
        self.destination = request.destination
        self.itinerary = result.itinerary
        self.source = result.source
        self.request = request
        self.saveUseCase = saveUseCase
        self.saveState = .idle
    }

    /// Persisted trip — read-only.
    init(trip: Trip) {
        self.destination = trip.destination
        self.itinerary = trip.itinerary
        self.source = trip.source
        self.request = nil
        self.saveUseCase = nil
        self.saveState = .notApplicable
    }

    var canSave: Bool {
        saveState == .idle || isFailed
    }

    var isFailed: Bool {
        if case .failed = saveState { return true }
        return false
    }

    func save() async {
        guard canSave, let request, let saveUseCase else { return }
        saveState = .saving
        do {
            _ = try await saveUseCase.execute(
                request: request,
                result: GeneratedResult(itinerary: itinerary, source: source),
                idempotencyKey: idempotencyKey
            )
            saveState = .saved
        } catch {
            saveState = .failed(message: "Não foi possível salvar. Tente novamente.")
        }
    }
}
