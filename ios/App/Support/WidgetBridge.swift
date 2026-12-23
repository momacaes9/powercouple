import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// What the Home/Lock Screen widget shows. Shared with the widget through an App Group, on this iPhone only.
struct CoupleSnapshot: Codable {
  var myName = "You"
  var myStreak = 0
  var myWeekKm = 0.0
  var myWeek: [Bool] = Array(repeating: false, count: 7)
  var partnerName: String?
  var partnerStreak = 0
  var partnerWeekKm = 0.0
  var units = "km"
  var goalDays = 4
  var updated = Date.now

  static let group = "group.app.powercouple"
  static let key = "snapshot.v1"

  static func load() -> CoupleSnapshot {
    guard let d = UserDefaults(suiteName: group)?.data(forKey: key), let s = try? JSONDecoder().decode(CoupleSnapshot.self, from: d) else { return .preview }
    return s
  }
  func save() {
    guard let d = try? JSONEncoder().encode(self) else { return }
    UserDefaults(suiteName: Self.group)?.set(d, forKey: Self.key)
    #if canImport(WidgetKit)
    WidgetCenter.shared.reloadAllTimelines()
    #endif
  }
  static let preview = CoupleSnapshot(myName: "Monica", myStreak: 6, myWeekKm: 21.4, myWeek: [true, true, false, true, true, false, false],
                                      partnerName: "Alex", partnerStreak: 4, partnerWeekKm: 18.2)
}
