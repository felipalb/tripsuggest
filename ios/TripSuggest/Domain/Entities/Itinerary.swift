import Foundation

enum Period: String, CaseIterable, Codable, Sendable {
    case manha, tarde, noite

    var displayName: String {
        switch self {
        case .manha: return "Manhã"
        case .tarde: return "Tarde"
        case .noite: return "Noite"
        }
    }

    var iconName: String {
        switch self {
        case .manha: return "sunrise"
        case .tarde: return "sun.max"
        case .noite: return "moon"
        }
    }
}

enum CostTier: String, CaseIterable, Codable, Sendable {
    case gratuito, barato, medio, caro

    var displayName: String {
        switch self {
        case .gratuito: return "Gratuito"
        case .barato: return "Barato"
        case .medio: return "Médio"
        case .caro: return "Caro"
        }
    }
}

enum GenerationSource: String, Codable, Sendable {
    case onDevice = "on_device"
    case gemini

    var badgeLabel: String {
        switch self {
        case .onDevice: return "Gerado no dispositivo"
        case .gemini: return "Gerado na nuvem"
        }
    }

    var badgeIcon: String {
        switch self {
        case .onDevice: return "iphone"
        case .gemini: return "cloud"
        }
    }
}

struct Activity: Equatable, Codable, Hashable, Sendable {
    var position: Int
    var period: Period
    var title: String
    var description: String
    var locationHint: String
    var costTier: CostTier
}

struct ItineraryDay: Equatable, Codable, Hashable, Sendable {
    var dayIndex: Int
    var dateLabel: String
    var theme: String
    var activities: [Activity]
}

struct Itinerary: Equatable, Codable, Sendable {
    var days: [ItineraryDay]
}
