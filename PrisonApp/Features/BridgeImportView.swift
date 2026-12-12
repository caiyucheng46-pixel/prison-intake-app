import SwiftUI
import PhotosUI

/// Cross-app bridge receiver. Partner apps (维兰德公国) hand off photos via
/// the system share sheet or a deep link; the user picks images here and they
/// are sealed into this app's encrypted vault. No automatic upload/sync.
struct BridgeImportView: View {
    @EnvironmentObject var albums: AlbumManager
    let request: BridgePort.ImportRequest
    let done: () -> Void

    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var selected: [UIImage] = []
    @State private var targetAlbumID: String = ""
    @State private var note = ""
    @State private var importing = false
    @State private var status = ""

    private var albumsList: [ExamAlbum] { albums.albums }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(spacing: 12) {
                            Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                                .font(.title).foregroundColor(Theme.accent2)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("跨应用影像导入").font(.headline).foregroundColor(Theme.text)
                                Text("来源：\(request.source) · \(request.receivedAt.formatted())")
                                    .font(.caption).foregroundColor(Theme.text2)
                            }
                        }

                        Text("从系统相册选择合作 App 共享的照片。导入后全部以 AES-256-GCM 加密存入本机，不会自动上传或备份。")
                            .font(.footnote).foregroundColor(Theme.text2)

                        PhotosPicker(selection: $pickerItems, maxSelectionCount: 20, matching: .images) {
                            HStack {
                                Image(systemName: "photo.on.rectangle.angled")
                                Text("选择要导入的照片（最多 20 张）")
                            }
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(Theme.surface2)
                            .foregroundColor(Theme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .onChange(of: pickerItems) { _, items in load(items) }

                        if !selected.isEmpty {
                            ScrollView(.horizontal) {
                                HStack(spacing: 8) {
                                    ForEach(selected.indices, id: \.self) { i in
                                        Image(uiImage: selected[i]).resizable().scaledToFill()
                                            .frame(width: 90, height: 90).clipped()
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                    }
                                }
                            }
                        }

                        Picker("导入到", selection: $targetAlbumID) {
                            Text("新建相册").tag("")
                            ForEach(albumsList) { a in Text(a.name).tag(a.id) }
                        }
                        .pickerStyle(.menu).colorScheme(.dark)

                        TextField("备注（选填）", text: $note)
                            .textFieldStyle(.plain).foregroundColor(Theme.text)
                            .padding(12).background(Theme.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: 10))

                        if !status.isEmpty {
                            Text(status).font(.footnote).foregroundColor(Theme.text2)
                        }

                        Button {
                            importPhotos()
                        } label: {
                            Label(importing ? "导入中…" : "确认导入 \(selected.count) 张（加密存储）",
                                  systemImage: "lock.shield.fill")
                                .primaryButton(disabled: importing || selected.isEmpty)
                        }
                        .disabled(importing || selected.isEmpty)
                    }
                    .padding(20)
                }
            }
            .navigationTitle("影像桥接")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { done() }
                }
            }
        }
    }

    private func load(_ items: [PhotosPickerItem]) {
        selected = []
        Task {
            for item in items {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    await MainActor.run { selected.append(img) }
                }
            }
        }
    }

    private func importPhotos() {
        importing = true
        Task {
            let albumID: String
            if !targetAlbumID.isEmpty,
               albums.albums.contains(where: { $0.id == targetAlbumID }) {
                // E4: only import into an album that actually exists here.
                albumID = targetAlbumID
            } else if let s = try? albums.createSession(selectedItemIDs: []) {
                albumID = s.albumID
            } else {
                await MainActor.run { status = "创建相册失败"; importing = false }
                return
            }
            var count = 0
            for img in selected {
                guard let data = img.jpegData(compressionQuality: 0.9),
                      var asset = try? VideoPipeline.shared.savePhoto(data: data, albumID: albumID, checkItemID: nil) else { continue }
                asset.caption = "跨应用导入 · \(request.source)\(note.isEmpty ? "" : " · \(note)")"
                albums.saveAsset(asset)
                albums.addAsset(asset, to: albumID)
                count += 1
            }
            await MainActor.run {
                importing = false
                status = "已加密导入 \(count) 张"
                if count > 0 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { done() }
                }
            }
        }
    }
}
