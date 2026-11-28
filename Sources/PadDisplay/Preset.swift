// 现代全面屏 iPad 系列与显示预设（移除 iPhone 与旧款 Home 键 iPad）
// HiDPI：逻辑尺寸 = 像素 / 2。同一型号内的「原生」与备用模式（「更多空间」或 mini「舒适大字」）共用同一块虚拟屏，秒切不断线。
import Foundation

enum IPadSeries: String, Equatable, CaseIterable, Identifiable {
    case air
    case pro
    case mini

    var id: String { rawValue }

    var title: String {
        switch self {
        case .air: return "Air"
        case .pro: return "Pro"
        case .mini: return "mini"
        }
    }

    var displayName: String {
        switch self {
        case .air: return "iPad Air"
        case .pro: return "iPad Pro"
        case .mini: return "iPad mini"
        }
    }

    var subtitle: String {
        switch self {
        case .air: return "含同屏 iPad 10/11 代"
        case .pro: return "M1–M5 全面屏 Pro"
        case .mini: return "8.3\" 全面屏 mini 6/7"
        }
    }
}

enum DisplayDensity: String, Equatable, CaseIterable, Identifiable {
    case native
    case alternate

    var id: String { rawValue }

    func label(for series: IPadSeries) -> String {
        switch self {
        case .native: return "原生"
        case .alternate: return series == .mini ? "舒适大字" : "更多空间"
        }
    }

    func pillTitle(for series: IPadSeries) -> String {
        switch self {
        case .native: return "原生点对点"
        case .alternate: return series == .mini ? "舒适大字 0.85×" : "更多空间 1.2×"
        }
    }
}

struct IPadModel: Equatable, Identifiable {
    let id: String
    let displayProductID: UInt32
    let series: IPadSeries
    let name: String
    let shortName: String
    let generations: String
    let aspectLabel: String
    let nativeWidth: Int
    let nativeHeight: Int
    let altWidth: Int
    let altHeight: Int

    var nativePreset: Preset {
        Preset(
            id: "\(id)-native",
            modelID: id,
            series: series,
            modelName: name,
            shortModelName: shortName,
            aspectLabel: aspectLabel,
            title: DisplayDensity.native.label(for: series),
            density: .native,
            pixelWidth: nativeWidth,
            pixelHeight: nativeHeight
        )
    }

    var alternatePreset: Preset {
        Preset(
            id: series == .mini ? "\(id)-large" : "\(id)-more",
            modelID: id,
            series: series,
            modelName: name,
            shortModelName: shortName,
            aspectLabel: aspectLabel,
            title: DisplayDensity.alternate.label(for: series),
            density: .alternate,
            pixelWidth: altWidth,
            pixelHeight: altHeight
        )
    }

    func preset(for density: DisplayDensity) -> Preset {
        density == .native ? nativePreset : alternatePreset
    }

    // MARK: - Air
    static let air11 = IPadModel(
        id: "air-11",
        displayProductID: 0x0101,
        series: .air,
        name: "iPad Air 11\" / 10.9\"",
        shortName: "Air 11\"",
        generations: "Air 4/5 · M2/M3 · iPad 10/11",
        aspectLabel: "59:41",
        nativeWidth: 2360, nativeHeight: 1640,
        altWidth: 2832, altHeight: 1968
    )

    static let air13 = IPadModel(
        id: "air-13",
        displayProductID: 0x0102,
        series: .air,
        name: "iPad Air 13\"",
        shortName: "Air 13\"",
        generations: "Air M2 / M3",
        aspectLabel: "4:3",
        nativeWidth: 2732, nativeHeight: 2048,
        altWidth: 3280, altHeight: 2460
    )

    // MARK: - Pro
    static let pro11M4 = IPadModel(
        id: "pro-11-m4",
        displayProductID: 0x0201,
        series: .pro,
        name: "iPad Pro 11\" (M4+)",
        shortName: "Pro 11\" M4+",
        generations: "Pro 11\" M4 / M5",
        aspectLabel: "1.45:1",
        nativeWidth: 2420, nativeHeight: 1668,
        altWidth: 2904, altHeight: 2000
    )

    static let pro11M1 = IPadModel(
        id: "pro-11-m1",
        displayProductID: 0x0202,
        series: .pro,
        name: "iPad Pro 11\" (M1–M2)",
        shortName: "Pro 11\"",
        generations: "Pro 11\" 2018–2022",
        aspectLabel: "1.43:1",
        nativeWidth: 2388, nativeHeight: 1668,
        altWidth: 2864, altHeight: 2000
    )

    static let pro13M4 = IPadModel(
        id: "pro-13-m4",
        displayProductID: 0x0203,
        series: .pro,
        name: "iPad Pro 13\" (M4+)",
        shortName: "Pro 13\" M4+",
        generations: "Pro 13\" M4 / M5",
        aspectLabel: "4:3",
        nativeWidth: 2752, nativeHeight: 2064,
        altWidth: 3296, altHeight: 2472
    )

    static let pro129M1 = IPadModel(
        id: "pro-129-m1",
        displayProductID: 0x0204,
        series: .pro,
        name: "iPad Pro 12.9\" (M1–M2)",
        shortName: "Pro 12.9\"",
        generations: "Pro 12.9\" 2018–2022",
        aspectLabel: "4:3",
        nativeWidth: 2732, nativeHeight: 2048,
        altWidth: 3280, altHeight: 2460
    )

    // MARK: - mini
    static let mini8 = IPadModel(
        id: "mini-8",
        displayProductID: 0x0301,
        series: .mini,
        name: "iPad mini 8.3\"",
        shortName: "mini 8.3\"",
        generations: "mini 6 / A17 Pro",
        aspectLabel: "3:2",
        nativeWidth: 2266, nativeHeight: 1488,
        altWidth: 1928, altHeight: 1264
    )

    static let all: [IPadModel] = [air11, air13, pro11M4, pro11M1, pro13M4, pro129M1, mini8]

    static func models(in series: IPadSeries) -> [IPadModel] {
        all.filter { $0.series == series }
    }

    static func named(_ id: String) -> IPadModel? {
        all.first { $0.id == id }
    }
}

struct Preset: Equatable, Identifiable {
    let id: String
    let modelID: String
    let series: IPadSeries
    let modelName: String
    let shortModelName: String
    let aspectLabel: String
    let title: String
    let density: DisplayDensity
    let pixelWidth: Int
    let pixelHeight: Int

    var pointWidth: Int { pixelWidth / 2 }
    var pointHeight: Int { pixelHeight / 2 }
    var sizeLabel: String { "\(pointWidth)×\(pointHeight)" }
    var pixelLabel: String { "\(pixelWidth)×\(pixelHeight)" }

    var model: IPadModel { IPadModel.named(modelID) ?? .air11 }
    var displayProductID: UInt32 { model.displayProductID }

    /// 同一块虚拟屏上可瞬时切换的备用模式
    var alternate: Preset {
        density == .native ? model.alternatePreset : model.nativePreset
    }

    func switchButtonTitle(usingAlternate: Bool) -> String {
        let next = usingAlternate ? self : alternate
        return "切到\(next.title)"
    }

    static let all: [Preset] = IPadModel.all.flatMap { [$0.nativePreset, $0.alternatePreset] }

    /// 覆盖 Air / Pro / mini 的代表性自测机型
    static let selfTestTargets: [Preset] = [
        IPadModel.air11.nativePreset,
        IPadModel.pro11M4.nativePreset,
        IPadModel.pro13M4.nativePreset,
        IPadModel.mini8.nativePreset,
    ]

    static func named(_ id: String) -> Preset? {
        switch id {
        case "ipad-native": return IPadModel.air11.nativePreset
        case "ipad-more": return IPadModel.air11.alternatePreset
        default: return all.first { $0.id == id }
        }
    }
}
