import Foundation

public enum Sport: String, Codable, CaseIterable, Sendable {
  case run, ride, swim, walk, strength, other
  public var main: Bool { self == .run || self == .ride || self == .swim }
  public var emoji: String { ["run": "🏃", "ride": "🚴", "swim": "🏊", "walk": "🚶", "strength": "🏋️", "other": "🧘"][rawValue]! }
}

/// One workout, reduced to what friends may see. No GPS, no heart rate, no place.
public struct Workout: Codable, Hashable, Identifiable, Sendable {
  public var id: UUID
  public var sport: Sport
  public var start: Date
  public var seconds: Double
  public var meters: Double
  public var climb: Double
  public init(id: UUID = UUID(), sport: Sport, start: Date, seconds: Double, meters: Double, climb: Double = 0) {
    self.id = id; self.sport = sport; self.start = start; self.seconds = seconds; self.meters = meters; self.climb = climb
  }
  public var km: Double { meters / 1000 }
  /// seconds per km, nil when it is not a distance sport
  public var pace: Double? { meters >= 100 ? seconds / km : nil }
}

public enum Units: String, Codable, Sendable { case km, mi
  public func distance(_ km: Double) -> Double { self == .km ? km : km / 1.609344 }
  public var label: String { rawValue }
}

/// Who the user locks in with. Every option is equal; labels are only words the user picks.
public enum CrewKind: String, Codable, CaseIterable, Sendable {
  case solo, partner, friends, group
}

public enum RelationshipLabel: String, Codable, CaseIterable, Sendable {
  case girlfriend, boyfriend, partner, wife, husband, fiance, friend, bestFriend, training, preferNot
  public var title: String {
    ["girlfriend": "Girlfriend", "boyfriend": "Boyfriend", "partner": "Partner", "wife": "Wife", "husband": "Husband",
     "fiance": "Fiancé(e)", "friend": "Friend", "bestFriend": "Best friend", "training": "Training buddy", "preferNot": "Prefer not to say"][rawValue]!
  }
}
