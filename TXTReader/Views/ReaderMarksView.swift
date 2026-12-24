import SwiftUI

/// 阅读器内的「书签与笔记」面板
struct ReaderMarksView: View {
    @Environment(\.appPalette) private var palette
    let book: Book
    let currentChapter: Int
    let currentOffset: Int
    let currentQuote: String
    let onJump: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var settings: ReaderSettings
    @ObservedObject private var bookmarkStore = BookmarkStore.shared
    @ObservedObject private var noteStore = NoteStore.shared
    @ObservedObject private var highlightStore = HighlightStore.shared

    @State private var tab = 0
    @State private var noteComment = ""
    @State private var showNoteComposer = false

    private var isBookmarked: Bool {
        bookmarkStore.exists(bookId: book.id, chapterIndex: currentChapter, charOffset: currentOffset)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $tab) {
                    Text("书签").tag(0)
                    Text("笔记").tag(1)
                    Text("划线").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

                if tab == 0 { bookmarkTab } else if tab == 1 { noteTab } else { highlightTab }
            }
            .scrollContentBackground(.hidden)
        .background(palette.background.ignoresSafeArea())
        .navigationTitle("书签与笔记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .alert("添加笔记", isPresented: $showNoteComposer) {
                TextField("写点想法…", text: $noteComment)
                Button("保存") { addNote() }
                Button("取消", role: .cancel) { noteComment = "" }
            }
        }
    }

    @ViewBuilder
    private var bookmarkTab: some View {
        List {
            Section {
                Button(isBookmarked ? "移除当前页书签" : "在当前页添加书签") {
                    toggleBookmarkAtCurrent()
                }
            }
            Section("全部书签") {
                let list = bookmarkStore.forBook(book.id).sorted {
                    settings.bookmarkSortOrder == "阅读进度" ? $0.charOffset < $1.charOffset : $0.createdAt > $1.createdAt
                }
                if list.isEmpty {
                    Text("暂无书签").foregroundColor(.secondary)
                }
                ForEach(list) { mark in
                    Button {
                        onJump(mark.charOffset)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(mark.excerpt).lineLimit(2)
                            Text(mark.createdAt, style: .date).font(.caption2).foregroundColor(.secondary)
                        }
                    }
                    .foregroundColor(.primary)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) { bookmarkStore.remove(mark) } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var noteTab: some View {
        List {
            Section {
                Button("在当前页添加笔记") { showNoteComposer = true }
            }
            Section("全部笔记") {
                let list = noteStore.forBook(book.id).sorted {
                    settings.noteSortOrder == "阅读进度" ? $0.charOffset < $1.charOffset : $0.createdAt > $1.createdAt
                }
                if list.isEmpty {
                    Text("暂无笔记").foregroundColor(.secondary)
                }
                ForEach(list) { note in
                    Button {
                        onJump(note.charOffset)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            if !note.quote.isEmpty {
                                Text(note.quote).font(.caption).foregroundColor(.secondary).lineLimit(2).underline(settings.noteUnderline)
                            }
                            Text(note.comment).underline(settings.noteListUnderline)
                            Text(note.createdAt, style: .date).font(.caption2).foregroundColor(.secondary)
                        }
                    }
                    .foregroundColor(.primary)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) { noteStore.remove(note) } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var highlightTab: some View {
        List {
            Section("划线（\(highlightStore.forBook(book.id).count)）") {
                let list = highlightStore.forBook(book.id)
                if list.isEmpty {
                    Text("暂无划线（阅读时长按文字即可划线）").foregroundColor(.secondary)
                }
                ForEach(list) { h in
                    Button {
                        onJump(h.charOffset)
                        dismiss()
                    } label: {
                        HStack(alignment: .top, spacing: 8) {
                            Rectangle()
                                .fill(Color(UIColor(hexString: h.colorHex) ?? .systemYellow))
                                .frame(width: 4)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(h.quote).font(.subheadline).lineLimit(2)
                                if !h.note.isEmpty { Text(h.note).font(.caption) }
                                Text(h.createdAt, style: .date).font(.caption2).foregroundColor(.secondary)
                            }
                        }
                    }
                    .foregroundColor(.primary)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) { highlightStore.remove(h) } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
                }
            }
        }
    }

    private func toggleBookmarkAtCurrent() {
        if let existing = bookmarkStore.forBook(book.id).first(where: {
            $0.chapterIndex == currentChapter && $0.charOffset == currentOffset
        }) {
            bookmarkStore.remove(existing)
        } else {
            let excerpt = currentQuote.isEmpty ? "书签" : String(currentQuote.prefix(80))
            bookmarkStore.add(bookId: book.id, chapterIndex: currentChapter,
                              charOffset: currentOffset, excerpt: excerpt)
        }
    }

    private func addNote() {
        let comment = noteComment.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !comment.isEmpty else { return }
        noteStore.add(bookId: book.id, chapterIndex: currentChapter, charOffset: currentOffset,
                      quote: String(currentQuote.prefix(100)), comment: comment)
        noteComment = ""
    }
}