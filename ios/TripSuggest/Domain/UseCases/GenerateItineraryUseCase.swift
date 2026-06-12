import Foundation

/// Orchestrates generation: route → (maybe) local attempt → remote fallback.
/// This is the ONLY place the local→remote fallback edge exists
/// (Constitution I — single fallback edge, source labeling).
struct GenerateItineraryUseCase: Sendable {
    enum Failure: Error, Equatable {
        /// Both paths failed — the one legitimate dead end (retryable in UI).
        case allPathsFailed(underlying: String)
    }

    private let localGenerator: ItineraryGenerating?
    private let remoteGenerator: ItineraryGenerating
    private let routePolicy: ItineraryRoutePolicy
    private let onLocalFailure: @Sendable (Error) -> Void

    init(
        localGenerator: ItineraryGenerating?,
        remoteGenerator: ItineraryGenerating,
        routePolicy: ItineraryRoutePolicy,
        onLocalFailure: @escaping @Sendable (Error) -> Void = { _ in }
    ) {
        self.localGenerator = localGenerator
        self.remoteGenerator = remoteGenerator
        self.routePolicy = routePolicy
        self.onLocalFailure = onLocalFailure
    }

    func execute(_ request: GenerationRequest) async throws -> GeneratedResult {
        if case .localFirst = routePolicy.decide(for: request),
           let local = localGenerator {
            do {
                let itinerary = try await local.generate(request)
                return GeneratedResult(itinerary: itinerary, source: .onDevice)
            } catch {
                // Constitution I: any local failure falls through silently.
                onLocalFailure(error)
            }
        }

        do {
            let itinerary = try await remoteGenerator.generate(request)
            return GeneratedResult(itinerary: itinerary, source: .gemini)
        } catch {
            throw Failure.allPathsFailed(underlying: String(describing: error))
        }
    }
}
