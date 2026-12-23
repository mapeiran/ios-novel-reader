import Foundation

/// 角色高亮：读书时把角色名染成指定颜色
struct BookRole: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var colorHex: String
}
