import XCTest
@testable import TripSuggest

/// SC-002: every availability branch + the size gate routes deterministically.
final class ItineraryRouterTests: XCTestCase {

    private func request(days: Int) -> GenerationRequest {
        let calendar = Calendar(identifier: .gregorian)
        let start = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_780_000_000))
        let end = calendar.date(byAdding: .day, value: days - 1, to: start)!
        return GenerationRequest(
            destination: "Lisboa",
            startDate: start,
            endDate: end,
            preferences: TravelPreferences(
                budget: .moderado, party: .casal, pace: .equilibrado,
                interests: [.gastronomia]
            )
        )
    }

    private func router(_ state: LocalAIAvailability.State) -> ItineraryRouter {
        ItineraryRouter(availability: { state })
    }

    func testAvailableAndSmallTripGoesLocalFirst() {
        XCTAssertEqual(
            router(.available).decide(for: request(days: 3)), .localFirst
        )
    }

    func testAvailableAtExactGateBoundaryGoesLocalFirst() {
        XCTAssertEqual(
            router(.available).decide(for: request(days: ItineraryRouter.maxLocalTripDays)),
            .localFirst
        )
    }

    func testAvailableButTripTooLongGoesBackend() {
        XCTAssertEqual(
            router(.available).decide(for: request(days: ItineraryRouter.maxLocalTripDays + 1)),
            .backendOnly(reason: .contentTooLarge)
        )
    }

    func testEveryUnavailableStateRoutesBackendWithMatchingReason() {
        let cases: [(LocalAIAvailability.State, BackendOnlyReason)] = [
            (.deviceNotEligible, .deviceUnsupported),
            (.appleIntelligenceDisabled, .appleIntelligenceDisabled),
            (.modelNotReady, .modelNotReady),
            (.osTooOld, .osTooOld),
            (.sdkUnavailable, .sdkUnavailable),
        ]
        for (state, reason) in cases {
            XCTAssertEqual(
                router(state).decide(for: request(days: 2)),
                .backendOnly(reason: reason),
                "state \(state) should map to \(reason)"
            )
        }
    }

    func testTripDaysIsInclusive() {
        XCTAssertEqual(request(days: 1).tripDays, 1)
        XCTAssertEqual(request(days: 7).tripDays, 7)
    }
}
