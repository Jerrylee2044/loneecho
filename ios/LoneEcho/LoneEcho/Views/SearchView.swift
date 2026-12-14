import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var session: SessionService
    @EnvironmentObject private var player: PlayerService

    @State private var keyword = ""
    @State private var results: SearchResults?
    @State private var isSearching = false
    @State private var searchTask: DispatchWorkItem?

    var body: some View {
        Group {
            if isSearching {
                ProgressView("搜索中…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let results = results {
                resultList(results)
            } else {
                EmptyStateView(
                    icon: "magnifyingglass",
                    title: "搜索你喜欢的音乐",
                    subtitle: session.hasSession ? "输入关键词开始搜索" : "请先在设置中登录"
                )
            }
        }
        .navigationTitle("搜索")
        .searchable(text: $keyword, prompt: "歌曲、音乐人、专辑")
        .onChange(of: keyword) { newValue in
            scheduleSearch(newValue)
        }
    }

    private func resultList(_ results: SearchResults) -> some View {
        List {
            if !results.tracks.isEmpty {
                Section("歌曲") {
                    ForEach(Array(results.tracks.enumerated()), id: \.element.id) { index, track in
                        TrackRowView(track: track)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                player.setQueue(results.tracks, startIndex: index)
                            }
                    }
                }
            }

            if !results.artists.isEmpty {
                Section("音乐人") {
                    ForEach(results.artists) { artist in
                        NavigationLink {
                            ArtistDetailView(artist: artist)
                        } label: {
                            ArtistRowView(artist: artist)
                        }
                    }
                }
            }

            if !results.albums.isEmpty {
                Section("专辑") {
                    ForEach(results.albums) { album in
                        NavigationLink {
                            AlbumDetailView(album: album)
                        } label: {
                            AlbumRowView(album: album)
                        }
                    }
                }
            }

            if !results.playlists.isEmpty {
                Section("歌单") {
                    ForEach(results.playlists) { playlist in
                        PlaylistRowView(playlist: playlist)
                    }
                }
            }

            if results.tracks.isEmpty && results.artists.isEmpty
                && results.albums.isEmpty && results.playlists.isEmpty {
                Text("未找到相关结果")
                    .foregroundColor(.secondary)
            }
        }
    }

    private func scheduleSearch(_ text: String) {
        searchTask?.cancel()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            results = nil
            isSearching = false
            return
        }
        guard session.hasSession else { return }

        let task = DispatchWorkItem {
            isSearching = true
            DispatchQueue.global(qos: .userInitiated).async {
                let response = session.searchScope(keyword: trimmed, scope: "all")
                DispatchQueue.main.async {
                    results = response
                    isSearching = false
                }
            }
        }
        searchTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: task)
    }
}

struct TrackRowView: View {
    let track: TrackItem

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: track.cover)) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().aspectRatio(contentMode: .fill)
                default:
                    Rectangle().fill(Color.gray.opacity(0.2))
                }
            }
            .frame(width: 44, height: 44)
            .clipShape(RoundedRectangle(cornerRadius: 6))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(track.title).lineLimit(1)
                    if track.vip {
                        Text("VIP")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Color.orange)
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                }
                Text("\(track.artist) · \(track.album)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Text(track.durationLabel)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}

struct ArtistRowView: View {
    let artist: ArtistItem

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: artist.avatar)) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().aspectRatio(contentMode: .fill)
                default:
                    Circle().fill(Color.gray.opacity(0.2))
                }
            }
            .frame(width: 44, height: 44)
            .clipShape(Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(artist.name).lineLimit(1)
                Text("\(artist.trackCount) 首 · \(artist.followerCount) 粉丝")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
    }
}

struct AlbumRowView: View {
    let album: AlbumItem

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: album.cover)) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().aspectRatio(contentMode: .fill)
                default:
                    Rectangle().fill(Color.gray.opacity(0.2))
                }
            }
            .frame(width: 44, height: 44)
            .clipShape(RoundedRectangle(cornerRadius: 6))

            VStack(alignment: .leading, spacing: 3) {
                Text(album.title).lineLimit(1)
                Text("\(album.artist) · \(album.trackCount) 首")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
    }
}
