import SwiftUI

struct ReaderContainerView: View {
    let book: Book
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var settings: ReaderSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ReaderViewRepresentable(book: book,
                                chapters: library.chapters(for: book),
                                onClose: { dismiss() })
            .ignoresSafeArea()
    }
}

struct ReaderViewRepresentable: UIViewControllerRepresentable {
    let book: Book
    let chapters: [Chapter]
    let onClose: () -> Void
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var settings: ReaderSettings

    func makeUIViewController(context: Context) -> ReaderViewController {
        ReaderViewController(book: book,
                             chapters: chapters,
                             settings: settings,
                             library: library,
                             onClose: onClose)
    }

    func updateUIViewController(_ uiViewController: ReaderViewController, context: Context) {}
}
