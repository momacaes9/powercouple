import StoreKit
import SwiftUI

/// Pro subscription through Apple In-App Purchase (required by App Store Guideline 3.1.1 for digital features).
/// Promo codes such as MONICA are App Store Offer Codes: Apple checks them, the app never sees a code list.
@Observable final class Store {
  static let proID = "app.powercouple.pro.monthly" // $19.99/month in App Store Connect
  var product: Product?
  var isPro = false
  var error: String?

  func start() async {
    product = try? await Product.products(for: [Self.proID]).first
    await refresh()
    Task.detached { [weak self] in
      for await update in Transaction.updates { if case .verified(let t) = update { await t.finish() }; await self?.refresh() }
    }
  }

  @MainActor func refresh() async {
    var pro = false
    for await e in Transaction.currentEntitlements { if case .verified(let t) = e, t.productID == Self.proID, t.revocationDate == nil { pro = true } }
    isPro = pro
  }

  @MainActor func buy() async {
    guard let product else { error = "Store unavailable. Try again later."; return }
    do {
      switch try await product.purchase() {
      case .success(.verified(let t)): await t.finish(); await refresh()
      case .success(.unverified): error = "Apple could not verify this purchase."
      default: break
      }
    } catch { self.error = error.localizedDescription }
  }

  @MainActor func restore() async { try? await AppStore.sync(); await refresh() }
}
