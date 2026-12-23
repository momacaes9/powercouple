import Foundation

/// Same rules as the web dashboard.
public enum Stats {
  /// Runs used for pace: at least 1 km and between 5:00 and 7:00 per km. Treadmill and GPS errors fall outside.
  public static let paceRange: ClosedRange<Double> = 300...420

  public static func validRuns(_ w: [Workout]) -> [Workout] {
    w.filter { $0.sport == .run && $0.km >= 1 && ($0.pace.map(paceRange.contains) ?? false) }
  }

  /// Distance-weighted average pace of valid runs, seconds per km.
  public static func averagePace(_ w: [Workout]) -> Double? {
    let r = validRuns(w); let km = r.reduce(0) { $0 + $1.km }
    return km > 0 ? r.reduce(0) { $0 + $1.seconds } / km : nil
  }

  public static func bestPace(_ w: [Workout], minKm: Double = 1) -> Double? {
    validRuns(w).filter { $0.km >= minKm }.compactMap(\.pace).min()
  }

  /// Days in a row (ending today or yesterday) with at least one workout.
  public static func streak(_ w: [Workout], today: Date = .now, calendar: Calendar = .current) -> Int {
    let days = Set(w.map { calendar.startOfDay(for: $0.start) })
    var d = calendar.startOfDay(for: today)
    if !days.contains(d) { d = calendar.date(byAdding: .day, value: -1, to: d)! }
    var n = 0
    while days.contains(d) { n += 1; d = calendar.date(byAdding: .day, value: -1, to: d)! }
    return n
  }

  /// Share of the last `weeks` weeks with at least `perWeek` workouts. 0...1
  public static func consistency(_ w: [Workout], weeks: Int = 8, perWeek: Int = 3, today: Date = .now, calendar: Calendar = .current) -> Double {
    guard weeks > 0 else { return 0 }
    var hits = 0
    for i in 0..<weeks {
      guard let end = calendar.date(byAdding: .day, value: -7 * i, to: today), let start = calendar.date(byAdding: .day, value: -7, to: end) else { continue }
      if w.filter({ $0.start > start && $0.start <= end }).count >= perWeek { hits += 1 }
    }
    return Double(hits) / Double(weeks)
  }

  public static func totalKm(_ w: [Workout], sports: Set<Sport> = [.run, .ride, .swim, .walk], from: Date, to: Date) -> Double {
    w.filter { sports.contains($0.sport) && $0.start >= from && $0.start < to }.reduce(0) { $0 + $1.km }
  }

  /// Riegel: time at a new distance from a known effort. t2 = t1 * (d2/d1)^1.06
  public static func predict(seconds: Double, km: Double, toKm: Double) -> Double { seconds * pow(toKm / km, 1.06) }

  public static func formatPace(_ s: Double, units: Units = .km) -> String {
    let v = Int((units == .km ? s : s * 1.609344).rounded())
    return String(format: "%d:%02d", v / 60, v % 60)
  }

  public static func formatTime(_ s: Double) -> String {
    let v = Int(s.rounded()); let h = v / 3600, m = v % 3600 / 60, sec = v % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
  }
}
