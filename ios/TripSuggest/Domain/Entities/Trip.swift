import Foundation

/// What the user asks for — input to itinerary generation.
struct GenerationRequest: Equatable, Sendable {
    var destination: String
    var startDate: Date
    var endDate: Date
    var preferences: TravelPreferences

    /// Inclusive day count (1-day trip when start == end).
    var tripDays: Int {
        let calendar = Calendar(identifier: .gregorian)
        let start = calendar.startOfDay(for: startDate)
        let end = calendar.startOfDay(for: endDate)
        let days = calendar.dateComponents([.day], from: start, to: end).day ?? 0
        return days + 1
    }
}

/// A generated itinerary plus where it came from (Constitution IV: labeled source).
struct GeneratedResult: Equatable, Sendable {
    var itinerary: Itinerary
    var source: GenerationSource
}

/// A persisted trip.
struct Trip: Equatable, Identifiable, Sendable {
    var id: String
    var destination: String
    var startDate: Date
    var endDate: Date
    var preferences: TravelPreferences
    var itinerary: Itinerary
    var source: GenerationSource
    var createdAt: Date
}

/// List-row projection (no day payload).
struct TripSummary: Equatable, Identifiable, Sendable {
    var id: String
    var destination: String
    var startDate: Date
    var endDate: Date
    var source: GenerationSource
    var dayCount: Int
    var createdAt: Date
}
