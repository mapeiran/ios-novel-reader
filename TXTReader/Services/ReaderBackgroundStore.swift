import Foundation
import Combine

/// 阅读背景图（全局）：Documents/TXTReader/reader_bg.jpg
final class ReaderBackgroundStore: ObservableObject {
    static let shared = ReaderBackgroundStore()

    @Published private(set) var imageData: Data?
    private let storage = Storage()
    private var fileURL: URL { storage.root.appendingPathComponent("reader_bg.jpg") }

    init() {
        imageData = try? Data(contentsOf: fileURL)
    }

    func setImage(_ data: Data) {
        imageData = data
        try? data.write(to: fileURL, options: .atomic)
    }

    func clear() {
        imageData = nil
        try? FileManager.default.removeItem(at: fileURL)
    }
}
