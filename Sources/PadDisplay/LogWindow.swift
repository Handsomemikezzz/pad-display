// 内置「运行日志」窗口：实时订阅日志增量、搜索过滤、异常高亮与一键复制
import AppKit
import SwiftUI

// MARK: - 日志行模型

struct LogEntry: Identifiable, Equatable {
    enum Level: Equatable {
        case info
        case success
        case error
    }

    let id: Int
    let rawLine: String
    let timestamp: String?
    let message: String
    let level: Level

    /// 展示用正文：去掉行首与左侧状态图标重复的 ✅ / ❌ 前缀，原始文本仍完整保留在 rawLine 中用于搜索和复制
    var displayMessage: String {
        for prefix in ["✅ ", "❌ ", "✅", "❌"] {
            if message.hasPrefix(prefix) {
                return String(message.dropFirst(prefix.count))
            }
        }
        return message
    }

    /// 解析 `[yyyy-MM-dd HH:mm:ss.SSS] 消息`；格式不符时原样作为 info 保留
    static func parse(id: Int, line: String) -> LogEntry? {
        let raw = line.trimmingCharacters(in: CharacterSet(charactersIn: "\r\n"))
        guard !raw.isEmpty else { return nil }

        // 严格匹配前缀 `[yyyy-MM-dd HH:mm:ss.SSS] `（26 个 ASCII 字符）
        let bytes = Array(raw.utf8)
        if bytes.count >= 26,
           bytes[0] == 0x5B,   // '['
           bytes[5] == 0x2D,   // '-'
           bytes[8] == 0x2D,   // '-'
           bytes[11] == 0x20,  // ' '
           bytes[14] == 0x3A,  // ':'
           bytes[17] == 0x3A,  // ':'
           bytes[20] == 0x2E,  // '.'
           bytes[24] == 0x5D,  // ']'
           bytes[25] == 0x20   // ' '
        {
            let ts = String(decoding: bytes[6..<20], as: UTF8.self) // MM-dd HH:mm:ss
            let msg = String(decoding: bytes[26...], as: UTF8.self)
            let level: Level
            if msg.contains("❌") {
                level = .error
            } else if msg.contains("✅") {
                level = .success
            } else {
                level = .info
            }
            return LogEntry(id: id, rawLine: raw, timestamp: ts, message: msg, level: level)
        }

        return LogEntry(id: id, rawLine: raw, timestamp: nil, message: raw, level: .info)
    }
}

// MARK: - 视图模型

@MainActor
final class LogViewModel: ObservableObject {
    static let maxLines = 2000

    @Published private(set) var entries: [LogEntry] = []
    @Published var searchText = ""
    @Published var onlyErrors = false
    @Published var followLatest = true
    @Published var copiedToast = false

    private var nextID = 1
    private var observer: NSObjectProtocol?
    private var copyResetTask: Task<Void, Never>?

    /// 正常模式：加载日志文件末尾约 2000 行并订阅实时增量
    init() {
        loadInitialLines()
        startObserving()
    }

    /// 离屏预览模式：仅使用传入样例，不读写真实日志、不订阅通知
    init(previewLines: [String]) {
        for line in previewLines {
            appendRawLine(line)
        }
    }

    var errorCount: Int {
        entries.reduce(0) { $0 + ($1.level == .error ? 1 : 0) }
    }

    var isFiltered: Bool {
        onlyErrors || !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var filteredEntries: [LogEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return entries.filter { entry in
            if onlyErrors && entry.level != .error { return false }
            if !query.isEmpty && !entry.rawLine.localizedCaseInsensitiveContains(query) {
                return false
            }
            return true
        }
    }

    func stopObserving() {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
            self.observer = nil
        }
        copyResetTask?.cancel()
        copyResetTask = nil
    }

    func copyFiltered() {
        let text = filteredEntries.map(\.rawLine).joined(separator: "\n")
        guard !text.isEmpty else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)

        copiedToast = true
        copyResetTask?.cancel()
        copyResetTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            self?.copiedToast = false
        }
    }

    func revealInFinder() {
        if FileManager.default.fileExists(atPath: Log.url.path) {
            NSWorkspace.shared.activateFileViewerSelecting([Log.url])
        } else {
            NSWorkspace.shared.open(Log.url.deletingLastPathComponent())
        }
    }

    private func loadInitialLines() {
        guard let content = try? String(contentsOf: Log.url, encoding: .utf8), !content.isEmpty else {
            return
        }
        let allLines = content.split(omittingEmptySubsequences: true, whereSeparator: \.isNewline)
        let tail = allLines.suffix(Self.maxLines)
        entries.reserveCapacity(tail.count)
        for line in tail {
            if let entry = LogEntry.parse(id: nextID, line: String(line)) {
                nextID += 1
                entries.append(entry)
            }
        }
    }

    private func startObserving() {
        observer = NotificationCenter.default.addObserver(
            forName: Log.didAppendNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let line = note.userInfo?[Log.lineUserInfoKey] as? String else { return }
            MainActor.assumeIsolated {
                self?.appendRawLine(line)
            }
        }
    }

    private func appendRawLine(_ line: String) {
        guard let entry = LogEntry.parse(id: nextID, line: line) else { return }
        nextID += 1
        entries.append(entry)
        if entries.count > Self.maxLines {
            entries.removeFirst(entries.count - Self.maxLines)
        }
    }
}

// MARK: - 单例窗口控制器

@MainActor
final class LogWindowController: NSObject, NSWindowDelegate {
    static let shared = LogWindowController()
    private static let frameAutosaveName = "PadDisplay.LogWindow.v2"

    private var window: NSWindow?
    private var viewModel: LogViewModel?

    private override init() {
        super.init()
    }

    func show() {
        if let win = window {
            if win.isMiniaturized { win.deminiaturize(nil) }
            NSApp.activate(ignoringOtherApps: true)
            win.makeKeyAndOrderFront(nil)
            return
        }

        let vm = LogViewModel()
        let hc = NSHostingController(rootView: LogView(model: vm))
        hc.sizingOptions = []
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 480),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        win.title = "PadDisplay 运行日志"
        win.minSize = NSSize(width: 520, height: 340)
        win.contentViewController = hc
        win.setContentSize(NSSize(width: 720, height: 480))
        win.isReleasedWhenClosed = false
        win.delegate = self
        win.center()
        win.setFrameAutosaveName(Self.frameAutosaveName)

        viewModel = vm
        window = win

        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        viewModel?.stopObserving()
        viewModel = nil
        window = nil
    }

    // MARK: - 离屏快照渲染（用于视觉验收，不建虚拟屏、不读写日志）

    static func renderPreviewPNGs(to dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let sampleLines = [
            "[2026-12-05 21:40:12.104] 启动 PadDisplay 1.4.0，CGVirtualDisplay 可用：true",
            "[2026-12-05 21:40:12.218] 已注册快捷键 ⌃⌥⌘9（退出虚拟屏）",
            "[2026-12-05 21:41:03.412] 面板：开启 Air 11\" · 原生（1180×820）",
            "[2026-12-05 21:41:03.520] 状态：idle -> entering（Air 11\" · 原生）",
            "[2026-12-05 21:41:04.186] ✅ 虚拟屏已创建并设为主屏：1180×820 pt（2360×1640 px @2x）",
            "[2026-12-05 21:41:04.241] 物理屏提示卡：已在内置显示器右上角展示返回按钮",
            "[2026-12-05 21:43:18.702] 面板：切换为更多空间（1416×984）",
            "[2026-12-05 21:43:19.015] ✅ 已应用备用显示模式：1416×984 pt（2832×1968 px @2x）",
            "[2026-12-05 21:45:02.884] ❌ 切换分辨率超时：CGConfigureDisplayWithDisplayMode 返回 -1011，尝试回滚",
            "[2026-12-05 21:45:03.310] ✅ 已回滚至 Air 11\" · 原生模式，桌面布局完整",
            "未带时间戳的原始诊断输出行（原样按 info 展示）",
            "[2026-12-05 21:48:20.044] 快捷键：退出虚拟屏",
            "[2026-12-05 21:50:11.903] ❌ 创建虚拟屏失败：显示服务暂时繁忙，请稍后重试",
        ]

        let vm = LogViewModel(previewLines: sampleLines)
        render(view: LogView(model: vm), appearance: .aqua, to: dir.appendingPathComponent("log-light.png"))
        render(view: LogView(model: vm), appearance: .darkAqua, to: dir.appendingPathComponent("log-dark.png"))
    }

    private static func render<V: View>(view: V, appearance: NSAppearance.Name, to url: URL) {
        let size = NSSize(width: 720, height: 480)
        let themed = view
            .frame(width: size.width, height: size.height)
            .preferredColorScheme(appearance == .darkAqua ? .dark : .light)
        let hosting = NSHostingView(rootView: themed)
        hosting.appearance = NSAppearance(named: appearance)
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.layoutSubtreeIfNeeded()
        guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { return }
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

// MARK: - 日志窗口 SwiftUI 视图

struct LogView: View {
    @ObservedObject var model: LogViewModel
    @Environment(\.colorScheme) private var colorScheme

    private var p: Palette { Palette(dark: colorScheme == .dark) }

    var body: some View {
        let filtered = model.filteredEntries

        VStack(spacing: 10) {
            toolbar
            logListCard(filtered: filtered)
            footerBar(filtered: filtered)
        }
        .padding(12)
        .frame(minWidth: 520, minHeight: 340)
        .background(p.canvas)
    }

    // MARK: 顶部工具栏

    private var toolbar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(p.muted)
                TextField("搜索日志…", text: $model.searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(p.ink)
                if !model.searchText.isEmpty {
                    Button {
                        model.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11.5))
                            .foregroundStyle(p.muted)
                    }
                    .buttonStyle(.plain)
                    .help("清空搜索")
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(p.card)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(p.border, lineWidth: 1))

            togglePill(
                title: "仅异常",
                symbol: "exclamationmark.circle",
                isOn: model.onlyErrors,
                activeColor: p.danger,
                activeBg: p.dangerTint,
                activeBorder: p.dangerBorder
            ) {
                model.onlyErrors.toggle()
            }

            togglePill(
                title: "跟随最新",
                symbol: "arrow.down.to.line",
                isOn: model.followLatest,
                activeColor: p.accent,
                activeBg: p.accentTint,
                activeBorder: p.accentBorder
            ) {
                model.followLatest.toggle()
            }
        }
    }

    private func togglePill(
        title: String,
        symbol: String,
        isOn: Bool,
        activeColor: Color,
        activeBg: Color,
        activeBorder: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 11.5, weight: isOn ? .semibold : .medium))
            }
            .foregroundStyle(isOn ? activeColor : p.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(isOn ? activeBg : p.card)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(isOn ? activeBorder : p.border, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 日志列表区

    private func logListCard(filtered: [LogEntry]) -> some View {
        Group {
            if model.entries.isEmpty {
                emptyState(symbol: "doc.text", message: "暂无日志")
            } else if filtered.isEmpty {
                emptyState(symbol: "magnifyingglass", message: "无匹配日志")
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(filtered.enumerated()), id: \.element.id) { idx, entry in
                                if idx > 0 {
                                    Divider().overlay(p.divider.opacity(0.75))
                                }
                                logRow(entry)
                                    .id(entry.id)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .onAppear {
                        if model.followLatest, let lastID = filtered.last?.id {
                            proxy.scrollTo(lastID, anchor: .bottom)
                        }
                    }
                    .onChange(of: filtered.last?.id) { _, lastID in
                        if model.followLatest, let lastID {
                            proxy.scrollTo(lastID, anchor: .bottom)
                        }
                    }
                    .onChange(of: model.followLatest) { _, isFollowing in
                        if isFollowing, let lastID = filtered.last?.id {
                            withAnimation(.easeOut(duration: 0.15)) {
                                proxy.scrollTo(lastID, anchor: .bottom)
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(p.card)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(p.border, lineWidth: 1))
    }

    private func logRow(_ entry: LogEntry) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            levelIndicator(for: entry.level)
                .frame(width: 13, alignment: .center)

            Text(entry.timestamp ?? "—")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(entry.level == .error ? p.danger.opacity(0.8) : p.muted)
                .frame(width: 98, alignment: .leading)

            Text(entry.displayMessage)
                .font(.system(size: 12))
                .foregroundStyle(entry.level == .error ? p.danger : p.ink)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5.5)
        .background(entry.level == .error ? p.dangerTint.opacity(0.65) : Color.clear)
    }

    @ViewBuilder
    private func levelIndicator(for level: LogEntry.Level) -> some View {
        switch level {
        case .error:
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 10.5))
                .foregroundStyle(p.danger)
        case .success:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 10.5))
                .foregroundStyle(p.accent)
        case .info:
            Circle()
                .fill(p.muted.opacity(0.45))
                .frame(width: 5, height: 5)
                .offset(y: -2)
        }
    }

    private func emptyState(symbol: String, message: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 24, weight: .light))
                .foregroundStyle(p.muted)
            Text(message)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(p.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: 底部状态栏

    private func footerBar(filtered: [LogEntry]) -> some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                if model.isFiltered {
                    Text("显示 \(filtered.count) / 共 \(model.entries.count) 条")
                        .foregroundStyle(p.secondary)
                } else {
                    Text("共 \(model.entries.count) 条")
                        .foregroundStyle(p.secondary)
                }
                Text("·")
                    .foregroundStyle(p.muted)
                Text("异常 \(model.errorCount) 条")
                    .foregroundStyle(model.errorCount > 0 ? p.danger : p.secondary)
            }
            .font(.system(size: 11.5).monospacedDigit())

            Spacer()

            footerButton(
                title: model.copiedToast ? "已复制" : "复制",
                symbol: model.copiedToast ? "checkmark" : "doc.on.doc",
                tint: model.copiedToast ? p.accent : p.secondary,
                disabled: filtered.isEmpty
            ) {
                model.copyFiltered()
            }

            footerButton(
                title: "在 Finder 中显示",
                symbol: "folder",
                tint: p.secondary,
                disabled: false
            ) {
                model.revealInFinder()
            }
        }
    }

    private func footerButton(
        title: String,
        symbol: String,
        tint: Color,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .medium))
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
            }
            .foregroundStyle(disabled ? p.muted : tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(p.card)
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(p.border, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}
