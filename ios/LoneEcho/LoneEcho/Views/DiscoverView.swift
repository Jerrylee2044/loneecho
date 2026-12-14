import SwiftUI

struct DiscoverView: View {
    @EnvironmentObject private var session: SessionService
    @EnvironmentObject private var player: PlayerService

    @State private var scenes: [SceneItem] = []
    @State private var cards: [DiscoverCard] = []
    @State private var feed: [TrackItem] = []
    @State private var hasMore = false
    @State private var isLoading = false
    @State private var isLoadingMore = false
    @State private var loadingSceneID: String?
    @State private var loadingCardID: String?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                if !session.hasSession {
                    EmptyStateView(
                        icon: "person.crop.circle.badge.exclamationmark",
                        title: "尚未登录",
                        subtitle: "前往「设置」填写汽水音乐 Cookie 与签名服务配置"
                    )
                } else {
                    cardsSection
                    feedSection
                    scenesSection
                }
            }
            .padding()
        }
        .navigationTitle("推荐")
        .refreshable { await loadAll() }
        .task { await loadAll() }
    }

    // MARK: - Discover cards

    @ViewBuilder
    private var cardsSection: some View {
        if !cards.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("探索").font(.title3).bold()
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(cards) { card in
                            DiscoverCardView(card: card, isLoading: loadingCardID == card.id)
                                .onTapGesture { open(card) }
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    // MARK: - Recommended feed

    @ViewBuilder
    private var feedSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("推荐流").font(.title3).bold()
                Spacer()
                if !feed.isEmpty {
                    Button {
                        player.setQueue(feed, startIndex: 0)
                    } label: {
                        Label("播放全部", systemImage: "play.fill").font(.footnote)
                    }
                    Button {
                        appendFeed()
                    } label: {
                        Label("换一批", systemImage: "arrow.2.squarepath").font(.footnote)
                    }
                    .disabled(isLoadingMore)
                }
            }

            if isLoading && feed.isEmpty {
                ProgressView("加载推荐…").frame(maxWidth: .infinity).padding(.vertical, 24)
            } else if feed.isEmpty {
                Text("暂无推荐内容，下拉刷新重试")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            } else {
                ForEach(Array(feed.enumerated()), id: \.element.id) { index, track in
                    TrackRowView(track: track)
                        .padding(.vertical, 2)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            player.setQueue(feed, startIndex: index)
                        }
                }
                if hasMore {
                    Button {
                        appendFeed()
                    } label: {
                        if isLoadingMore {
                            ProgressView()
                        } else {
                            Text("加载更多")
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .buttonStyle(.bordered)
                    .disabled(isLoadingMore)
                }
            }
        }
    }

    // MARK: - Listening modes

    @ViewBuilder
    private var scenesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("听歌模式").font(.title3).bold()

            if scenes.isEmpty {
                Text("暂无听歌模式")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            } else {
                ForEach(scenes) { scene in
                    SceneCardView(scene: scene)
                        .overlay(alignment: .trailing) {
                            if loadingSceneID == scene.id {
                                ProgressView().padding(.trailing, 16)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { startScene(scene) }
                }
            }
        }
    }

    // MARK: - Loading

    private func loadAll() async {
        guard session.hasSession else {
            scenes = []
            feed = []
            return
        }
        isLoading = true
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let loadedScenes = session.feedScenes()
                let loadedCards = session.discoverCards()
                let start = session.recommendStart()
                DispatchQueue.main.async {
                    scenes = loadedScenes
                    cards = loadedCards
                    if let start = start {
                        feed = start.tracks
                        hasMore = start.hasMore
                    } else {
                        feed = []
                        hasMore = false
                    }
                    isLoading = false
                    continuation.resume()
                }
            }
        }
    }

    private func appendFeed() {
        guard !isLoadingMore else { return }
        isLoadingMore = true
        DispatchQueue.global(qos: .userInitiated).async {
            let batch = session.recommendAppend()
            DispatchQueue.main.async {
                if let batch = batch {
                    let known = Set(feed.map(\.id))
                    feed.append(contentsOf: batch.tracks.filter { !known.contains($0.id) })
                    hasMore = batch.hasMore
                    player.appendToQueue(batch.tracks)
                }
                isLoadingMore = false
            }
        }
    }

    private func startScene(_ scene: SceneItem) {
        guard loadingSceneID == nil else { return }
        loadingSceneID = scene.id
        DispatchQueue.global(qos: .userInitiated).async {
            let start = session.recommendSceneStart(scene)
            DispatchQueue.main.async {
                loadingSceneID = nil
                if let start = start {
                    player.setQueue(start.tracks, startIndex: 0)
                }
            }
        }
    }

    private func open(_ card: DiscoverCard) {
        guard loadingCardID == nil else { return }
        loadingCardID = card.id
        DispatchQueue.global(qos: .userInitiated).async {
            let tracks: [TrackItem]
            if card.isRadio {
                tracks = session.radioTracks(card: card)
            } else {
                tracks = session.playlistTracks(playlistID: card.playlistId)
            }
            DispatchQueue.main.async {
                loadingCardID = nil
                if !tracks.isEmpty {
                    player.setQueue(tracks, startIndex: 0)
                }
            }
        }
    }
}

struct DiscoverCardView: View {
    let card: DiscoverCard
    let isLoading: Bool

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            AsyncImage(url: URL(string: card.cover)) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().aspectRatio(contentMode: .fill)
                default:
                    Rectangle().fill(Color.gray.opacity(0.25))
                }
            }
            .frame(width: 140, height: 140)
            .clipShape(RoundedRectangle(cornerRadius: 14))

            LinearGradient(
                colors: [.black.opacity(0.55), .clear],
                startPoint: .bottom,
                endPoint: .center
            )
            .clipShape(RoundedRectangle(cornerRadius: 14))

            Text(card.title)
                .font(.footnote.bold())
                .foregroundColor(.white)
                .lineLimit(2)
                .padding(10)

            if isLoading {
                ProgressView()
                    .frame(width: 140, height: 140)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
        .frame(width: 140, height: 140)
    }
}

struct SceneCardView: View {
    let scene: SceneItem

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: scene.cover)) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().aspectRatio(contentMode: .fill)
                default:
                    Rectangle().fill(Color.gray.opacity(0.2))
                        .overlay(
                            Image(systemName: "music.note")
                                .foregroundColor(.secondary)
                        )
                }
            }
            .frame(width: 64, height: 64)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 4) {
                Text(scene.text).font(.headline).lineLimit(2)
                Text(scene.subQueueType.isEmpty ? "听歌模式" : scene.subQueueType)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()
            Image(systemName: "play.circle").font(.title2).foregroundColor(.accentColor)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 44))
                .foregroundColor(.secondary)
            Text(title).font(.headline)
            Text(subtitle)
                .font(.footnote)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
        .padding(.horizontal, 32)
    }
}
