import SwiftUI

struct ArtistDetailView: View {
    let artist: ArtistItem

    @EnvironmentObject private var session: SessionService
    @EnvironmentObject private var player: PlayerService

    @State private var detail: ArtistDetail?
    @State private var tracks: [TrackItem] = []
    @State private var cursor = ""
    @State private var hasMore = false
    @State private var isLoading = true
    @State private var isLoadingMore = false

    var body: some View {
        List {
            Section {
                HStack(spacing: 16) {
                    AsyncImage(url: URL(string: artist.avatar)) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().aspectRatio(contentMode: .fill)
                        default:
                            Circle().fill(Color.gray.opacity(0.2))
                        }
                    }
                    .frame(width: 84, height: 84)
                    .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 6) {
                        Text(artist.name).font(.title3).bold()
                        Text("\(artist.trackCount) 首歌曲 · \(artist.followerCount) 粉丝")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Button {
                            player.setQueue(tracks, startIndex: 0)
                        } label: {
                            Label("播放全部", systemImage: "play.fill").font(.footnote)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(tracks.isEmpty)
                    }
                    Spacer()
                }
                .padding(.vertical, 6)

                if let description = detail?.description, !description.isEmpty {
                    Text(description)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }

            Section("热门歌曲") {
                if isLoading {
                    ProgressView()
                } else if tracks.isEmpty {
                    Text("暂无歌曲").foregroundColor(.secondary)
                } else {
                    ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                        TrackRowView(track: track)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                player.setQueue(tracks, startIndex: index)
                            }
                    }
                    if hasMore {
                        Button {
                            loadMore()
                        } label: {
                            if isLoadingMore {
                                ProgressView()
                            } else {
                                Text("加载更多")
                            }
                        }
                        .disabled(isLoadingMore)
                    }
                }
            }

            if let albums = detail?.albums, !albums.isEmpty {
                Section("专辑") {
                    ForEach(albums) { album in
                        NavigationLink {
                            AlbumDetailView(album: album)
                        } label: {
                            AlbumRowView(album: album)
                        }
                    }
                }
            }
        }
        .navigationTitle(artist.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        isLoading = true
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let loaded = session.artistDetail(artistID: artist.id)
                DispatchQueue.main.async {
                    detail = loaded
                    tracks = loaded?.tracks ?? []
                    cursor = loaded?.tracksCursor ?? ""
                    hasMore = loaded?.tracksHasMore ?? false
                    isLoading = false
                    continuation.resume()
                }
            }
        }
    }

    private func loadMore() {
        guard !isLoadingMore, hasMore else { return }
        isLoadingMore = true
        let currentCursor = cursor
        DispatchQueue.global(qos: .userInitiated).async {
            let page = session.artistTracks(artistID: artist.id, cursor: currentCursor, count: 30)
            DispatchQueue.main.async {
                if let page = page {
                    let known = Set(tracks.map(\.id))
                    tracks.append(contentsOf: page.tracks.filter { !known.contains($0.id) })
                    cursor = page.nextCursor
                    hasMore = page.hasMore
                }
                isLoadingMore = false
            }
        }
    }
}

struct AlbumDetailView: View {
    let album: AlbumItem

    @EnvironmentObject private var session: SessionService
    @EnvironmentObject private var player: PlayerService

    @State private var tracks: [TrackItem] = []
    @State private var isLoading = true

    var body: some View {
        List {
            Section {
                HStack(spacing: 16) {
                    AsyncImage(url: URL(string: album.cover)) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().aspectRatio(contentMode: .fill)
                        default:
                            Rectangle().fill(Color.gray.opacity(0.2))
                        }
                    }
                    .frame(width: 96, height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 6) {
                        Text(album.title).font(.title3).bold()
                        Text(album.artist).font(.caption).foregroundColor(.secondary)
                        Text("\(album.trackCount) 首歌曲")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Button {
                            player.setQueue(tracks, startIndex: 0)
                        } label: {
                            Label("播放全部", systemImage: "play.fill").font(.footnote)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(tracks.isEmpty)
                    }
                    Spacer()
                }
                .padding(.vertical, 6)
            }

            Section {
                if isLoading {
                    ProgressView()
                } else if tracks.isEmpty {
                    Text("暂无曲目").foregroundColor(.secondary)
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
        }
        .navigationTitle(album.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        isLoading = true
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let detail = session.albumDetail(albumID: album.id)
                DispatchQueue.main.async {
                    tracks = detail?.tracks ?? []
                    isLoading = false
                    continuation.resume()
                }
            }
        }
    }
}
