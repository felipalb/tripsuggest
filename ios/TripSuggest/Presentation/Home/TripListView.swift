import SwiftUI

/// Root screen: saved trips + entry point to the planner (US2).
struct TripListView: View {
    @State private var viewModel: TripListViewModel
    private let container: AppContainer

    init(container: AppContainer) {
        self.container = container
        _viewModel = State(
            initialValue: TripListViewModel(
                fetchUseCase: container.fetchTrips,
                deleteUseCase: container.deleteTrip
            )
        )
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("TripSuggest")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        NavigationLink {
                            PlannerFormView(container: container) {
                                Task { await viewModel.load() }
                            }
                        } label: {
                            Label("Nova viagem", systemImage: "plus")
                        }
                    }
                }
        }
        .task { await viewModel.load() }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .loading:
            ProgressView("Carregando viagens…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            ErrorStateView(message: message) {
                Task { await viewModel.load() }
            }
        case .loaded where viewModel.trips.isEmpty:
            emptyState
        case .loaded:
            tripList
        }
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "Nenhuma viagem ainda",
            systemImage: "airplane.departure",
            description: Text("Toque em + para planejar sua primeira viagem com IA.")
        )
    }

    private var tripList: some View {
        List {
            ForEach(viewModel.trips) { trip in
                NavigationLink {
                    SavedTripLoaderView(tripID: trip.id, viewModel: viewModel)
                } label: {
                    TripRow(trip: trip)
                }
            }
            .onDelete { indexSet in
                let ids = indexSet.map { viewModel.trips[$0].id }
                Task {
                    for id in ids { await viewModel.delete(id: id) }
                }
            }
        }
        .refreshable { await viewModel.load() }
    }
}

private struct TripRow: View {
    let trip: TripSummary

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(trip.destination)
                .font(.headline)
            HStack(spacing: Theme.Spacing.sm) {
                Text(Self.rangeText(trip))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                SourceBadge(source: trip.source)
            }
        }
        .padding(.vertical, Theme.Spacing.xs)
    }

    private static func rangeText(_ trip: TripSummary) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.dateFormat = "d MMM"
        return "\(formatter.string(from: trip.startDate)) – \(formatter.string(from: trip.endDate)) · \(trip.dayCount) dia(s)"
    }
}

/// Loads the full trip lazily when a row is tapped.
private struct SavedTripLoaderView: View {
    let tripID: String
    let viewModel: TripListViewModel

    @State private var trip: Trip?
    @State private var failed = false

    var body: some View {
        Group {
            if let trip {
                ItineraryDetailView(trip: trip)
            } else if failed {
                ErrorStateView(message: "Não foi possível abrir esta viagem.") {
                    failed = false
                    Task { await load() }
                }
            } else {
                ProgressView()
            }
        }
        .task { await load() }
    }

    private func load() async {
        do {
            trip = try await viewModel.loadTrip(id: tripID)
        } catch {
            failed = true
        }
    }
}
