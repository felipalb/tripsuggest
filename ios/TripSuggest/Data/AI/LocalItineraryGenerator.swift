import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

enum LocalGenerationError: Error {
    case unavailable
    case wrongDayCount(expected: Int, got: Int)
}

/// On-device generation via Apple Foundation Models. Conforms to the Domain
/// seam; everything FoundationModels-specific is gated so the iOS 17 baseline
/// build never sees the SDK (Constitution I).
struct LocalItineraryGenerator: ItineraryGenerating {

    func generate(_ request: GenerationRequest) async throws -> Itinerary {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            return try await FoundationModelsEngine.generate(request)
        }
        #endif
        throw LocalGenerationError.unavailable
    }
}

#if canImport(FoundationModels)

@available(iOS 26.0, *)
private enum FoundationModelsEngine {

    @Generable
    struct GenActivity {
        @Guide(description: "Período do dia", .anyOf(["manha", "tarde", "noite"]))
        var period: String
        @Guide(description: "Nome curto da atividade (máx. 80 caracteres)")
        var title: String
        @Guide(description: "Descrição como sugestão a confirmar, sem preços exatos nem endereços precisos (máx. 280 caracteres)")
        var description: String
        @Guide(description: "Bairro ou região real e conhecida do destino")
        var locationHint: String
        @Guide(description: "Custo relativo", .anyOf(["gratuito", "barato", "medio", "caro"]))
        var costTier: String
    }

    @Generable
    struct GenDay {
        @Guide(description: "Tema do dia em poucas palavras")
        var theme: String
        @Guide(description: "2 a 4 atividades distribuídas entre manhã, tarde e noite", .count(3))
        var activities: [GenActivity]
    }

    @Generable
    struct GenItinerary {
        @Guide(description: "Um item por dia da viagem, na ordem")
        var days: [GenDay]
    }

    static func generate(_ request: GenerationRequest) async throws -> Itinerary {
        let p = request.preferences
        let instructions = """
        Você é um planejador de viagens experiente. Crie roteiros dia a dia \
        personalizados em português do Brasil. Descrições são sugestões a \
        confirmar: nunca invente preços exatos, endereços precisos ou garantias \
        de reserva. Bairros citados devem ser reais e conhecidos do destino.
        """
        let prompt = """
        Destino: \(request.destination)
        Dias de viagem: \(request.tripDays)
        Orçamento: \(p.budget.rawValue)
        Companhia: \(p.party.rawValue)
        Ritmo: \(p.pace.rawValue)
        Interesses: \(p.interests.map(\.rawValue).joined(separator: ", "))

        Gere exatamente \(request.tripDays) dia(s) de roteiro.
        """

        let session = LanguageModelSession(instructions: instructions)
        let response = try await session.respond(to: prompt, generating: GenItinerary.self)

        return try map(response.content, request: request)
    }

    /// Maps the @Generable output into the Domain entity. Date labels are
    /// computed locally (deterministic) instead of asking the model — saves
    /// tokens and guarantees correct dates.
    static func map(_ generated: GenItinerary, request: GenerationRequest) throws -> Itinerary {
        var days = generated.days
        if days.count > request.tripDays {
            days = Array(days.prefix(request.tripDays))
        }
        guard days.count == request.tripDays else {
            throw LocalGenerationError.wrongDayCount(
                expected: request.tripDays, got: days.count
            )
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.dateFormat = "EEE, d MMM"
        let calendar = Calendar(identifier: .gregorian)

        return Itinerary(
            days: days.enumerated().map { index, day in
                let date = calendar.date(
                    byAdding: .day, value: index,
                    to: calendar.startOfDay(for: request.startDate)
                ) ?? request.startDate
                return ItineraryDay(
                    dayIndex: index,
                    dateLabel: formatter.string(from: date),
                    theme: day.theme,
                    activities: day.activities.enumerated().map { position, activity in
                        Activity(
                            position: position,
                            period: Period(rawValue: activity.period) ?? .tarde,
                            title: activity.title,
                            description: activity.description,
                            locationHint: activity.locationHint,
                            costTier: CostTier(rawValue: activity.costTier) ?? .medio
                        )
                    }
                )
            }
        )
    }
}
#endif
