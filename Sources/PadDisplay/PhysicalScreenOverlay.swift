// 物理屏退出提示卡：开启虚拟屏期间，在每一块非 PadDisplay 物理显示器中央显示常驻浮窗，
// 避免回到本机桌面时面对空副屏壁纸找不到退出入口；虚拟屏上不显示，零系统权限要求。
import AppKit
import CoreGraphics
import SwiftUI

private extension NSScreen {
    var displayID: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber).map {
            CGDirectDisplayID($0.uint32Value)
        }
    }
}

/// 允许在非激活状态下首次点击直接触发按钮，不必先点一次激活窗口
private final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private final class ReturnCardPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(contentView: NSView) {
        super.init(
            contentRect: NSRect(origin: .zero, size: contentView.fittingSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        level = .floating
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isMovableByWindowBackground = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        self.contentView = contentView
    }
}

@MainActor
final class ReturnCardViewModel: ObservableObject {
    @Published var modelTitle: String
    @Published var specDetail: String
    @Published var isExiting: Bool
    var onExit: (() -> Void)?

    init(
        modelTitle: String = "Air 11\" · 原生",
        specDetail: String = "1180×820 pt · 2360×1640 px",
        isExiting: Bool = false
    ) {
        self.modelTitle = modelTitle
        self.specDetail = specDetail
        self.isExiting = isExiting
    }
}

struct ReturnCardView: View {
    @ObservedObject var model: ReturnCardViewModel
    @Environment(\.colorScheme) private var colorScheme

    private var dark: Bool { colorScheme == .dark }
    private var cardBg: Color { dark ? Color(red: 0.13, green: 0.145, blue: 0.14).opacity(0.94) : Color.white.opacity(0.96) }
    private var innerBg: Color { dark ? Color.white.opacity(0.06) : Color(red: 0.955, green: 0.968, blue: 0.962) }
    private var border: Color { dark ? Color.white.opacity(0.12) : Color.black.opacity(0.09) }
    private var ink: Color { dark ? Color.white.opacity(0.94) : Color(red: 0.11, green: 0.13, blue: 0.12) }
    private var secondary: Color { dark ? Color.white.opacity(0.60) : Color(red: 0.42, green: 0.46, blue: 0.44) }
    private var muted: Color { dark ? Color.white.opacity(0.42) : Color(red: 0.56, green: 0.60, blue: 0.58) }
    private var accent: Color { dark ? Color(red: 0.30, green: 0.85, blue: 0.52) : Color(red: 0.08, green: 0.56, blue: 0.30) }
    private var accentTint: Color { dark ? Color(red: 0.16, green: 0.34, blue: 0.23) : Color(red: 0.885, green: 0.960, blue: 0.910) }
    private var accentBorder: Color { dark ? Color(red: 0.30, green: 0.85, blue: 0.52).opacity(0.35) : Color(red: 0.08, green: 0.56, blue: 0.30).opacity(0.18) }
    private var dangerBg: Color { dark ? Color(red: 0.86, green: 0.27, blue: 0.25) : Color(red: 0.82, green: 0.22, blue: 0.20) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "ipad.landscape.badge.play")
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(accent)

                Text("PadDisplay 虚拟屏运行中")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(ink)

                Spacer()

                Text("● 主屏模式")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(accentTint)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(accentBorder, lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(model.modelTitle)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(ink)
                    Spacer()
                    Text(model.specDetail)
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundStyle(secondary)
                }

                Text("应用窗口与程序坞当前位于 iPad 虚拟屏上；如需直接在本显示器操作，点击下方即可退出。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(11)
            .background(innerBg)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(border, lineWidth: 1))

            Button {
                model.onExit?()
            } label: {
                HStack(spacing: 7) {
                    if model.isExiting {
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)
                    } else {
                        Image(systemName: "power")
                            .font(.system(size: 12.5, weight: .bold))
                    }
                    Text(model.isExiting ? "正在退出虚拟屏…" : "退出虚拟屏，回到此显示器")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .background(dangerBg.opacity(model.isExiting ? 0.65 : 1.0))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(model.isExiting)

            HStack {
                Spacer()
                Text("也可随时按全局快捷键 ⌃⌥⌘9 退出")
                    .font(.system(size: 10.5))
                    .foregroundStyle(muted)
                Spacer()
            }
        }
        .padding(16)
        .frame(width: 356)
        .background(cardBg)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(border, lineWidth: 1))
    }
}

@MainActor
final class PhysicalScreenOverlay {
    private let screen: VirtualScreen
    private var entries: [CGDirectDisplayID: (panel: ReturnCardPanel, vm: ReturnCardViewModel)] = [:]

    init(screen: VirtualScreen) {
        self.screen = screen
    }

    func refresh() {
        switch screen.phase {
        case .active:
            showOrUpdate()
        case .exiting:
            for entry in entries.values {
                entry.vm.isExiting = true
            }
        case .idle, .entering, .failed, .wedged:
            hideAll()
        }
    }

    func hideAll() {
        guard !entries.isEmpty else { return }
        for entry in entries.values {
            entry.panel.close()
        }
        entries.removeAll()
        Log.info("物理屏提示卡：已关闭")
    }

    private func showOrUpdate() {
        guard let preset = screen.activePreset ?? screen.current else { return }
        let title = "\(preset.shortModelName) · \(preset.title)"
        let detail = "\(preset.sizeLabel) pt · \(preset.pixelLabel) px"

        let physicalScreens: [(CGDirectDisplayID, NSScreen)] = NSScreen.screens.compactMap { nsScreen in
            guard let id = nsScreen.displayID, !DisplayConfig.isOurs(id) else { return nil }
            return (id, nsScreen)
        }
        let activeIDs = Set(physicalScreens.map(\.0))

        for id in Array(entries.keys) where !activeIDs.contains(id) {
            entries.removeValue(forKey: id)?.panel.close()
            Log.info("物理屏提示卡：已移除断开的显示器 #\(id)")
        }

        for (id, nsScreen) in physicalScreens {
            if let existing = entries[id] {
                existing.vm.modelTitle = title
                existing.vm.specDetail = detail
                existing.vm.isExiting = false
                if !nsScreen.visibleFrame.intersects(existing.panel.frame) {
                    center(existing.panel, on: nsScreen)
                }
                existing.panel.orderFrontRegardless()
            } else {
                let vm = ReturnCardViewModel(modelTitle: title, specDetail: detail, isExiting: false)
                vm.onExit = { [weak self] in
                    Log.info("物理屏提示卡：点击退出虚拟屏")
                    self?.screen.exit()
                }
                let hosting = FirstMouseHostingView(rootView: ReturnCardView(model: vm))
                let panel = ReturnCardPanel(contentView: hosting)
                panel.setContentSize(hosting.fittingSize)
                center(panel, on: nsScreen)
                panel.orderFrontRegardless()
                entries[id] = (panel, vm)
                Log.info("物理屏提示卡：已在 #\(id) 显示")
            }
        }
    }

    private func center(_ panel: NSPanel, on nsScreen: NSScreen) {
        let vf = nsScreen.visibleFrame
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(
            x: (vf.midX - size.width / 2).rounded(),
            y: (vf.midY - size.height / 2).rounded()
        ))
    }
}
