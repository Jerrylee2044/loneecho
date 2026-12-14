import SwiftUI

struct AddToPlaylistView: View {
    let track: TrackItem

    @EnvironmentObject private var session: SessionService
    @Environment(\.dismiss) private var dismiss

    @State private var playlists: [PlaylistItem] = []
    @State private var newName = ""
    @State private var isBusy = false
    @State private var isLoading = true
    @State private var status: String?

    var body: some View {
        NavigationStack {
            List {
                Section("新建歌单并添加") {
                    HStack {
                        TextField("歌单名称", text: $newName)
                        Button("创建") { createAndAdd() }
                            .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty || isBusy)
                    }
                }

                Section("我的歌单") {
                    if isLoading {
                        ProgressView()
                    } else if playlists.isEmpty {
                        Text("暂无歌单").foregroundColor(.secondary)
                    } else {
                        ForEach(playlists) { playlist in
                            Button {
                                add(to: playlist)
                            } label: {
                                HStack {
                                    PlaylistRowView(playlist: playlist)
                                    Spacer()
                                    Image(systemName: "plus.circle")
                                        .foregroundColor(.accentColor)
                                }
                            }
                            .disabled(isBusy)
                        }
                    }
                }

                if let status = status {
                    Section {
                        Text(status).font(.footnote).foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("添加到歌单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            .overlay {
                if isBusy {
                    ProgressView().padding().background(.regularMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
            .task { await load() }
        }
    }

    private func load() async {
        isLoading = true
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let result = session.userPlaylists()
                DispatchQueue.main.async {
                    playlists = result
                    isLoading = false
                    continuation.resume()
                }
            }
        }
    }

    private func add(to playlist: PlaylistItem) {
        guard !isBusy else { return }
        isBusy = true
        DispatchQueue.global(qos: .userInitiated).async {
            let ok = session.addTracks(playlistID: playlist.id, trackIDs: [track.id])
            DispatchQueue.main.async {
                isBusy = false
                if ok {
                    dismiss()
                } else {
                    status = session.errorMessage ?? "添加失败"
                }
            }
        }
    }

    private func createAndAdd() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, !isBusy else { return }
        isBusy = true
        DispatchQueue.global(qos: .userInitiated).async {
            let id = session.createPlaylist(name: name, isPrivate: false, trackIDs: [track.id])
            DispatchQueue.main.async {
                isBusy = false
                if id != nil {
                    dismiss()
                } else {
                    status = session.errorMessage ?? "创建失败"
                }
            }
        }
    }
}
