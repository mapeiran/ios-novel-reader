import SwiftUI

/// 书架分类管理：新建 / 子分类 / 重命名 / 删除
struct CategoryManagementView: View {
    @EnvironmentObject var library: LibraryStore
    @ObservedObject var store = CategoryStore.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appPalette) private var palette

    @State private var newName = ""
    @State private var newParent: UUID?
    @State private var editing: BookCategory?
    @State private var editName = ""
    @State private var showEdit = false

    var body: some View {
        NavigationStack {
            List {
                Section("新建分类") {
                    HStack {
                        TextField("分类名", text: $newName)
                        Button("添加") { addCategory() }
                            .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    Picker("父分类（可选）", selection: $newParent) {
                        Text("无（顶级分类）").tag(UUID?.none)
                        ForEach(store.categories) { c in
                            Text(store.path(of: c)).tag(UUID?.some(c.id))
                        }
                    }
                }

                Section("全部分类（\(store.categories.count)）") {
                    if store.categories.isEmpty {
                        Text("还没有分类").foregroundColor(.secondary)
                    }
                    ForEach(store.categories) { c in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.path(of: c))
                                Text("\(bookCount(c)) 本").font(.caption).foregroundColor(.secondary)
                            }
                            Spacer()
                            Menu {
                                Button("重命名") {
                                    editing = c
                                    editName = c.name
                                    showEdit = true
                                }
                                Button("删除", role: .destructive) { deleteCategory(c) }
                            } label: {
                                Image(systemName: "ellipsis")
                            }
                        }
                    }
                }

                Section {
                    Text("子分类显示为「父 / 子」。删除分类不会删书，书会回到未分类。")
                        .font(.caption).foregroundColor(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("分类管理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("完成") { dismiss() } }
            }
            .alert("重命名分类", isPresented: $showEdit) {
                TextField("分类名", text: $editName)
                Button("确定") {
                    if let e = editing {
                        let n = editName.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !n.isEmpty { store.rename(e.id, to: n) }
                    }
                }
                Button("取消", role: .cancel) {}
            }
        }
    }

    private func bookCount(_ c: BookCategory) -> Int {
        let ids = Set([c.id] + store.descendants(of: c.id))
        return library.books.filter { b in
            if let cid = b.categoryID { return ids.contains(cid) }
            return false
        }.count
    }

    private func addCategory() {
        let n = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else { return }
        _ = store.add(name: n, parentID: newParent)
        newName = ""
    }

    private func deleteCategory(_ c: BookCategory) {
        let ids = Set([c.id] + store.descendants(of: c.id))
        for var b in library.books where b.categoryID.map({ ids.contains($0) }) == true {
            b.categoryID = nil
            library.update(b)
        }
        store.delete(c.id)
    }
}
