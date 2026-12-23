// Remapper Lite：用 CGEventTap 拦下设好的按键，改成别的动作。不分设备，不保存、不上传按键记录。
import AppKit
import ServiceManagement
import SwiftUI

/// 能被改的一个键：键盘键码、鼠标按钮、或滚轮左右拨，三选一；mods = 一起按住的 ⌃⇧⌥⌘（见 Mods）
struct Trigger: Codable, Hashable {
    var key: Int?, button: Int?, tilt: Int?
    var mods = 0

    /// 滚轮左右拨没有“松开”，只有“拨一下”
    var isTurn: Bool { tilt != nil }
    var name: String {
        let n: String
        if let tilt { n = tilt > 0 ? tr("滚轮右拨") : tr("滚轮左拨") }
        else if let button { n = tx(buttonNames[button + 1]) ?? tr("鼠标按钮 \(button + 1)") }
        else { n = comboName(key ?? 0, 0) }
        return Mods.text(mods) + n
    }
    /// 左右键、修饰键本身改了容易把自己锁住，不让改
    var allowed: Bool {
        if let button { return button >= 2 }
        if let key { return modifierKeys[key] == nil && key != 57 } // 57 = 大写锁定
        return tilt != nil
    }
}

enum Gesture: String, CaseIterable { case single = "单击", double = "双击", long = "长按"; var title: String { tx(rawValue) } }

/// 一个键的全部设置。单击为空、但设了双击或长按时，单击仍执行原来的作用
struct Mapping: Codable, Identifiable {
    var id = UUID()
    let trigger: Trigger
    var action: Action?
    var double: Action?, long: Action?
    var on = true

    subscript(_ g: Gesture) -> Action? {
        get { switch g { case .single: action; case .double: double; case .long: long } }
        set { switch g { case .single: action = newValue; case .double: double = newValue; case .long: long = newValue } }
    }
    var isSet: Bool { action != nil || double != nil || long != nil }
}

/// 组合键里一起按住的修饰键：1 = ⌃，2 = ⇧，4 = ⌥，8 = ⌘
enum Mods {
    static let list: [(Int, CGEventFlags, String)] = [(1, .maskControl, "⌃"), (4, .maskAlternate, "⌥"), (2, .maskShift, "⇧"), (8, .maskCommand, "⌘")]
    static func of(_ f: CGEventFlags) -> Int { list.reduce(0) { f.contains($1.1) ? $0 | $1.0 : $0 } }
    static func flags(_ m: Int) -> CGEventFlags { list.reduce([]) { m & $1.0 != 0 ? $0.union($1.1) : $0 } }
    static func text(_ m: Int) -> String { list.reduce("") { m & $1.0 != 0 ? $0 + $1.2 : $0 } }
}

/// 原按键已被拦下时，补发它原来的作用
func original(_ t: Trigger) -> Work {
    if let key = t.key { return .keys(key, Mods.flags(t.mods)) }
    if let b = t.button { return .click3(b) }
    return .nothing
}

let modifierMask: CGEventFlags = [.maskCommand, .maskControl, .maskAlternate, .maskShift]
let buttonNames = [3: "中键（按下滚轮）", 4: "后退侧键", 5: "前进侧键"]

/// 系统键码 → 名字
let keyNames: [Int: String] = {
    var m: [Int: String] = [36: "回车", 48: "Tab", 49: "空格", 51: "退格", 53: "Esc", 117: "Delete", 115: "Home", 119: "End", 116: "Page Up", 121: "Page Down",
                            123: "←", 124: "→", 125: "↓", 126: "↑", 76: "小键盘回车", 71: "小键盘清除", 114: "Help",
                            27: "-", 24: "=", 33: "[", 30: "]", 42: "\\", 41: ";", 39: "'", 50: "`", 43: ",", 47: ".", 44: "/"]
    for (i, c) in [0, 11, 8, 2, 14, 3, 5, 4, 34, 38, 40, 37, 46, 45, 31, 35, 12, 15, 1, 17, 32, 9, 13, 7, 16, 6].enumerated() { m[c] = String(UnicodeScalar(UInt8(65 + i))) }
    for (i, c) in [29, 18, 19, 20, 21, 23, 22, 26, 28, 25].enumerated() { m[c] = "\(i)" }
    for (i, c) in [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90].enumerated() { m[c] = "F\(i + 1)" }
    for (i, c) in [82, 83, 84, 85, 86, 87, 88, 89, 91, 92].enumerated() { m[c] = "小键盘 \(i)" }
    return m
}()

/// 拦截按键：在独立线程运行，只做「要不要吞掉」的判断，其余交给主线程。界面卡顿不会拖慢键盘鼠标
final class Interceptor {
    private let lock = NSLock()
    private var triggers = Set<Trigger>()
    private var swallowed = Set<Int64>() // 已吞掉按下的键：它的重复和松开也吞掉
    private var tap: CFMachPort?, loop: CFRunLoop?
    /// 主线程收到：按下 / 松开 / 拨一下
    var onPress: (Trigger) -> Void = { _ in }, onRelease: (Trigger) -> Void = { _ in }, onTurn: (Trigger) -> Void = { _ in }
    var running: Bool { tap != nil }

    func update(_ t: Set<Trigger>) { lock.lock(); triggers = t; lock.unlock() }

    /// 返回是否建好；没有权限时建不起来
    @discardableResult func start() -> Bool {
        guard tap == nil else { return true }
        let mask: CGEventMask = [CGEventType.keyDown, .keyUp, .scrollWheel, .otherMouseDown, .otherMouseUp, .otherMouseDragged].reduce(0) { $0 | 1 << $1.rawValue }
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask, callback: { _, type, e, c in
            Unmanaged<Interceptor>.fromOpaque(c!).takeUnretainedValue().handle(type, e) ? nil : Unmanaged.passUnretained(e)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        tap = t
        let ready = DispatchSemaphore(value: 0)
        let th = Thread { [self] in
            loop = CFRunLoopGetCurrent()
            CFRunLoopAddSource(loop, CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
            ready.signal()
            CFRunLoopRun()
        }
        th.qualityOfService = .userInteractive
        th.start()
        ready.wait()
        return true
    }

    func stop() {
        guard let t = tap else { return }
        CGEvent.tapEnable(tap: t, enable: false)
        CFMachPortInvalidate(t)
        if let loop { CFRunLoopStop(loop) }
        tap = nil; loop = nil
        lock.lock(); swallowed = []; lock.unlock()
    }

    private func handle(_ type: CGEventType, _ e: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        // 自己发出的按键直接放行，防止循环
        if e.getIntegerValueField(.eventSourceUnixProcessID) == Int64(getpid()) { return false }
        func field(_ f: CGEventField) -> Int64 { e.getIntegerValueField(f) }
        let mods = Mods.of(e.flags)
        switch type {
        case .keyDown:
            let code = field(.keyboardEventKeycode)
            return press(code, Trigger(key: Int(code), mods: mods), isRepeat: field(.keyboardEventAutorepeat) != 0)
        case .keyUp:
            let code = field(.keyboardEventKeycode)
            return release(code, Trigger(key: Int(code)))
        case .otherMouseDown:
            let n = field(.mouseEventButtonNumber)
            return press(1000 + n, Trigger(button: Int(n), mods: mods), isRepeat: false)
        case .otherMouseUp:
            let n = field(.mouseEventButtonNumber)
            return release(1000 + n, Trigger(button: Int(n)))
        case .otherMouseDragged:
            lock.lock(); defer { lock.unlock() }
            return swallowed.contains(1000 + field(.mouseEventButtonNumber))
        case .scrollWheel:
            // 只认鼠标滚轮的一格一格（触控板是连续滚动，不算）
            guard field(.scrollWheelEventIsContinuous) == 0 else { return false }
            let v = field(.scrollWheelEventDeltaAxis1), h = field(.scrollWheelEventDeltaAxis2)
            guard h != 0, v == 0 else { return false }
            let t = Trigger(tilt: h > 0 ? -1 : 1, mods: mods) // 系统里向左拨是正数
            lock.lock(); let mine = triggers.contains(t), hit = mine || triggers.contains(Trigger(tilt: -t.tilt!, mods: mods)); lock.unlock()
            if mine { DispatchQueue.main.async { self.onTurn(t) } }
            return hit // 两个方向只要改了一个，就拦下整个横向滚动
        default: return false
        }
    }

    private func press(_ id: Int64, _ t: Trigger, isRepeat: Bool) -> Bool {
        lock.lock(); defer { lock.unlock() }
        if isRepeat { return swallowed.contains(id) }
        swallowed.remove(id)
        guard triggers.contains(t) else { return false }
        swallowed.insert(id)
        DispatchQueue.main.async { self.onPress(t) }
        return true
    }
    private func release(_ id: Int64, _ t: Trigger) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard swallowed.remove(id) != nil else { return false }
        DispatchQueue.main.async { self.onRelease(t) }
        return true
    }
}

final class Model: ObservableObject {
    @Published var on = true { didSet { store.set(on, forKey: "on"); stopRepeat(); sync() } }
    @Published var mappings: [Mapping] = [] { didSet { save(); stopRepeat(); sync() } } // 全局配置
    /// 给某个应用单独配的
    @Published var profiles: [Profile] = [] { didSet { if let d = try? JSONEncoder().encode(profiles) { store.set(d, forKey: "profiles") }; stopRepeat(); sync() } }
    /// 界面上正在编辑哪个应用的配置，空 = 全局
    @Published var editing: String?
    /// 前台应用
    private(set) var front: String?
    @Published var canListen = CGPreflightListenEventAccess()
    @Published var canPost = CGPreflightPostEventAccess()
    /// 拦截已经建好、正在工作
    @Published var tapOK = false
    /// 双击等待时间、长按判定时间
    @Published var doubleDelay = 0.28 { didSet { store.set(doubleDelay, forKey: "doubleDelay") } }
    @Published var longDelay = 0.45 { didSet { store.set(longDelay, forKey: "longDelay") } }
    @Published var lastAction = "" // 空 = 还没有执行动作
    @Published var notice = ""
    @Published var loginText = ""
    /// 界面语言，见 Lang.swift
    @Published var lang = Lang.choice
    var onLang: () -> Void = {}
    /// 正在录什么：要改的键，或某个键某种按法的自定义快捷键
    enum Recording: Equatable { case trigger, shortcut(Trigger, Gesture) }
    @Published var recording: Recording? { didSet { captured = false; stopRepeat(); sync() } }
    var visible = false
    let shop = Shop()

    let store: UserDefaults
    let interceptor = Interceptor()
    private var active: [Trigger: Mapping] = [:]
    private var holdTimer: Timer?, tapTimer: Timer?
    private var current: (key: Trigger, used: Bool)? // 正按着的键；used = 这次按下已执行过动作
    private var waiting: Trigger? // 单击过一次，等着看是不是双击
    private var lastTurn: [Trigger: Date] = [:]
    private var sent = 0
    private var captured = false

    init(store: UserDefaults = .standard) {
        self.store = store
        mappings = store.data(forKey: "mappings").flatMap { try? JSONDecoder().decode([Mapping].self, from: $0) } ?? []
        profiles = store.data(forKey: "profiles").flatMap { try? JSONDecoder().decode([Profile].self, from: $0) } ?? []
        on = store.object(forKey: "on") as? Bool ?? true
        if let d = store.object(forKey: "doubleDelay") as? Double { doubleDelay = d }
        if let d = store.object(forKey: "longDelay") as? Double { longDelay = d }
    }
    private func save() { if let d = try? JSONEncoder().encode(mappings) { store.set(d, forKey: "mappings") } }

    /// 前台应用有专属配置就只用它，没有才用全局。只有开着、已授权、没在录制时才拦截
    private func sync() {
        let all = profile(front)?.mappings ?? mappings
        active = Dictionary(all.filter { $0.on && $0.isSet }.map { ($0.trigger, $0) }, uniquingKeysWith: { a, _ in a })
        interceptor.update(Set(active.keys))
        if on && canPost && recording == nil { interceptor.start() } else { interceptor.stop() }
        let ok = interceptor.running || !on || recording != nil
        if ok != tapOK { tapOK = ok }
    }
    func quit() { stopRepeat(); interceptor.stop() }

    func start() {
        interceptor.onPress = { [weak self] in self?.press($0) }
        interceptor.onRelease = { [weak self] in self?.release($0) }
        interceptor.onTurn = { [weak self] in self?.turn($0) }
        askAccess()
        setFront(NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] n in
            self?.setFront((n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier)
        }
        // 录制：窗口里按下的键、鼠标按钮、滚轮左右拨
        NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .otherMouseDown, .scrollWheel]) { [weak self] e in
            guard let self, let r = recording else { return e }
            if captured { return nil }
            let mods = Mods.of(e.cgEvent?.flags ?? [])
            switch (r, e.type) {
            case (.trigger, .keyDown): if !e.isARepeat { record(Trigger(key: Int(e.keyCode), mods: mods)) }
            case (.trigger, .otherMouseDown): record(Trigger(button: e.buttonNumber, mods: mods))
            case (.trigger, .scrollWheel):
                guard !e.hasPreciseScrollingDeltas, e.scrollingDeltaX != 0, e.scrollingDeltaY == 0 else { return e }
                record(Trigger(tilt: e.scrollingDeltaX > 0 ? -1 : 1, mods: mods))
            case (.shortcut(let t, let g), .keyDown):
                guard !e.isARepeat else { return nil }
                captured = true
                let flags = (e.cgEvent?.flags ?? []).intersection(modifierMask)
                set(t, g, Action(id: Action.custom, code: Int(e.keyCode), flags: flags.rawValue))
                endRecording()
            default: return e
            }
            return nil
        }
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.tick() }
        sync()
    }

    /// 两项权限：输入监控（看按键）和辅助功能（拦下、发出按键）。系统只会弹一次提示
    func askAccess() {
        if !CGPreflightListenEventAccess() { _ = CGRequestListenEventAccess() }
        if !CGPreflightPostEventAccess() { _ = CGRequestPostEventAccess() }
        tick()
    }
    private func tick() {
        let l = CGPreflightListenEventAccess(), p = CGPreflightPostEventAccess()
        if l != canListen { canListen = l }
        if p != canPost { canPost = p; sync() }
        if on, canPost, recording == nil, !interceptor.running { sync() } // 刚给了权限，再试一次
    }

    func setFront(_ app: String?) {
        guard app != front else { return }
        // 有键还按着：等松开再换，免得按到一半换了配置
        if current != nil || waiting != nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in self?.setFront(NSWorkspace.shared.frontmostApplication?.bundleIdentifier) }
            return
        }
        let old = front
        front = app
        if profiles.contains(where: { $0.app == old || $0.app == front }) { sync() }
    }

    // MARK: 编辑

    func profile(_ app: String?) -> Profile? { app.flatMap { a in profiles.first { $0.app == a } } }
    /// 界面上正在编辑的那一份
    var list: [Mapping] { profile(editing)?.mappings ?? mappings }
    func mapping(_ t: Trigger) -> Mapping? { list.first { $0.trigger == t } }
    func edit(_ t: Trigger, _ change: (inout Mapping) -> Void) {
        var m = mapping(t) ?? Mapping(trigger: t)
        change(&m)
        changeList { l in if let i = l.firstIndex(where: { $0.trigger == t }) { l[i] = m } else { l.append(m) } }
    }
    private func changeList(_ f: (inout [Mapping]) -> Void) {
        if let a = editing, let i = profiles.firstIndex(where: { $0.app == a }) { f(&profiles[i].mappings) } else { f(&mappings) }
    }
    func set(_ t: Trigger, _ g: Gesture, _ a: Action?) { edit(t) { $0[g] = a } }
    func remove(_ t: Trigger) { changeList { $0.removeAll { $0.trigger == t } } }
    /// 免费版每份配置最多几个键
    var canAddKey: Bool { unlocked || list.count < Shop.freeKeys }
    var unlocked: Bool { MainActor.assumeIsolated { shop.unlocked } }

    /// 稍等再结束，让这次按键的余波仍被录制状态吃掉
    private func endRecording() { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.recording = nil } }
    private func record(_ t: Trigger) {
        guard !captured else { return }
        guard t.allowed else {
            if t.button != nil { return } // 左右键要用来点界面，不提示
            notice = tr("「\(t.name)」不能改，请换一个键")
            return
        }
        captured = true
        if mapping(t) != nil { notice = tr("「\(t.name)」已经在列表里，直接改它的动作就行") }
        else if !canAddKey { notice = tr("免费版每份配置最多 \(Shop.freeKeys) 个键，解锁完整版后不限") }
        else { edit(t) { _ in }; notice = tr("已添加「\(t.name)」，请选动作") }
        endRecording()
    }

    // MARK: 执行

    private func run(_ t: Trigger, _ g: Gesture, _ a: Action?) {
        sent += 1
        post(a?.work ?? original(t))
        guard visible else { return }
        let what = t.isTurn ? t.name : t.name + " " + g.title, does = a?.name ?? tr("原来的作用")
        if let p = profile(front) { lastAction = tr("\(what) → \(does)（\(p.name ?? tr("应用")) 配置，第 \(sent) 次）") }
        else { lastAction = tr("\(what) → \(does)（第 \(sent) 次）") }
    }

    private func press(_ t: Trigger) {
        flushTap(unless: t)
        guard let m = active[t] else { return }
        // 上一个键还没松开就按了新键：先把上一个键当单击执行
        if let c = current, !c.used, let old = active[c.key] { run(c.key, .single, old.action) }
        holdTimer?.invalidate()
        if waiting == t {
            endTap(); current = (t, true)
            run(t, .double, m.double)
            return
        }
        current = (t, false)
        if m.double == nil, m.long == nil { current!.used = true; run(t, .single, m.action) }
        holdTimer = Timer.scheduledTimer(withTimeInterval: longDelay, repeats: false) { [weak self] _ in self?.held(t, m) }
    }

    /// 按住超过设定时间：执行长按，或连续执行；最多 10 秒，避免丢了松开信号时停不下来
    private func held(_ t: Trigger, _ m: Mapping) {
        let g: Gesture = m.long != nil ? .long : .single
        if m.long == nil, m.action?.repeats != true { return } // 设了长按，按住就归长按
        current = (t, true)
        run(t, g, m[g])
        guard let a = m[g], a.repeats else { return }
        let began = Date()
        holdTimer = Timer.scheduledTimer(withTimeInterval: a.interval, repeats: true) { [weak self] _ in
            if Date().timeIntervalSince(began) > 10 { self?.stopRepeat() } else { self?.run(t, g, a) }
        }
    }

    /// 松开时只比键本身，不比修饰键（可能先松开了 ⌃）
    private func release(_ t: Trigger) {
        guard let c = current, c.key.key == t.key, c.key.button == t.button else { return }
        holdTimer?.invalidate(); current = nil
        guard !c.used, let m = active[c.key] else { return }
        guard m.double != nil else { run(c.key, .single, m.action); return }
        waiting = c.key
        tapTimer = Timer.scheduledTimer(withTimeInterval: doubleDelay, repeats: false) { [weak self] _ in self?.flushTap(unless: nil) }
    }
    private func endTap() { tapTimer?.invalidate(); waiting = nil }
    private func flushTap(unless t: Trigger?) {
        guard let w = waiting, w != t else { return }
        endTap()
        if let m = active[w] { run(w, .single, m.action) }
    }

    /// 拨一下：音量、缩放等最快每 60 毫秒一次；其他动作一次连续拨动只执行一次
    private func turn(_ t: Trigger) {
        guard let a = active[t]?.action else { return }
        let now = Date(), gap = now.timeIntervalSince(lastTurn[t] ?? .distantPast)
        if a.holds { if gap >= 0.06 { lastTurn[t] = now; run(t, .single, a) } }
        else { lastTurn[t] = now; if gap >= 0.3 { run(t, .single, a) } }
    }
    private func stopRepeat() { holdTimer?.invalidate(); endTap(); current = nil }

    // MARK: 开机启动

    var atLogin: Bool { SMAppService.mainApp.status == .enabled }
    func setAtLogin(_ v: Bool) {
        do { if v { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }; loginText = "" }
        catch { loginText = tr("设置失败：\(error.localizedDescription)") }
        if v, SMAppService.mainApp.status == .requiresApproval {
            loginText = tr("请在「登录项」里允许「\(appTitle)」")
            SMAppService.openSystemSettingsLoginItems()
        }
        objectWillChange.send()
    }
}

let appTitle = "Remapper Lite"
