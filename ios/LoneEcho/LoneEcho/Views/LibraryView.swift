import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var session: SessionService
    @EnvironmentObject private var player: PlayerService

    @State private var playlists: [PlaylistItem] = []
    @State private var isLoading = false
    @State private var showingCreate = false
    @State private var newPlaylistName = ""
    @State private var isCreating = false

    var body: some View {
        List {
            Section {
                NavigationLink {
                    LikedSongsView()
                } label: {
                    Label("我喜欢的音乐", systemImage: "heart.fill")
                        .foregroundColor(.pink)
                }
            }

            Section("我的歌单") {
                if isLoading {
                    ProgressView()
                } else if playlists.isEmpty {
                    Text(session.hasSession ? "暂无歌单" : "登录后显示你的歌单")
                        .foregroundColor(.secondary)
                } else {
                    ForEach(playlists) { playlist in
                        NavigationLink {
                            PlaylistDetailView(playlist: playlist)
                        } label: {
                            PlaylistRowView(playlist: playlist)
                        }
                        .swipeActions(edge: .trailing) {
                            if !Self.isProtectedPlaylist(playlist) {
                                Button(role: .destructive) {
                                    delete(playlist)
                                } label: {
                                    Label("删除", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("音乐库")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    newPlaylistName = ""
                    showingCreate = true
                } label: {
                    Image(systemName: "plus")
                }
                .disabled(!session.hasSession)
            }
        }
        .sheet(isPresented: $showingCreate) {
            NavigationStack {
                Form {
                    Section("歌单名称") {
                        TextField("例如：通勤路上", text: $newPlaylistName)
                    }
                }
                .navigationTitle("新建歌单")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("取消") { showingCreate = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("创建") { createPlaylist() }
                            .disabled(newPlaylistName.trimmingCharacters(in: .whitespaces).isEmpty || isCreating)
                    }
                }
                .overlay {
                    if isCreating {
                        ProgressView().padding().background(.regularMaterial)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
            .presentationDetents([.medium])
        }
        .refreshable { await load() }
        .task { await load() }
    }

    private static func isProtectedPlaylist(_ playlist: PlaylistItem) -> Bool {
        playlist.title.contains("喜欢") || playlist.title.contains("收藏")
    }

    private func createPlaylist() {
        let name = newPlaylistName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        isCreating = true
        DispatchQueue.global(qos: .userInitiated).async {
            let id = session.createPlaylist(name: name, isPrivate: false, trackIDs: [])
            DispatchQueue.main.async {
                isCreating = false
                if id != nil {
                    showingCreate = false
                    Task { await load() }
                }
            }
        }
    }

    private func delete(_ playlist: PlaylistItem) {
        DispatchQueue.global(qos: .userInitiated).async {
            let ok = session.deletePlaylist(playlistID: playlist.id)
            DispatchQueue.main.async {
                if ok {
                    playlists.removeAll { $0.id == playlist.id }
                }
            }
        }
    }

    private func load() async {
        guard session.hasSession else {
            playlists = []
            return
        }
        isLoading = true
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let result = session.userPlaylists()
                DispatchQueue.main.async {
                    playlists = result
                    isLoading = false
                    continuation.resume()
                }
            }
        }
    }
}

struct PlaylistRowView: View {
    let playlist: PlaylistItem

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: playlist.cover)) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().aspectRatio(contentMode: .fill)
                default:
                    Rectangle().fill(Color.gray.opacity(0.2))
                }
            }
            .frame(width: 48, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                Text(playlist.title).lineLimit(1)
                Text("\(playlist.trackCount) 首")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

struct PlaylistDetailView: View {
    let playlist: PlaylistItem

    @EnvironmentObject private var session: SessionService
    @EnvironmentObject private var player: PlayerService

    @State private var tracks: [TrackItem] = []
    @State private var isLoading = false

    var body: some View {
        List {
            Section {
                HStack(spacing: 16) {
                    AsyncImage(url: URL(string: playlist.cover)) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().aspectRatio(contentMode: .fill)
                        default:
                            Rectangle().fill(Color.gray.opacity(0.2))
                        }
                    }
                    .frame(width: 96, height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 8) {
                        Text(playlist.title).font(.title3).bold()
                        Text("\(playlist.trackCount) 首歌曲")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        if !playlist.creator.isEmpty {
                            Text("by \(playlist.creator)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Button {
                            player.setQueue(tracks, startIndex: 0)
                        } label: {
                            Label("播放全部", systemImage: "play.fill")
                                .font(.footnote)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(tracks.isEmpty)
                    }
                    Spacer()
                }
                .padding(.vertical, 8)
            }

            Section {
                if isLoading {
                    ProgressView()
                } else {
                    ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                        TrackRowView(track: track)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                player.setQueue(tracks, startIndex: index)
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    remove(track)
                                } label: {
                                    Label("移除", systemImage: "minus.circle")
                                }
                            }
                    }
                }
            }
        }
        .navigationTitle(playlist.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        isLoading = true
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let result = session.playlistTracks(playlistID: playlist.id)
                DispatchQueue.main.async {
                    tracks = result
                    isLoading = false
                    continuation.resume()
                }
            }
        }
    }

    private func remove(_ track: TrackItem) {
        DispatchQueue.global(qos: .userInitiated).async {
            let ok = session.removeTracks(playlistID: playlist.id, trackIDs: [track.id])
            DispatchQueue.main.async {
                if ok {
                    tracks.removeAll { $0.id == track.id }
                }
            }
        }
    }
}

struct LikedSongsView: View {
    @EnvironmentObject private var session: SessionService
    @EnvironmentObject private var player: PlayerService

    @State private var tracks: [TrackItem] = []
    @State private var isLoading = false

    var body: some View {
        List {
            if isLoading {
                ProgressView()
            } else if tracks.isEmpty {
                Text("暂无喜欢的音乐").foregroundColor(.secondary)
            } else {
                ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                    TrackRowView(track: track)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            player.setQueue(tracks, startIndex: index)
                        }
                }
            }
        }
        .navigationTitle("我喜欢的音乐")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        guard session.hasSession else { return }
        isLoading = true
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let result = session.likedSongs()
                DispatchQueue.main.async {
                    tracks = result
                    isLoading = false
                    continuation.resume()
                }
            }
        }
    }
}
