import Foundation
import Combine

final class BookmarkStore: ObservableObject {
    static let shared = BookmarkStore()

    @Published private(set) var bookmarks: [Bookmark]
    private let storage = Storage()

    init() {
        bookmarks = storage.read([Bookmark].self, from: storage.bookmarksFile) ?? []
    }

    func add(bookId: UUID, chapterIndex: Int, charOffset: Int, excerpt: String) {
        bookmarks.append(Bookmark(bookId: bookId, chapterIndex: chapterIndex,
                                  charOffset: charOffset, excerpt: excerpt))
        save()
    }

    func remove(_ bookmark: Bookmark) {
        bookmarks.removeAll { $0.id == bookmark.id }
        save()
    }

    func forBook(_ bookId: UUID) -> [Bookmark] {
        bookmarks.filter { $0.bookId == bookId }.sorted { $0.createdAt > $1.createdAt }
    }

    func exists(bookId: UUID, chapterIndex: Int, charOffset: Int) -> Bool {
        bookmarks.contains { $0.bookId == bookId && $0.chapterIndex == chapterIndex && $0.charOffset == charOffset }
    }

    func removeAll(for bookId: UUID) {
        bookmarks.removeAll { $0.bookId == bookId }
        save()
    }

    func replaceAll(_ list: [Bookmark]) {
        bookmarks = list
        save()
    }

    private func save() { storage.write(bookmarks, to: storage.bookmarksFile) }
}
