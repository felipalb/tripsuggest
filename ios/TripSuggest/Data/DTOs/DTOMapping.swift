import Foundation

/// DTO ↔ Domain mapping. Pure functions, fully covered by
/// `DTOMappingTests` — when the contract evolves, the tests pin the seam.
enum DTOMapping {

    enum MappingError: Error, Equatable {
        case invalidEnum(field: String, value: String)
        case invalidDate(value: String)
    }

    // MARK: - Dates (API uses `yyyy-MM-dd` for trip dates)

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func dateString(_ date: Date) -> String {
        dayFormatter.string(from: date)
    }

    static func date(from string: String) throws -> Date {
        guard let date = dayFormatter.date(from: string) else {
            throw MappingError.invalidDate(value: string)
        }
        return date
    }

    // MARK: - Requests (Domain → DTO)

    static func requestDTO(_ request: GenerationRequest) -> GenerateItineraryRequestDTO {
        GenerateItineraryRequestDTO(
            destination: request.destination,
            startDate: dateString(request.startDate),
            endDate: dateString(request.endDate),
            preferences: preferencesDTO(request.preferences)
        )
    }

    static func tripCreateDTO(
        request: GenerationRequest, result: GeneratedResult
    ) -> TripCreateRequestDTO {
        TripCreateRequestDTO(
            destination: request.destination,
            startDate: dateString(request.startDate),
            endDate: dateString(request.endDate),
            preferences: preferencesDTO(request.preferences),
            generationSource: result.source.rawValue,
            days: result.itinerary.days.map(dayDTO)
        )
    }

    static func preferencesDTO(_ preferences: TravelPreferences) -> TravelPreferencesDTO {
        TravelPreferencesDTO(
            budget: preferences.budget.rawValue,
            party: preferences.party.rawValue,
            pace: preferences.pace.rawValue,
            interests: preferences.interests.map(\.rawValue)
        )
    }

    static func dayDTO(_ day: ItineraryDay) -> ItineraryDayDTO {
        ItineraryDayDTO(
            dayIndex: day.dayIndex,
            dateLabel: day.dateLabel,
            theme: day.theme,
            activities: day.activities.map { activity in
                ActivityDTO(
                    position: activity.position,
                    period: activity.period.rawValue,
                    title: activity.title,
                    description: activity.description,
                    locationHint: activity.locationHint,
                    costTier: activity.costTier.rawValue
                )
            }
        )
    }

    // MARK: - Responses (DTO → Domain)

    static func itinerary(from days: [ItineraryDayDTO]) throws -> Itinerary {
        Itinerary(days: try days.map(itineraryDay))
    }

    static func itineraryDay(_ dto: ItineraryDayDTO) throws -> ItineraryDay {
        ItineraryDay(
            dayIndex: dto.dayIndex,
            dateLabel: dto.dateLabel,
            theme: dto.theme,
            activities: try dto.activities.map(activity)
        )
    }

    static func activity(_ dto: ActivityDTO) throws -> Activity {
        guard let period = Period(rawValue: dto.period) else {
            throw MappingError.invalidEnum(field: "period", value: dto.period)
        }
        guard let costTier = CostTier(rawValue: dto.costTier) else {
            throw MappingError.invalidEnum(field: "cost_tier", value: dto.costTier)
        }
        return Activity(
            position: dto.position,
            period: period,
            title: dto.title,
            description: dto.description,
            locationHint: dto.locationHint,
            costTier: costTier
        )
    }

    static func preferences(_ dto: TravelPreferencesDTO) throws -> TravelPreferences {
        guard let budget = BudgetTier(rawValue: dto.budget) else {
            throw MappingError.invalidEnum(field: "budget", value: dto.budget)
        }
        guard let party = PartyType(rawValue: dto.party) else {
            throw MappingError.invalidEnum(field: "party", value: dto.party)
        }
        guard let pace = Pace(rawValue: dto.pace) else {
            throw MappingError.invalidEnum(field: "pace", value: dto.pace)
        }
        return TravelPreferences(
            budget: budget,
            party: party,
            pace: pace,
            interests: try dto.interests.map { raw in
                guard let interest = Interest(rawValue: raw) else {
                    throw MappingError.invalidEnum(field: "interests", value: raw)
                }
                return interest
            }
        )
    }

    static func source(_ raw: String) throws -> GenerationSource {
        guard let source = GenerationSource(rawValue: raw) else {
            throw MappingError.invalidEnum(field: "generation_source", value: raw)
        }
        return source
    }

    static func trip(_ dto: TripDTO) throws -> Trip {
        Trip(
            id: dto.id,
            destination: dto.destination,
            startDate: try date(from: dto.startDate),
            endDate: try date(from: dto.endDate),
            preferences: try preferences(dto.preferences),
            itinerary: try itinerary(from: dto.days),
            source: try source(dto.generationSource),
            createdAt: dto.createdAt
        )
    }

    static func tripSummary(_ dto: TripSummaryDTO) throws -> TripSummary {
        TripSummary(
            id: dto.id,
            destination: dto.destination,
            startDate: try date(from: dto.startDate),
            endDate: try date(from: dto.endDate),
            source: try source(dto.generationSource),
            dayCount: dto.dayCount,
            createdAt: dto.createdAt
        )
    }
}
