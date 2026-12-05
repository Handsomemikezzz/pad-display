// 菜单栏入口：点击弹出 SwiftUI 卡片面板（iPad Air / Pro / mini 分类与状态摘要）
import AppKit
import SwiftUI

@MainActor
final class StatusBarController: NSObject, NSPopoverDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let screen: VirtualScreen
    private let popover = NSPopover()
    private let viewModel = AppViewModel()
    private var hostingController: NSHostingController<PopoverView>?
    private var outsideClickMonitor: Any?

    init(screen: VirtualScreen) {
        self.screen = screen
        super.init()

        viewModel.onEnter = { [weak self] preset in
            Log.info("面板：开启 \(preset.shortModelName) · \(preset.title)（\(preset.sizeLabel)）")
            self?.screen.enter(preset)
        }
        viewModel.onSetAlternate = { [weak self] on in
            guard let cur = self?.screen.current else { return }
            Log.info("面板：\(cur.switchButtonTitle(usingAlternate: !on))")
            self?.screen.setAlternate(on)
        }
        viewModel.onExitScreen = { [weak self] in
            Log.info("面板：退出虚拟屏")
            self?.screen.exit()
        }
        viewModel.onOpenLog = { [weak self] in
            self?.closePopover()
            LogWindowController.shared.show()
        }
        viewModel.onQuit = { [weak self] in
            self?.closePopover()
            NSApp.terminate(nil)
        }

        let hc = NSHostingController(rootView: PopoverView(model: viewModel))
        hc.sizingOptions = .preferredContentSize
        hostingController = hc

        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.contentViewController = hc

        if let button = item.button {
            button.target = self
            button.action = #selector(togglePopover(_:))
        }
        refresh()
    }

    func refresh() {
        viewModel.sync(from: screen)
        let on = screen.phase.isOn
        let symbol = on ? "ipad.landscape.badge.play" : "ipad.landscape"
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "PadDisplay")
            ?? NSImage(systemSymbolName: "ipad.landscape", accessibilityDescription: "PadDisplay")
        image?.isTemplate = true
        item.button?.image = image
        item.button?.toolTip = "PadDisplay：\(screen.statusText)"
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        if popover.isShown {
            closePopover()
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let button = item.button else { return }
        viewModel.sync(from: screen)
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        removeOutsideMonitor()
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in self?.closePopover() }
        }
    }

    private func closePopover() {
        popover.performClose(nil)
        removeOutsideMonitor()
    }

    private func removeOutsideMonitor() {
        if let m = outsideClickMonitor {
            NSEvent.removeMonitor(m)
            outsideClickMonitor = nil
        }
    }

    func popoverDidClose(_ notification: Notification) {
        removeOutsideMonitor()
    }
}
