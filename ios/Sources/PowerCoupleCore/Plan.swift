import Foundation

/// Pro: a personalized week built from the onboarding answers and recent training. Runs on the device; nothing leaves it.
public struct PlanDay: Codable, Hashable, Identifiable, Sendable {
  public var id: Int { weekday }
  public var weekday: Int // 1 = Monday
  public var sport: Sport?
  public var title: String
  public var detail: String
}

public enum Goal: String, Codable, CaseIterable, Sendable {
  case firstFiveK, tenK, half, marathon, triathlon, getFit
  public var title: String {
    ["firstFiveK": "First 5k", "tenK": "10k", "half": "Half marathon", "marathon": "Marathon", "triathlon": "Triathlon / 70.3", "getFit": "Get fit & consistent"][rawValue]!
  }
}

public enum PlanBuilder {
  public static func week(goal: Goal, daysPerWeek: Int, recent: [Workout], units: Units = .km) -> [PlanDay] {
    let days = min(6, max(2, daysPerWeek))
    let easy = Stats.averagePace(recent) ?? 400 // 6:40/km when we know nothing yet
    let longestKm = Stats.validRuns(recent).map(\.km).max() ?? 3
    // grow the long run by at most 10 % a week
    let cap: Double = ["firstFiveK": 6, "tenK": 12, "half": 18, "marathon": 32, "triathlon": 18, "getFit": 8][goal.rawValue]!
    let long = min(cap, max(3, (longestKm * 1.1 * 2).rounded() / 2))
    let p = { (s: Double) in Stats.formatPace(s, units: units) + "/" + units.label }
    let km = { (k: Double) in String(format: "%.1f %@", units.distance(k), units.label) }

    var slots: [(Sport, String, String)] = [
      (.run, "Easy run", "\(km(max(3, long * 0.45))) at \(p(easy + 20)) — you can talk the whole time"),
      (.run, "Long run", "\(km(long)) easy at \(p(easy + 25))"),
      (.run, "Intervals", "6 × 400 m at \(p(easy - 50)), 90 s walk between"),
      (.strength, "Strength", "30 min: squats, lunges, glute bridges, plank"),
      (.run, "Tempo", "\(km(max(3, long * 0.4))) with the middle third at \(p(easy - 25))"),
      (.other, "Mobility", "20 min yoga or stretching"),
    ]
    if goal == .triathlon {
      slots[3] = (.swim, "Swim", "1500 m: 300 easy, 8 × 100 steady, 400 pull")
      slots[5] = (.ride, "Ride", "60–90 min easy spin, high cadence")
    }
    let pattern: [Int: [Int]] = [2: [1, 5], 3: [1, 3, 6], 4: [1, 3, 5, 6], 5: [1, 2, 4, 5, 6], 6: [1, 2, 3, 4, 5, 6]]
    let order = [0, 2, 3, 4, 1, 5] // long run always lands on the last training day
    let on = pattern[days]!
    var picks = Array(order.prefix(days)); if let i = picks.firstIndex(of: 1) { picks.remove(at: i); picks.append(1) } else { picks[picks.count - 1] = 1 }
    return (1...7).map { wd in
      if let i = on.firstIndex(of: wd) { let s = slots[picks[i]]; return PlanDay(weekday: wd, sport: s.0, title: s.1, detail: s.2) }
      return PlanDay(weekday: wd, sport: nil, title: "Rest", detail: "Sleep, water, walk if you want")
    }
  }
}
