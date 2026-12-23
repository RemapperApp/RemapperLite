import AppKit
import SwiftUI

final class Delegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    let model: Model = {
        Lang.use(UserDefaults.standard.string(forKey: "lang") ?? "system") // 先定语言，界面和提示才会用对
        return Model()
    }()
    var window: NSWindow?
    var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_: Notification) {
        model.onLang = { buildMenu() }
        model.start()
        let s = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        s.button?.image = NSImage(systemSymbolName: "computermouse", accessibilityDescription: appTitle)
        s.button?.target = self
        s.button?.action = #selector(clickIcon)
        s.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusItem = s
        // 开机自动启动时只在后台运行，不弹窗口
        let e = NSAppleEventManager.shared().currentAppleEvent
        let atLogin = e?.eventID == kAEOpenApplication && e?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        if atLogin { NSApp.setActivationPolicy(.accessory) } else { show() }
    }

    @objc func show() {
        if window == nil {
            let w = NSWindow(contentRect: .init(x: 0, y: 0, width: 860, height: 620), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            w.title = appTitle
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.contentView = NSHostingView(rootView: Root(m: model))
            w.center()
            window = w
        }
        model.visible = true
        NSApp.setActivationPolicy(.regular)
        window!.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// 关窗后留在菜单栏，改键照常生效
    func windowWillClose(_: Notification) {
        model.recording = nil
        model.visible = false
        NSApp.setActivationPolicy(.accessory)
        DispatchQueue.main.async { self.window?.contentView = nil; self.window?.delegate = nil; self.window = nil }
    }

    /// 点图标直接打开窗口；右键（或按住 Control 点）才出菜单
    @objc func clickIcon() {
        let e = NSApp.currentEvent
        guard e?.type == .rightMouseUp || e?.modifierFlags.contains(.control) == true else { show(); return }
        let m = NSMenu()
        m.delegate = self
        statusItem?.menu = m
        statusItem?.button?.performClick(nil) // 菜单关掉后才返回
        statusItem?.menu = nil
    }
    func menuNeedsUpdate(_ m: NSMenu) {
        m.removeAllItems()
        let t = m.addItem(withTitle: tr("启用改键"), action: #selector(toggle), keyEquivalent: "")
        t.state = model.on ? .on : .off
        m.addItem(withTitle: tr("打开设置窗口"), action: #selector(show), keyEquivalent: "")
        m.addItem(.separator())
        m.addItem(withTitle: tr("完全退出（按键恢复原样）"), action: #selector(quitApp), keyEquivalent: "")
        for i in m.items { i.target = self }
    }
    @objc func toggle() { model.on.toggle() }
    @objc func quitApp() { NSApp.terminate(nil) }

    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool { show(); return true }
    func applicationWillTerminate(_: Notification) { model.quit() }
}

let app = NSApplication.shared
let delegate = Delegate()
app.delegate = delegate
let menu = NSMenu()
func submenu(_ title: String, _ items: [(String, Selector, String)]) {
    let i = NSMenuItem(), m = NSMenu(title: title)
    for x in items { m.addItem(withTitle: x.0, action: x.1, keyEquivalent: x.2) }
    i.submenu = m
    menu.addItem(i)
}
func buildMenu() {
    menu.removeAllItems()
    submenu("", [(tr("关闭窗口"), #selector(NSWindow.performClose(_:)), "w"), (tr("完全退出"), #selector(NSApplication.terminate(_:)), "q")])
    submenu(tr("编辑"), [(tr("剪切"), #selector(NSText.cut(_:)), "x"), (tr("拷贝"), #selector(NSText.copy(_:)), "c"), (tr("粘贴"), #selector(NSText.paste(_:)), "v"), (tr("全选"), #selector(NSText.selectAll(_:)), "a")])
}
buildMenu()
app.mainMenu = menu
app.run()
