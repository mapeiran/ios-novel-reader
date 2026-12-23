import SwiftUI

struct ReaderSearchResult: Identifiable {
    let id = UUID()
    let chapterIndex: Int
    let offset: Int
    let snippet: String
    let chapterTitle: String
}

/// 书内搜索：全文查找 + 结果片段 → 点击跳转到对应字符偏移
struct ReaderSearchView: View {
    @Environment(\.appPalette) private var palette
    let text: String
    let chapters: [Chapter]
    let onSelect: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [ReaderSearchResult] = []
    @State private var searched = false
    @State private var searching = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    TextField("搜索全书", text: $query)
                        .textFieldStyle(.roundedBorder)
                        .submitLabel(.search)
                        .onSubmit { runSearch() }
                    Button("搜索") { runSearch() }
                        .disabled(query.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

                if searching { ProgressView().padding() }

                List(results) { r in
                    Button {
                        onSelect(r.offset)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(r.chapterTitle).font(.caption).foregroundColor(.secondary)
                            Text(r.snippet).font(.subheadline).lineLimit(2)
                        }
                    }
                    .foregroundColor(.primary)
                }

                if searched && !searching && results.isEmpty {
                    Text("没有找到「\(query)」").foregroundColor(.secondary).padding()
                }
            }
            .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("书内搜索")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }

    private func runSearch() {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, !searching else { return }
        searching = true
        let textCopy = text
        let chaptersCopy = chapters
        Task {
            let found = await Task.detached(priority: .userInitiated) {
                Self.compute(text: textCopy, chapters: chaptersCopy, query: q)
            }.value
            results = found
            searching = false
            searched = true
        }
    }

    static func compute(text: String, chapters: [Chapter], query: String) -> [ReaderSearchResult] {
        let ns = text as NSString
        guard !query.isEmpty, ns.length > 0 else { return [] }
        var out: [ReaderSearchResult] = []
        var searchRange = NSRange(location: 0, length: ns.length)
        while out.count < 200 {
            let range = ns.range(of: query, options: [.caseInsensitive], range: searchRange)
            if range.location == NSNotFound { break }

            var ci = 0
            for (i, c) in chapters.enumerated() where c.start <= range.location { ci = i }

            let ctxStart = max(0, range.location - 20)
            let ctxEnd = min(ns.length, range.location + range.length + 30)
            let snippet = ns.substring(with: NSRange(location: ctxStart, length: ctxEnd - ctxStart))
                .replacingOccurrences(of: "\n", with: " ")

            out.append(ReaderSearchResult(chapterIndex: ci,
                                          offset: range.location,
                                          snippet: snippet,
                                          chapterTitle: chapters.indices.contains(ci) ? chapters[ci].title : ""))

            let next = range.location + max(range.length, 1)
            if next >= ns.length { break }
            searchRange = NSRange(location: next, length: ns.length - next)
        }
        return out
    }
}
