import Foundation

/// 书籍合并：把 source 的笔记/书签/划线/统计/标签并入 target，然后删除 source
enum BookMergeService {
    static func merge(source: Book, into target: Book, library: LibraryStore) {
        guard source.id != target.id else { return }

        let bms = BookmarkStore.shared.bookmarks.map { b -> Bookmark in
            var x = b
            if x.bookId == source.id { x.bookId = target.id }
            return x
        }
        BookmarkStore.shared.replaceAll(bms)

        let nts = NoteStore.shared.notes.map { n -> Note in
            var x = n
            if x.bookId == source.id { x.bookId = target.id }
            return x
        }
        NoteStore.shared.replaceAll(nts)

        let hls = HighlightStore.shared.highlights.map { h -> Highlight in
            var x = h
            if x.bookId == source.id { x.bookId = target.id }
            return x
        }
        HighlightStore.shared.replaceAll(hls)

        let sessions = ReadingStatsStore.shared.sessions.map { s -> ReadingSession in
            var x = s
            if x.bookId == source.id { x.bookId = target.id }
            return x
        }
        ReadingStatsStore.shared.replaceSessions(sessions)

        var t = target
        for tag in source.tags where !t.tags.contains(tag) { t.tags.append(tag) }
        t.progress = max(t.progress, source.progress)
        if source.isFavorite { t.isFavorite = true }
        library.update(t)
        library.delete(source)
    }
}
