import SwiftUI

@main
struct LoneEchoApp: App {
    @StateObject private var player = PlayerService.shared
    @StateObject private var session = SessionService.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(player)
                .environmentObject(session)
        }
    }
}
