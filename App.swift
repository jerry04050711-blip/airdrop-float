import AppKit
import OSLog
import ServiceManagement

private let appName = "隔空投送懸浮窗"
private let bundleIdentifier = Bundle.main.bundleIdentifier ?? "io.github.airdropfloat.app"
private let airDropSymbol = "airplayaudio"
private let installedPath = "/Applications/隔空投送懸浮窗.app"
private let dropTypes: [NSPasteboard.PasteboardType] = [.fileURL, .URL, .string]
private let dragLog = Logger(subsystem: bundleIdentifier, category: "拖放")

@MainActor
private class DropTarget: NSView {
    var send: (([Any]) -> Void)?
    var hoverChanged: ((Bool) -> Void)?
    private var loggedUpdate = false
    private let targetName: String

    init(frame: NSRect, targetName: String) {
        self.targetName = targetName
        super.init(frame: frame)
        registerForDraggedTypes(dropTypes)
    }

    required init?(coder: NSCoder) { nil }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { superview?.mouseDown(with: event) }
    override func rightMouseDown(with event: NSEvent) { superview?.rightMouseDown(with: event) }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        loggedUpdate = false
        let mask = sender.draggingSourceOperationMask
        let acceptsCopy = mask.contains(.copy)
        dragLog.notice("\(self.targetName, privacy: .public) draggingEntered mask=\(mask.rawValue) copy=\(acceptsCopy) location=\(NSStringFromPoint(sender.draggingLocation), privacy: .public)")
        guard acceptsCopy else { return [] }
        hoverChanged?(true)
        return .copy
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        let operation: NSDragOperation = sender.draggingSourceOperationMask.contains(.copy) ? .copy : []
        if !loggedUpdate {
            loggedUpdate = true
            dragLog.notice("\(self.targetName, privacy: .public) draggingUpdated operation=\(operation.rawValue)")
        }
        return operation
    }

    override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        dragLog.notice("\(self.targetName, privacy: .public) draggingExited cursor=\(NSStringFromPoint(NSEvent.mouseLocation), privacy: .public)")
        hoverChanged?(false)
    }

    override func prepareForDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let ready = sender.draggingPasteboard.availableType(from: dropTypes) != nil
        dragLog.notice("\(self.targetName, privacy: .public) prepareForDragOperation ready=\(ready)")
        return ready
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        hoverChanged?(false)
        let board = sender.draggingPasteboard
        let urls = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
        let files = (urls as? [NSURL] ?? []).compactMap { $0.filePathURL }
        let items: [Any] = files.isEmpty ? (board.pasteboardItems ?? []).compactMap { item in
            if let value = item.string(forType: .URL), let url = URL(string: value), url.scheme != nil {
                return url
            }
            return item.string(forType: .string)
        } : files
        dragLog.notice("\(self.targetName, privacy: .public) performDragOperation items=\(items.count)")
        guard !items.isEmpty else { return false }
        DispatchQueue.main.async { [weak self] in self?.send?(items) }
        return true
    }
}

@MainActor
private final class DropView: NSView {
    let dropTarget = DropTarget(frame: .zero, targetName: "浮窗")
    var chooseFiles: (() -> Void)?
    var didMove: (() -> Void)?
    private var mouseStart = NSPoint.zero
    private var windowStart = NSPoint.zero
    private var moving = false
    private let icon = NSImageView()
    private let caption = NSTextField(labelWithString: "")
    private var resetFeedback: Timer?

    override init(frame: NSRect) {
        super.init(frame: frame)
        let glass = NSVisualEffectView(frame: bounds)
        glass.material = .hudWindow
        glass.state = .active
        glass.blendingMode = .behindWindow
        glass.wantsLayer = true
        glass.layer?.cornerRadius = 26
        glass.layer?.masksToBounds = true
        glass.layer?.borderWidth = 1
        glass.layer?.borderColor = NSColor.white.withAlphaComponent(0.24).cgColor
        addSubview(glass)

        icon.imageScaling = .scaleProportionallyUpOrDown
        addSubview(icon)
        caption.frame = NSRect(x: 4, y: 12, width: bounds.width - 8, height: 18)
        caption.font = .systemFont(ofSize: 11, weight: .medium)
        caption.alignment = .center
        caption.textColor = .white
        addSubview(caption)
        toolTip = "拖入檔案、網址或文字，或按一下選擇檔案"
        display(airDropSymbol, "隔空投送", .white)
        // AppKit 維持單一拖放目標，同時動態切換圖示與提示文字。
        dropTarget.frame = bounds
        dropTarget.autoresizingMask = [.width, .height]
        dropTarget.hoverChanged = { [weak self] hovering in
            self?.resetFeedback?.invalidate()
            self?.display(airDropSymbol, hovering ? "放開以傳送" : "隔空投送",
                          hovering ? .systemCyan : .white, enlarged: hovering)
        }
        addSubview(dropTarget)
    }

    required init?(coder: NSCoder) { nil }

    override func mouseDown(with event: NSEvent) {
        mouseStart = NSEvent.mouseLocation
        windowStart = window?.frame.origin ?? .zero
        moving = false
    }

    override func mouseDragged(with event: NSEvent) {
        let mouse = NSEvent.mouseLocation
        let dx = mouse.x - mouseStart.x
        let dy = mouse.y - mouseStart.y
        guard moving || hypot(dx, dy) >= 4 else { return }
        moving = true
        window?.setFrameOrigin(NSPoint(x: windowStart.x + dx, y: windowStart.y + dy))
    }

    override func mouseUp(with event: NSEvent) {
        if moving { didMove?() } else { chooseFiles?() }
    }

    func feedback(_ symbol: String, _ message: String, _ color: NSColor) {
        resetFeedback?.invalidate()
        display(symbol, message, color)
        resetFeedback = Timer.scheduledTimer(withTimeInterval: 3, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.display(airDropSymbol, "隔空投送", .white) }
        }
    }

    private func display(_ symbol: String, _ message: String, _ color: NSColor, enlarged: Bool = false) {
        let size: CGFloat = enlarged && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 58 : 46
        icon.frame = NSRect(x: (bounds.width - size) / 2, y: 63 - size / 2, width: size, height: size)
        icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: message)
        icon.contentTintColor = color
        caption.stringValue = message
    }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSSharingServiceDelegate {
    private let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 108, height: 108),
                                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    private let statusItem = NSStatusBar.system.statusItem(withLength: 34)
    private let toggleItem = NSMenuItem(title: "隱藏浮窗", action: #selector(togglePanel), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "登入時啟動", action: #selector(toggleLogin), keyEquivalent: "")
    private let automaticItem = NSMenuItem(title: "拖曳時自動出現", action: #selector(chooseMode(_:)), keyEquivalent: "")
    private let permanentItem = NSMenuItem(title: "常駐顯示", action: #selector(chooseMode(_:)), keyEquivalent: "")
    private let originKey = "浮窗位置"
    private let hiddenKey = "浮窗已隱藏"
    private let permanentKey = "浮窗常駐顯示"
    private var automatic = true
    private var manuallyShown = false
    private var panelVisible = false
    private var visibilityChange = 0
    private var monitors: [Any] = []
    private var dragStartCount: Int?
    private var shownForDrag = false
    private var dismissWork: DispatchWorkItem?
    private var sharing: NSSharingService?
    private var openPanel: NSOpenPanel?
    private lazy var dropView = DropView(frame: NSRect(origin: .zero, size: panel.frame.size))

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel.title = appName
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .canJoinAllApplications]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.contentView = dropView
        dropView.chooseFiles = { [weak self] in self?.chooseFiles() }
        dropView.dropTarget.send = { [weak self] in self?.send($0) }
        dropView.didMove = { [weak self] in
            guard let self else { return }
            UserDefaults.standard.set(NSStringFromPoint(panel.frame.origin), forKey: originKey)
        }
        positionPanel()
        let menu = NSMenu()
        let items = [toggleItem, automaticItem, permanentItem, .separator(),
                     NSMenuItem(title: "選擇檔案傳送…", action: #selector(chooseFiles), keyEquivalent: ""),
                     NSMenuItem(title: "開啟「下載項目」", action: #selector(openDownloads), keyEquivalent: ""),
                     loginItem, .separator(),
                     NSMenuItem(title: "結束", action: #selector(quit), keyEquivalent: "q")]
        for item in items {
            item.target = self
            menu.addItem(item)
        }
        menu.delegate = self
        dropView.menu = menu
        statusItem.autosaveName = "AirDropFloat"
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            let target = DropTarget(frame: button.bounds, targetName: "選單列")
            target.autoresizingMask = [.width, .height]
            target.send = dropView.dropTarget.send
            target.hoverChanged = { [weak button] in button?.highlight($0) }
            button.addSubview(target)
        }
        automatic = !UserDefaults.standard.bool(forKey: permanentKey)
        setPanelVisible(!automatic && !UserDefaults.standard.bool(forKey: hiddenKey))
        updateDragMonitors()
        if Bundle.main.bundleURL.path == installedPath {
            let register = CommandLine.arguments.contains("--register-login")
            if register || CommandLine.arguments.contains("--report-login") {
                reportLoginAtLaunch(register: register)
            }
        }
    }

    private func positionPanel(near cursor: NSPoint? = nil) {
        let screens = NSScreen.screens
        let screen = cursor.flatMap { point in screens.first { $0.frame.contains(point) } } ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        let size = panel.frame.size
        if let cursor {
            let gap: CGFloat = 28
            let x = cursor.x + gap + size.width <= area.maxX ? cursor.x + gap : cursor.x - gap - size.width
            let y = cursor.y - size.height / 2
            panel.setFrameOrigin(NSPoint(x: min(max(x, area.minX), area.maxX - size.width),
                                         y: min(max(y, area.minY), area.maxY - size.height)))
        } else if let saved = UserDefaults.standard.string(forKey: originKey).map(NSPointFromString),
                  screens.contains(where: { $0.visibleFrame.contains(NSRect(origin: saved, size: size)) }) {
            panel.setFrameOrigin(saved)
        } else {
            panel.setFrameOrigin(NSPoint(x: area.maxX - size.width - 24, y: area.midY))
        }
    }

    private func updateDragMonitors() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
        dragStartCount = nil
        shownForDrag = false
        guard automatic else { return }
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        let global = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            self?.observeDrag(event.type)
        }
        let local = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            self?.observeDrag(event.type)
            return event
        }
        monitors = [global, local].compactMap { $0 }
        if global == nil {
            Logger(subsystem: bundleIdentifier, category: "拖曳").error("無法安裝全域滑鼠監看")
        }
    }

    private func observeDrag(_ type: NSEvent.EventType) {
        guard automatic else { return }
        switch type {
        case .leftMouseDown:
            dragStartCount = NSPasteboard(name: .drag).changeCount
            shownForDrag = false
        case .leftMouseDragged:
            guard let dragStartCount, !shownForDrag, !manuallyShown, sharing == nil else { return }
            let board = NSPasteboard(name: .drag)
            guard board.changeCount != dragStartCount, board.availableType(from: dropTypes) != nil else { return }
            shownForDrag = true
            dragLog.notice("自動浮窗：偵測到拖曳，顯示浮窗")
            dismissWork?.cancel()
            positionPanel(near: NSEvent.mouseLocation)
            setPanelVisible(true, animated: true)
        case .leftMouseUp:
            dragStartCount = nil
            if shownForDrag && !manuallyShown && sharing == nil && openPanel == nil {
                dragLog.notice("自動浮窗：滑鼠放開，安排 0.6 秒後收起")
                dismissAfter(0.6)
            }
            shownForDrag = false
        default:
            break
        }
    }

    private func dismissAfter(_ delay: TimeInterval) {
        dismissWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            manuallyShown = false
            setPanelVisible(false, animated: true)
        }
        dismissWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    @objc private func chooseMode(_ item: NSMenuItem) {
        let newAutomatic = item === automaticItem
        guard automatic != newAutomatic else { return }
        automatic = newAutomatic
        manuallyShown = false
        dismissWork?.cancel()
        UserDefaults.standard.set(!automatic, forKey: permanentKey)
        if !automatic {
            UserDefaults.standard.set(false, forKey: hiddenKey)
            positionPanel()
        }
        setPanelVisible(!automatic, animated: true)
        updateDragMonitors()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        toggleItem.title = panelVisible ? "隱藏浮窗" : "顯示浮窗"
        automaticItem.state = automatic ? .on : .off
        permanentItem.state = automatic ? .off : .on
        let status = SMAppService.mainApp.status
        loginItem.state = status == .enabled ? .on : status == .requiresApproval ? .mixed : .off
    }

    @objc private func togglePanel() {
        let visible = !panelVisible
        dismissWork?.cancel()
        if automatic {
            manuallyShown = visible
            if visible { positionPanel() }
        } else {
            UserDefaults.standard.set(!visible, forKey: hiddenKey)
        }
        setPanelVisible(visible, animated: true)
    }

    @objc private func statusClicked(_ button: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            guard statusItem.menu == nil else { return }
            statusItem.menu = dropView.menu
            defer { statusItem.menu = nil }
            button.performClick(nil)
        } else {
            togglePanel()
        }
    }

    private func setPanelVisible(_ visible: Bool, animated: Bool = false) {
        panelVisible = visible
        visibilityChange += 1
        let change = visibilityChange
        let fades = animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if visible && !panel.isVisible {
            panel.alphaValue = fades ? 0 : 1
            panel.orderFrontRegardless()
        }
        if fades && panel.isVisible {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.16
                panel.animator().alphaValue = visible ? 1 : 0
            } completionHandler: { [weak self] in
                Task { @MainActor in
                    if let self, self.visibilityChange == change, !visible { self.panel.orderOut(nil) }
                }
            }
        } else {
            panel.alphaValue = 1
            if !visible { panel.orderOut(nil) }
        }
        guard let button = statusItem.button else { return }
        let label = visible ? "隔空投送懸浮窗已顯示" : "隔空投送懸浮窗已隱藏"
        let name = visible ? "airplayaudio.circle.fill" : airDropSymbol
        let symbol = NSImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        button.image = NSImage(systemSymbolName: name, accessibilityDescription: label)?
            .withSymbolConfiguration(symbol)
        button.setAccessibilityLabel(label)
        button.toolTip = label + "，按一下切換"
    }

    @objc private func chooseFiles() {
        guard openPanel == nil, sharing == nil else { return }
        let picker = NSOpenPanel()
        picker.title = "選擇要隔空投送的項目"
        picker.prompt = "選擇"
        picker.canChooseDirectories = true
        picker.allowsMultipleSelection = true
        openPanel = picker
        NSApp.activate()
        picker.begin { [weak self] answer in
            self?.openPanel = nil
            if answer == .OK { self?.send(picker.urls) }
            else if let self, automatic && !manuallyShown { dismissAfter(0.6) }
        }
    }

    private func send(_ items: [Any]) {
        dragLog.notice("send items=\(items.count) busy=\(self.sharing != nil)")
        guard sharing == nil else {
            dropView.feedback("exclamationmark.triangle.fill", "正在隔空投送", .systemYellow)
            return
        }
        dismissWork?.cancel()
        guard let service = NSSharingService(named: .sendViaAirDrop), service.canPerform(withItems: items) else {
            alert("無法使用隔空投送", "請確認 Wi-Fi 與藍牙已開啟，並檢查選取的項目。")
            if automatic { dismissAfter(0.6) }
            return
        }
        sharing = service
        service.delegate = self
        dragLog.notice("呼叫 NSSharingService.perform")
        service.perform(withItems: items)
    }

    func sharingService(_ sharingService: NSSharingService, didShareItems items: [Any]) {
        sharing = nil
        dropView.feedback("checkmark.circle.fill", "傳送成功", .systemGreen)
        if automatic { dismissAfter(3) }
    }

    func sharingService(_ sharingService: NSSharingService, didFailToShareItems items: [Any], error: any Error) {
        sharing = nil
        let nsError = error as NSError
        if nsError.domain == NSCocoaErrorDomain && nsError.code == NSUserCancelledError {
            if automatic { dismissAfter(0.6) }
            return
        }
        dropView.feedback("exclamationmark.triangle.fill", "傳送失敗", .systemYellow)
        if automatic { dismissAfter(3) }
    }

    @objc private func openDownloads() {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
        NSWorkspace.shared.open(downloads)
    }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled || service.status == .requiresApproval {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            alert("無法變更登入時啟動", "請在「系統設定」的「登入項目與延伸功能」確認狀態。")
        }
    }

    private func reportLoginAtLaunch(register: Bool) {
        let service = SMAppService.mainApp
        let logger = Logger(subsystem: bundleIdentifier, category: "登入項目")
        do {
            if register && (service.status == .notRegistered || service.status == .notFound) {
                try service.register()
            }
        } catch {
            let failure = error as NSError
            logger.error("SMAppService.mainApp.register: \(failure.domain, privacy: .public) \(failure.code)")
        }
        logger.notice("SMAppService.mainApp.status=\(service.status.rawValue)")
    }

    private func alert(_ title: String, _ message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        NSApp.activate()
        alert.runModal()
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
private let delegate = AppDelegate()
app.delegate = delegate
app.run()
