import SwiftUI
import Translation

@available(iOS 18.0, *)
struct TranslationSheet: View {
    let text: String

    @Environment(\.dismiss) private var dismiss
    @State private var configuration: TranslationSession.Configuration?
    @State private var result = ""
    @State private var errorText = ""

    var body: some View {
        NavigationStack {
            List {
                Section("原文") {
                    Text(text).textSelection(.enabled)
                }
                Section("译文") {
                    if !result.isEmpty {
                        Text(result).textSelection(.enabled)
                    } else if !errorText.isEmpty {
                        Text(errorText).foregroundColor(.red)
                    } else {
                        HStack { ProgressView(); Text("翻译中…") }
                    }
                }
            }
            .navigationTitle("翻译")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("关闭") { dismiss() } }
            .onAppear {
                configuration = TranslationSession.Configuration(
                    source: nil, target: Locale.Language(identifier: "zh-Hans"))
            }
            .translationTask(configuration) { session in
                do {
                    let response = try await session.translate(text)
                    result = response.targetText
                } catch {
                    errorText = "翻译失败：\(error.localizedDescription)"
                }
            }
        }
    }
}
