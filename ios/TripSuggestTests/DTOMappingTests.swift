import XCTest
@testable import TripSuggest

/// Constitution III: the DTO↔Domain seam round-trips losslessly and rejects
/// unknown enum values instead of silently coercing them.
final class DTOMappingTests: XCTestCase {

    private let dayDTO = ItineraryDayDTO(
        dayIndex: 0,
        dateLabel: "Sex, 10 jul",
        theme: "Alfama e miradouros",
        activities: [
            ActivityDTO(
                position: 0, period: "manha", title: "Castelo",
                description: "Sugestão de visita ao castelo.",
                locationHint: "Alfama", costTier: "medio"
            ),
            ActivityDTO(
                position: 1, period: "noite", title: "Fado",
                description: "Sugestão de casa de fado.",
                locationHint: "Bairro Alto", costTier: "caro"
            ),
        ]
    )

    func testItineraryDTOMapsToDomainAndBack() throws {
        let domain = try DTOMapping.itinerary(from: [dayDTO])

        XCTAssertEqual(domain.days.count, 1)
        XCTAssertEqual(domain.days[0].activities[0].period, .manha)
        XCTAssertEqual(domain.days[0].activities[1].costTier, .caro)

        let back = DTOMapping.dayDTO(domain.days[0])
        XCTAssertEqual(back, dayDTO)
    }

    func testUnknownPeriodThrowsInsteadOfCoercing() {
        var bad = dayDTO
        bad.activities[0].period = "madrugada"

        XCTAssertThrowsError(try DTOMapping.itineraryDay(bad)) { error in
            XCTAssertEqual(
                error as? DTOMapping.MappingError,
                .invalidEnum(field: "period", value: "madrugada")
            )
        }
    }

    func testUnknownInterestThrows() {
        let dto = TravelPreferencesDTO(
            budget: "moderado", party: "casal", pace: "equilibrado",
            interests: ["gastronomia", "criptomoedas"]
        )

        XCTAssertThrowsError(try DTOMapping.preferences(dto))
    }

    func testRequestDTOUsesContractDateFormat() {
        let calendar = Calendar(identifier: .gregorian)
        var components = DateComponents()
        components.year = 2026
        components.month = 7
        components.day = 10
        components.timeZone = TimeZone(identifier: "UTC")
        let date = calendar.date(from: components)!

        let request = GenerationRequest(
            destination: "Lisboa",
            startDate: date,
            endDate: date,
            preferences: TravelPreferences(
                budget: .luxo, party: .familia, pace: .relaxado,
                interests: [.praia, .vidaNoturna]
            )
        )

        let dto = DTOMapping.requestDTO(request)

        XCTAssertEqual(dto.startDate, "2026-07-10")
        // Raw values must match the backend contract exactly.
        XCTAssertEqual(dto.preferences.interests, ["praia", "vida_noturna"])
        XCTAssertEqual(dto.preferences.budget, "luxo")
    }

    func testGenerationSourceRawValuesMatchContract() {
        XCTAssertEqual(GenerationSource.onDevice.rawValue, "on_device")
        XCTAssertEqual(GenerationSource.gemini.rawValue, "gemini")
    }
}
