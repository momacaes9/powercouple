import HealthKit
import PowerCoupleCore

/// Reads workouts from Apple Health. Strava, Garmin, Apple Watch, Nike Run Club and most apps write there,
/// so PowerCouple works with all of them without a Strava API key. Read-only; nothing is written back.
@Observable final class HealthStore {
  private let hk = HKHealthStore()
  var workouts: [Workout] = []
  var authorized = UserDefaults.standard.bool(forKey: "health.asked")
  var available: Bool { HKHealthStore.isHealthDataAvailable() }

  func requestAccess() async {
    guard available else { return }
    let types: Set<HKObjectType> = [HKObjectType.workoutType(), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling), HKQuantityType(.distanceSwimming)]
    try? await hk.requestAuthorization(toShare: [], read: types)
    authorized = true; UserDefaults.standard.set(true, forKey: "health.asked")
    await load()
  }

  func refreshIfAuthorized() async { if authorized { await load() } }

  func load(days: Int = 400) async {
    let since = Calendar.current.date(byAdding: .day, value: -days, to: .now)!
    let q = HKSampleQueryDescriptor(predicates: [.workout(HKQuery.predicateForSamples(withStart: since, end: nil))],
                                    sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)], limit: 2000)
    guard let res = try? await q.result(for: hk) else { return }
    workouts = res.map { w in
      let meters = w.totalDistance?.doubleValue(for: .meter()) ?? 0
      return Workout(id: w.uuid, sport: Self.sport(w.workoutActivityType), start: w.startDate, seconds: w.duration, meters: meters)
    }
  }

  static func sport(_ t: HKWorkoutActivityType) -> Sport {
    switch t {
    case .running: .run
    case .cycling, .handCycling: .ride
    case .swimming: .swim
    case .walking, .hiking: .walk
    case .traditionalStrengthTraining, .functionalStrengthTraining, .crossTraining, .highIntensityIntervalTraining: .strength
    default: .other
    }
  }
}
