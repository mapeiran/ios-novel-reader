import Foundation
import Combine

struct BookCategory: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var parentID: UUID?
    var createdAt: Date = Date()
}

/// 书架分类（支持父子层级）
final class CategoryStore: ObservableObject {
    static let shared = CategoryStore()

    @Published private(set) var categories: [BookCategory] = []
    private let storage = Storage()
    private var fileURL: URL { storage.root.appendingPathComponent("categories.json") }

    init() {
        categories = storage.read([BookCategory].self, from: fileURL) ?? []
    }

    @discardableResult
    func add(name: String, parentID: UUID? = nil) -> BookCategory {
        let c = BookCategory(name: name.trimmingCharacters(in: .whitespacesAndNewlines), parentID: parentID)
        categories.append(c)
        save()
        return c
    }

    func ensureTop(name: String) -> BookCategory {
        if let existing = categories.first(where: { $0.name == name && $0.parentID == nil }) { return existing }
        return add(name: name)
    }

    func rename(_ id: UUID, to name: String) {
        guard let i = categories.firstIndex(where: { $0.id == id }) else { return }
        categories[i].name = name
        save()
    }

    func descendants(of id: UUID) -> [UUID] {
        var out: [UUID] = []
        var stack = [id]
        var guardCount = 0
        while let cur = stack.popLast(), guardCount < 1000 {
            guardCount += 1
            for c in categories where c.parentID == cur {
                out.append(c.id)
                stack.append(c.id)
            }
        }
        return out
    }

    func delete(_ id: UUID) {
        let ids = Set([id] + descendants(of: id))
        categories.removeAll { ids.contains($0.id) }
        save()
    }

    func path(of c: BookCategory) -> String {
        var parts = [c.name]
        var p = c.parentID
        var guardCount = 0
        while let pid = p, let parent = categories.first(where: { $0.id == pid }), guardCount < 50 {
            parts.insert(parent.name, at: 0)
            p = parent.parentID
            guardCount += 1
        }
        return parts.joined(separator: " / ")
    }

    private func save() { storage.write(categories, to: fileURL) }
}
