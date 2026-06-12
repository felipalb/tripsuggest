import XCTest
@testable import TripSuggest

/// Constitution I: single fallback edge — local throw must fall through to
/// remote; backendOnly must skip local entirely; sources must be labeled.
final class GenerateItineraryUseCaseTests: XCTestCase {

    private final class SpyGenerator: ItineraryGenerating, @unchecked Sendable {
        let result: Result<Itinerary, Error>
        private(set) var callCount = 0

        init(_ result: Result<Itinerary, Error>) {
            self.result = result
        }

        func generate(_ request: GenerationRequest) async throws -> Itinerary {
            callCount += 1
            return try result.get()
        }
    }

    private struct FixedPolicy: ItineraryRoutePolicy {
        let decision: RouteDecision
        func decide(for request: GenerationRequest) -> RouteDecision { decision }
    }

    private struct DummyError: Error {}

    private let sampleItinerary = Itinerary(days: [
        ItineraryDay(
            dayIndex: 0, dateLabel: "Sex, 10 jul", theme: "Centro histórico",
            activities: [
                Activity(
                    position: 0, period: .manha, title: "Caminhada",
                    description: "Sugestão de passeio.", locationHint: "Centro",
                    costTier: .gratuito
                ),
                Activity(
                    position: 1, period: .tarde, title: "Museu",
                    description: "Sugestão de visita.", locationHint: "Centro",
                    costTier: .barato
                ),
            ]
        )
    ])

    private var request: GenerationRequest {
        GenerationRequest(
            destination: "Lisboa",
            startDate: Date(timeIntervalSince1970: 1_780_000_000),
            endDate: Date(timeIntervalSince1970: 1_780_000_000),
            preferences: TravelPreferences(
                budget: .moderado, party: .casal, pace: .equilibrado,
                interests: [.cultura]
            )
        )
    }

    func testLocalSuccessIsLabeledOnDevice() async throws {
        let local = SpyGenerator(.success(sampleItinerary))
        let remote = SpyGenerator(.success(sampleItinerary))
        let useCase = GenerateItineraryUseCase(
            localGenerator: local,
            remoteGenerator: remote,
            routePolicy: FixedPolicy(decision: .localFirst)
        )

        let result = try await useCase.execute(request)

        XCTAssertEqual(result.source, .onDevice)
        XCTAssertEqual(local.callCount, 1)
        XCTAssertEqual(remote.callCount, 0)
    }

    func testLocalThrowFallsBackToRemoteAsGemini() async throws {
        let local = SpyGenerator(.failure(DummyError()))
        let remote = SpyGenerator(.success(sampleItinerary))
        let localFailureReported = expectation(description: "local failure reported")
        let useCase = GenerateItineraryUseCase(
            localGenerator: local,
            remoteGenerator: remote,
            routePolicy: FixedPolicy(decision: .localFirst),
            onLocalFailure: { _ in localFailureReported.fulfill() }
        )

        let result = try await useCase.execute(request)

        XCTAssertEqual(result.source, .gemini)
        XCTAssertEqual(local.callCount, 1)
        XCTAssertEqual(remote.callCount, 1)
        await fulfillment(of: [localFailureReported], timeout: 1)
    }

    func testBackendOnlySkipsLocalEntirely() async throws {
        let local = SpyGenerator(.success(sampleItinerary))
        let remote = SpyGenerator(.success(sampleItinerary))
        let useCase = GenerateItineraryUseCase(
            localGenerator: local,
            remoteGenerator: remote,
            routePolicy: FixedPolicy(decision: .backendOnly(reason: .contentTooLarge))
        )

        let result = try await useCase.execute(request)

        XCTAssertEqual(result.source, .gemini)
        XCTAssertEqual(local.callCount, 0)
    }

    func testBothPathsFailingThrowsRetryableFailure() async {
        let useCase = GenerateItineraryUseCase(
            localGenerator: SpyGenerator(.failure(DummyError())),
            remoteGenerator: SpyGenerator(.failure(DummyError())),
            routePolicy: FixedPolicy(decision: .localFirst)
        )

        do {
            _ = try await useCase.execute(request)
            XCTFail("expected allPathsFailed")
        } catch let error as GenerateItineraryUseCase.Failure {
            guard case .allPathsFailed = error else {
                return XCTFail("unexpected failure: \(error)")
            }
        } catch {
            XCTFail("unexpected error type: \(error)")
        }
    }

    func testNilLocalGeneratorGoesStraightToRemote() async throws {
        let remote = SpyGenerator(.success(sampleItinerary))
        let useCase = GenerateItineraryUseCase(
            localGenerator: nil,
            remoteGenerator: remote,
            routePolicy: FixedPolicy(decision: .localFirst)
        )

        let result = try await useCase.execute(request)

        XCTAssertEqual(result.source, .gemini)
        XCTAssertEqual(remote.callCount, 1)
    }
}
