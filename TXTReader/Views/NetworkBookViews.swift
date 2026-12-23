import SwiftUI

// MARK: - WebDAV

struct WebDAVHomeView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var library: LibraryStore
    @AppStorage("webdav.url") private var urlString = ""
    @AppStorage("webdav.user") private var username = ""
    @AppStorage("webdav.pass") private var password = ""
    @State private var client: WebDAVClient?
    @State private var error: String?

    var body: some View {
        Group {
            if let client {
                WebDAVDirectoryView(client: client, path: "")
            } else {
                Form {
                    Section("连接 WebDAV") {
                        TextField("服务器地址（http/https）", text: $urlString)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                        TextField("用户名", text: $username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField("密码", text: $password)
                    }
                    Section {
                        Button("连接") { connect() }
                        if let error {
                            Text(error).foregroundColor(.red).font(.caption)
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("WebDAV")
        .toolbar {
            if client != nil {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("断开") { client = nil }
                }
            }
        }
    }

    private func connect() {
        guard let c = WebDAVClient(urlString: urlString, username: username, password: password) else {
            error = "服务器地址无效"
            return
        }
        error = nil
        client = c
    }
}

struct WebDAVDirectoryView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var library: LibraryStore
    let client: WebDAVClient
    let path: String

    @State private var items: [WebDAVItem] = []
    @State private var loading = true
    @State private var error: String?
    @State private var message: String?
    @State private var downloading: String?

    var body: some View {
        List {
            if loading {
                HStack { ProgressView(); Text("加载中…") }
            }
            if let error {
                Text(error).foregroundColor(.red).font(.caption)
            }
            ForEach(items) { item in
                if item.isDirectory {
                    NavigationLink {
                        WebDAVDirectoryView(client: client, path: item.href)
                    } label: {
                        Label(item.name, systemImage: "folder")
                    }
                } else {
                    Button { download(item) } label: {
                        HStack {
                            Label(item.name, systemImage: "doc")
                            Spacer()
                            if downloading == item.id {
                                ProgressView()
                            } else if let size = item.size {
                                Text(byteText(size)).font(.caption).foregroundColor(.secondary)
                            }
                        }
                    }
                    .foregroundColor(.primary)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle(path.isEmpty ? "根目录" : (path as NSString).lastPathComponent.removingPercentEncoding ?? "目录")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .alert("提示", isPresented: Binding(get: { message != nil },
                                           set: { if !$0 { message = nil } })) {
            Button("好", role: .cancel) { message = nil }
        } message: { Text(message ?? "") }
    }

    private func load() async {
        loading = true
        do {
            var list = try await client.list(path: path)
            list.sort { a, b in
                if a.isDirectory != b.isDirectory { return a.isDirectory }
                return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
            }
            items = list
        } catch {
            self.error = error.localizedDescription
        }
        loading = false
    }

    private func download(_ item: WebDAVItem) {
        downloading = item.id
        Task {
            do {
                let data = try await client.download(href: item.href)
                let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(item.name)
                try data.write(to: tmp)
                let (book, chapters) = try await BookImportService(storage: library.storage).importFile(from: tmp)
                await MainActor.run { library.add(book, chapters: chapters) }
                message = "已导入：\(book.title)"
            } catch {
                message = "下载失败：\(error.localizedDescription)"
            }
            downloading = nil
        }
    }

    private func byteText(_ size: Int64) -> String {
        let f = ByteCountFormatter()
        f.countStyle = .file
        return f.string(fromByteCount: size)
    }
}

// MARK: - OPDS

struct OPDSHomeView: View {
    @Environment(\.appPalette) private var palette
    @AppStorage("opds.url") private var urlString = ""
    @State private var showBrowser = false

    private var parsedURL: URL? {
        let s = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let u = URL(string: s), u.scheme != nil else { return nil }
        return u
    }

    var body: some View {
        Form {
            Section("OPDS 书库地址") {
                TextField("https://example.com/opds", text: $urlString)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                Button("打开书库") { showBrowser = true }
                    .disabled(parsedURL == nil)
            }
            Section {
                Text("OPDS 是开放的电子书目录协议（Atom feed）。填写 OPDS 地址后可浏览并下载 EPUB / TXT。")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("OPDS 书库")
        .navigationDestination(isPresented: $showBrowser) {
            if let parsedURL { OPDSBrowserView(url: parsedURL) }
        }
    }
}

struct OPDSBrowserView: View {
    @Environment(\.appPalette) private var palette
    @EnvironmentObject var library: LibraryStore
    let url: URL

    @State private var feed: OPDSFeed?
    @State private var loading = true
    @State private var error: String?
    @State private var message: String?
    @State private var downloading: String?

    var body: some View {
        List {
            if loading {
                HStack { ProgressView(); Text("加载中…") }
            }
            if let error {
                Text(error).foregroundColor(.red).font(.caption)
            }
            ForEach(feed?.entries ?? []) { entry in
                entryRow(entry)
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle(feed?.title ?? "OPDS")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .alert("提示", isPresented: Binding(get: { message != nil },
                                           set: { if !$0 { message = nil } })) {
            Button("好", role: .cancel) { message = nil }
        } message: { Text(message ?? "") }
    }

    @ViewBuilder
    private func entryRow(_ entry: OPDSEntry) -> some View {
        if let nav = entry.navigationLink, let u = URL(string: nav.href) {
            NavigationLink {
                OPDSBrowserView(url: u)
            } label: {
                entryLabel(entry)
            }
        } else if entry.acquisitionLink != nil {
            Button { download(entry) } label: {
                HStack {
                    entryLabel(entry)
                    Spacer()
                    if downloading == entry.id { ProgressView() }
                }
            }
            .foregroundColor(.primary)
        } else {
            entryLabel(entry)
        }
    }

    private func entryLabel(_ e: OPDSEntry) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(e.title).lineLimit(2)
            if let a = e.author { Text(a).font(.caption).foregroundColor(.secondary) }
            if let s = e.summary { Text(s).font(.caption2).foregroundColor(.secondary).lineLimit(2) }
        }
    }

    private func load() async {
        loading = true
        do {
            feed = try await OPDSClient.fetch(url)
        } catch {
            self.error = error.localizedDescription
        }
        loading = false
    }

    private func download(_ entry: OPDSEntry) {
        guard let link = entry.acquisitionLink, let linkURL = URL(string: link.href) else { return }
        downloading = entry.id
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: linkURL)
                let name = fileName(entry: entry, link: link, linkURL: linkURL)
                let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(name)
                try data.write(to: tmp)
                let (book, chapters) = try await BookImportService(storage: library.storage).importFile(from: tmp)
                await MainActor.run { library.add(book, chapters: chapters) }
                message = "已导入：\(book.title)"
            } catch {
                message = "下载失败：\(error.localizedDescription)"
            }
            downloading = nil
        }
    }

    private func fileName(entry: OPDSEntry, link: OPDSLink, linkURL: URL) -> String {
        var name = linkURL.lastPathComponent
        if name.isEmpty || name.contains(".") == false {
            name = entry.title.replacingOccurrences(of: "/", with: "_")
            if link.type.contains("epub") { name += ".epub" }
            else if link.type.contains("html") { name += ".html" }
            else { name += ".txt" }
        }
        return name.replacingOccurrences(of: "/", with: "_")
    }
}
