// 配置：一份全局配置，还可以给某个应用单独配一份；以及导入、导出
import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct Profile: Codable {
    var app: String? // 应用编号；空 = 全局
    var name: String? // 应用名
    var mappings: [Mapping]
    var title: String { name ?? app ?? tr("全局") }
}

struct ConfigFile: Codable {
    var format = "remapper-lite", version = 1
    var profiles: [Profile]

    struct Bad: LocalizedError { let errorDescription: String? }
    /// 读取别人给的文件：不认识的动作、会把自己锁住的键一律丢掉
    static func read(_ d: Data) throws -> (file: ConfigFile, dropped: Int) {
        guard var f = try? JSONDecoder().decode(ConfigFile.self, from: d), f.format == "remapper-lite" else { throw Bad(errorDescription: tr("这不是 Remapper Lite 的配置文件，或者文件已损坏。")) }
        guard f.version == 1 else { throw Bad(errorDescription: tr("这份配置来自更新的版本，请先升级软件。")) }
        var dropped = 0, seen: [String: Profile] = [:], order: [String] = []
        for var p in f.profiles {
            var used = Set<Trigger>()
            p.mappings = p.mappings.compactMap { m in
                guard m.trigger.allowed, used.insert(m.trigger).inserted else { dropped += 1; return nil }
                var m = m
                m.id = UUID()
                for g in Gesture.allCases { if let a = m[g], !a.valid { m[g] = nil; dropped += 1 } }
                return m
            }
            if seen.updateValue(p, forKey: p.app ?? "") == nil { order.append(p.app ?? "") }
        }
        f.profiles = order.map { seen[$0]! }
        guard !f.profiles.isEmpty else { throw Bad(errorDescription: tr("文件里没有配置。")) }
        return (f, dropped)
    }
    func data() throws -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try e.encode(self)
    }
}

extension Action {
    /// 导入的动作是否认识、是否合理
    var valid: Bool {
        switch id {
        case Action.custom: (0..<128).contains(code)
        case Action.app: text.map { $0.hasPrefix("/") && $0.hasSuffix(".app") && !$0.contains("/../") } ?? false
        default: presets[id] != nil
        }
    }
}

extension Model {
    func editName() -> String { profile(editing)?.title ?? tr("全局") }
    /// 新配置先照抄全局，再按需要改
    func addProfile(_ app: String, _ name: String) {
        if profile(app) == nil { profiles.append(Profile(app: app, name: name, mappings: mappings)) }
        editing = app
    }
    func removeProfile(_ app: String) {
        editing = nil
        profiles.removeAll { $0.app == app }
    }

    var everything: ConfigFile { ConfigFile(profiles: [Profile(mappings: mappings)] + profiles) }

    /// 文件里有的那几份覆盖同名的，其他配置不动
    func merge(_ f: ConfigFile) {
        var all = mappings, apps = profiles
        for p in f.profiles {
            if p.app == nil { all = p.mappings }
            else if let i = apps.firstIndex(where: { $0.app == p.app }) { apps[i] = p } else { apps.append(p) }
        }
        guard unlocked || ([all] + apps.map(\.mappings)).allSatisfy({ $0.count <= Shop.freeKeys }) else {
            alert(tr("没有导入"), tr("免费版每份配置最多 \(Shop.freeKeys) 个键，这个文件超过了。解锁完整版后可以导入。"))
            return
        }
        editing = nil
        mappings = all; profiles = apps
    }

    func export() {
        let p = NSSavePanel()
        p.allowedContentTypes = [.json]
        p.nameFieldStringValue = "Remapper-Lite.json"
        guard p.runModal() == .OK, let u = p.url else { return }
        do { try everything.data().write(to: u, options: .atomic) } catch { alert(tr("导出失败"), error.localizedDescription) }
    }
    func importFile() {
        let p = NSOpenPanel()
        p.allowedContentTypes = [.json]
        guard p.runModal() == .OK, let u = p.url else { return }
        do {
            let (f, dropped) = try ConfigFile.read(Data(contentsOf: u))
            let a = NSAlert()
            a.messageText = tr("导入这 \(f.profiles.count) 份配置？")
            a.informativeText = f.profiles.map { tr("• \($0.title)（\($0.mappings.filter(\.isSet).count) 个键）") }.joined(separator: "\n")
                + "\n\n" + tr("会覆盖现有的同名配置，其他配置不变。")
                + (dropped > 0 ? "\n" + tr("有 \(dropped) 项不支持，会跳过。") : "")
            a.addButton(withTitle: tr("导入")); a.addButton(withTitle: tr("取消"))
            if a.runModal() == .alertFirstButtonReturn { merge(f) }
        } catch { alert(tr("没有导入"), error.localizedDescription) }
    }
    func alert(_ t: String, _ s: String) { let a = NSAlert(); a.messageText = t; a.informativeText = s; a.runModal() }
}

// MARK: 选择正在编辑哪一份

struct ProfileBar: View {
    @ObservedObject var m: Model
    @State private var asking = false

    var body: some View {
        let now = m.profile(m.editing)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        chip(tr("全局"), nil)
                        ForEach(m.profiles, id: \.app) { p in chip(p.title, p.app) }
                    }
                }.fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Menu {
                    ForEach(choices, id: \.id) { a in Button(a.name) { m.addProfile(a.id, a.name) } }
                    Divider()
                    Button(tr("选择其他应用…"), action: choose)
                } label: { Label(tr("给应用单独配置"), systemImage: "plus") }.fixedSize()
            }
            HStack(spacing: 8) {
                Text(now == nil ? tr("没有单独配置的应用，都用这一份。") : tr("「\(m.editName())」在前台时，只用这一份，不再用全局配置。")).font(.caption).foregroundStyle(.secondary)
                if let now { Button(tr("删除这份配置")) { asking = true }.controlSize(.small)
                    .confirmationDialog(tr("删除「\(now.title)」？"), isPresented: $asking) { Button(tr("删除"), role: .destructive) { m.removeProfile(now.app!) } } message: { Text(tr("删除后，这个应用改用全局配置。")) } }
            }.frame(height: 20)
        }
    }

    private func chip(_ name: String, _ app: String?) -> some View {
        let hot = m.editing == app
        return Button { m.recording = nil; m.editing = app } label: {
            HStack(spacing: 5) {
                if let app, let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) { Image(nsImage: NSWorkspace.shared.icon(forFile: u.path)).resizable().frame(width: 16, height: 16) }
                Text(name).font(.callout)
            }
            .foregroundStyle(hot ? .white : .primary).padding(.horizontal, 11).padding(.vertical, 5)
            .background(hot ? Color.accentColor : Color.primary.opacity(0.06), in: Capsule()).contentShape(Capsule())
        }.buttonStyle(.plain)
    }

    /// 正在运行的应用，已经配过的不再列
    private var choices: [(id: String, name: String)] {
        var out: [String: String] = [:]
        for a in NSWorkspace.shared.runningApplications where a.activationPolicy == .regular { if let i = a.bundleIdentifier { out[i] = a.localizedName ?? i } }
        out[Bundle.main.bundleIdentifier ?? ""] = nil
        return out.filter { m.profile($0.key) == nil }.map { (id: $0.key, name: $0.value) }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    private func choose() {
        let p = NSOpenPanel()
        p.allowedContentTypes = [.application]
        p.directoryURL = URL(fileURLWithPath: "/Applications")
        if p.runModal() == .OK, let u = p.url, let i = Bundle(url: u)?.bundleIdentifier { m.addProfile(i, appName(u.path)) }
    }
}
