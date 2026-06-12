import SwiftUI

/// Day-by-day itinerary display with source badge (US1, US3) + save (US2).
struct ItineraryDetailView: View {
    @State private var viewModel: ItineraryDetailViewModel
    private let onSaved: () -> Void

    /// Freshly generated itinerary (savable).
    init(
        container: AppContainer,
        request: GenerationRequest,
        result: GeneratedResult,
        onSaved: @escaping () -> Void
    ) {
        self.onSaved = onSaved
        _viewModel = State(
            initialValue: ItineraryDetailViewModel(
                request: request,
                result: result,
                saveUseCase: container.saveTrip
            )
        )
    }

    /// Persisted trip (read-only).
    init(trip: Trip) {
        self.onSaved = {}
        _viewModel = State(initialValue: ItineraryDetailViewModel(trip: trip))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                header
                ForEach(viewModel.itinerary.days, id: \.dayIndex) { day in
                    DayCard(day: day)
                }
                disclaimer
            }
            .padding(Theme.Spacing.md)
        }
        .background(Theme.Colors.screenBackground)
        .navigationTitle(viewModel.destination)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            if viewModel.saveState != .notApplicable {
                ToolbarItem(placement: .confirmationAction) {
                    saveButton
                }
            }
        }
    }

    private var header: some View {
        HStack {
            SourceBadge(source: viewModel.source)
            Spacer()
            Text("\(viewModel.itinerary.days.count) dia(s)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var saveButton: some View {
        switch viewModel.saveState {
        case .saving:
            ProgressView()
        case .saved:
            Label("Salvo", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .labelStyle(.titleAndIcon)
        default:
            Button {
                Task {
                    await viewModel.save()
                    if viewModel.saveState == .saved { onSaved() }
                }
            } label: {
                Label("Salvar", systemImage: "square.and.arrow.down")
            }
        }
    }

    /// Constitution IV — AI output is a suggestion, not verified fact.
    private var disclaimer: some View {
        Text("Roteiro gerado por IA: confirme horários, preços e disponibilidade antes de ir.")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, Theme.Spacing.sm)
    }
}

private struct DayCard: View {
    let day: ItineraryDay

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text("Dia \(day.dayIndex + 1) — \(day.dateLabel)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(day.theme)
                    .font(.headline)
            }
            ForEach(day.activities, id: \.position) { activity in
                ActivityRow(activity: activity)
            }
        }
        .padding(Theme.Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Theme.Colors.cardBackground,
            in: RoundedRectangle(cornerRadius: Theme.Radius.card)
        )
    }
}

private struct ActivityRow: View {
    let activity: Activity

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.md) {
            Image(systemName: activity.period.iconName)
                .foregroundStyle(Theme.Colors.accent)
                .frame(width: 24)
                .accessibilityLabel(activity.period.displayName)
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(activity.title)
                    .font(.subheadline.weight(.semibold))
                Text(activity.description)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                HStack(spacing: Theme.Spacing.sm) {
                    Label(activity.locationHint, systemImage: "mappin.and.ellipse")
                    Label(activity.costTier.displayName, systemImage: "creditcard")
                }
                .font(.caption2)
                .foregroundStyle(.tertiary)
            }
        }
    }
}
