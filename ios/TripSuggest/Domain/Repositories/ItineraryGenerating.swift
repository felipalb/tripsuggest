import Foundation

/// One itinerary generation strategy (on-device or remote). Data-layer
/// implementations: `LocalItineraryGenerator`, `RemoteItineraryGenerator`.
protocol ItineraryGenerating: Sendable {
    func generate(_ request: GenerationRequest) async throws -> Itinerary
}

/// Where a generation request should run. Mirrors TheHighers'
/// `AdaptationRouter.Decision`; produced by `ItineraryRouter` (Data layer).
enum RouteDecision: Equatable, Sendable {
    /// Try the local Foundation Models pipeline once; on ANY throw the caller
    /// MUST fall back to the remote path (Constitution I).
    case localFirst

    /// Skip local processing entirely — go straight to the backend.
    case backendOnly(reason: BackendOnlyReason)
}

enum BackendOnlyReason: String, Equatable, Sendable {
    case deviceUnsupported
    case appleIntelligenceDisabled
    case modelNotReady
    case osTooOld
    case sdkUnavailable
    case forcedByUser
    /// Trip is long enough that the on-device 4096-token context window would
    /// almost certainly overflow — skipping local saves a doomed attempt.
    case contentTooLarge
}

/// Pure routing policy seam so the Domain use case never imports the
/// availability probe directly.
protocol ItineraryRoutePolicy: Sendable {
    func decide(for request: GenerationRequest) -> RouteDecision
}
