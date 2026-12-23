import AppKit
import SwiftUI

struct Root: View {
    @ObservedObject var m: Model
    @State private var page = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Picker("", selection: $page) { Text(tr("按键")).tag(0); Text(tr("设置")).tag(1) }.pickerStyle(.segmented).labelsHidden().fixedSize()
                Spacer()
                Toggle(tr("启用改键"), isOn: $m.on).toggleStyle(.switch)
            }
            warnings
            if page == 0 { keys } else { SettingsPage(m: m) }
        }
        .padding(20)
        .frame(minWidth: 720, minHeight: 520)
        .id(m.lang) // 换语言后整个界面重画
    }

    @ViewBuilder private var warnings: some View {
        if !m.canPost { warn(tr("需要授权：在「辅助功能」里打开「\(appTitle)」，改键才会生效。"), "Privacy_Accessibility") }
        if !m.canListen { warn(tr("需要授权：在「输入监控」里打开「\(appTitle)」。"), "Privacy_ListenEvent") }
        if m.canPost && !m.tapOK { warn(tr("按键拦截没有启动，请退出后重新打开本软件。"), nil) }
    }
    private func warn(_ s: String, _ pane: String?) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text(s); Spacer()
            if let pane { Button(tr("打开系统设置")) { m.askAccess(); NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?" + pane)!) } }
        }.padding(.horizontal, 12).frame(minHeight: 40).background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var keys: some View {
        VStack(alignment: .leading, spacing: 12) {
            ProfileBar(m: m)
            HStack {
                if m.recording == .trigger {
                    Button(tr("取消")) { m.recording = nil }
                    Text(tr("请按下要改的键：鼠标侧键、滚轮左右拨，或键盘组合键（如 ⌃J）")).foregroundStyle(Color.accentColor)
                } else {
                    Button { m.notice = ""; m.recording = .trigger } label: { Label(tr("添加按键"), systemImage: "plus") }.controlSize(.large)
                    Text(m.notice).foregroundStyle(.secondary)
                }
                Spacer()
            }
            if m.list.isEmpty {
                Text(tr("还没有设置按键。点「添加按键」，再按一下鼠标侧键或键盘组合键。")).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 120)
            }
            ScrollView {
                VStack(spacing: 8) { ForEach(m.list) { Row(m: m, x: $0) } }
            }
            Spacer(minLength: 0)
            Text(m.lastAction.isEmpty ? tr("所有鼠标和键盘共用这套设置。") : m.lastAction).font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// 一个键：单击、双击、长按各设一个动作
struct Row: View {
    @ObservedObject var m: Model
    let x: Mapping
    var body: some View {
        let t = x.trigger
        HStack(spacing: 10) {
            Text(t.name).fontWeight(.semibold).frame(width: 150, alignment: .leading).lineLimit(1)
            ForEach(t.isTurn ? [.single] : Gesture.allCases, id: \.self) { g in
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.isTurn ? tr("每拨一下") : g.title).font(.caption).foregroundStyle(.secondary)
                    ActionMenu(m: m, t: t, g: g, a: x[g])
                }
            }
            Toggle("", isOn: Binding(get: { x.on }, set: { v in m.edit(t) { $0.on = v } })).toggleStyle(.switch).controlSize(.mini).labelsHidden().help(tr("临时关闭这个键的改键，设置会保留"))
            Button { m.remove(t) } label: { Image(systemName: "trash") }.buttonStyle(.plain).foregroundStyle(.secondary).help(tr("删除这个键的改键，恢复原来的作用"))
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .opacity(x.on ? 1 : 0.5)
    }
}

struct ActionMenu: View {
    @ObservedObject var m: Model
    let t: Trigger, g: Gesture, a: Action?
    var body: some View {
        let recording = m.recording == .shortcut(t, g)
        Menu(recording ? tr("请按快捷键…") : a?.name ?? (g == .single ? tr("原来的作用") : tr("未设置"))) {
            Button(g == .single ? tr("原来的作用") : tr("未设置")) { m.set(t, g, nil) }
            Divider()
            ForEach(presetGroups, id: \.name) { group in
                Menu(tx(group.name)) { ForEach(group.items) { p in Button(p.name) { m.set(t, g, Action(id: p.id)) } } }
            }
            Divider()
            Button(tr("自定义快捷键…")) { m.recording = .shortcut(t, g) }
            Button(tr("打开 App…"), action: chooseApp)
            if let a, a.canRepeat, g != .double, !t.isTurn {
                Divider()
                Toggle(tr("按住时一直重复"), isOn: Binding(get: { a.repeats }, set: { v in var b = a; b.again = v; m.set(t, g, b) }))
            }
        }.frame(width: 150)
    }
    private func chooseApp() {
        let p = NSOpenPanel()
        p.allowedContentTypes = [.application]
        p.directoryURL = URL(fileURLWithPath: "/Applications")
        if p.runModal() == .OK, let u = p.url { m.set(t, g, Action(id: Action.app, text: u.path)) }
    }
}

struct SettingsPage: View {
    @ObservedObject var m: Model
    var body: some View {
        Form {
            ShopSection(s: m.shop)
            Section(tr("通用")) {
                Picker(tr("语言"), selection: Binding(get: { m.lang }, set: { m.setLang($0) })) {
                    Text(tr("跟随系统")).tag("system"); Text("中文").tag("zh"); Text("English").tag("en")
                }
                Toggle(tr("开机自动启动"), isOn: Binding(get: { m.atLogin }, set: { m.setAtLogin($0) }))
                if !m.loginText.isEmpty { Text(m.loginText).font(.caption).foregroundStyle(.orange) }
            }
            Section {
                LabeledContent(tr("双击间隔")) { slider($m.doubleDelay, 0.15...0.6) }
                LabeledContent(tr("长按时间")) { slider($m.longDelay, 0.25...1.2) }
            } header: { Text(tr("按键速度")) } footer: { Text(tr("设了双击的键，单击会稍等片刻再执行。")).font(.caption).foregroundStyle(.secondary) }
            Section(tr("配置文件")) {
                HStack { Button(tr("导出全部配置…")) { m.export() }; Button(tr("导入配置…")) { m.importFile() } }
            }
            Section {
                LabeledContent(tr("版本"), value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                LabeledContent(tr("完全退出，按键恢复原样")) { Button(tr("退出")) { NSApp.terminate(nil) } }
            }
        }.formStyle(.grouped).scrollContentBackground(.hidden)
    }
    private func slider(_ v: Binding<Double>, _ r: ClosedRange<Double>) -> some View {
        HStack { Slider(value: v, in: r).frame(width: 240); Text(tr("\(Int(v.wrappedValue * 1000)) 毫秒")).monospacedDigit().foregroundStyle(.secondary).frame(width: 70, alignment: .trailing) }
    }
}
