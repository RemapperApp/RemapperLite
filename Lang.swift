// 多语言：内置中文和英文。代码里直接写中文，中文原文就是查找用的键；没翻译到的显示中文。
import AppKit
import SwiftUI

/// 界面上的一句话。插进去的内容记成 {0}、{1}，翻译时可以换位置
struct Tr: ExpressibleByStringInterpolation {
    struct StringInterpolation: StringInterpolationProtocol {
        var key = "", args: [String] = []
        init(literalCapacity _: Int, interpolationCount _: Int) {}
        mutating func appendLiteral(_ s: String) { key += s }
        mutating func appendInterpolation(_ v: some CustomStringConvertible) { key += "{\(args.count)}"; args.append(v.description) }
    }
    let key: String, args: [String]
    init(stringLiteral s: String) { key = s; args = [] }
    init(stringInterpolation s: StringInterpolation) { key = s.key; args = s.args }
    var text: String { args.isEmpty ? tx(key) : Lang.fill(tx(key), args) }
}

func tr(_ s: Tr) -> String { s.text }
/// 按中文原文查翻译，用在按键名、动作名这类数据上。「##」后面是给译者看的说明，不显示
func tx(_ zh: String) -> String { Lang.english[zh] ?? zh.components(separatedBy: "##")[0] }
func tx(_ zh: String?) -> String? { zh.map { tx($0) } }

private struct LanguagePack: Codable { var strings: [String: String] }

enum Lang {
    private(set) static var english: [String: String] = [:]
    /// 用户的选择：system、zh、en
    private(set) static var choice = "system"

    static func use(_ c: String) {
        choice = ["system", "zh", "en"].contains(c) ? c : "system"
        let zh = choice == "zh" || choice == "system" && Locale.preferredLanguages.first?.hasPrefix("zh") == true
        english = zh ? [:] : Bundle.main.url(forResource: "en", withExtension: "json").flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode(LanguagePack.self, from: $0) }?.strings ?? [:]
    }

    /// 只替换原文里的 {0}、{1}，填进去的内容里就算有 {1} 也不再替换
    static func fill(_ s: String, _ args: [String]) -> String {
        var out = "", rest = Substring(s)
        while let m = rest.firstMatch(of: #/\{(\d+)\}/#) {
            out += rest[..<m.range.lowerBound]
            if let i = Int(m.1), args.indices.contains(i) { out += args[i] } else { out += m.0 }
            rest = rest[m.range.upperBound...]
        }
        return out + rest
    }
}

extension Model {
    func setLang(_ c: String) {
        Lang.use(c)
        store.set(Lang.choice, forKey: "lang")
        lang = Lang.choice; lastAction = ""; loginText = ""; notice = ""
        onLang()
    }
}
