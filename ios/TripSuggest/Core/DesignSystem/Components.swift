import SwiftUI

/// Badge showing where an itinerary was generated (Constitution IV —
/// honest source labeling).
struct SourceBadge: View {
    let source: GenerationSource

    var body: some View {
        Label(source.badgeLabel, systemImage: source.badgeIcon)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, Theme.Spacing.sm)
            .padding(.vertical, Theme.Spacing.xs)
            .background(badgeColor.opacity(0.15), in: Capsule())
            .foregroundStyle(badgeColor)
            .accessibilityLabel(source.badgeLabel)
    }

    private var badgeColor: Color {
        switch source {
        case .onDevice: return Theme.Colors.onDeviceBadge
        case .gemini: return Theme.Colors.cloudBadge
        }
    }
}

/// Selectable chip used for interests in the planner form.
struct SelectableChip: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.subheadline)
                .padding(.horizontal, Theme.Spacing.md)
                .padding(.vertical, Theme.Spacing.sm)
                .background(
                    isSelected ? Theme.Colors.accent.opacity(0.18) : Theme.Colors.cardBackground,
                    in: RoundedRectangle(cornerRadius: Theme.Radius.chip)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.chip)
                        .strokeBorder(
                            isSelected ? Theme.Colors.accent : Color.clear, lineWidth: 1.5
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// Full-screen retryable error state (the only legitimate dead end — spec
/// edge case "backend unreachable AND local unavailable").
struct ErrorStateView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: Theme.Spacing.md) {
            Image(systemName: "wifi.exclamationmark")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Tentar novamente", action: retry)
                .buttonStyle(.borderedProminent)
        }
        .padding(Theme.Spacing.xl)
    }
}
