import SwiftUI
import StoreKit
import PowerCoupleCore

struct PaywallView: View {
  @Environment(AppModel.self) var app
  @Environment(Store.self) var store
  var onboarding = false
  let close: () -> Void
  @State private var redeem = false
  @State private var busy = false

  var body: some View {
    ScrollView {
      VStack(spacing: 18) {
        Mascot(mood: .proud).frame(height: 150).padding(.top, 12)
        Text("PowerCouple Pro").font(.system(.largeTitle, design: app.theme.titleFont, weight: .black))
        Text("Your plan, built around you.").foregroundStyle(app.theme.muted)
        VStack(alignment: .leading, spacing: 12) {
          feature("calendar.badge.checkmark", "A personalized training week from your goal, days and recent workouts")
          feature("chart.line.uptrend.xyaxis", "Race predictions for 5k, 10k and half")
          feature("person.3.fill", "Bigger crews (up to 12) and all challenges")
          feature("square.grid.2x2.fill", "Couple widgets for your Home and Lock Screen")
        }.padding().background(app.theme.card, in: RoundedRectangle(cornerRadius: 20))

        if store.isPro {
          Label("You're Pro. Thank you!", systemImage: "checkmark.seal.fill").font(.headline).foregroundStyle(app.theme.accent)
          BigButton(title: "Continue", action: close)
        } else {
          VStack(spacing: 4) {
            Text(store.product?.displayPrice ?? "$19.99").font(.title.bold()) + Text(" / month").foregroundStyle(app.theme.muted)
            Text("Auto-renews monthly until you cancel. Cancel anytime in Settings › Apple ID › Subscriptions.").font(.caption).foregroundStyle(app.theme.muted).multilineTextAlignment(.center)
          }
          BigButton(title: busy ? "…" : "Start Pro", enabled: !busy) { Task { busy = true; await store.buy(); busy = false; if store.isPro { close() } } }
          Button("Have a code? Redeem") { redeem = true }.font(.subheadline.weight(.semibold))
          if let e = store.error { Text(e).font(.footnote).foregroundStyle(.red) }
          Button(onboarding ? "Continue with Free" : "Not now", action: close).foregroundStyle(app.theme.muted)
        }
        HStack(spacing: 18) {
          Link("Terms", destination: Legal.terms); Link("Privacy", destination: Legal.privacy)
          Button("Restore") { Task { await store.restore() } }
        }.font(.caption).foregroundStyle(app.theme.muted).padding(.bottom, 20)
      }
    }
    .offerCodeRedemption(isPresented: $redeem) { _ in Task { await store.refresh(); if store.isPro { close() } } }
  }

  func feature(_ icon: String, _ text: String) -> some View {
    Label { Text(text) } icon: { Image(systemName: icon).foregroundStyle(app.theme.accent) }
  }
}

enum Legal {
  static let privacy = URL(string: "https://powercouple.vercel.app/legal/privacy")!
  static let terms = URL(string: "https://powercouple.vercel.app/legal/terms")!
  static let support = URL(string: "mailto:support@powercouple.app")!
}
