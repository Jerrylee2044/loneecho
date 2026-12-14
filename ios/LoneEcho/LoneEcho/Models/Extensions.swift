import Foundation

// UniFFI already generates Equatable/Hashable for records and enums.
// Only add the SwiftUI conformances it does not emit.

extension TrackItem: Identifiable {
    var durationLabel: String {
        guard durationSeconds > 0 else { return "--:--" }
        let total = Int(durationSeconds)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

extension PlaylistItem: Identifiable {}

extension ArtistItem: Identifiable {}

extension AlbumItem: Identifiable {}

extension SceneItem: Identifiable {
    public var id: String { "\(text)-\(sceneModeId)-\(subQueueType)" }
}

extension DiscoverCard: Identifiable {}
