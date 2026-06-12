import SwiftUI

@main
struct TripSuggestApp: App {
    @State private var container = AppContainer()

    var body: some Scene {
        WindowGroup {
            TripListView(container: container)
        }
    }
}
