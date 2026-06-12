import Foundation

/// Decides whether a generation request should attempt the on-device pipeline
/// (Foundation Models) before falling back to the backend Gemini path.
/// Ported from TheHighers `Services/AdaptationRouter.swift`, adapted for an
/// output-heavy workload: the gate keys on requested trip days, not input size.
struct ItineraryRouter: ItineraryRoutePolicy {

    // MARK: - Token-budget heuristics
    //
    // Apple's on-device model is hard-capped at 4096 tokens (input + schema
    // metadata + output). Each itinerary day costs ~450–600 output tokens
    // (theme + 2–4 activities × ~45 tokens + labels); instructions + @Generable
    // schema metadata + prompt reserve ~1,200. 5 days ≈ 1,200 + 5 × 550 ≈ 3,950
    // — the safe ceiling. See specs/001-trip-itinerary-mvp/research.md §R3.
    static let maxLocalTripDays = 5

    private let availability: @Sendable () -> LocalAIAvailability.State

    /// `availability` is injectable for tests; defaults to the real probe.
    init(
        availability: @escaping @Sendable () -> LocalAIAvailability.State = {
            LocalAIAvailability.current()
        }
    ) {
        self.availability = availability
    }

    /// Routes the request based on (a) device capability and (b) the trip
    /// size estimate. Pure — no I/O.
    func decide(for request: GenerationRequest) -> RouteDecision {
        switch availability() {
        case .available:
            return sizeGate(for: request)
        case .deviceNotEligible:
            return .backendOnly(reason: .deviceUnsupported)
        case .appleIntelligenceDisabled:
            return .backendOnly(reason: .appleIntelligenceDisabled)
        case .modelNotReady:
            return .backendOnly(reason: .modelNotReady)
        case .osTooOld:
            return .backendOnly(reason: .osTooOld)
        case .sdkUnavailable:
            return .backendOnly(reason: .sdkUnavailable)
        }
    }

    private func sizeGate(for request: GenerationRequest) -> RouteDecision {
        if request.tripDays > Self.maxLocalTripDays {
            return .backendOnly(reason: .contentTooLarge)
        }
        return .localFirst
    }
}
