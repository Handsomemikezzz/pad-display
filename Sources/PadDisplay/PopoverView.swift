// 状态栏弹出面板 UI（参考简洁浅色卡片风格：系列分段、模式切换胶囊、4 栏规格摘要与机型列表）
import AppKit
import SwiftUI

@MainActor
final class AppViewModel: ObservableObject {
    @Published var phase: VirtualScreen.Phase = .idle
    @Published var currentPreset: Preset?
    @Published var desiredPreset: Preset?
    @Published var usingAlternate = false
    @Published var showingAlternate = false
    @Published var statusText = "虚拟屏未开启"
    @Published var isClean = true

    @Published var selectedSeries: IPadSeries {
        didSet { UserDefaults.standard.set(selectedSeries.rawValue, forKey: Self.seriesKey) }
    }
    @Published var selectedDensity: DisplayDensity {
        didSet { UserDefaults.standard.set(selectedDensity.rawValue, forKey: Self.densityKey) }
    }
    @Published var lastModelID: String {
        didSet { UserDefaults.standard.set(lastModelID, forKey: Self.modelKey) }
    }

    var onEnter: ((Preset) -> Void)?
    var onSetAlternate: ((Bool) -> Void)?
    var onExitScreen: (() -> Void)?
    var onOpenLog: (() -> Void)?
    var onQuit: (() -> Void)?

    private static let seriesKey = "ui.selectedSeries"
    private static let densityKey = "ui.selectedDensity"
    private static let modelKey = "ui.lastModelID"

    init() {
        let s = IPadSeries(rawValue: UserDefaults.standard.string(forKey: Self.seriesKey) ?? "") ?? .air
        let d = DisplayDensity(rawValue: UserDefaults.standard.string(forKey: Self.densityKey) ?? "") ?? .native
        let m = UserDefaults.standard.string(forKey: Self.modelKey) ?? IPadModel.air11.id
        self.selectedSeries = s
        self.selectedDensity = d
        self.lastModelID = m
    }

    func sync(from screen: VirtualScreen) {
        phase = screen.phase
        currentPreset = screen.current
        desiredPreset = screen.desiredPreset
        usingAlternate = screen.usingAlternate
        showingAlternate = screen.showingAlternate
        statusText = screen.statusText
        isClean = screen.isClean
        if let active = displayedActivePreset {
            selectedSeries = active.series
            selectedDensity = active.density
            lastModelID = active.modelID
        }
    }

    /// 当前运行中或进入中的实际目标预设
    var displayedActivePreset: Preset? {
        switch phase {
        case .active:
            guard let cur = currentPreset else { return nil }
            return usingAlternate ? cur.alternate : cur
        case .entering:
            return desiredPreset
        default:
            return nil
        }
    }

    /// 摘要卡片展示的预设（运行中显示实际生效预设；未开启时预览当前标签下的机型）
    var summaryPreset: Preset {
        if let active = displayedActivePreset { return active }
        let models = IPadModel.models(in: selectedSeries)
        let model = models.first { $0.id == lastModelID } ?? models.first ?? .air11
        return model.preset(for: selectedDensity)
    }

    func isModelActive(_ model: IPadModel) -> Bool {
        guard let active = displayedActivePreset else { return false }
        return active.modelID == model.id
    }

    func selectDensity(_ density: DisplayDensity) {
        selectedDensity = density
        if phase == .active, let cur = currentPreset, cur.series == selectedSeries {
            onSetAlternate?(density != cur.density)
        }
    }

    func selectModel(_ model: IPadModel) {
        lastModelID = model.id
        if phase == .active, let cur = currentPreset, cur.modelID == model.id {
            let needAlt = selectedDensity != cur.density
            if needAlt != usingAlternate { onSetAlternate?(needAlt) }
            return
        }
        onEnter?(model.preset(for: selectedDensity))
    }

    // MARK: - 离屏快照渲染（用于视觉验收，不创建虚拟屏）

    static func renderPreviewPNGs(to dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let idleVM = AppViewModel()
        idleVM.phase = .idle
        idleVM.selectedSeries = .air
        idleVM.selectedDensity = .native
        idleVM.lastModelID = IPadModel.air11.id
        render(view: PopoverView(model: idleVM), to: dir.appendingPathComponent("popover-idle.png"))

        let activeVM = AppViewModel()
        activeVM.phase = .active
        activeVM.currentPreset = IPadModel.air11.nativePreset
        activeVM.selectedSeries = .air
        activeVM.selectedDensity = .native
        activeVM.lastModelID = IPadModel.air11.id
        activeVM.statusText = "Air 11\" · 原生 1180×820"
        render(view: PopoverView(model: activeVM), to: dir.appendingPathComponent("popover-active.png"))

        let proVM = AppViewModel()
        proVM.phase = .idle
        proVM.selectedSeries = .pro
        proVM.selectedDensity = .native
        proVM.lastModelID = IPadModel.pro11M4.id
        render(view: PopoverView(model: proVM), to: dir.appendingPathComponent("popover-pro.png"))

        render(view: PopoverView(model: activeVM), appearance: .darkAqua, to: dir.appendingPathComponent("popover-dark.png"))

        let cardVM = ReturnCardViewModel(
            modelTitle: "Air 11\" · 更多空间",
            specDetail: "1416×984 pt · 2832×1968 px"
        )
        render(view: ReturnCardView(model: cardVM), appearance: .aqua, to: dir.appendingPathComponent("return-card-light.png"))
        render(view: ReturnCardView(model: cardVM), appearance: .darkAqua, to: dir.appendingPathComponent("return-card-dark.png"))
    }

    private static func render<V: View>(view: V, appearance: NSAppearance.Name = .aqua, to url: URL) {
        let themed = view.preferredColorScheme(appearance == .darkAqua ? .dark : .light)
        let hosting = NSHostingView(rootView: themed)
        hosting.appearance = NSAppearance(named: appearance)
        let size = hosting.fittingSize
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.layoutSubtreeIfNeeded()
        guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { return }
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

// MARK: - 自适应浅/深色主题调色板（参考图 2 薄荷绿 + 卡片风）

private struct Palette {
    let dark: Bool

    var canvas: Color { dark ? Color(red: 0.10, green: 0.11, blue: 0.11) : Color(red: 0.955, green: 0.968, blue: 0.962) }
    var card: Color { dark ? Color(red: 0.145, green: 0.16, blue: 0.155) : Color.white }
    var pillBg: Color { dark ? Color.white.opacity(0.06) : Color.white.opacity(0.85) }
    var border: Color { dark ? Color.white.opacity(0.09) : Color.black.opacity(0.075) }
    var divider: Color { dark ? Color.white.opacity(0.08) : Color.black.opacity(0.065) }
    var rowHover: Color { dark ? Color.white.opacity(0.05) : Color.black.opacity(0.025) }

    var ink: Color { dark ? Color.white.opacity(0.92) : Color(red: 0.11, green: 0.13, blue: 0.12) }
    var secondary: Color { dark ? Color.white.opacity(0.55) : Color(red: 0.43, green: 0.47, blue: 0.45) }
    var muted: Color { dark ? Color.white.opacity(0.38) : Color(red: 0.56, green: 0.60, blue: 0.58) }

    var accent: Color { dark ? Color(red: 0.30, green: 0.85, blue: 0.52) : Color(red: 0.08, green: 0.56, blue: 0.30) }
    var accentTint: Color { dark ? Color(red: 0.16, green: 0.34, blue: 0.23) : Color(red: 0.885, green: 0.960, blue: 0.910) }
    var accentBorder: Color { dark ? Color(red: 0.30, green: 0.85, blue: 0.52).opacity(0.35) : Color(red: 0.08, green: 0.56, blue: 0.30).opacity(0.18) }

    var danger: Color { dark ? Color(red: 0.98, green: 0.45, blue: 0.42) : Color(red: 0.80, green: 0.21, blue: 0.19) }
    var dangerTint: Color { dark ? Color(red: 0.38, green: 0.16, blue: 0.16) : Color(red: 0.985, green: 0.915, blue: 0.910) }
    var dangerBorder: Color { dark ? Color(red: 0.98, green: 0.45, blue: 0.42).opacity(0.35) : Color(red: 0.80, green: 0.21, blue: 0.19).opacity(0.18) }
}

// MARK: - 主面板视图

struct PopoverView: View {
    @ObservedObject var model: AppViewModel
    @Environment(\.colorScheme) private var colorScheme
    @State private var hoveredModelID: String?

    private var p: Palette { Palette(dark: colorScheme == .dark) }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            headerBar
            seriesTabBar
            densityControlBar
            if let alert = alertMessage { alertBanner(alert) }
            summaryMetricCard
            modelListCard
            footerBar
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .frame(width: 392)
        .background(p.canvas)
    }

    // MARK: 1. 顶栏

    private var headerBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "ipad.landscape")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(p.ink)
            Text("PadDisplay")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(p.ink)

            Spacer()

            statusPill

            Button {
                model.onOpenLog?()
            } label: {
                Image(systemName: "doc.text")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(p.secondary)
                    .frame(width: 26, height: 26)
                    .background(p.card)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(p.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("打开日志")
        }
    }

    private var statusPill: some View {
        let (label, fg, bg, stroke): (String, Color, Color, Color) = {
            switch model.phase {
            case .active:
                return ("● 已开启", p.accent, p.accentTint, p.accentBorder)
            case .entering:
                return ("● 开启中", p.accent, p.accentTint, p.accentBorder)
            case .exiting:
                return ("● 退出中", p.secondary, p.card, p.border)
            case .failed, .wedged:
                return ("● 异常", p.danger, p.dangerTint, p.dangerBorder)
            case .idle:
                return ("未开启", p.secondary, p.card, p.border)
            }
        }()
        return Text(label)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(fg)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(bg)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(stroke, lineWidth: 1))
    }

    // MARK: 2. 系列分段栏（Air / Pro / mini）

    private var seriesTabBar: some View {
        HStack(spacing: 6) {
            ForEach(IPadSeries.allCases) { series in
                let selected = model.selectedSeries == series
                let count = IPadModel.models(in: series).count
                Button {
                    withAnimation(.easeOut(duration: 0.14)) {
                        model.selectedSeries = series
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(series.title)
                            .font(.system(size: 12.5, weight: selected ? .semibold : .medium))
                        Text("\(count)")
                            .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                            .foregroundStyle(selected ? p.accent.opacity(0.85) : p.muted)
                    }
                    .foregroundStyle(selected ? p.accent : p.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(selected ? p.accentTint : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(selected ? p.accentBorder : Color.clear, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: 3. 密度开关与退出操作栏

    private var densityControlBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 2) {
                ForEach(DisplayDensity.allCases) { density in
                    let selected = model.selectedDensity == density
                    Button {
                        model.selectDensity(density)
                    } label: {
                        Text(density.pillTitle(for: model.selectedSeries))
                            .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                            .foregroundStyle(selected ? p.accent : p.secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(selected ? p.accentTint : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
            .background(p.pillBg)
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(p.border, lineWidth: 1))

            Spacer()

            if model.phase == .active || model.phase == .entering {
                Button {
                    model.onExitScreen?()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "power")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text("退出虚拟屏")
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .foregroundStyle(p.danger)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5.5)
                    .background(p.dangerTint)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(p.dangerBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
            } else {
                Text("横屏满屏 · HiDPI")
                    .font(.system(size: 11))
                    .foregroundStyle(p.muted)
            }
        }
    }

    // MARK: 错误提示横幅

    private var alertMessage: String? {
        switch model.phase {
        case .failed(let why):
            return "开启失败：\(why)\(model.isClean ? "（已恢复原桌面）" : "，正在清理…")"
        case .wedged:
            return "显示服务无响应：请退出 PadDisplay，必要时注销"
        default:
            return nil
        }
    }

    private func alertBanner(_ text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11.5))
                .foregroundStyle(p.danger)
            Text(text)
                .font(.system(size: 11.5))
                .foregroundStyle(p.danger)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(p.dangerTint)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(p.dangerBorder, lineWidth: 1))
    }

    // MARK: 4. 四栏摘要指标卡

    private var summaryMetricCard: some View {
        let spec = model.summaryPreset
        let isLive = model.phase == .active || model.phase == .entering
        let statusTitle: String = {
            switch model.phase {
            case .active: return "运行中"
            case .entering: return "开启中"
            case .exiting: return "退出中"
            case .failed, .wedged: return "异常"
            case .idle: return "就绪"
            }
        }()
        let statusColor: Color = {
            switch model.phase {
            case .active, .entering: return p.accent
            case .failed, .wedged: return p.danger
            default: return p.ink
            }
        }()

        return HStack(spacing: 0) {
            metricCell(
                label: "当前状态",
                value: statusTitle,
                caption: isLive ? "\(spec.shortModelName) · \(spec.title)" : "预览 \(spec.shortModelName)",
                valueColor: statusColor
            )
            metricDivider
            metricCell(
                label: "逻辑尺寸",
                value: spec.sizeLabel,
                caption: "pt 工作区",
                valueColor: p.ink
            )
            metricDivider
            metricCell(
                label: "渲染像素",
                value: spec.pixelLabel,
                caption: "HiDPI @2x",
                valueColor: p.ink
            )
            metricDivider
            metricCell(
                label: "屏幕比例",
                value: spec.aspectLabel,
                caption: "横屏无黑边",
                valueColor: p.ink
            )
        }
        .padding(.vertical, 11)
        .background(p.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(p.border, lineWidth: 1))
    }

    private func metricCell(label: String, value: String, caption: String, valueColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 10.5))
                .foregroundStyle(p.muted)
            Text(value)
                .font(.system(size: 13.5, weight: .bold).monospacedDigit())
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(caption)
                .font(.system(size: 10))
                .foregroundStyle(p.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(p.divider)
            .frame(width: 1)
            .padding(.vertical, 4)
    }

    // MARK: 5. 机型选择卡片

    private var modelListCard: some View {
        let models = IPadModel.models(in: model.selectedSeries)
        let isBusy = model.phase == .exiting || model.phase == .wedged

        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(model.selectedSeries.displayName) 系列")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(p.ink)
                Text(model.selectedSeries.subtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(p.muted)
                Spacer()
                Text(model.phase == .active ? "点击切换机型" : "点击即开启")
                    .font(.system(size: 10.5))
                    .foregroundStyle(p.muted)
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 8)

            Divider().overlay(p.divider)

            ForEach(Array(models.enumerated()), id: \.element.id) { idx, item in
                if idx > 0 {
                    Divider().overlay(p.divider).padding(.horizontal, 12)
                }
                modelRow(item, disabled: isBusy)
            }
        }
        .background(p.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(p.border, lineWidth: 1))
    }

    private func modelRow(_ item: IPadModel, disabled: Bool) -> some View {
        let active = model.isModelActive(item)
        let activePreset = active ? model.displayedActivePreset : nil
        let targetPreset = activePreset ?? item.preset(for: model.selectedDensity)
        let hovered = hoveredModelID == item.id

        return Button {
            model.selectModel(item)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 9) {
                    Circle()
                        .fill(active ? p.accent : p.muted.opacity(0.45))
                        .frame(width: 6.5, height: 6.5)

                    Image(systemName: "ipad.landscape")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(active ? p.accent : p.secondary)
                        .frame(width: 18)

                    VStack(alignment: .leading, spacing: 1.5) {
                        HStack(spacing: 6) {
                            Text(item.name)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(p.ink)
                            if active {
                                Text(model.phase == .entering ? "开启中" : "运行中")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(p.accent)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1.5)
                                    .background(p.accentTint)
                                    .clipShape(Capsule())
                            }
                        }
                        Text(item.generations)
                            .font(.system(size: 10.5))
                            .foregroundStyle(p.muted)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 1.5) {
                        Text(targetPreset.sizeLabel)
                            .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
                            .foregroundStyle(active ? p.accent : p.ink)
                        Text("\(targetPreset.pixelLabel) · \(item.aspectLabel)")
                            .font(.system(size: 10).monospacedDigit())
                            .foregroundStyle(p.muted)
                    }
                }

                if active {
                    Capsule()
                        .fill(p.accent)
                        .frame(height: 3)
                        .padding(.leading, 15)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(active ? p.accentTint.opacity(0.32) : (hovered ? p.rowHover : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .onHover { inside in hoveredModelID = inside ? item.id : (hoveredModelID == item.id ? nil : hoveredModelID) }
    }

    // MARK: 6. 底栏

    private var footerBar: some View {
        HStack {
            Text("快捷键 ⌃⌥⌘9 退出虚拟屏")
                .font(.system(size: 11))
                .foregroundStyle(p.muted)

            Spacer()

            Button("退出") {
                model.onQuit?()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(p.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
        .padding(.top, 2)
    }
}
