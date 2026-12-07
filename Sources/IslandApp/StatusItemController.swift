import AppKit
import IslandCore

@MainActor
final class StatusItemController: NSObject, NSMenuItemValidation {
    private let statusItem: NSStatusItem
    private var presentation: IslandPresentation?
    private var showHideItem: NSMenuItem?

    var onToggle: (() -> Void)?
    var onNewTask: (() -> Void)?
    var onSummon: (() -> Void)?
    var onClipboard: (() -> Void)?
    var onSettings: (() -> Void)?
    var onCheckForUpdates: (() -> Void)?
    var canCheckForUpdates: (() -> Bool)?
    var onQuit: (() -> Void)?

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        if let button = statusItem.button {
            button.image = AppBrand.statusImage
            button.toolTip = "Herdr Island"
        }

        let menu = NSMenu()
        let showHide = NSMenuItem(
            title: "显示岛",
            action: #selector(toggleIsland),
            keyEquivalent: ""
        )
        showHide.target = self
        menu.addItem(showHide)
        showHideItem = showHide

        let newTask = NSMenuItem(
            title: "新建 agent 任务…  ⌃⌥N",
            action: #selector(newTaskPressed),
            keyEquivalent: ""
        )
        newTask.target = self
        menu.addItem(newTask)

        let summon = NSMenuItem(title: "随手投递…  ⌃⌥⏎", action: #selector(summonPressed), keyEquivalent: "")
        summon.target = self
        menu.addItem(summon)
        let clipboard = NSMenuItem(title: "投递剪贴板内容…", action: #selector(clipboardPressed), keyEquivalent: "")
        clipboard.target = self
        menu.addItem(clipboard)

        let settings = NSMenuItem(
            title: "设置…",
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settings.target = self
        menu.addItem(settings)

        let updates = NSMenuItem(
            title: "检查更新…",
            action: #selector(checkForUpdates),
            keyEquivalent: ""
        )
        updates.target = self
        menu.addItem(updates)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "退出 Herdr Island", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        statusItem.menu = menu
    }

    func update(_ presentation: IslandPresentation) {
        self.presentation = presentation
        let text = StatusItemController.headline(presentation)
        statusItem.button?.toolTip = "Herdr Island · \(text)"
        showHideItem?.title = presentation.isExpanded || presentation.drop != nil ? "隐藏岛" : "显示岛"
        statusItem.button?.appearsDisabled = presentation.health == .failed
    }

    var frame: CGRect? {
        guard let button = statusItem.button, let window = button.window else { return nil }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }

    static func headline(_ presentation: IslandPresentation) -> String {
        switch presentation.headline {
        case .blocked(let count):
            return count == 1 ? "1 个需要你" : "\(count) 个需要你"
        case .completed(let count):
            return "\(count) 个已完成"
        case .working(let count):
            return "\(count) 个运行中"
        case .stale:
            return "Herdr 离线"
        case .starting:
            return "Herdr 启动中"
        case .empty:
            return "Herdr 空闲"
        case .setup:
            return "安装 Herdr"
        }
    }

    @objc private func toggleIsland() {
        onToggle?()
    }

    @objc private func newTaskPressed() {
        onNewTask?()
    }

    @objc private func summonPressed() { onSummon?() }
    @objc private func clipboardPressed() { onClipboard?() }

    @objc private func openSettings() {
        onSettings?()
    }

    @objc private func checkForUpdates() {
        onCheckForUpdates?()
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(checkForUpdates) {
            return canCheckForUpdates?() ?? false
        }
        if menuItem.action == #selector(newTaskPressed)
            || menuItem.action == #selector(summonPressed)
            || menuItem.action == #selector(clipboardPressed) {
            return presentation?.setup == nil
        }
        return true
    }

    @objc private func quit() {
        onQuit?()
    }
}
