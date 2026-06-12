import Foundation

/// User trip preferences. Raw values match the backend contract
/// (specs/001-trip-itinerary-mvp/contracts/api.md) — do not rename.
enum BudgetTier: String, CaseIterable, Codable, Identifiable, Sendable {
    case economico, moderado, conforto, luxo

    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .economico: return "Econômico"
        case .moderado: return "Moderado"
        case .conforto: return "Conforto"
        case .luxo: return "Luxo"
        }
    }
}

enum PartyType: String, CaseIterable, Codable, Identifiable, Sendable {
    case sozinho, casal, familia, amigos

    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .sozinho: return "Sozinho(a)"
        case .casal: return "Casal"
        case .familia: return "Família"
        case .amigos: return "Amigos"
        }
    }
}

enum Pace: String, CaseIterable, Codable, Identifiable, Sendable {
    case relaxado, equilibrado, intenso

    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .relaxado: return "Relaxado"
        case .equilibrado: return "Equilibrado"
        case .intenso: return "Intenso"
        }
    }
}

enum Interest: String, CaseIterable, Codable, Identifiable, Sendable {
    case gastronomia, cultura, natureza
    case vidaNoturna = "vida_noturna"
    case compras, aventura, praia, historia

    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .gastronomia: return "Gastronomia"
        case .cultura: return "Cultura"
        case .natureza: return "Natureza"
        case .vidaNoturna: return "Vida noturna"
        case .compras: return "Compras"
        case .aventura: return "Aventura"
        case .praia: return "Praia"
        case .historia: return "História"
        }
    }

    var iconName: String {
        switch self {
        case .gastronomia: return "fork.knife"
        case .cultura: return "building.columns"
        case .natureza: return "leaf"
        case .vidaNoturna: return "moon.stars"
        case .compras: return "bag"
        case .aventura: return "figure.hiking"
        case .praia: return "beach.umbrella"
        case .historia: return "book.closed"
        }
    }
}

struct TravelPreferences: Equatable, Codable, Sendable {
    var budget: BudgetTier
    var party: PartyType
    var pace: Pace
    var interests: [Interest]
}
