import SwiftUI
import PowerCoupleCore

struct ProView: View {
  @Environment(AppModel.self) var app
  @Environment(Store.self) var store
  @Environment(HealthStore.self) var health
  @State private var paywall = false
  let names = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

  var body: some View {
    NavigationStack {
      ThemedScreen {
        ScrollView {
          VStack(alignment: .leading, spacing: 12) {
            Text("Goal: \(app.profile.goal.title) · \(app.profile.daysPerWeek) days/week").foregroundStyle(app.theme.muted)
            let plan = PlanBuilder.week(goal: app.profile.goal, daysPerWeek: app.profile.daysPerWeek, recent: health.workouts, units: app.profile.units)
            ForEach(plan) { d in
              Card {
                HStack(alignment: .top) {
                  Text(names[d.weekday - 1]).font(.headline).frame(width: 44, alignment: .leading)
                  VStack(alignment: .leading, spacing: 4) {
                    Text("\(d.sport?.emoji ?? "😴") \(d.title)").font(.headline)
                    Text(d.detail).font(.subheadline).foregroundStyle(app.theme.muted)
                  }
                }
              }
              .blur(radius: store.isPro || d.weekday == 1 ? 0 : 6)
            }
            if let s = Stats.bestPace(health.workouts, minKm: 5) {
              Card {
                Text("Race predictions").font(.headline)
                ForEach([(5.0, "5k"), (10.0, "10k"), (21.0975, "Half")], id: \.1) { km, n in
                  HStack { Text(n); Spacer(); Text(Stats.formatTime(Stats.predict(seconds: s * 5, km: 5, toKm: km))).font(.headline.monospacedDigit()) }
                }
              }.blur(radius: store.isPro ? 0 : 6)
            }
            if !store.isPro { BigButton(title: "Unlock your full plan") { paywall = true } }
          }.padding(20)
        }.navigationTitle("Your week")
      }
      .sheet(isPresented: $paywall) { ThemedScreen { PaywallView { paywall = false }.padding(.horizontal, 20) } }
    }
  }
}
