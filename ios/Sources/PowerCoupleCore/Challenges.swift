import Foundation

public struct Challenge: Codable, Hashable, Identifiable, Sendable {
  public enum Metric: String, Codable, Sendable { case km, workouts, activeDays }
  public var id: String
  public var title: String
  public var subtitle: String
  public var emoji: String
  public var metric: Metric
  public var target: Double
  public var start: Date
  public var end: Date
  public var sports: Set<Sport>

  public func progress(_ w: [Workout]) -> Double {
    let inside = w.filter { $0.start >= start && $0.start < end && sports.contains($0.sport) }
    switch metric {
    case .km: return inside.reduce(0) { $0 + $1.km }
    case .workouts: return Double(inside.count)
    case .activeDays: return Double(Set(inside.map { Calendar.current.startOfDay(for: $0.start) }).count)
    }
  }
  public func fraction(_ w: [Workout]) -> Double { min(1, progress(w) / target) }

  /// Steady pace needed to finish on time, per day, from `today`.
  public func perDayNeeded(_ w: [Workout], today: Date = .now) -> Double {
    let left = max(0, target - progress(w))
    let days = max(1, Calendar.current.dateComponents([.day], from: today, to: end).day ?? 1)
    return left / Double(days)
  }

  static func d(_ y: Int, _ m: Int, _ day: Int) -> Date { Calendar(identifier: .gregorian).date(from: DateComponents(year: y, month: m, day: day))! }

  public static func catalog(year: Int = Calendar.current.component(.year, from: .now)) -> [Challenge] {
    let all: Set<Sport> = [.run, .ride, .swim, .walk]
    return [
      Challenge(id: "1000-\(year)", title: "1000 km in \(year)", subtitle: "Run, ride, swim or walk. Every km counts.", emoji: "🏛️",
                metric: .km, target: 1000, start: d(year, 1, 1), end: d(year + 1, 1, 1), sports: all),
      Challenge(id: "xmas-\(year)", title: "Christmas Lock-In", subtitle: "Move 20 of the 24 days before Christmas.", emoji: "🎄",
                metric: .activeDays, target: 20, start: d(year, 12, 1), end: d(year, 12, 25), sports: Set(Sport.allCases)),
      Challenge(id: "summer-2027", title: "Summer 2027 Shape", subtitle: "60 workouts before June 21, 2027.", emoji: "☀️",
                metric: .workouts, target: 60, start: d(2027, 3, 1), end: d(2027, 6, 21), sports: Set(Sport.allCases)),
    ]
  }
}
