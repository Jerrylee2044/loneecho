import SwiftUI

struct PlayerView: View {
    @EnvironmentObject private var player: PlayerService
    @EnvironmentObject private var session: SessionService
    @Environment(\.dismiss) private var dismiss

    @State private var dragPosition: Double?
    @State private var isLiked = false
    @State private var showLyrics = false
    @State private var showAddToPlaylist = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer(minLength: 8)

                AsyncImage(url: URL(string: player.currentTrack?.cover ?? "")) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().aspectRatio(contentMode: .fit)
                    default:
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color.gray.opacity(0.2))
                            .overlay(
                                Image(systemName: "music.note")
                                    .font(.system(size: 48))
                                    .foregroundColor(.secondary)
                            )
                    }
                }
                .frame(maxWidth: 320, maxHeight: 320)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .shadow(radius: 12)

                VStack(spacing: 6) {
                    HStack(spacing: 8) {
                        Text(player.currentTrack?.title ?? "未在播放")
                            .font(.title3).bold()
                            .lineLimit(1)
                        if player.currentTrack != nil {
                            Button {
                                toggleLiked()
                            } label: {
                                Image(systemName: isLiked ? "heart.fill" : "heart")
                                    .foregroundColor(isLiked ? .pink : .secondary)
                            }
                        }
                    }
                    Text(player.currentTrack?.artist ?? "")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }

                VStack(spacing: 8) {
                    Slider(
                        value: Binding(
                            get: { dragPosition ?? player.position },
                            set: { dragPosition = $0 }
                        ),
                        in: 0...max(player.duration, 0.01),
                        onEditingChanged: { editing in
                            if !editing, let target = dragPosition {
                                player.seek(to: target)
                                dragPosition = nil
                            }
                        }
                    )
                    HStack {
                        Text(timeLabel(dragPosition ?? player.position))
                        Spacer()
                        Text(timeLabel(player.duration))
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)
                }

                HStack(spacing: 36) {
                    Button {
                        player.cyclePlayMode()
                    } label: {
                        Image(systemName: modeIcon)
                            .font(.title3)
                    }

                    Button {
                        player.previous()
                    } label: {
                        Image(systemName: "backward.fill").font(.title)
                    }

                    Button {
                        player.togglePlayPause()
                    } label: {
                        Image(systemName: player.isBuffering
                              ? "hourglass"
                              : (player.isPlaying ? "pause.circle.fill" : "play.circle.fill"))
                            .font(.system(size: 64))
                    }
                    .disabled(player.isBuffering)

                    Button {
                        player.next()
                    } label: {
                        Image(systemName: "forward.fill").font(.title)
                    }

                    Button {
                        player.volume = player.volume > 0 ? 0 : 1
                    } label: {
                        Image(systemName: player.volume > 0 ? "speaker.wave.2.fill" : "speaker.slash.fill")
                            .font(.title3)
                    }
                }

                if let error = player.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundColor(.red)
                        .padding(.horizontal)
                }

                Spacer(minLength: 8)
            }
            .padding(.horizontal, 24)
            .navigationTitle("正在播放")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.down")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button {
                            showLyrics = true
                        } label: {
                            Label("歌词", systemImage: "text.alignleft")
                        }
                        Button {
                            showAddToPlaylist = true
                        } label: {
                            Label("添加到歌单", systemImage: "text.badge.plus")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .disabled(player.currentTrack == nil)
                }
            }
            .sheet(isPresented: $showLyrics) {
                NavigationStack {
                    LyricsView()
                        .environmentObject(player)
                        .environmentObject(session)
                }
            }
            .sheet(isPresented: $showAddToPlaylist) {
                if let track = player.currentTrack {
                    AddToPlaylistView(track: track)
                        .environmentObject(session)
                }
            }
            .task(id: player.currentTrack?.id) {
                await refreshLiked()
            }
        }
    }

    private func toggleLiked() {
        guard let track = player.currentTrack else { return }
        let target = !isLiked
        isLiked = target
        DispatchQueue.global(qos: .userInitiated).async {
            let ok = session.setLiked(trackID: track.id, liked: target)
            DispatchQueue.main.async {
                if !ok {
                    isLiked = !target
                }
            }
        }
    }

    private func refreshLiked() async {
        guard let track = player.currentTrack else {
            isLiked = false
            return
        }
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let ids = session.likedTrackIDs()
                DispatchQueue.main.async {
                    isLiked = ids.contains(track.id)
                    continuation.resume()
                }
            }
        }
    }

    private var modeIcon: String {
        switch player.playMode {
        case .listLoop: return "repeat"
        case .repeatOne: return "repeat.1"
        case .shuffle: return "shuffle"
        }
    }

    private func timeLabel(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "--:--" }
        let total = Int(seconds)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
