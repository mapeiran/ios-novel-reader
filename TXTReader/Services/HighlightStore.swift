import Foundation
import Combine

final class HighlightStore: ObservableObject {
    static let shared = HighlightStore()

    @Published private(set) var highlights: [Highlight] = []
    private let storage = Storage()
    private var fileURL: URL { storage.root.appendingPathComponent("highlights.json") }

    init() {
        highlights = storage.read([Highlight].self, from: fileURL) ?? []
    }

    func add(_ highlight: Highlight) {
        highlights.append(highlight)
        save()
    }

    func remove(_ highlight: Highlight) {
        highlights.removeAll { $0.id == highlight.id }
        save()
    }

    func forBook(_ bookId: UUID) -> [Highlight] {
        highlights.filter { $0.bookId == bookId }.sorted { $0.createdAt > $1.createdAt }
    }

    func removeAll(for bookId: UUID) {
        highlights.removeAll { $0.bookId == bookId }
        save()
    }

    func replaceAll(_ list: [Highlight]) {
        highlights = list
        save()
    }

    private func save() { storage.write(highlights, to: fileURL) }
}
