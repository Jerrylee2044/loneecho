import Foundation
import Combine

struct SessionConfig: Codable {
    var cookie: String
    var signerURL: String
    var signerToken: String
    var deviceID: String
    var iid: String
    var fp: String
    var quality: String
}

/// Owns the Rust `LoneEchoSession` and exposes it to SwiftUI.
final class SessionService: ObservableObject {
    static let shared = SessionService()

    @Published private(set) var isLoggedIn = false
    @Published private(set) var accountInfo: AccountInfo?
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    private var session: LoneEchoSession?
    private let configKey = "loneecho.session.config"

    private init() {
        restoreSession()
    }

    var hasSession: Bool { session != nil }

    // MARK: - Auth

    func login(
        cookie: String,
        signerURL: String,
        signerToken: String,
        deviceID: String,
        iid: String,
        fp: String,
        quality: String,
        completion: (() -> Void)? = nil
    ) {
        isLoading = true
        errorMessage = nil

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let newSession = LoneEchoSession(
                    cookie: cookie,
                    signerUrl: signerURL,
                    signerToken: signerToken,
                    deviceId: deviceID,
                    iid: iid,
                    fp: fp,
                    quality: quality
                )
                let account = try newSession.fetchAccount()

                DispatchQueue.main.async {
                    self.session = newSession
                    self.accountInfo = account
                    self.isLoggedIn = true
                    self.isLoading = false
                    let config = SessionConfig(
                        cookie: cookie,
                        signerURL: signerURL,
                        signerToken: signerToken,
                        deviceID: deviceID,
                        iid: iid,
                        fp: fp,
                        quality: quality
                    )
                    KeychainStore.save(config, forKey: self.configKey)
                    completion?()
                }
            } catch {
                DispatchQueue.main.async {
                    self.errorMessage = error.localizedDescription
                    self.isLoading = false
                    completion?()
                }
            }
        }
    }

    func logout() {
        session = nil
        accountInfo = nil
        isLoggedIn = false
        errorMessage = nil
        KeychainStore.delete(forKey: configKey)
    }

    private func restoreSession() {
        guard let config = KeychainStore.load(SessionConfig.self, forKey: configKey) else { return }
        let restored = LoneEchoSession(
            cookie: config.cookie,
            signerUrl: config.signerURL,
            signerToken: config.signerToken,
            deviceId: config.deviceID,
            iid: config.iid,
            fp: config.fp,
            quality: config.quality
        )
        session = restored
        isLoggedIn = true

        DispatchQueue.global(qos: .utility).async {
            let account = try? restored.fetchAccount()
            DispatchQueue.main.async {
                self.accountInfo = account
            }
        }
    }

    // MARK: - Library

    func search(_ keyword: String) -> [TrackItem] {
        guard let session = session else { return [] }
        do {
            return try session.search(keyword: keyword)
        } catch {
            publish(error)
            return []
        }
    }

    func searchScope(keyword: String, scope: String) -> SearchResults {
        guard let session = session else {
            return SearchResults(keyword: keyword, tracks: [], artists: [], albums: [], playlists: [])
        }
        do {
            return try session.searchScope(keyword: keyword, scope: scope)
        } catch {
            publish(error)
            return SearchResults(keyword: keyword, tracks: [], artists: [], albums: [], playlists: [])
        }
    }

    func userPlaylists() -> [PlaylistItem] {
        guard let session = session else { return [] }
        do {
            return try session.userPlaylists()
        } catch {
            publish(error)
            return []
        }
    }

    func playlistTracks(playlistID: String) -> [TrackItem] {
        guard let session = session else { return [] }
        do {
            return try session.playlistTracks(playlistId: playlistID)
        } catch {
            publish(error)
            return []
        }
    }

    func likedSongs() -> [TrackItem] {
        guard let session = session else { return [] }
        do {
            return try session.likedSongs()
        } catch {
            publish(error)
            return []
        }
    }

    func feedScenes() -> [SceneItem] {
        guard let session = session else { return [] }
        do {
            return try session.feedScenes()
        } catch {
            publish(error)
            return []
        }
    }

    // MARK: - Playback support

    /// Downloads (and decrypts) a track, returning the local file path.
    func downloadTrack(_ track: TrackItem) -> String? {
        guard let session = session else { return nil }
        do {
            return try session.downloadTrack(track: track)
        } catch {
            publish(error)
            return nil
        }
    }

    /// Reports actual listening time; feeds `played_media` in later requests.
    func observePlayback(track: TrackItem, playedMs: Int64) {
        session?.observePlayback(track: track, playedMs: playedMs)
    }

    // MARK: - Quality

    var currentQuality: String {
        KeychainStore.load(SessionConfig.self, forKey: configKey)?.quality ?? "auto"
    }

    func setQuality(_ quality: String) -> Bool {
        guard let session = session else { return false }
        do {
            try session.setQuality(quality: quality)
            if var config = KeychainStore.load(SessionConfig.self, forKey: configKey) {
                config.quality = quality
                KeychainStore.save(config, forKey: configKey)
            }
            return true
        } catch {
            publish(error)
            return false
        }
    }

    // MARK: - Playlist editing

    func createPlaylist(name: String, isPrivate: Bool, trackIDs: [String]) -> String? {
        guard let session = session else { return nil }
        do {
            return try session.createPlaylist(name: name, isPrivate: isPrivate, trackIds: trackIDs)
        } catch {
            publish(error)
            return nil
        }
    }

    func addTracks(playlistID: String, trackIDs: [String]) -> Bool {
        guard let session = session else { return false }
        do {
            try session.addTracksToPlaylist(playlistId: playlistID, trackIds: trackIDs)
            return true
        } catch {
            publish(error)
            return false
        }
    }

    func removeTracks(playlistID: String, trackIDs: [String]) -> Bool {
        guard let session = session else { return false }
        do {
            try session.removeTracksFromPlaylist(playlistId: playlistID, trackIds: trackIDs)
            return true
        } catch {
            publish(error)
            return false
        }
    }

    func deletePlaylist(playlistID: String) -> Bool {
        guard let session = session else { return false }
        do {
            try session.deletePlaylist(playlistId: playlistID)
            return true
        } catch {
            publish(error)
            return false
        }
    }

    // MARK: - Recommendations

    func recommendStart() -> RecommendedFeed? {
        guard let session = session else { return nil }
        do {
            return try session.recommendedStart()
        } catch {
            publish(error)
            return nil
        }
    }

    func recommendSceneStart(_ scene: SceneItem) -> RecommendedFeed? {
        guard let session = session else { return nil }
        do {
            return try session.recommendedSceneStart(scene: scene)
        } catch {
            publish(error)
            return nil
        }
    }

    func recommendAppend() -> RecommendedFeed? {
        guard let session = session else { return nil }
        do {
            return try session.recommendedAppend()
        } catch {
            publish(error)
            return nil
        }
    }

    // MARK: - Lyrics / likes / details

    func lyrics(for track: TrackItem) -> [LyricLine] {
        guard let session = session else { return [] }
        do {
            return try session.lyrics(track: track)
        } catch {
            publish(error)
            return []
        }
    }

    func likedTrackIDs() -> Set<String> {
        guard let session = session else { return [] }
        do {
            return Set(try session.likedTrackIds())
        } catch {
            publish(error)
            return []
        }
    }

    func setLiked(trackID: String, liked: Bool) -> Bool {
        guard let session = session else { return false }
        do {
            try session.setTrackLiked(trackId: trackID, liked: liked)
            return true
        } catch {
            publish(error)
            return false
        }
    }

    func artistDetail(artistID: String) -> ArtistDetail? {
        guard let session = session else { return nil }
        do {
            return try session.artistDetail(artistId: artistID)
        } catch {
            publish(error)
            return nil
        }
    }

    func artistTracks(artistID: String, cursor: String, count: Int64) -> ArtistTracksPage? {
        guard let session = session else { return nil }
        do {
            return try session.artistTracks(artistId: artistID, cursor: cursor, count: count)
        } catch {
            publish(error)
            return nil
        }
    }

    func albumDetail(albumID: String) -> AlbumDetail? {
        guard let session = session else { return nil }
        do {
            return try session.albumDetail(albumId: albumID)
        } catch {
            publish(error)
            return nil
        }
    }

    // MARK: - Discover cards / radio

    func discoverCards() -> [DiscoverCard] {
        guard let session = session else { return [] }
        do {
            return try session.sceneDiscoverCards()
        } catch {
            publish(error)
            return []
        }
    }

    func radioTracks(card: DiscoverCard) -> [TrackItem] {
        guard let session = session else { return [] }
        do {
            return try session.radioTracks(
                radioId: card.radioId,
                flowType: card.flowType,
                triggerInfo: card.triggerInfo
            )
        } catch {
            publish(error)
            return []
        }
    }

    private func publish(_ error: Error) {
        DispatchQueue.main.async {
            self.errorMessage = error.localizedDescription
        }
    }
}
