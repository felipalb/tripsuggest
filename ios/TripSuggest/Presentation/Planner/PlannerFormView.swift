import SwiftUI

/// Trip preferences form → generation → navigates to the itinerary (US1).
struct PlannerFormView: View {
    @State private var viewModel: PlannerViewModel
    @State private var showItinerary = false

    private let container: AppContainer
    /// Called after a trip is saved so Home can refresh.
    private let onSaved: () -> Void

    init(container: AppContainer, onSaved: @escaping () -> Void) {
        self.container = container
        self.onSaved = onSaved
        _viewModel = State(
            initialValue: PlannerViewModel(
                generateUseCase: container.generateItinerary,
                localAIReason: container.localAIState().userFacingReason
            )
        )
    }

    var body: some View {
        Form {
            Section("Para onde?") {
                TextField("Destino (cidade, país)", text: $viewModel.destination)
                    .textInputAutocapitalization(.words)
                DatePicker(
                    "Início", selection: $viewModel.startDate, displayedComponents: .date
                )
                DatePicker(
                    "Fim", selection: $viewModel.endDate,
                    in: viewModel.startDate..., displayedComponents: .date
                )
            }

            Section("Estilo de viagem") {
                Picker("Orçamento", selection: $viewModel.budget) {
                    ForEach(BudgetTier.allCases) { Text($0.displayName).tag($0) }
                }
                Picker("Companhia", selection: $viewModel.party) {
                    ForEach(PartyType.allCases) { Text($0.displayName).tag($0) }
                }
                Picker("Ritmo", selection: $viewModel.pace) {
                    ForEach(Pace.allCases) { Text($0.displayName).tag($0) }
                }
            }

            Section("Interesses") {
                FlowChips(
                    interests: Interest.allCases,
                    isSelected: { viewModel.selectedInterests.contains($0) },
                    toggle: { viewModel.toggleInterest($0) }
                )
            }

            Section {
                if let message = viewModel.validationMessage,
                   !viewModel.destination.isEmpty || !viewModel.selectedInterests.isEmpty {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
                Button {
                    Task {
                        await viewModel.generate()
                        if viewModel.result != nil { showItinerary = true }
                    }
                } label: {
                    if viewModel.phase == .generating {
                        HStack(spacing: Theme.Spacing.sm) {
                            ProgressView()
                            Text("Criando seu roteiro…")
                        }
                        .frame(maxWidth: .infinity)
                    } else {
                        Label("Gerar roteiro", systemImage: "sparkles")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(!viewModel.canGenerate)
            } footer: {
                // US3: transparent AI availability.
                Label(viewModel.localAIReason, systemImage: "cpu")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Nova viagem")
        .alert(
            "Falha na geração",
            isPresented: .constant(isFailed),
            actions: {
                Button("Tentar novamente") {
                    viewModel.dismissError()
                    Task {
                        await viewModel.generate()
                        if viewModel.result != nil { showItinerary = true }
                    }
                }
                Button("Cancelar", role: .cancel) { viewModel.dismissError() }
            },
            message: { Text(failureMessage) }
        )
        .navigationDestination(isPresented: $showItinerary) {
            if let result = viewModel.result {
                ItineraryDetailView(
                    container: container,
                    request: viewModel.currentRequest,
                    result: result,
                    onSaved: onSaved
                )
            }
        }
    }

    private var isFailed: Bool {
        if case .failed = viewModel.phase { return true }
        return false
    }

    private var failureMessage: String {
        if case .failed(let message) = viewModel.phase { return message }
        return ""
    }
}

/// Wrapping grid of interest chips.
private struct FlowChips: View {
    let interests: [Interest]
    let isSelected: (Interest) -> Bool
    let toggle: (Interest) -> Void

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: Theme.Spacing.sm)]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: Theme.Spacing.sm) {
            ForEach(interests) { interest in
                SelectableChip(
                    title: interest.displayName,
                    systemImage: interest.iconName,
                    isSelected: isSelected(interest),
                    action: { toggle(interest) }
                )
            }
        }
        .padding(.vertical, Theme.Spacing.xs)
    }
}
