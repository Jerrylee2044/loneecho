import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var player: PlayerService
    @EnvironmentObject private var session: SessionService

    var body: some View {
        TabView {
            NavigationStack { DiscoverView() }
                .tabItem { Label("推荐", systemImage: "music.note.list") }

            NavigationStack { LibraryView() }
                .tabItem { Label("音乐库", systemImage: "square.stack") }

            NavigationStack { SearchView() }
                .tabItem { Label("搜索", systemImage: "magnifyingglass") }

            NavigationStack { SettingsView() }
                .tabItem { Label("设置", systemImage: "gear") }
        }
        .safeAreaInset(edge: .bottom) {
            if player.currentTrack != nil {
                MiniPlayerView()
                    .padding(.horizontal)
                    .padding(.bottom, 4)
            }
        }
    }
}
