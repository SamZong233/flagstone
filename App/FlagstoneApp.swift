import SwiftUI

@main
struct FlagstoneApp: App {
    @StateObject private var state = FlagState(backend: DeviceGate.makeBackend())

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
        }
    }
}
