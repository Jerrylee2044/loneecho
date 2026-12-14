import SwiftUI

struct LyricsView: View {
    @EnvironmentObject private var player: PlayerService
    @EnvironmentObject private var session: SessionService

    @State private var lines: [LyricLine] = []
    @State private var isLoading = false
    @State private var failed = false
    @State private var loadedTrackID: String?

    var body: some View {
        Group {
            if player.currentTrack == nil {
                EmptyStateView(icon: "music.note", title: "未在播放", subtitle: "播放歌曲后显示歌词")
            } else if isLoading {
                ProgressView("加载歌词…")
            } else if lines.isEmpty {
                EmptyStateView(
                    icon: failed ? "exclamationmark.bubble" : "text.alignleft",
                    title: failed ? "歌词加载失败" : "暂无歌词",
                    subtitle: failed ? "请检查网络后重试" : "这首歌可能没有提供歌词"
                )
            } else {
                lyricList
            }
        }
        .navigationTitle("歌词")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: player.currentTrack?.id) { await load() }
    }

    private var lyricList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                        Text(line.text.isEmpty ? " " : line.text)
                            .font(index == activeIndex ? .title3.bold() : .body)
                            .foregroundColor(color(for: index))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .id(index)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 180)
            }
            .onChange(of: activeIndex) { newValue in
                guard newValue >= 0 else { return }
                withAnimation(.easeInOut(duration: 0.25)) {
                    proxy.scrollTo(newValue, anchor: .center)
                }
            }
        }
    }

    private var activeIndex: Int {
        guard !lines.isEmpty else { return -1 }
        return lines.lastIndex { $0.startSeconds <= player.position + 0.05 } ?? -1
    }

    private func color(for index: Int) -> Color {
        if index == activeIndex { return .accentColor }
        return index < activeIndex ? .secondary.opacity(0.6) : .secondary
    }

    private func load() async {
        guard let track = player.currentTrack else {
            lines = []
            failed = false
            return
        }
        if loadedTrackID == track.id { return }
        loadedTrackID = track.id
        isLoading = true
        failed = false
        lines = []
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let loaded = session.lyrics(for: track)
                DispatchQueue.main.async {
                    lines = loaded
                    failed = loaded.isEmpty && session.errorMessage != nil
                    isLoading = false
                    continuation.resume()
                }
            }
        }
    }
}
