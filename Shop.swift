// 内购：一次性买断「解锁完整功能」（StoreKit 2，非消耗型）
import StoreKit
import SwiftUI

@MainActor final class Shop: ObservableObject {
    static let productID = "app.remapper.lite.unlock"
    /// 免费版每份配置最多几个键
    nonisolated static let freeKeys = 3
    @Published private(set) var unlocked = UserDefaults.standard.bool(forKey: "unlocked")
    @Published private(set) var product: Product?
    @Published var busy = false
    @Published var note = ""
    private var updates: Task<Void, Never>?

    nonisolated init() { Task { @MainActor in self.begin() } }

    private func begin() {
        // 别的设备买的、退款、家人共享：都从这里来
        updates = Task { for await r in StoreKit.Transaction.updates { await self.handle(r) } }
        Task { await refresh() }
        Task { product = try? await Product.products(for: [Self.productID]).first }
    }

    /// 以系统记录为准
    func refresh() async {
        var has = false
        for await r in StoreKit.Transaction.currentEntitlements {
            if case .verified(let t) = r, t.productID == Self.productID, t.revocationDate == nil { has = true }
        }
        set(has)
    }
    private func handle(_ r: VerificationResult<StoreKit.Transaction>) async {
        guard case .verified(let t) = r else { return }
        if t.productID == Self.productID { set(t.revocationDate == nil) }
        await t.finish()
    }
    private func set(_ v: Bool) {
        if v != unlocked { unlocked = v }
        UserDefaults.standard.set(v, forKey: "unlocked")
    }

    func buy() async {
        busy = true; defer { busy = false }
        note = ""
        do {
            if product == nil { product = try await Product.products(for: [Self.productID]).first }
            guard let product else { note = tr("暂时连不上 App Store，请稍后再试"); return }
            switch try await product.purchase() {
            case .success(let r): await handle(r); if unlocked { note = tr("已解锁，谢谢支持！") }
            case .pending: note = tr("等待批准，批准后会自动解锁")
            default: break
            }
        } catch { note = tr("购买失败：\(error.localizedDescription)") }
    }
    /// 恢复购买：换电脑或重装后用
    func restore() async {
        busy = true; defer { busy = false }
        try? await AppStore.sync()
        await refresh()
        note = unlocked ? tr("已恢复购买") : tr("没有找到购买记录")
    }
}

struct ShopSection: View {
    @ObservedObject var s: Shop
    var body: some View {
        Section {
            if s.unlocked {
                Label(tr("已解锁完整功能"), systemImage: "checkmark.seal.fill").foregroundStyle(.green)
            } else {
                Text(tr("免费版每份配置最多 \(Shop.freeKeys) 个键。解锁后不限数量，一次购买永久使用。")).foregroundStyle(.secondary)
                HStack {
                    Button(s.product.map { tr("解锁完整功能（\($0.displayPrice)）") } ?? tr("解锁完整功能")) { Task { await s.buy() } }.disabled(s.busy)
                    Button(tr("恢复购买")) { Task { await s.restore() } }.disabled(s.busy)
                    if s.busy { ProgressView().controlSize(.small) }
                }
            }
            if !s.note.isEmpty { Text(s.note).font(.caption).foregroundStyle(.secondary) }
        } header: { Text(tr("完整功能")) }
    }
}
