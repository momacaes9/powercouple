import SwiftUI
import CloudKit
import PowerCoupleCore

@main
struct PowerCoupleApp: App {
  @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
  @State private var app = AppModel()
  @State private var store = Store()
  @State private var health = HealthStore()
  @State private var crew = CrewService.shared

  var body: some Scene {
    WindowGroup {
      RootView()
        .environment(app).environment(store).environment(health).environment(crew)
        .tint(app.theme.accent)
        .preferredColorScheme(app.theme.scheme)
        .task { await store.start(); await health.refreshIfAuthorized() }
    }
  }
}

struct RootView: View {
  @Environment(AppModel.self) var app
  var body: some View {
    Group {
      if app.profile.onboarded { MainTabs() } else { OnboardingFlow() }
    }
    .animation(.easeInOut, value: app.profile.onboarded)
  }
}

struct MainTabs: View {
  @Environment(AppModel.self) var app
  @Environment(HealthStore.self) var health
  @Environment(CrewService.self) var crew
  var body: some View {
    TabView {
      HomeView().tabItem { Label("Today", systemImage: "flame.fill") }
      CommunityView().tabItem { Label("Community", systemImage: "globe") }
      CrewView().tabItem { Label("Couple", systemImage: "heart.fill") }
      ProView().tabItem { Label("Plan", systemImage: "calendar") }
      SettingsView().tabItem { Label("Me", systemImage: "person.crop.circle") }
    }
    .task(id: "\(health.workouts.count)-\(crew.members.count)") { updateWidget() }
  }

  /// Keeps the Home Screen widget in step with the app.
  func updateWidget() {
    let w = health.workouts, start = Calendar.current.dateInterval(of: .weekOfYear, for: .now)!.start
    let week = (0..<7).map { i in let d = Calendar.current.date(byAdding: .day, value: i, to: start)!; return w.contains { Calendar.current.isDate($0.start, inSameDayAs: d) } }
    let partner = crew.members.first { $0.id != "member-\(crew.myID)" }
    CoupleSnapshot(myName: app.profile.name, myStreak: Stats.streak(w), myWeekKm: app.profile.units.distance(Stats.totalKm(w, from: start, to: .now)), myWeek: week,
                   partnerName: partner?.name, partnerStreak: partner?.streak ?? 0, partnerWeekKm: app.profile.units.distance(partner?.weekKm ?? 0),
                   units: app.profile.units.label, goalDays: app.profile.daysPerWeek).save()
  }
}

/// Everything the user chose. Stored on the device only (UserDefaults), never sent to a server.
struct Profile: Codable, Equatable {
  var name = ""
  var birth: Date = Calendar.current.date(byAdding: .year, value: -20, to: .now)!
  var heardFrom = ""
  var sports: Set<Sport> = [.run]
  var goal: Goal = .getFit
  var daysPerWeek = 4
  var feelings: Set<String> = []
  var crew: CrewKind = .solo
  var label: RelationshipLabel = .preferNot
  var units: Units = .km
  var theme: ThemeID = .black
  var onboarded = false
}

@Observable final class AppModel {
  var profile: Profile { didSet { save() } }
  var theme: Theme { Theme.all[profile.theme]! }
  private static let key = "profile.v1"

  init() {
    if let d = UserDefaults.standard.data(forKey: Self.key), let p = try? JSONDecoder().decode(Profile.self, from: d) { profile = p } else { profile = Profile() }
  }
  private func save() { if let d = try? JSONEncoder().encode(profile) { UserDefaults.standard.set(d, forKey: Self.key) } }

  /// App Store Guideline 5.1.1(v): people can delete their account and data from inside the app.
  func deleteEverything() async {
    await CrewService.shared.leaveAndDelete()
    await CommunityService.shared.remove(Challenge.catalog().map(\.id))
    UserDefaults(suiteName: CoupleSnapshot.group)?.removePersistentDomain(forName: CoupleSnapshot.group)
    UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier!)
    profile = Profile()
  }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
  func application(_ application: UIApplication, configurationForConnecting s: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
    let c = UISceneConfiguration(name: nil, sessionRole: s.role); c.delegateClass = SceneDelegate.self; return c
  }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
  /// A crew invite link was tapped.
  func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith metadata: CKShare.Metadata) {
    Task { await CrewService.shared.accept(metadata) }
  }
}

