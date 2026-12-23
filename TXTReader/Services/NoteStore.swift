import Foundation
import Combine

/// 笔记 / 划线批注
struct Note: Codable, Identifiable, Hashable {
    var id = UUID()
    var bookId: UUID
    var chapterIndex: Int
    var charOffset: Int
    var quote: String
    var comment: String
    var createdAt: Date = Date()
}

final class NoteStore: ObservableObject {
    static let shared = NoteStore()

    @Published private(set) var notes: [Note] = []
    private let storage = Storage()

    init() {
        notes = storage.read([Note].self, from: storage.notesFile) ?? []
    }

    func add(bookId: UUID, chapterIndex: Int, charOffset: Int, quote: String, comment: String) {
        notes.append(Note(bookId: bookId, chapterIndex: chapterIndex, charOffset: charOffset,
                          quote: quote, comment: comment))
        save()
    }

    func remove(_ note: Note) {
        notes.removeAll { $0.id == note.id }
        save()
    }

    func update(_ note: Note) {
        if let i = notes.firstIndex(where: { $0.id == note.id }) { notes[i] = note; save() }
    }

    func forBook(_ bookId: UUID) -> [Note] {
        notes.filter { $0.bookId == bookId }.sorted { $0.createdAt > $1.createdAt }
    }

    func removeAll(for bookId: UUID) {
        notes.removeAll { $0.bookId == bookId }
        save()
    }

    func replaceAll(_ list: [Note]) {
        notes = list
        save()
    }

    private func save() { storage.write(notes, to: storage.notesFile) }
}
