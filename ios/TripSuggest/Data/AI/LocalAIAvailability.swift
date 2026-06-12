import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

/// Reports whether the device can run the on-device LLM (Apple Intelligence,
/// iOS 26+). Centralizes the availability check so callers never reach for
/// `FoundationModels` symbols directly — keeping iOS 17 baseline builds clean.
/// Ported from TheHighers `Services/LocalAIAvailability.swift`.
enum LocalAIAvailability {

    enum State: Equatable, Sendable {
        case available
        case deviceNotEligible
        case appleIntelligenceDisabled
        case modelNotReady
        case osTooOld
        case sdkUnavailable

        var isReady: Bool {
            if case .available = self { return true }
            return false
        }

        var userFacingReason: String {
            switch self {
            case .available: return "IA no dispositivo disponível"
            case .deviceNotEligible: return "Este iPhone não suporta Apple Intelligence"
            case .appleIntelligenceDisabled: return "Apple Intelligence está desativada nos Ajustes"
            case .modelNotReady: return "Modelo on-device ainda sendo preparado"
            case .osTooOld: return "Requer iOS 26 ou superior — usando nuvem"
            case .sdkUnavailable: return "SDK Foundation Models indisponível neste build"
            }
        }
    }

    static func current() -> State {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            return FoundationModelsProbe.current()
        }
        return .osTooOld
        #else
        return .sdkUnavailable
        #endif
    }

    static var isReady: Bool { current().isReady }
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
private enum FoundationModelsProbe {
    static func current() -> LocalAIAvailability.State {
        let model = SystemLanguageModel.default
        switch model.availability {
        case .available:
            return .available
        case .unavailable(let reason):
            switch reason {
            case .deviceNotEligible: return .deviceNotEligible
            case .appleIntelligenceNotEnabled: return .appleIntelligenceDisabled
            case .modelNotReady: return .modelNotReady
            @unknown default: return .modelNotReady
            }
        @unknown default:
            return .modelNotReady
        }
    }
}
#endif
