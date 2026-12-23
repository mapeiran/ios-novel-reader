import SwiftUI

struct CoverCandidate: Identifiable {
    let id = UUID()
    let title: String
    let url: String
}

/// 在线封面候选列表
struct CoverMatchView: View {
    let candidates: [CoverCandidate]
    let onSelect: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(candidates) { c in
                Button {
                    onSelect(c.url)
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        AsyncImage(url: URL(string: c.url)) { image in
                            image.resizable().scaledToFit()
                        } placeholder: {
                            ProgressView()
                        }
                        .frame(width: 50, height: 70)
                        Text(c.title).lineLimit(2)
                    }
                }
                .foregroundColor(.primary)
            }
            .navigationTitle("选择封面")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("关闭") { dismiss() } }
        }
    }
}
