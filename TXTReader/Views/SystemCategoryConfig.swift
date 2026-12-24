import SwiftUI

/// 系统分类（Readingo 手机版）：未分类 / 喜欢 / 未读 / 已读 / 阅读中 / 弃文
enum SystemCategoryKey: String, CaseIterable, Identifiable {
    case uncategorized, favorite, unread, finished, reading, abandoned
    var id: String { rawValue }

    var title: String {
        switch self {
        case .uncategorized: return "未分类"
        case .favorite: return "喜欢"
        case .unread: return "未读"
        case .finished: return "已读"
        case .reading: return "阅读中"
        case .abandoned: return "弃文"
        }
    }

    var badge: String {
        switch self {
        case .uncategorized: return "N"
        case .favorite: return "heart"
        case .unread: return "U"
        case .finished: return "F"
        case .reading: return "R"
        case .abandoned: return "X"
        }
    }
}

final class SystemCategoryStore: ObservableObject {
    static let shared = SystemCategoryStore()
    private let d = UserDefaults.standard

    @Published var order: [SystemCategoryKey]
    @Published var hidden: Set<String>

    init() {
        if d.bool(forKey: "sysCategoryOrderSet") {
            order = (d.string(forKey: "sysCategoryOrder") ?? "")
                .split(separator: ",").map(String.init).compactMap(SystemCategoryKey.init(rawValue:))
        } else {
            order = SystemCategoryKey.allCases
        }
        hidden = Set(d.stringArray(forKey: "sysCategoryHidden") ?? [])
    }

    private func saveOrder() {
        d.set(order.map(\.rawValue).joined(separator: ","), forKey: "sysCategoryOrder")
        d.set(true, forKey: "sysCategoryOrderSet")
    }

    var visible: [SystemCategoryKey] { order.filter { !hidden.contains($0.rawValue) } }

    func setVisible(_ key: SystemCategoryKey, _ visible: Bool) {
        if visible { hidden.remove(key.rawValue) } else { hidden.insert(key.rawValue) }
        d.set(Array(hidden), forKey: "sysCategoryHidden")
    }

    func move(from source: IndexSet, to destination: Int) {
        order.move(fromOffsets: source, toOffset: destination)
        saveOrder()
    }

    func delete(_ key: SystemCategoryKey) {
        order.removeAll { $0 == key }
        hidden.insert(key.rawValue)
        saveOrder()
        d.set(Array(hidden), forKey: "sysCategoryHidden")
    }

    func reset() {
        order = SystemCategoryKey.allCases
        hidden = []
        d.removeObject(forKey: "sysCategoryOrder")
        d.removeObject(forKey: "sysCategoryHidden")
        d.set(false, forKey: "sysCategoryOrderSet")
    }
}

/// Readingo iPhone「系统分类配置」页
struct SystemCategoryConfigView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appPalette) private var palette
    @ObservedObject private var store = SystemCategoryStore.shared

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(palette.textPrimary)
                            .frame(width: 36, height: 36)
                            .background(palette.surface, in: Circle())
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Button("恢复默认") { store.reset() }
                        .font(.system(size: 14))
                        .foregroundColor(palette.brand)
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(palette.surface, in: Capsule())
                        .overlay(Capsule().stroke(palette.divider.opacity(0.4), lineWidth: 1))
                        .buttonStyle(.plain)
                }
                Text("系统分类配置")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(palette.textPrimary)
            }
            .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 10)

            List {
                ForEach(store.order) { key in
                    HStack(spacing: 12) {
                        badge(key)
                        Text(key.title)
                            .font(.system(size: 16))
                            .foregroundColor(store.hidden.contains(key.rawValue) ? palette.textTertiary : palette.textPrimary)
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { !store.hidden.contains(key.rawValue) },
                            set: { store.setVisible(key, $0) }))
                            .labelsHidden()
                            .tint(palette.brand)
                    }
                    .listRowBackground(palette.surface)
                }
                .onMove { from, to in store.move(from: from, to: to) }
                .onDelete { idx in
                    let keys = idx.compactMap { i in store.order.indices.contains(i) ? store.order[i] : nil }
                    for k in keys { store.delete(k) }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.editMode, .constant(.active))

            Text("可调整系统分类的显示状态和排列次序。关闭开关隐藏后，在顶部下拉菜单和移动分类等位置也将不再显示。")
                .font(.system(size: 12))
                .foregroundColor(palette.textSecondary)
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
        }
        .background(palette.background.ignoresSafeArea())
    }

    @ViewBuilder
    private func badge(_ key: SystemCategoryKey) -> some View {
        if key == .favorite {
            Image(systemName: "heart")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(palette.brand)
                .frame(width: 22)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 4)
                    .stroke(palette.brand, lineWidth: 1)
                    .frame(width: 20, height: 20)
                Text(key.badge)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(palette.brand)
            }
            .frame(width: 22)
        }
    }
}