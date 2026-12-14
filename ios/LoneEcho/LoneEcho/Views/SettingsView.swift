import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var session: SessionService
    @State private var showingLogin = false
    @State private var quality = "auto"

    private let qualities: [(String, String)] = [
        ("auto", "自动"),
        ("lossless", "无损"),
        ("highest", "极高"),
        ("higher", "较高"),
        ("standard", "标准"),
    ]

    var body: some View {
        List {
            Section("账号") {
                if session.isLoggedIn, let account = session.accountInfo {
                    HStack(spacing: 12) {
                        AsyncImage(url: URL(string: account.avatarUrl)) { phase in
                            switch phase {
                            case .success(let image):
                                image.resizable().aspectRatio(contentMode: .fill)
                            default:
                                Circle().fill(Color.gray.opacity(0.2))
                            }
                        }
                        .frame(width: 52, height: 52)
                        .clipShape(Circle())

                        VStack(alignment: .leading, spacing: 4) {
                            Text(account.nickname).font(.headline)
                            HStack(spacing: 6) {
                                Text("ID: \(account.userId)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                if account.vip {
                                    Text("VIP")
                                        .font(.system(size: 9, weight: .bold))
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 1)
                                        .background(Color.orange)
                                        .foregroundColor(.white)
                                        .clipShape(RoundedRectangle(cornerRadius: 3))
                                }
                            }
                        }
                        Spacer()
                    }
                    .padding(.vertical, 4)

                    Button(role: .destructive) {
                        session.logout()
                    } label: {
                        Label("退出登录", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                } else {
                    Button {
                        showingLogin = true
                    } label: {
                        Label("登录 / 填写凭据", systemImage: "person.circle")
                    }
                }
            }

            Section("播放") {
                Picker("音质偏好", selection: $quality) {
                    ForEach(qualities, id: \.0) { item in
                        Text(item.1).tag(item.0)
                    }
                }
                .disabled(!session.isLoggedIn)
                .onChange(of: quality) { newValue in
                    guard session.isLoggedIn, newValue != session.currentQuality else { return }
                    _ = session.setQuality(newValue)
                }
                Text("切换音质后再播放的歌曲会按新档位取流；已缓存曲目保持原档位。")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            Section("关于") {
                HStack {
                    Text("版本")
                    Spacer()
                    Text("1.0.0").foregroundColor(.secondary)
                }
                Link("项目主页", destination: URL(string: "https://github.com/Jerrylee2044/loneecho")!)
            }

            Section("说明") {
                Text("本应用为汽水音乐第三方客户端（非官方）。账号登录与曲库均来自汽水音乐官方服务，凭据仅保存在本机钥匙串。")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
        .navigationTitle("设置")
        .onAppear {
            quality = session.currentQuality
        }
        .sheet(isPresented: $showingLogin) {
            LoginView()
        }
    }
}

struct LoginView: View {
    @EnvironmentObject private var session: SessionService
    @Environment(\.dismiss) private var dismiss

    @State private var cookie = ""
    @State private var signerURL = ""
    @State private var signerToken = ""
    @State private var deviceID = ""
    @State private var iid = ""
    @State private var fp = ""
    @State private var quality = "auto"

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Cookie", text: $cookie, axis: .vertical)
                        .lineLimit(3...6)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("登录凭据")
                } footer: {
                    Text("从浏览器登录汽水音乐后复制 Cookie；签名服务用于 VIP 整曲解密。")
                }

                Section("签名服务") {
                    TextField("签名服务 URL", text: $signerURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    TextField("签名服务 Token（可留空）", text: $signerToken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section("设备指纹") {
                    TextField("Device ID", text: $deviceID)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("IID", text: $iid)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("FP", text: $fp)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section("音质") {
                    Picker("音质偏好", selection: $quality) {
                        Text("自动").tag("auto")
                        Text("无损").tag("lossless")
                        Text("极高").tag("highest")
                        Text("较高").tag("higher")
                        Text("标准").tag("standard")
                    }
                }

                if let error = session.errorMessage {
                    Section {
                        Text(error).foregroundColor(.red).font(.footnote)
                    }
                }
            }
            .navigationTitle("登录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("登录") {
                        session.login(
                            cookie: cookie,
                            signerURL: signerURL,
                            signerToken: signerToken,
                            deviceID: deviceID,
                            iid: iid,
                            fp: fp,
                            quality: quality
                        ) {
                            if session.isLoggedIn { dismiss() }
                        }
                    }
                    .disabled(cookie.trimmingCharacters(in: .whitespaces).isEmpty || session.isLoading)
                }
            }
            .overlay {
                if session.isLoading {
                    ProgressView("登录中…")
                        .padding()
                        .background(.regularMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
        }
    }
}
