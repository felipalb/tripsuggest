import Foundation

/// Composition root — the only place where Data implementations are bound to
/// Domain seams (Constitution II: DI here, no singletons reached from Views).
@MainActor
final class AppContainer {
    let generateItinerary: GenerateItineraryUseCase
    let saveTrip: SaveTripUseCase
    let fetchTrips: FetchTripsUseCase
    let deleteTrip: DeleteTripUseCase

    /// Availability probe surfaced to the planner UI (US3).
    let localAIState: () -> LocalAIAvailability.State

    init() {
        let client = APIClient(
            baseURL: AppConfig.apiBaseURL,
            deviceID: DeviceIdentity.current()
        )
        let repository = RemoteTripRepository(client: client)

        self.generateItinerary = GenerateItineraryUseCase(
            localGenerator: LocalItineraryGenerator(),
            remoteGenerator: RemoteItineraryGenerator(client: client),
            routePolicy: ItineraryRouter()
        )
        self.saveTrip = SaveTripUseCase(repository: repository)
        self.fetchTrips = FetchTripsUseCase(repository: repository)
        self.deleteTrip = DeleteTripUseCase(repository: repository)
        self.localAIState = { LocalAIAvailability.current() }
    }
}
