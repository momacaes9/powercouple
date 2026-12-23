import SwiftUI
import StoreKit
import PowerCoupleCore

struct SettingsView: View {
  @Environment(AppModel.self) var app
  @Environment(Store.self) var store
  @State private var confirmDelete = false
  @State private var redeem = false

  var body: some View {
    @Bindable var app = app
    NavigationStack {
      Form {
        Section("You") {
          TextField("Name", text: $app.profile.name)
          Picker("Training with", selection: $app.profile.crew) {
            Text("Solo").tag(CrewKind.solo); Text("Partner").tag(CrewKind.partner); Text("Friends").tag(CrewKind.friends); Text("Group").tag(CrewKind.group)
          }
          if app.profile.crew == .partner { Picker("They are my", selection: $app.profile.label) { ForEach(RelationshipLabel.allCases, id: \.self) { Text($0.title).tag($0) } } }
          Picker("Goal", selection: $app.profile.goal) { ForEach(Goal.allCases, id: \.self) { Text($0.title).tag($0) } }
          Stepper("Days per week: \(app.profile.daysPerWeek)", value: $app.profile.daysPerWeek, in: 2...6)
        }
        Section("Units") {
                    Picker("Units", selection: $app.profile.units) { Text("km").tag(Units.km); Text("mi").tag(Units.mi) }.pickerStyle(.segmented)
        }
        Section("Subscription") {
          LabeledContent("Plan", value: store.isPro ? "Pro" : "Free")
          Button("Redeem a code") { redeem = true }
          Button("Restore purchases") { Task { await store.restore() } }
          Link("Manage subscription", destination: URL(string: "https://apps.apple.com/account/subscriptions")!)
        }
        Section("Help & legal") {
          Link("Privacy Policy", destination: Legal.privacy)
          Link("Terms of Use", destination: Legal.terms)
          Link("Contact support", destination: Legal.support)
        }
        Section {
          Button("Delete my account and data", role: .destructive) { confirmDelete = true }
        } footer: { Text("Removes your profile from this phone and your crew data from iCloud. Cancel a subscription separately in Apple settings.") }
      }
      .navigationTitle("Me")
      .offerCodeRedemption(isPresented: $redeem) { _ in Task { await store.refresh() } }
      .confirmationDialog("Delete everything?", isPresented: $confirmDelete, titleVisibility: .visible) {
        Button("Delete", role: .destructive) { Task { await app.deleteEverything() } }
      } message: { Text("This can't be undone.") }
    }
  }
}
