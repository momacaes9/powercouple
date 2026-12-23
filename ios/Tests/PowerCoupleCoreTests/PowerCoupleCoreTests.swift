import XCTest
@testable import PowerCoupleCore

final class PowerCoupleCoreTests: XCTestCase {
  let cal = Calendar(identifier: .gregorian)
  func day(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date { cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))! }
  func run(_ km: Double, _ min: Double, _ date: Date) -> Workout { Workout(sport: .run, start: date, seconds: min * 60, meters: km * 1000) }

  func testOutliersAreLeftOutOfPace() {
    let w = [run(5, 32.5, day(2026, 12, 1)),   // 6:30 ✓
             run(1, 2.77, day(2026, 12, 2)),   // 2:46 treadmill lie ✗
             run(10, 80, day(2026, 12, 3)),    // 8:00 walk-run ✗
             run(0.5, 3, day(2026, 12, 4))]    // too short ✗
    XCTAssertEqual(Stats.validRuns(w).count, 1)
    XCTAssertEqual(Stats.averagePace(w)!, 390, accuracy: 0.01)
    XCTAssertEqual(Stats.formatPace(390), "6:30")
    XCTAssertEqual(Stats.formatPace(359.6), "6:00") // never "5:60"
  }

  func testStreakAndConsistency() {
    let w = (0..<5).map { run(3, 20, day(2026, 12, 23 - $0)) }
    XCTAssertEqual(Stats.streak(w, today: day(2026, 12, 23), calendar: cal), 5)
    XCTAssertEqual(Stats.streak(w, today: day(2026, 12, 24), calendar: cal), 5) // today not done yet
    XCTAssertEqual(Stats.streak(w, today: day(2026, 12, 26), calendar: cal), 0)
    XCTAssertEqual(Stats.consistency(w, weeks: 1, perWeek: 3, today: day(2026, 12, 23, 23), calendar: cal), 1)
  }

  func testChallenge1000() {
    let c = Challenge.catalog(year: 2027)[0]
    let w = (1...10).map { run(10, 65, day(2027, 1, $0)) }
    XCTAssertEqual(c.progress(w), 100, accuracy: 0.001)
    XCTAssertEqual(c.fraction(w), 0.1, accuracy: 0.001)
  }

  func testPrediction() {
    let half = Stats.predict(seconds: 30 * 60, km: 5, toKm: 21.0975)
    XCTAssertEqual(Stats.formatTime(half), "2:18:00")
  }

  func testPlanHasLongRunAndRest() {
    let plan = PlanBuilder.week(goal: .half, daysPerWeek: 4, recent: [run(10, 66, .now)])
    XCTAssertEqual(plan.count, 7)
    XCTAssertEqual(plan.filter { $0.sport != nil }.count, 4)
    XCTAssertTrue(plan.contains { $0.title == "Long run" && $0.detail.hasPrefix("11.0 km") })
    XCTAssertEqual(PlanBuilder.week(goal: .triathlon, daysPerWeek: 6, recent: []).filter { $0.sport == .swim }.count, 1)
  }

  func testAgeGate() {
    XCTAssertFalse(AgeGate.allowed(birth: day(2014, 6, 1), today: day(2026, 12, 23)))
    XCTAssertTrue(AgeGate.allowed(birth: day(2013, 12, 23), today: day(2026, 12, 23)))
    XCTAssertTrue(AgeGate.isMinor(birth: day(2010, 1, 1), today: day(2026, 12, 23)))
  }

  func testMessageFilter() {
    XCTAssertEqual(MessageFilter.check("  lock in 🔒 "), .ok("lock in 🔒"))
    XCTAssertEqual(MessageFilter.check("call me +1 (919) 555-0100"), .containsContact)
    XCTAssertEqual(MessageFilter.check("me@mail.com"), .containsContact)
    XCTAssertEqual(MessageFilter.check(String(repeating: "a", count: 501)), .tooLong)
    XCTAssertEqual(MessageFilter.check("   "), .empty)
    XCTAssertEqual(MessageFilter.check("ran 10 km in 1:05:00 today"), .ok("ran 10 km in 1:05:00 today"))
  }
}
