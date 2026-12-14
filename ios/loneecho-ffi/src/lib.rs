//! LoneEcho iOS FFI bindings via UniFFI.
//!
//! Wraps `sodam-core` types for consumption by Swift on iOS.

use std::sync::Mutex;

uniffi::setup_scaffolding!("loneecho");

#[derive(Debug, thiserror::Error, uniffi::Error)]
pub enum LoneEchoError {
    #[error("Session error: {0}")]
    Session(String),
    #[error("Playback error: {0}")]
    Playback(String),
    #[error("Network error: {0}")]
    Network(String),
    #[error("Cache error: {0}")]
    Cache(String),
    #[error("Authentication error: {0}")]
    Auth(String),
    #[error("Unknown error: {0}")]
    Unknown(String),
}

impl From<anyhow::Error> for LoneEchoError {
    fn from(err: anyhow::Error) -> Self {
        let msg = err.to_string();
        if msg.contains("Cookie") || msg.contains("登录") || msg.contains("cookie") {
            LoneEchoError::Auth(msg)
        } else if msg.contains("网络") || msg.contains("network") || msg.contains("HTTP") {
            LoneEchoError::Network(msg)
        } else if msg.contains("缓存") || msg.contains("cache") || msg.contains("disk") {
            LoneEchoError::Cache(msg)
        } else if msg.contains("播放") || msg.contains("audio") || msg.contains("rodio") {
            LoneEchoError::Playback(msg)
        } else {
            LoneEchoError::Unknown(msg)
        }
    }
}

impl From<sodam_core::failure::PlaybackFailure> for LoneEchoError {
    fn from(err: sodam_core::failure::PlaybackFailure) -> Self {
        LoneEchoError::Playback(err.to_string())
    }
}

impl From<libresoda::SodaError> for LoneEchoError {
    fn from(err: libresoda::SodaError) -> Self {
        LoneEchoError::Network(err.to_string())
    }
}

#[derive(uniffi::Record)]
pub struct TrackItem {
    pub id: String,
    pub title: String,
    pub artist: String,
    pub album: String,
    pub artist_id: String,
    pub album_id: String,
    pub cover: String,
    pub duration_seconds: i64,
    pub vip: bool,
}

impl From<sodam_core::TrackItem> for TrackItem {
    fn from(t: sodam_core::TrackItem) -> Self {
        Self {
            id: t.id,
            title: t.title,
            artist: t.artist,
            album: t.album,
            artist_id: t.artist_id,
            album_id: t.album_id,
            cover: t.cover,
            duration_seconds: t.duration_seconds,
            vip: t.vip,
        }
    }
}

impl From<&TrackItem> for sodam_core::TrackItem {
    fn from(t: &TrackItem) -> Self {
        Self {
            id: t.id.clone(),
            title: t.title.clone(),
            artist: t.artist.clone(),
            album: t.album.clone(),
            artist_id: t.artist_id.clone(),
            album_id: t.album_id.clone(),
            cover: t.cover.clone(),
            duration_seconds: t.duration_seconds,
            vip: t.vip,
        }
    }
}

#[derive(uniffi::Record)]
pub struct PlaylistItem {
    pub id: String,
    pub title: String,
    pub cover: String,
    pub track_count: i64,
    pub creator: String,
}

impl From<sodam_core::PlaylistItem> for PlaylistItem {
    fn from(p: sodam_core::PlaylistItem) -> Self {
        Self {
            id: p.id,
            title: p.title,
            cover: p.cover,
            track_count: p.track_count,
            creator: p.creator,
        }
    }
}

#[derive(uniffi::Record)]
pub struct ArtistItem {
    pub id: String,
    pub name: String,
    pub avatar: String,
    pub track_count: i64,
    pub follower_count: i64,
}

impl From<sodam_core::models::ArtistItem> for ArtistItem {
    fn from(a: sodam_core::models::ArtistItem) -> Self {
        Self {
            id: a.id,
            name: a.name,
            avatar: a.avatar,
            track_count: a.track_count,
            follower_count: a.follower_count,
        }
    }
}

#[derive(uniffi::Record)]
pub struct AlbumItem {
    pub id: String,
    pub title: String,
    pub cover: String,
    pub artist: String,
    pub track_count: i64,
    pub release_date: i64,
    pub company: String,
}

impl From<sodam_core::models::AlbumItem> for AlbumItem {
    fn from(a: sodam_core::models::AlbumItem) -> Self {
        Self {
            id: a.id,
            title: a.title,
            cover: a.cover,
            artist: a.artist,
            track_count: a.track_count,
            release_date: a.release_date,
            company: a.company,
        }
    }
}

#[derive(uniffi::Record)]
pub struct SceneItem {
    pub text: String,
    pub entry_type: String,
    pub scene_mode_id: i64,
    pub sub_queue_type: String,
    pub cover: String,
}

impl From<sodam_core::SceneItem> for SceneItem {
    fn from(s: sodam_core::SceneItem) -> Self {
        Self {
            text: s.text,
            entry_type: s.entry_type,
            scene_mode_id: s.scene_mode_id,
            sub_queue_type: s.sub_queue_type,
            cover: s.cover,
        }
    }
}

impl From<&SceneItem> for sodam_core::SceneItem {
    fn from(s: &SceneItem) -> Self {
        Self {
            text: s.text.clone(),
            entry_type: s.entry_type.clone(),
            scene_mode_id: s.scene_mode_id,
            sub_queue_type: s.sub_queue_type.clone(),
            cover: s.cover.clone(),
        }
    }
}

#[derive(uniffi::Record)]
pub struct SearchResults {
    pub keyword: String,
    pub tracks: Vec<TrackItem>,
    pub artists: Vec<ArtistItem>,
    pub albums: Vec<AlbumItem>,
    pub playlists: Vec<PlaylistItem>,
}

impl From<sodam_core::models::SearchResults> for SearchResults {
    fn from(r: sodam_core::models::SearchResults) -> Self {
        Self {
            keyword: r.keyword,
            tracks: r.tracks.into_iter().map(Into::into).collect(),
            artists: r.artists.into_iter().map(Into::into).collect(),
            albums: r.albums.into_iter().map(Into::into).collect(),
            playlists: r.playlists.into_iter().map(Into::into).collect(),
        }
    }
}

#[derive(uniffi::Record)]
pub struct AccountInfo {
    pub nickname: String,
    pub user_id: String,
    pub vip: bool,
    pub avatar_url: String,
}

impl From<sodam_core::session::AccountInfo> for AccountInfo {
    fn from(a: sodam_core::session::AccountInfo) -> Self {
        Self {
            nickname: a.nickname,
            user_id: a.user_id,
            vip: a.vip,
            avatar_url: a.avatar_url,
        }
    }
}

#[derive(uniffi::Record)]
pub struct RecommendedFeed {
    pub tracks: Vec<TrackItem>,
    pub has_more: bool,
}

#[derive(uniffi::Record)]
pub struct LyricWord {
    pub start_seconds: f64,
    pub end_seconds: f64,
    pub text: String,
}

impl From<sodam_core::models::LyricWord> for LyricWord {
    fn from(w: sodam_core::models::LyricWord) -> Self {
        Self {
            start_seconds: w.start_seconds,
            end_seconds: w.end_seconds,
            text: w.text,
        }
    }
}

#[derive(uniffi::Record)]
pub struct LyricLine {
    pub start_seconds: f64,
    pub end_seconds: f64,
    pub text: String,
    pub words: Vec<LyricWord>,
    pub has_word_timeline: bool,
}

impl From<sodam_core::models::LyricLine> for LyricLine {
    fn from(l: sodam_core::models::LyricLine) -> Self {
        Self {
            start_seconds: l.start_seconds,
            end_seconds: l.end_seconds,
            text: l.text,
            words: l.words.into_iter().map(Into::into).collect(),
            has_word_timeline: l.has_word_timeline,
        }
    }
}

#[derive(uniffi::Record)]
pub struct ArtistDetail {
    pub artist: ArtistItem,
    pub description: String,
    pub tracks: Vec<TrackItem>,
    pub albums: Vec<AlbumItem>,
    pub tracks_cursor: String,
    pub tracks_has_more: bool,
}

impl From<sodam_core::models::ArtistDetail> for ArtistDetail {
    fn from(d: sodam_core::models::ArtistDetail) -> Self {
        Self {
            artist: d.artist.into(),
            description: d.description,
            tracks: d.tracks.into_iter().map(Into::into).collect(),
            albums: d.albums.into_iter().map(Into::into).collect(),
            tracks_cursor: d.tracks_cursor,
            tracks_has_more: d.tracks_has_more,
        }
    }
}

#[derive(uniffi::Record)]
pub struct ArtistTracksPage {
    pub tracks: Vec<TrackItem>,
    pub next_cursor: String,
    pub has_more: bool,
}

impl From<sodam_core::models::ArtistTracksPage> for ArtistTracksPage {
    fn from(p: sodam_core::models::ArtistTracksPage) -> Self {
        Self {
            tracks: p.tracks.into_iter().map(Into::into).collect(),
            next_cursor: p.next_cursor,
            has_more: p.has_more,
        }
    }
}

#[derive(uniffi::Record)]
pub struct AlbumDetail {
    pub album: AlbumItem,
    pub tracks: Vec<TrackItem>,
}

impl From<sodam_core::models::AlbumDetail> for AlbumDetail {
    fn from(d: sodam_core::models::AlbumDetail) -> Self {
        Self {
            album: d.album.into(),
            tracks: d.tracks.into_iter().map(Into::into).collect(),
        }
    }
}

#[derive(uniffi::Record)]
pub struct DiscoverCard {
    pub id: String,
    pub playlist_id: String,
    pub title: String,
    pub cover: String,
    pub is_radio: bool,
    pub radio_id: String,
    pub flow_type: i64,
    pub trigger_info: String,
}

impl From<sodam_core::library::SceneCard> for DiscoverCard {
    fn from(card: sodam_core::library::SceneCard) -> Self {
        let is_radio = matches!(card.kind, sodam_core::library::SceneCardKind::Radio);
        let playlist_id = card.playlist.id.clone();
        let (radio_id, flow_type, trigger_info) = match card.radio {
            Some(radio) => (radio.radio_id, radio.flow_type, radio.trigger_info),
            None => (String::new(), 0, String::new()),
        };
        Self {
            id: card.inner_block_id,
            playlist_id,
            title: card.playlist.title,
            cover: card.playlist.cover,
            is_radio,
            radio_id,
            flow_type,
            trigger_info,
        }
    }
}

#[derive(uniffi::Enum)]
pub enum PlayMode {
    ListLoop,
    RepeatOne,
    Shuffle,
}

impl From<sodam_core::PlayMode> for PlayMode {
    fn from(m: sodam_core::PlayMode) -> Self {
        match m {
            sodam_core::PlayMode::ListLoop => PlayMode::ListLoop,
            sodam_core::PlayMode::RepeatOne => PlayMode::RepeatOne,
            sodam_core::PlayMode::Shuffle => PlayMode::Shuffle,
        }
    }
}

impl From<PlayMode> for sodam_core::PlayMode {
    fn from(m: PlayMode) -> Self {
        match m {
            PlayMode::ListLoop => sodam_core::PlayMode::ListLoop,
            PlayMode::RepeatOne => sodam_core::PlayMode::RepeatOne,
            PlayMode::Shuffle => sodam_core::PlayMode::Shuffle,
        }
    }
}

/// FFI-safe wrapper around `sodam_core::Session`.
#[derive(uniffi::Object)]
pub struct LoneEchoSession {
    inner: Mutex<sodam_core::Session>,
    recommend_source: Mutex<Option<sodam_core::library::RecommendationSource>>,
    played: Mutex<Vec<libresoda::MediaPlayed>>,
}

/// Official `played_media` cap (`MAX_COUNT`).
const MAX_PLAYED_MEDIA: usize = 30;

#[uniffi::export]
impl LoneEchoSession {
    #[uniffi::constructor]
    pub fn new(
        cookie: String,
        signer_url: String,
        signer_token: String,
        device_id: String,
        iid: String,
        fp: String,
        quality: String,
    ) -> Self {
        let settings = sodam_core::Settings {
            cookie,
            signer_url,
            signer_token,
            device_id,
            iid,
            fp,
            quality,
            ..Default::default()
        };
        Self {
            inner: Mutex::new(sodam_core::Session::new(settings)),
            recommend_source: Mutex::new(None),
            played: Mutex::new(Vec::new()),
        }
    }

    pub fn fetch_account(&self) -> Result<AccountInfo, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let info = session.fetch_account()?;
        Ok(info.into())
    }

    pub fn search(&self, keyword: String) -> Result<Vec<TrackItem>, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let tracks = session.search(&keyword)?;
        Ok(tracks.into_iter().map(Into::into).collect())
    }

    pub fn search_scope(&self, keyword: String, scope: String) -> Result<SearchResults, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let search_scope = match scope.as_str() {
            "tracks" => sodam_core::library::SearchScope::Tracks,
            "artists" => sodam_core::library::SearchScope::Artists,
            "albums" => sodam_core::library::SearchScope::Albums,
            "playlists" => sodam_core::library::SearchScope::Playlists,
            _ => sodam_core::library::SearchScope::All,
        };
        let results = session.search_scope(&keyword, search_scope)?;
        Ok(results.into())
    }

    pub fn user_playlists(&self) -> Result<Vec<PlaylistItem>, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let playlists = sodam_core::library::user_playlists(&session)?;
        Ok(playlists.into_iter().map(Into::into).collect())
    }

    pub fn playlist_tracks(&self, playlist_id: String) -> Result<Vec<TrackItem>, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let tracks = sodam_core::library::playlist_tracks(&session, &playlist_id)?;
        Ok(tracks.into_iter().map(Into::into).collect())
    }

    pub fn liked_songs(&self) -> Result<Vec<TrackItem>, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let tracks = sodam_core::library::liked_songs(&session)?;
        Ok(tracks.into_iter().map(Into::into).collect())
    }

    pub fn feed_scenes(&self) -> Result<Vec<SceneItem>, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let scenes = sodam_core::library::feed_scenes(&session)?;
        Ok(scenes.into_iter().map(Into::into).collect())
    }

    pub fn cached_cover_path(&self, url: String) -> Result<Option<String>, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        Ok(session.cover_path(&url).map(|p| p.to_string_lossy().to_string()))
    }

    pub fn download_track(&self, track: TrackItem) -> Result<Option<String>, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let core_track: sodam_core::TrackItem = (&track).into();
        let is_vip = session.is_vip().ok();
        let cached = session.download_to_cache(&core_track, is_vip)?;
        Ok(Some(cached.path.to_string_lossy().to_string()))
    }

    // MARK: - Recommendations

    pub fn recommended_start(&self) -> Result<RecommendedFeed, LoneEchoError> {
        let played = self
            .played
            .lock()
            .map_err(|e| LoneEchoError::Session(e.to_string()))?
            .clone();
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let start = sodam_core::library::recommended_start(&session, &played)?;
        let feed = RecommendedFeed {
            tracks: start.tracks.into_iter().map(Into::into).collect(),
            has_more: start.source.has_more,
        };
        *self
            .recommend_source
            .lock()
            .map_err(|e| LoneEchoError::Session(e.to_string()))? = Some(start.source);
        Ok(feed)
    }

    pub fn recommended_scene_start(&self, scene: SceneItem) -> Result<RecommendedFeed, LoneEchoError> {
        let played = self
            .played
            .lock()
            .map_err(|e| LoneEchoError::Session(e.to_string()))?
            .clone();
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let core_scene: sodam_core::SceneItem = (&scene).into();
        let start = sodam_core::library::recommended_scene_start(&session, core_scene, &played)?;
        let feed = RecommendedFeed {
            tracks: start.tracks.into_iter().map(Into::into).collect(),
            has_more: start.source.has_more,
        };
        *self
            .recommend_source
            .lock()
            .map_err(|e| LoneEchoError::Session(e.to_string()))? = Some(start.source);
        Ok(feed)
    }

    pub fn recommended_append(&self) -> Result<RecommendedFeed, LoneEchoError> {
        let source = self
            .recommend_source
            .lock()
            .map_err(|e| LoneEchoError::Session(e.to_string()))?
            .take()
            .ok_or_else(|| LoneEchoError::Session("推荐队列尚未初始化".to_string()))?;
        let played = self
            .played
            .lock()
            .map_err(|e| LoneEchoError::Session(e.to_string()))?
            .clone();
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        match sodam_core::library::recommended_append(&session, &source, &played) {
            Ok(batch) => {
                let feed = RecommendedFeed {
                    tracks: batch.tracks.into_iter().map(Into::into).collect(),
                    has_more: batch.source.has_more,
                };
                *self
                    .recommend_source
                    .lock()
                    .map_err(|e| LoneEchoError::Session(e.to_string()))? = Some(batch.source);
                Ok(feed)
            }
            Err(err) => {
                // Keep the old source so the caller can retry later.
                *self
                    .recommend_source
                    .lock()
                    .map_err(|e| LoneEchoError::Session(e.to_string()))? = Some(source);
                Err(err.into())
            }
        }
    }

    /// Records actual listening time for a track so later recommendation and
    /// radio requests can report `played_media` (drives personalized mixes).
    pub fn observe_playback(&self, track: TrackItem, played_ms: i64) {
        if played_ms <= 0 || track.id.trim().is_empty() {
            return;
        }
        let Ok(mut list) = self.played.lock() else { return };
        list.retain(|item| item.media_id != track.id);
        list.insert(
            0,
            libresoda::MediaPlayed::played(track.id, "track", track.duration_seconds, played_ms),
        );
        list.truncate(MAX_PLAYED_MEDIA);
    }

    /// Switches the quality intent and rebuilds the underlying session.
    pub fn set_quality(&self, quality: String) -> Result<(), LoneEchoError> {
        let mut session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let mut settings = session.settings().clone();
        settings.quality = quality;
        session.apply(settings)?;
        Ok(())
    }

    // MARK: - Playlist editing

    pub fn create_playlist(
        &self,
        name: String,
        is_private: bool,
        track_ids: Vec<String>,
    ) -> Result<String, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let id = session
            .soda()
            .create_playlist(&name, is_private, &track_ids)?;
        Ok(id)
    }

    pub fn add_tracks_to_playlist(
        &self,
        playlist_id: String,
        track_ids: Vec<String>,
    ) -> Result<(), LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        session
            .soda()
            .append_playlist_tracks(&playlist_id, &track_ids)?;
        Ok(())
    }

    pub fn remove_tracks_from_playlist(
        &self,
        playlist_id: String,
        track_ids: Vec<String>,
    ) -> Result<(), LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        session
            .soda()
            .delete_playlist_tracks(&playlist_id, &track_ids)?;
        Ok(())
    }

    pub fn delete_playlist(&self, playlist_id: String) -> Result<(), LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        session.soda().delete_playlists(&[playlist_id])?;
        Ok(())
    }

    // MARK: - Lyrics / likes / details

    pub fn lyrics(&self, track: TrackItem) -> Result<Vec<LyricLine>, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let core_track: sodam_core::TrackItem = (&track).into();
        let lines = session.lyrics(&core_track)?;
        Ok(lines.into_iter().map(Into::into).collect())
    }

    pub fn liked_track_ids(&self) -> Result<Vec<String>, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let ids = sodam_core::library::liked_track_ids(&session)?;
        Ok(ids.into_iter().collect())
    }

    pub fn set_track_liked(&self, track_id: String, liked: bool) -> Result<(), LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        sodam_core::library::set_track_liked(&session, &track_id, liked)?;
        Ok(())
    }

    pub fn artist_detail(&self, artist_id: String) -> Result<ArtistDetail, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let detail = session.artist_detail(&artist_id)?;
        Ok(detail.into())
    }

    pub fn artist_tracks(
        &self,
        artist_id: String,
        cursor: String,
        count: i64,
    ) -> Result<ArtistTracksPage, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let page = session.artist_tracks(&artist_id, &cursor, count)?;
        Ok(page.into())
    }

    pub fn album_detail(&self, album_id: String) -> Result<AlbumDetail, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let detail = session.album_detail(&album_id)?;
        Ok(detail.into())
    }

    // MARK: - Discover cards / radio

    pub fn scene_discover_cards(&self) -> Result<Vec<DiscoverCard>, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let cards = sodam_core::library::scene_discover_cards(&session)?;
        Ok(cards.into_iter().map(Into::into).collect())
    }

    pub fn radio_tracks(
        &self,
        radio_id: String,
        flow_type: i64,
        trigger_info: String,
    ) -> Result<Vec<TrackItem>, LoneEchoError> {
        let session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        let radio = sodam_core::library::RadioSource {
            radio_id,
            flow_type,
            trigger_info,
        };
        let tracks = sodam_core::library::radio_tracks(&session, &radio, &[])?;
        Ok(tracks.into_iter().map(Into::into).collect())
    }

    pub fn has_cookie(&self) -> bool {
        self.inner.lock().map(|s| s.has_cookie()).unwrap_or(false)
    }

    pub fn apply_login_cookie(&self, cookie: String) -> Result<(), LoneEchoError> {
        let mut session = self.inner.lock().map_err(|e| LoneEchoError::Session(e.to_string()))?;
        session.apply_login_cookie(&cookie)?;
        Ok(())
    }
}

/// FFI-safe wrapper around `sodam_core::Queue`.
#[derive(uniffi::Object)]
pub struct LoneEchoQueue {
    inner: Mutex<sodam_core::Queue>,
}

#[uniffi::export]
impl LoneEchoQueue {
    #[uniffi::constructor]
    pub fn new() -> Self {
        Self {
            inner: Mutex::new(sodam_core::Queue::new(vec![])),
        }
    }

    pub fn append(&self, tracks: Vec<TrackItem>) {
        if let Ok(mut queue) = self.inner.lock() {
            let items: Vec<sodam_core::TrackItem> = tracks.iter().map(Into::into).collect();
            queue.append(items);
        }
    }

    pub fn replace(&self, tracks: Vec<TrackItem>, start: u32) {
        if let Ok(mut queue) = self.inner.lock() {
            let items: Vec<sodam_core::TrackItem> = tracks.iter().map(Into::into).collect();
            queue.replace(items, start as usize);
        }
    }

    pub fn remove(&self, index: u32) -> Option<TrackItem> {
        self.inner
            .lock()
            .ok()
            .and_then(|mut q| q.remove(index as usize).map(Into::into))
    }

    pub fn current(&self) -> Option<TrackItem> {
        self.inner.lock().ok().and_then(|q| q.current().cloned().map(Into::into))
    }

    pub fn advance(&self) -> Option<TrackItem> {
        self.inner.lock().ok().and_then(|mut q| q.advance().cloned().map(Into::into))
    }

    pub fn rewind(&self) -> Option<TrackItem> {
        self.inner.lock().ok().and_then(|mut q| q.rewind().cloned().map(Into::into))
    }

    pub fn jump(&self, index: u32) -> Option<TrackItem> {
        self.inner.lock().ok().and_then(|mut q| q.jump(index as usize).cloned().map(Into::into))
    }

    pub fn tracks(&self) -> Vec<TrackItem> {
        self.inner
            .lock()
            .map(|q| q.tracks().iter().cloned().map(Into::into).collect())
            .unwrap_or_default()
    }

    pub fn index(&self) -> u32 {
        self.inner.lock().map(|q| q.index() as u32).unwrap_or(0)
    }

    pub fn len(&self) -> u32 {
        self.inner.lock().map(|q| q.len() as u32).unwrap_or(0)
    }

    pub fn set_play_mode(&self, mode: PlayMode) {
        if let Ok(mut queue) = self.inner.lock() {
            queue.mode = mode.into();
        }
    }

    pub fn play_mode(&self) -> PlayMode {
        self.inner
            .lock()
            .map(|q| q.mode.into())
            .unwrap_or(PlayMode::ListLoop)
    }
}
