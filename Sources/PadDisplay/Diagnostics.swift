// 自测与压测：在真实显示系统上跑进入/退出流程，并校验结束后回到进入前的状态
import CoreGraphics
import Foundation

@MainActor
enum Diagnostics {
    private struct Baseline {
        let main = CGMainDisplayID()
        let displays = DisplayConfig.snapshotDisplays()
    }

    private static func sleep(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    private static func wait(_ timeout: Double, _ cond: () -> Bool) async -> Bool {
        let start = Date()
        while !cond() {
            if Date().timeIntervalSince(start) > timeout { return false }
            await sleep(0.25)
        }
        return true
    }

    private static func check(_ ok: Bool, _ what: String, _ results: inout [String]) {
        results.append("\(ok ? "✅" : "❌") \(what)")
    }

    /// 退出后应回到基线：无本程序虚拟屏、主屏不变、布局不变、物理屏模式（分辨率/HiDPI/刷新率）不变
    private static func verifyRestored(_ base: Baseline, _ screen: VirtualScreen, _ results: inout [String]) async {
        check(await wait(30) { screen.phase == .idle }, "回到未开启状态（\(screen.statusText)）", &results)
        // 本进程的显示器列表可能有缓存，再给 5 秒
        let gone = await wait(5) { !DisplayConfig.onlineDisplays().contains(where: DisplayConfig.isOurs) }
        check(gone, "虚拟屏已消失", &results)
        check(await wait(5) { CGMainDisplayID() == base.main }, "主屏恢复为 #\(base.main)", &results)
        let current = DisplayConfig.snapshotDisplays()
        check(current.mapValues(\.origin) == base.displays.mapValues(\.origin), "显示器布局与进入前一致", &results)
        let modesOK = base.displays.allSatisfy { id, expected in
            guard let expectedMode = expected.mode else { return true }
            guard let actualMode = current[id]?.mode else { return false }
            let ok = actualMode.width == expectedMode.width
                && actualMode.height == expectedMode.height
                && actualMode.pixelWidth == expectedMode.pixelWidth
                && actualMode.pixelHeight == expectedMode.pixelHeight
                && (actualMode.refreshRate == expectedMode.refreshRate
                    || (actualMode.refreshRate > 0 && expectedMode.refreshRate > 0 && abs(actualMode.refreshRate - expectedMode.refreshRate) < 0.5))
            if !ok {
                Log.info("❌ 物理屏 #\(id) 模式未还原：当前 \(actualMode.label)，进入前 \(expectedMode.label)")
            }
            return ok
        }
        check(modesOK, "物理屏显示模式（分辨率/HiDPI/刷新率）与进入前一致", &results)
        check(!FileManager.default.fileExists(atPath: VirtualScreen.markerURL.path), "布局记录已清除", &results)
    }

    static func selfTest(_ screen: VirtualScreen, all: Bool = false) async -> Bool {
        _ = await wait(10) { screen.phase == .idle }
        let base = Baseline()
        var results: [String] = []
        let targets = all ? Preset.all : Preset.selfTestTargets
        for p in targets {
            let label = "\(p.shortModelName)·\(p.title)"
            Log.info("—— 自测：进入 \(label)")
            let t0 = Date()
            screen.enter(p)
            let ok = await wait(15) { screen.phase == .active }
            check(ok, "\(label)：进入虚拟屏（\(String(format: "%.1f", Date().timeIntervalSince(t0))) 秒）", &results)
            if ok, let id = screen.activeDisplayID {
                check(DisplayConfig.isMain(id), "\(label)：虚拟屏是主屏", &results)
                check(DisplayConfig.dockSideOK(id), "\(label)：虚拟屏位于 Dock 外侧（orientation=\(DisplayConfig.dockOrientation)）", &results)
                let m = CGDisplayCopyDisplayMode(id)
                check(m?.width == p.pointWidth && m?.height == p.pointHeight,
                      "\(label)：逻辑尺寸 \(m.map { "\($0.width)×\($0.height)" } ?? "?") = \(p.sizeLabel)", &results)
                check(m?.pixelWidth == p.pixelWidth && m?.pixelHeight == p.pixelHeight,
                      "\(label)：像素尺寸 \(m.map { "\($0.pixelWidth)×\($0.pixelHeight)" } ?? "?")（HiDPI 2x）", &results)
                DisplayConfig.logAll("\(label) 已开启")
                await sleep(3)
                // 同一块屏切到备用模式（原生 ↔ 更多空间 / 舒适大字）再切回
                let alt = p.alternate
                screen.setAlternate(true)
                let switched = await wait(10) { screen.showingAlternate && screen.usingAlternate && DisplayConfig.hasMode(id, alt) }
                check(switched && DisplayConfig.isMain(id) && screen.activeDisplayID == id,
                      "\(label)：切到\(alt.title) \(DisplayConfig.describe(id))（同一块屏、仍是主屏）", &results)
                DisplayConfig.logAll("\(label) 切到\(alt.title)")
                await sleep(2)
                screen.setAlternate(false)
                let back = await wait(10) { DisplayConfig.hasMode(id, p) }
                check(back && DisplayConfig.isMain(id), "\(label)：切回 \(DisplayConfig.describe(id))", &results)
                DisplayConfig.logAll("\(label) 切回")
                await sleep(2)
            }
            Log.info("—— 自测：退出 \(label)")
            let t1 = Date()
            screen.exit()
            await verifyRestored(base, screen, &results)
            Log.info("退出耗时 \(String(format: "%.1f", Date().timeIntervalSince(t1))) 秒")
        }
        return report("自测", results)
    }

    static func stress(_ screen: VirtualScreen, rounds: Int) async -> Bool {
        _ = await wait(10) { screen.phase == .idle }
        let base = Baseline()
        for r in 1...rounds {
            let p = Preset.all.randomElement()!
            Log.info("—— 压测 \(r)/\(rounds)：进入 \(p.shortModelName)·\(p.title)")
            screen.enter(p)
            await sleep(Double.random(in: 0.3...5))
            if Bool.random() {
                Log.info("—— 压测 \(r)/\(rounds)：切换备用模式 \(!screen.usingAlternate)（未开启时忽略）")
                screen.setAlternate(!screen.usingAlternate)
                await sleep(Double.random(in: 0.3...3))
            }
            if Bool.random() {
                let q = Preset.all.randomElement()!
                Log.info("—— 压测 \(r)/\(rounds)：切换为 \(q.shortModelName)·\(q.title)")
                screen.enter(q)
                await sleep(Double.random(in: 0.3...4))
            }
            Log.info("—— 压测 \(r)/\(rounds)：退出")
            screen.exit()
            await sleep(Double.random(in: 0.3...5))
            if screen.phase == .wedged { break }
        }
        screen.exit()
        var results: [String] = []
        check(screen.phase != .wedged, "未进入保护状态", &results)
        check(screen.failureCount == 0, "失败次数 \(screen.failureCount)", &results)
        await verifyRestored(base, screen, &results)
        return report("压测 \(rounds) 轮", results)
    }

    private static func report(_ title: String, _ results: [String]) -> Bool {
        let passed = !results.contains { $0.hasPrefix("❌") }
        Log.info("—— \(title)结果：\(passed ? "PASS" : "FAIL")")
        results.forEach { Log.info($0) }
        DisplayConfig.logAll("\(title)结束")
        return passed
    }
}
