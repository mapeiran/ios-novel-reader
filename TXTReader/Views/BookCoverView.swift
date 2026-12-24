import SwiftUI

/// 封面：有 coverData 用图，否则用书名生成默认封面
struct BookCoverView: View {
    let book: Book
    var width: CGFloat = 90
    var height: CGFloat = 120
    var cornerRadius: CGFloat = 6

    @AppStorage("reader.shelfPreferCoverSet") private var preferCoverSet = false
    @AppStorage("reader.shelfCoverFillMode") private var fillMode = "保持比例"

    var body: some View {
        Group {
            if !preferCoverSet, let data = book.coverData, let image = UIImage(data: data) {
                coverImage(image)
            } else if let def = BookCoverView.defaultCoverImage {
                coverImage(def)
            } else if let data = book.coverData, let image = UIImage(data: data) {
                coverImage(image)
            } else {
                generated
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }

    private func coverImage(_ image: UIImage) -> some View {
        Image(uiImage: image)
            .resizable()
            .aspectRatio(contentMode: fillMode == "填满" ? .fill : .fit)
    }

    static var defaultCoverImage: UIImage? {
        guard let name = UserDefaults.standard.string(forKey: "shelfDefaultCover"), !name.isEmpty else { return nil }
        guard let p = Bundle.main.path(forResource: name, ofType: "png") else { return nil }
        return UIImage(contentsOfFile: p)
    }

    private var generated: some View {
        ZStack {
            LinearGradient(colors: gradient, startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(spacing: 4) {
                Text(shortTitle)
                    .font(.system(size: min(width, height) * 0.32, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(book.title)
                    .font(.system(size: max(8, min(width, height) * 0.09)))
                    .foregroundColor(.white.opacity(0.85))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .padding(4)
        }
    }

    private var shortTitle: String {
        let t = book.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "书" : String(t.prefix(2))
    }

    private var gradient: [Color] {
        var seed = 0
        for scalar in book.title.unicodeScalars {
            seed = (seed &* 31 &+ Int(scalar.value)) & 0x7fffffff
        }
        let hue = Double(seed % 360) / 360.0
        return [Color(hue: hue, saturation: 0.5, brightness: 0.78),
                Color(hue: (hue + 0.08).truncatingRemainder(dividingBy: 1), saturation: 0.6, brightness: 0.55)]
    }
}