import Foundation
import Combine
import MediaPlayer
import UIKit

/// Coordinates the Rust queue, the AVAudioEngine, and system playback surfaces
/// (lock screen, Control Center, CarPlay).
final class PlayerService: ObservableObject {
    static let shared = PlayerService()

    @Published private(set) var currentTrack: TrackItem?
    @Published private(set) var isPlaying = false
    @Published private(set) var position: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var queue: [TrackItem] = []
    @Published private(set) var queueIndex: Int = 0
    @Published private(set) var isBuffering = false
    @Published private(set) var playMode: PlayMode = .listLoop
    @Published var errorMessage: String?

    @Published var volume: Float = 1.0 {
        didSet {
            audio.setVolume(volume)
            UserDefaults.standard.set(Double(volume), forKey: "player.volume")
        }
    }

    private let audio = AudioEngine()
    private let queueFFI = LoneEchoQueue()
    private let session = SessionService.shared
    private let remoteCenter = MPRemoteCommandCenter.shared()
    private var cancellables = Set<AnyCancellable>()
    private var loadGeneration = 0
    private var playedMs: Int64 = 0
    private var lastPositionSample: Double = 0

    private init() {
        if let stored = UserDefaults.standard.object(forKey: "player.volume") as? NSNumber {
            volume = stored.floatValue
        } else {
            volume = 1.0
        }
        audio.setVolume(volume)
        audio.onFinish = { [weak self] in
            self?.handleTrackFinished()
        }

        audio.$isPlaying
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in self?.isPlaying = value }
            .store(in: &cancellables)
        audio.$currentTime
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in
                guard let self = self else { return }
                let delta = value - self.lastPositionSample
                // Ignore seeks and pauses; only count continuous playback.
                if delta > 0 && delta < 3 {
                    self.playedMs += Int64(delta * 1000)
                }
                self.lastPositionSample = value
                self.position = value
            }
            .store(in: &cancellables)
        audio.$duration
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in self?.duration = value }
            .store(in: &cancellables)

        configureRemoteCommands()
        refreshQueue()
    }

    // MARK: - Queue

    func setQueue(_ tracks: [TrackItem], startIndex: Int = 0) {
        guard !tracks.isEmpty else { return }
        let index = min(max(startIndex, 0), tracks.count - 1)
        queueFFI.replace(tracks: tracks, start: UInt32(index))
        refreshQueue()
        if let track = queueFFI.current() {
            playNow(track)
        }
    }

    func appendToQueue(_ tracks: [TrackItem]) {
        guard !tracks.isEmpty else { return }
        queueFFI.append(tracks: tracks)
        refreshQueue()
    }

    func playNow(_ track: TrackItem) {
        flushPlayback()
        currentTrack = track
        duration = Double(track.durationSeconds)
        position = 0
        lastPositionSample = 0
        isBuffering = true
        errorMessage = nil
        loadGeneration += 1
        let generation = loadGeneration
        updateNowPlayingMetadata()

        DispatchQueue.global(qos: .userInitiated).async {
            let path = self.session.downloadTrack(track)

            DispatchQueue.main.async {
                guard generation == self.loadGeneration else { return }
                self.isBuffering = false

                guard let path = path, self.audio.load(filePath: path) else {
                    self.errorMessage = "无法加载音频文件，请检查网络或登录状态"
                    return
                }
                self.audio.setVolume(self.volume)
                self.audio.play()
                self.updateNowPlayingMetadata()
                self.prefetchUpcoming(after: track)
            }
        }
    }

    /// Downloads the next couple of queue tracks in the background so track
    /// changes feel instant (mirrors the desktop prefetch pipeline).
    private func prefetchUpcoming(after track: TrackItem) {
        guard let index = queue.firstIndex(where: { $0.id == track.id }) else { return }
        let upcoming = queue.dropFirst(index + 1).prefix(2)
        for item in upcoming {
            DispatchQueue.global(qos: .utility).async {
                _ = self.session.downloadTrack(item)
            }
        }
    }

    // MARK: - Transport

    func togglePlayPause() {
        if isPlaying {
            audio.pause()
        } else if currentTrack != nil {
            audio.play()
        }
        updateNowPlayingMetadata()
    }

    func next() {
        guard let track = queueFFI.advance() else { return }
        refreshQueue()
        playNow(track)
    }

    func previous() {
        guard let track = queueFFI.rewind() else { return }
        refreshQueue()
        playNow(track)
    }

    func seek(to time: Double) {
        audio.seek(to: time)
        updateNowPlayingMetadata()
    }

    func jump(to index: Int) {
        guard let track = queueFFI.jump(index: UInt32(index)) else { return }
        refreshQueue()
        playNow(track)
    }

    func cyclePlayMode() {
        switch playMode {
        case .listLoop:
            playMode = .repeatOne
        case .repeatOne:
            playMode = .shuffle
        case .shuffle:
            playMode = .listLoop
        }
        queueFFI.setPlayMode(mode: playMode)
    }

    private func handleTrackFinished() {
        flushPlayback()
        if playMode == .repeatOne, let track = currentTrack {
            playNow(track)
        } else {
            next()
        }
    }

    /// Sends the accumulated listening time for the current track to Rust.
    private func flushPlayback() {
        guard let track = currentTrack, playedMs > 0 else {
            playedMs = 0
            return
        }
        let ms = playedMs
        playedMs = 0
        DispatchQueue.global(qos: .utility).async {
            self.session.observePlayback(track: track, playedMs: ms)
        }
    }

    private func refreshQueue() {
        queue = queueFFI.tracks()
        queueIndex = Int(queueFFI.index())
    }

    // MARK: - System integration

    private func configureRemoteCommands() {
        remoteCenter.playCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            if !self.isPlaying { self.togglePlayPause() }
            return .success
        }
        remoteCenter.pauseCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            if self.isPlaying { self.togglePlayPause() }
            return .success
        }
        remoteCenter.togglePlayPauseCommand.addTarget { [weak self] _ in
            self?.togglePlayPause()
            return .success
        }
        remoteCenter.nextTrackCommand.addTarget { [weak self] _ in
            self?.next()
            return .success
        }
        remoteCenter.previousTrackCommand.addTarget { [weak self] _ in
            self?.previous()
            return .success
        }
        remoteCenter.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            self?.seek(to: event.positionTime)
            return .success
        }
        remoteCenter.skipForwardCommand.preferredIntervals = [15]
        remoteCenter.skipForwardCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            self.seek(to: min(self.position + 15, self.duration))
            return .success
        }
        remoteCenter.skipBackwardCommand.preferredIntervals = [15]
        remoteCenter.skipBackwardCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            self.seek(to: max(self.position - 15, 0))
            return .success
        }
    }

    func updateNowPlayingMetadata() {
        guard let track = currentTrack else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: position,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
        ]

        if let url = URL(string: track.cover), !track.cover.isEmpty {
            URLSession.shared.dataTask(with: url) { data, _, _ in
                guard let data = data, let image = UIImage(data: data) else { return }
                let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                DispatchQueue.main.async {
                    var updated = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? info
                    updated[MPMediaItemPropertyArtwork] = artwork
                    MPNowPlayingInfoCenter.default().nowPlayingInfo = updated
                }
            }.resume()
        }

        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    func refreshNowPlayingProgress() {
        guard var info = MPNowPlayingInfoCenter.default().nowPlayingInfo else { return }
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = position
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
