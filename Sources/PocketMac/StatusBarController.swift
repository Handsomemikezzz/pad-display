// 菜单栏：状态 / 按设备进入虚拟屏（iPad Air 5、iPhone）或切换模式、退出 / 打开日志 / 退出
import AppKit

final class StatusBarController: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let screen: VirtualScreen

    init(screen: VirtualScreen) {
        self.screen = screen
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        refresh()
    }

    func refresh() {
        let symbolName: String
        if screen.phase.isOn {
            symbolName = screen.activeDevice?.activeSymbolName ?? "iphone.circle.fill"
        } else {
            symbolName = "ipad.and.iphone"
        }
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Pocket Mac")
            ?? NSImage(systemSymbolName: screen.phase.isOn ? "iphone.circle.fill" : "iphone", accessibilityDescription: "Pocket Mac")
        image?.isTemplate = true
        item.button?.image = image
        item.button?.toolTip = "Pocket Mac：\(screen.statusText)"
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let status = NSMenuItem(title: screen.statusText, action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        menu.addItem(.separator())

        switch screen.phase {
        case .idle, .failed:
            for (index, device) in DeviceKind.allCases.enumerated() {
                if index > 0 { menu.addItem(.separator()) }
                menu.addItem(NSMenuItem.sectionHeader(title: device.title))
                for p in Preset.presets(for: device) {
                    let it = action(p.menuTitle, #selector(enter(_:)))
                    it.representedObject = p.id
                    menu.addItem(it)
                }
            }
        case .entering, .active:
            if screen.phase == .active, let cur = screen.current {
                menu.addItem(action(cur.switchMenuTitle(usingAlternate: screen.usingAlternate), #selector(toggleAlternate)))
            }
            let exitTitle = "退出\(screen.activeDevice?.modeLabel ?? "虚拟屏")"
            let it = action(exitTitle, #selector(exitVirtualScreen), key: "9")
            it.keyEquivalentModifierMask = [.control, .option, .command]
            menu.addItem(it)
        case .exiting:
            let it = NSMenuItem(title: screen.statusText, action: nil, keyEquivalent: "")
            it.isEnabled = false
            menu.addItem(it)
        case .wedged:
            break
        }

        menu.addItem(.separator())
        menu.addItem(action("打开日志", #selector(openLog)))
        menu.addItem(action("退出 Pocket Mac", #selector(quit), key: "q"))
    }

    private func action(_ title: String, _ sel: Selector, key: String = "") -> NSMenuItem {
        let it = NSMenuItem(title: title, action: sel, keyEquivalent: key)
        it.target = self
        return it
    }

    @objc private func enter(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String, let p = Preset.named(id) else { return }
        Log.info("菜单：进入\(p.device.modeLabel) · \(p.title)")
        screen.enter(p)
    }

    @objc private func toggleAlternate() {
        let next = !screen.usingAlternate
        Log.info("菜单：\(screen.current?.switchButtonTitle(usingAlternate: screen.usingAlternate) ?? (next ? "切换备用模式" : "切回预设"))")
        screen.setAlternate(next)
    }

    @objc private func exitVirtualScreen() {
        Log.info("菜单：退出\(screen.activeDevice?.modeLabel ?? "虚拟屏")")
        screen.exit()
    }

    @objc private func openLog() { NSWorkspace.shared.open(Log.url) }

    @objc private func quit() { NSApp.terminate(nil) }
}
