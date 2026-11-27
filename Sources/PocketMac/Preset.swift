// 支持设备与显示预设：
// - iPad Air 5 横屏（59:41 比例）：原生点对点 1180×820pt（2360×1640px）与更多空间 1416×984pt（2832×1968px）
// - iPhone 竖屏（~19.5:9 比例）：大字 660×1434pt、标准 800×1738pt、临时宽屏 1080×2346pt
// HiDPI：逻辑尺寸 = 像素 / 2。同一设备内的切换模式与预设共用同一块虚拟屏，只切换模式不重建屏。
enum DeviceKind: String, Equatable, CaseIterable {
    case ipadAir5
    case iphone

    var title: String {
        switch self {
        case .ipadAir5: return "iPad Air 5"
        case .iphone: return "iPhone"
        }
    }

    var modeLabel: String {
        switch self {
        case .ipadAir5: return "iPad Air 5 模式"
        case .iphone: return "手机模式"
        }
    }

    var activeSymbolName: String {
        switch self {
        case .ipadAir5: return "ipad.landscape"
        case .iphone: return "iphone.circle.fill"
        }
    }
}

struct Preset: Equatable {
    let id: String
    let device: DeviceKind
    let title: String
    let pixelWidth: Int
    let pixelHeight: Int

    var pointWidth: Int { pixelWidth / 2 }
    var pointHeight: Int { pixelHeight / 2 }
    var sizeLabel: String { "\(pointWidth)×\(pointHeight)" }

    static let ipadNative = Preset(id: "ipad-native", device: .ipadAir5, title: "原生", pixelWidth: 2360, pixelHeight: 1640)
    static let ipadMore = Preset(id: "ipad-more", device: .ipadAir5, title: "更多空间", pixelWidth: 2832, pixelHeight: 1968)

    static let large = Preset(id: "large", device: .iphone, title: "大字", pixelWidth: 1320, pixelHeight: 2868)
    static let standard = Preset(id: "standard", device: .iphone, title: "标准", pixelWidth: 1600, pixelHeight: 3476)
    /// 临时宽屏：macOS 26 的保存/打开面板最小宽 982pt，加上左侧 Dock 仍需 ≥1040pt 才放得下。
    /// 与两档手机预设同一块虚拟屏、同一比例，只切换模式，不重建虚拟屏（UU 里选中的屏不变）
    static let wide = Preset(id: "wide", device: .iphone, title: "宽屏", pixelWidth: 2160, pixelHeight: 4692)

    static let all = [ipadNative, ipadMore, large, standard]

    static func presets(for device: DeviceKind) -> [Preset] {
        all.filter { $0.device == device }
    }

    static func named(_ id: String) -> Preset? { all.first { $0.id == id } }

    /// 同一块虚拟屏上可瞬时切换的备用模式
    var alternate: Preset {
        switch id {
        case Self.ipadNative.id: return .ipadMore
        case Self.ipadMore.id: return .ipadNative
        default: return .wide
        }
    }

    var menuTitle: String {
        id == Self.ipadNative.id ? "原生（1180×820 · 点对点）" : "\(title)（\(sizeLabel)）"
    }

    func switchButtonTitle(usingAlternate: Bool) -> String {
        switch device {
        case .iphone:
            return usingAlternate ? "切回\(title)" : "临时宽屏"
        case .ipadAir5:
            let next = usingAlternate ? self : alternate
            return "切到\(next.title)"
        }
    }

    func switchMenuTitle(usingAlternate: Bool) -> String {
        switch device {
        case .iphone:
            return usingAlternate
                ? "切回\(title)（\(sizeLabel)）"
                : "临时宽屏（\(alternate.sizeLabel)，放得下保存/打开面板）"
        case .ipadAir5:
            let next = usingAlternate ? self : alternate
            return "切换到\(next.title)（\(next.sizeLabel)）"
        }
    }
}
