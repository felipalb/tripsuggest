import Foundation
import Observation

/// Planner form state + generation orchestration (US1, US3).
@MainActor
@Observable
final class PlannerViewModel {
    enum Phase: Equatable {
        case editing
        case generating
        case failed(message: String)
    }

    // Form state
    var destination: String = ""
    var startDate: Date = Calendar.current.startOfDay(for: .now)
    var endDate: Date = Calendar.current.startOfDay(for: .now)
    var budget: BudgetTier = .moderado
    var party: PartyType = .casal
    var pace: Pace = .equilibrado
    var selectedInterests: Set<Interest> = []

    private(set) var phase: Phase = .editing
    private(set) var result: GeneratedResult?

    let localAIReason: String
    private let generateUseCase: GenerateItineraryUseCase

    init(
        generateUseCase: GenerateItineraryUseCase,
        localAIReason: String
    ) {
        self.generateUseCase = generateUseCase
        self.localAIReason = localAIReason
    }

    // MARK: - Validation (spec FR-001 + edge cases)

    static let maxTripDays = 14

    var validationMessage: String? {
        if destination.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Informe o destino."
        }
        if endDate < startDate {
            return "A data final não pode ser antes da inicial."
        }
        if currentRequest.tripDays > Self.maxTripDays {
            return "Viagens de até \(Self.maxTripDays) dias."
        }
        if selectedInterests.isEmpty {
            return "Escolha pelo menos um interesse."
        }
        return nil
    }

    var canGenerate: Bool { validationMessage == nil && phase != .generating }

    var currentRequest: GenerationRequest {
        GenerationRequest(
            destination: destination.trimmingCharacters(in: .whitespacesAndNewlines),
            startDate: startDate,
            endDate: endDate,
            preferences: TravelPreferences(
                budget: budget,
                party: party,
                pace: pace,
                interests: Interest.allCases.filter(selectedInterests.contains)
            )
        )
    }

    func toggleInterest(_ interest: Interest) {
        if selectedInterests.contains(interest) {
            selectedInterests.remove(interest)
        } else {
            selectedInterests.insert(interest)
        }
    }

    // MARK: - Generation

    func generate() async {
        guard canGenerate else { return }
        phase = .generating
        result = nil
        do {
            result = try await generateUseCase.execute(currentRequest)
            phase = .editing
        } catch {
            phase = .failed(
                message: "Não foi possível gerar o roteiro agora. Verifique sua conexão e tente novamente."
            )
        }
    }

    func dismissError() {
        if case .failed = phase { phase = .editing }
    }

    func clearResult() {
        result = nil
    }
}
