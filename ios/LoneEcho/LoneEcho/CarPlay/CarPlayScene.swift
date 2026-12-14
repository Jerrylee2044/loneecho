import CarPlay
import Combine
import UIKit

/// CarPlay entry point. Declared in Info.plist under
/// `CPTemplateApplicationSceneSessionRoleApplication`.
final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    private var interfaceController: CPInterfaceController?
    private var cancellables = Set<AnyCancellable>()

    private var likedTracks: [TrackItem] = []
    private var playlists: [PlaylistItem] = []
    private var isLibraryLoading = false

    // MARK: - Scene lifecycle

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didConnect interfaceController: CPInterfaceController
    ) {
        self.interfaceController = interfaceController
        interfaceController.setRootTemplate(makeRootTemplate(), animated: false)
        configureNowPlayingButtons()
        observePlayer()
        loadLibrary()
    }

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didDisconnectInterfaceController interfaceController: CPInterfaceController
    ) {
        cancellables.removeAll()
        self.interfaceController = nil
    }

    // MARK: - Player observation

    private func observePlayer() {
        let player = PlayerService.shared
        Publishers.CombineLatest(player.$queue, player.$currentTrack)
            .map { pair -> String in
                let ids = pair.0.map(\.id).joined(separator: ",")
                return "\(ids)|\(pair.1?.id ?? "")"
            }
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self = self, let controller = self.interfaceController else { return }
                controller.setRootTemplate(self.makeRootTemplate(), animated: false)
            }
            .store(in: &cancellables)
    }

    // MARK: - Library

    private func loadLibrary() {
        guard !isLibraryLoading else { return }
        isLibraryLoading = true
        DispatchQueue.global(qos: .userInitiated).async {
            let liked = SessionService.shared.likedSongs()
            let lists = SessionService.shared.userPlaylists()
            DispatchQueue.main.async {
                self.likedTracks = liked
                self.playlists = lists
                self.isLibraryLoading = false
                self.interfaceController?.setRootTemplate(self.makeRootTemplate(), animated: false)
            }
        }
    }

    // MARK: - Templates

    private func makeRootTemplate() -> CPListTemplate {
        let player = PlayerService.shared
        var sections: [CPListSection] = []

        if let current = player.currentTrack {
            let item = CPListItem(
                text: current.title,
                detailText: "正在播放 · \(current.artist)"
            )
            decorate(item, coverURL: current.cover)
            item.handler = { [weak self] _, completion in
                self?.pushNowPlaying()
                completion()
            }
            sections.append(CPListSection(items: [item], header: "正在播放", sectionIndexTitle: nil))
        }

        if !player.queue.isEmpty {
            let items = player.queue.enumerated().prefix(50).map { index, track -> CPListItem in
                let item = CPListItem(text: track.title, detailText: track.artist)
                decorate(item, coverURL: track.cover)
                item.handler = { [weak self] _, completion in
                    PlayerService.shared.jump(to: index)
                    self?.pushNowPlaying()
                    completion()
                }
                return item
            }
            sections.append(CPListSection(items: items, header: "播放队列", sectionIndexTitle: nil))
        }

        if !likedTracks.isEmpty {
            let liked = likedTracks
            let items = liked.enumerated().prefix(15).map { index, track -> CPListItem in
                let item = CPListItem(text: track.title, detailText: track.artist)
                decorate(item, coverURL: track.cover)
                item.handler = { [weak self] _, completion in
                    PlayerService.shared.setQueue(liked, startIndex: index)
                    self?.pushNowPlaying()
                    completion()
                }
                return item
            }
            sections.append(CPListSection(items: items, header: "我喜欢的音乐", sectionIndexTitle: nil))
        }

        if !playlists.isEmpty {
            let items = playlists.prefix(15).map { playlist -> CPListItem in
                let item = CPListItem(text: playlist.title, detailText: "\(playlist.trackCount) 首")
                decorate(item, coverURL: playlist.cover)
                item.handler = { [weak self] _, completion in
                    self?.play(playlist: playlist)
                    completion()
                }
                return item
            }
            sections.append(CPListSection(items: items, header: "我的歌单", sectionIndexTitle: nil))
        }

        if sections.isEmpty {
            let hint = CPListItem(
                text: isLibraryLoading ? "正在加载音乐库…" : "打开手机 App 开始播放",
                detailText: nil
            )
            sections.append(CPListSection(items: [hint]))
        }

        return CPListTemplate(title: "LoneEcho", sections: sections)
    }

    private func play(playlist: PlaylistItem) {
        DispatchQueue.global(qos: .userInitiated).async {
            let tracks = SessionService.shared.playlistTracks(playlistID: playlist.id)
            DispatchQueue.main.async {
                guard !tracks.isEmpty else { return }
                PlayerService.shared.setQueue(tracks, startIndex: 0)
                self.pushNowPlaying()
            }
        }
    }

    private func configureNowPlayingButtons() {
        let player = PlayerService.shared
        let shuffle = CPNowPlayingShuffleButton { _ in
            player.cyclePlayMode()
        }
        let repeatButton = CPNowPlayingRepeatButton { _ in
            player.cyclePlayMode()
        }
        CPNowPlayingTemplate.shared.updateNowPlayingButtons([shuffle, repeatButton])
    }

    private func pushNowPlaying() {
        interfaceController?.pushTemplate(CPNowPlayingTemplate.shared, animated: true)
    }

    private func decorate(_ item: CPListItem, coverURL: String) {
        guard let url = URL(string: coverURL), !coverURL.isEmpty else { return }
        URLSession.shared.dataTask(with: url) { data, _, _ in
            guard let data = data, let image = UIImage(data: data) else { return }
            DispatchQueue.main.async {
                item.setImage(image)
            }
        }.resume()
    }
}
