import SwiftUI

@main
struct SixSevenApp: App {
    @StateObject private var manager = BlockManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(manager)
                .environment(\.layoutDirection, .rightToLeft)
                .task { await manager.refreshAuthorization() }
        }
    }
}
