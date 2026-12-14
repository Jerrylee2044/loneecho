import SwiftUI

struct MiniPlayerView: View {
    @EnvironmentObject private var player: PlayerService
    @State private var showFullPlayer = false

    var body: some View {
        if let track = player.currentTrack {
            VStack(spacing: 0) {
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(Color.gray.opacity(0.25)).frame(height: 2)
                        Rectangle().fill(Color.accentColor)
                            .frame(
                                width: geometry.size.width * progressFraction,
                                height: 2
                            )
                    }
                }
                .frame(height: 2)

                HStack(spacing: 12) {
                    AsyncImage(url: URL(string: track.cover)) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().aspectRatio(contentMode: .fill)
                        default:
                            Rectangle().fill(Color.gray.opacity(0.2))
                        }
                    }
                    .frame(width: 40, height: 40)
                    .clipShape(RoundedRectangle(cornerRadius: 6))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title).font(.subheadline).lineLimit(1)
                        Text(track.artist).font(.caption).foregroundColor(.secondary).lineLimit(1)
                    }

                    Spacer()

                    Button {
                        player.togglePlayPause()
                    } label: {
                        Image(systemName: player.isBuffering
                              ? "hourglass"
                              : (player.isPlaying ? "pause.fill" : "play.fill"))
                            .font(.title2)
                    }
                    .disabled(player.isBuffering)

                    Button {
                        player.next()
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.title3)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: .black.opacity(0.12), radius: 8, y: -2)
            .contentShape(Rectangle())
            .onTapGesture { showFullPlayer = true }
            .sheet(isPresented: $showFullPlayer) {
                PlayerView()
                    .environmentObject(player)
                    .environmentObject(SessionService.shared)
            }
        }
    }

    private var progressFraction: Double {
        guard player.duration > 0 else { return 0 }
        return min(max(player.position / player.duration, 0), 1)
    }
}
