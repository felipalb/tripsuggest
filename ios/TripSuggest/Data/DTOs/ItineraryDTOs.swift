import Foundation

/// Codable mirrors of the backend Pydantic schemas. Field names map via the
/// client's snake_case strategy. Contract:
/// specs/001-trip-itinerary-mvp/contracts/api.md — change both sides together
/// (Constitution III).

struct TravelPreferencesDTO: Codable, Equatable {
    var budget: String
    var party: String
    var pace: String
    var interests: [String]
}

struct GenerateItineraryRequestDTO: Codable, Equatable {
    var destination: String
    var startDate: String
    var endDate: String
    var preferences: TravelPreferencesDTO
}

struct ActivityDTO: Codable, Equatable {
    var position: Int
    var period: String
    var title: String
    var description: String
    var locationHint: String
    var costTier: String
}

struct ItineraryDayDTO: Codable, Equatable {
    var dayIndex: Int
    var dateLabel: String
    var theme: String
    var activities: [ActivityDTO]
}

struct ItineraryResponseDTO: Codable, Equatable {
    var generationSource: String
    var days: [ItineraryDayDTO]
}

struct TripCreateRequestDTO: Codable, Equatable {
    var destination: String
    var startDate: String
    var endDate: String
    var preferences: TravelPreferencesDTO
    var generationSource: String
    var days: [ItineraryDayDTO]
}

struct TripDTO: Codable, Equatable {
    var id: String
    var destination: String
    var startDate: String
    var endDate: String
    var preferences: TravelPreferencesDTO
    var generationSource: String
    var createdAt: Date
    var days: [ItineraryDayDTO]
}

struct TripSummaryDTO: Codable, Equatable {
    var id: String
    var destination: String
    var startDate: String
    var endDate: String
    var generationSource: String
    var dayCount: Int
    var createdAt: Date
}

struct TripListResponseDTO: Codable, Equatable {
    var trips: [TripSummaryDTO]
}
