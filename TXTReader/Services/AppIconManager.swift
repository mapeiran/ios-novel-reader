import UIKit

enum AppIconManager {
    struct Option: Identifiable {
        let name: String?
        let title: String
        var id: String { name ?? "default" }
    }

    static let options: [Option] = [
        Option(name: nil, title: "默认（深蓝 / 金色）"),
        Option(name: "AppIconSky", title: "天空蓝"),
        Option(name: "AppIconCoral", title: "珊瑚粉"),
        Option(name: "AppIconBamboo", title: "竹绿")
    ]

    static var current: String? { UIApplication.shared.alternateIconName }

    static func set(_ name: String?) {
        guard UIApplication.shared.supportsAlternateIcons else { return }
        UIApplication.shared.setAlternateIconName(name) { _ in }
    }
}
