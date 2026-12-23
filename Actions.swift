// 动作：分类的内置动作、自定义快捷键、打开 App
import AppKit
import ApplicationServices

enum Work {
    case media(Int32), keys(Int, CGEventFlags), app(String)
    case scroll(Int32), page(Double), edge(Int32), move(CGFloat, CGFloat), click(CGMouseButton, Int), click3(Int)
    case switchApp, nothing
}

struct Preset: Identifiable {
    let id: String, zh: String, work: Work
    var hold = false // 按住时默认连续执行
    var name: String { tx(zh) }
}

private func k(_ id: String, _ name: String, _ code: Int, _ f: CGEventFlags = [], hold: Bool = false) -> Preset {
    Preset(id: id, zh: name, work: .keys(code, f), hold: hold)
}

let presetGroups: [(name: String, items: [Preset])] = [
    ("基础按键", [
        k("esc", "Esc", 53), k("enter", "回车", 36), k("cmdEnter", "⌘ 回车", 36, .maskCommand), k("shiftEnter", "⇧ 回车", 36, .maskShift), k("tab", "Tab", 48),
        k("space", "空格", 49), k("backspace", "退格", 51, hold: true), k("fwdDelete", "向后删除", 117, hold: true), k("delLine", "删除到行首", 51, .maskCommand),
        k("home", "Home 键", 115), k("end", "End 键", 119),
        k("up", "↑", 126, hold: true), k("down", "↓", 125, hold: true), k("left", "←", 123, hold: true), k("right", "→", 124, hold: true),
        k("copy", "复制", 8, .maskCommand), k("paste", "粘贴", 9, .maskCommand), k("cut", "剪切", 7, .maskCommand), k("selectAll", "全选", 0, .maskCommand),
        k("undo", "撤销", 6, .maskCommand), k("redo", "重做", 6, [.maskCommand, .maskShift]), k("find", "查找", 3, .maskCommand), k("save", "保存", 1, .maskCommand),
    ]),
    ("窗口与标签", [
        k("closeWin", "关闭窗口 / 标签", 13, .maskCommand), k("quitApp", "退出 App", 12, .maskCommand), k("minimize", "最小化窗口", 46, .maskCommand),
        k("fullscreen", "切换全屏", 3, [.maskCommand, .maskControl]), k("hide", "隐藏当前 App", 4, .maskCommand), k("newWin", "新建窗口", 45, .maskCommand),
        k("nextWin", "切换窗口", 50, .maskCommand), k("newTab", "新建标签页", 17, .maskCommand), k("reopenTab", "恢复关闭的标签", 17, [.maskCommand, .maskShift]),
        k("prevTab", "上一个标签页", 48, [.maskControl, .maskShift]), k("nextTab", "下一个标签页", 48, .maskControl),
        k("back", "后退", 33, .maskCommand), k("forward", "前进", 30, .maskCommand), k("reload", "刷新", 15, .maskCommand),
    ]),
    ("滚动与缩放", [
        Preset(id: "scrollUp", zh: "向上滚动", work: .scroll(4), hold: true), Preset(id: "scrollDown", zh: "向下滚动", work: .scroll(-4), hold: true),
        Preset(id: "halfUp", zh: "向上翻半页", work: .page(0.35)), Preset(id: "halfDown", zh: "向下翻半页", work: .page(-0.35)),
        Preset(id: "pageUp", zh: "向上翻页", work: .page(0.6)), Preset(id: "pageDown", zh: "向下翻页", work: .page(-0.6)),
        Preset(id: "top", zh: "滚到顶部", work: .edge(1)), Preset(id: "bottom", zh: "滚到底部", work: .edge(-1)),
        k("zoomIn", "放大", 24, .maskCommand, hold: true), k("zoomOut", "缩小", 27, .maskCommand, hold: true), k("zoomReset", "恢复原大小", 29, .maskCommand),
    ]),
    ("系统与媒体", [
        Preset(id: "volUp", zh: "音量 +", work: .media(NX_KEYTYPE_SOUND_UP), hold: true), Preset(id: "volDown", zh: "音量 -", work: .media(NX_KEYTYPE_SOUND_DOWN), hold: true),
        Preset(id: "mute", zh: "静音", work: .media(NX_KEYTYPE_MUTE)), Preset(id: "play", zh: "播放 / 暂停", work: .media(NX_KEYTYPE_PLAY)),
        Preset(id: "prev", zh: "上一首", work: .media(NX_KEYTYPE_PREVIOUS)), Preset(id: "next", zh: "下一首", work: .media(NX_KEYTYPE_NEXT)),
        Preset(id: "brightUp", zh: "亮度 +", work: .media(NX_KEYTYPE_BRIGHTNESS_UP), hold: true), Preset(id: "brightDown", zh: "亮度 -", work: .media(NX_KEYTYPE_BRIGHTNESS_DOWN), hold: true),
        Preset(id: "switchApp", zh: "切换 App", work: .switchApp), k("mission", "调度中心", 126, .maskControl), k("appWindows", "应用程序窗口", 125, .maskControl), k("desktop", "显示桌面", 103),
        k("spaceL", "向左切换桌面", 123, .maskControl), k("spaceR", "向右切换桌面", 124, .maskControl),
        k("spotlight", "聚焦搜索", 49, .maskCommand), k("forceQuit", "强制退出", 53, [.maskCommand, .maskAlternate]),
        k("lock", "锁定屏幕", 12, [.maskCommand, .maskControl]), k("shot", "区域截屏", 21, [.maskCommand, .maskShift]), k("shotPanel", "截屏工具", 23, [.maskCommand, .maskShift]),
        Preset(id: "nothing", zh: "屏蔽（什么都不做）", work: .nothing),
    ]),
    ("鼠标", [
        Preset(id: "click", zh: "左键单击", work: .click(.left, 1)), Preset(id: "dblClick", zh: "左键双击", work: .click(.left, 2)),
        Preset(id: "rightClick", zh: "右键菜单", work: .click(.right, 1)), Preset(id: "midClick", zh: "中键单击", work: .click(.center, 1)),
        Preset(id: "mUp", zh: "鼠标向上", work: .move(0, -14), hold: true), Preset(id: "mDown", zh: "鼠标向下", work: .move(0, 14), hold: true),
        Preset(id: "mLeft", zh: "鼠标向左", work: .move(-14, 0), hold: true), Preset(id: "mRight", zh: "鼠标向右", work: .move(14, 0), hold: true),
    ]),
]
let presets = Dictionary(uniqueKeysWithValues: presetGroups.flatMap(\.items).map { ($0.id, $0) })

func appName(_ path: String) -> String { FileManager.default.displayName(atPath: path).replacingOccurrences(of: ".app", with: "") }

/// 重复执行只会添乱的动作，不提供「按住时一直重复」
private let onceOnly: Set = ["closeWin", "quitApp", "minimize", "fullscreen", "hide", "newWin", "newTab", "reopenTab", "reload", "top", "bottom", "zoomReset",
                             "mute", "play", "switchApp", "mission", "desktop", "appWindows", "lock", "shot", "shotPanel", "nothing", "dblClick", "rightClick", "midClick",
                             "selectAll", "find", "save", "spotlight", "forceQuit"]

struct Action: Codable, Hashable {
    var id: String
    var code = 0, flags: UInt64 = 0
    var text: String? // App 路径
    var again: Bool? // 按住时一直重复；空 = 用该动作的默认值
    static let custom = "custom", app = "app"

    var work: Work {
        switch id {
        case Action.custom: .keys(code, CGEventFlags(rawValue: flags))
        case Action.app: .app(text ?? "")
        default: presets[id]?.work ?? .nothing
        }
    }
    var holds: Bool { presets[id]?.hold ?? false }
    var canRepeat: Bool { id != Action.app && !onceOnly.contains(id) }
    var repeats: Bool { canRepeat && (again ?? holds) }
    /// 按住时两次之间的间隔
    var interval: Double { if case .move = work { 0.016 } else { 0.1 } }
    var name: String {
        switch id {
        case Action.app: return tr("打开 \(appName(text ?? ""))")
        case Action.custom: return comboName(code, flags)
        default: return presets[id]?.name ?? id
        }
    }
}

/// 修饰键本身的键码和标记
let modifierKeys: [Int: CGEventFlags] = [59: .maskControl, 62: .maskControl, 58: .maskAlternate, 61: .maskAlternate, 56: .maskShift, 60: .maskShift,
                                         55: .maskCommand, 54: .maskCommand, 63: .maskSecondaryFn]
private let modifierOrder: [(CGEventFlags, Int, String)] = [(.maskSecondaryFn, 63, "Fn "), (.maskControl, 59, "⌃"), (.maskAlternate, 58, "⌥"), (.maskShift, 56, "⇧"), (.maskCommand, 55, "⌘")]
private let modifierNames = [59: "Control", 62: "右 Control", 58: "Option", 61: "右 Option", 56: "Shift", 60: "右 Shift", 55: "Command", 54: "右 Command", 63: "Fn"]

/// 按键组合的名字，如 ⌃⌘空格、Fn、右 Command
func comboName(_ code: Int, _ flags: UInt64) -> String {
    let own = modifierKeys[code]
    let mods = modifierOrder.filter { CGEventFlags(rawValue: flags).contains($0.0) && $0.0 != own }.map(\.2).joined()
    if own != nil { return mods + (tx(modifierNames[code]) ?? "") }
    return mods + (tx(keyNames[code]) ?? tr("键 \(code)"))
}

private func sendKey(_ code: Int, _ flags: CGEventFlags, _ downs: [Bool] = [true, false]) {
    let held = CGEventSource.flagsState(.combinedSessionState).intersection(modifierMask) // 用户自己按着的
    var f = flags
    // 真实键盘的方向键、翻页键自带这些标记，少了有的系统快捷键不认
    if (123...126).contains(code) { f.formUnion([.maskNumericPad, .maskSecondaryFn]) }
    if [115, 116, 117, 119, 121].contains(code) { f.insert(.maskSecondaryFn) }
    for d in downs {
        let e = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: d)
        e?.flags = f
        e?.post(tap: .cghidEventTap)
    }
    // 发完组合键要补一个“修饰键已松开”，否则系统会以为 ⌘⌥ 还按着，下一次按键就被当成组合键跳过
    if downs.count == 2, !flags.intersection(modifierMask).subtracting(held).isEmpty { releaseModifiers(held) }
}
private func releaseModifiers(_ keep: CGEventFlags) {
    let e = CGEvent(keyboardEventSource: nil, virtualKey: 55, keyDown: false)
    e?.type = .flagsChanged
    e?.flags = keep
    e?.post(tap: .cghidEventTap)
}

/// 执行动作，需要「辅助功能」权限
func post(_ w: Work) {
    switch w {
    case .media(let key):
        for state in [0xA, 0xB] {
            NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: .init(rawValue: UInt(state << 8)), timestamp: 0,
                               windowNumber: 0, context: nil, subtype: 8, data1: Int(key) << 16 | state << 8, data2: -1)?
                .cgEvent?.post(tap: .cghidEventTap)
        }
    case .keys(let code, let flags): sendKey(code, flags)
    case .switchApp:
        // 切换器要看到 ⌘ 真的按下又松开
        sendKey(55, .maskCommand, [true]); sendKey(48, .maskCommand, [true]); sendKey(48, .maskCommand, [false])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { releaseModifiers([]) }
    case .app(let path): NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: .init())
    case .scroll(let n): scroll(.line, 1, n)
    case .page(let part): scroll(.pixel, 8, Int32((NSScreen.main?.visibleFrame.height ?? 800) * part / 8))
    case .edge(let dir): scroll(.pixel, 30, dir * 10000)
    case .move(let dx, let dy):
        guard let p = CGEvent(source: nil)?.location else { return }
        let q = CGPoint(x: p.x + dx, y: p.y + dy)
        var n: UInt32 = 0
        CGGetDisplaysWithPoint(q, 0, nil, &n)
        if n > 0 { CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: q, mouseButton: .left)?.post(tap: .cghidEventTap) }
    case .click(let b, let times):
        for i in 1...times { click(b, Int(b.rawValue), i) }
    case .click3(let n): click(.center, n, 1)
    case .nothing: break
    }
}

/// 在鼠标指着的地方滚动，分几次滚完
private func scroll(_ unit: CGScrollEventUnit, _ times: Int, _ n: Int32) {
    for i in 0..<times {
        DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.012) {
            let e = CGEvent(scrollWheelEvent2Source: nil, units: unit, wheelCount: 1, wheel1: n, wheel2: 0, wheel3: 0)
            e?.flags = [] // 用户按着 ⌘ 之类时不变成缩放
            e?.post(tap: .cghidEventTap)
        }
    }
}

private func click(_ b: CGMouseButton, _ number: Int, _ count: Int) {
    guard let p = CGEvent(source: nil)?.location else { return }
    let types: [CGEventType] = b == .left ? [.leftMouseDown, .leftMouseUp] : b == .right ? [.rightMouseDown, .rightMouseUp] : [.otherMouseDown, .otherMouseUp]
    for t in types {
        let e = CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: b)
        e?.flags = []
        e?.setIntegerValueField(.mouseEventButtonNumber, value: Int64(number))
        e?.setIntegerValueField(.mouseEventClickState, value: Int64(count))
        e?.post(tap: .cghidEventTap)
    }
}
