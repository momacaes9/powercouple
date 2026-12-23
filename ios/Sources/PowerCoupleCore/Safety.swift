import Foundation

public enum AgeGate {
  public static let minimumAge = 13
  public static func age(birth: Date, today: Date = .now, calendar: Calendar = .current) -> Int {
    calendar.dateComponents([.year], from: birth, to: today).year ?? 0
  }
  public static func allowed(birth: Date, today: Date = .now) -> Bool { age(birth: birth, today: today) >= minimumAge }
  /// 13–17: crew messages only with people they invited by link; no public discovery.
  public static func isMinor(birth: Date, today: Date = .now) -> Bool { age(birth: birth, today: today) < 18 }
}

/// Keeps chat friendly and keeps personal data out of messages.
public enum MessageFilter {
  public static let maxLength = 500
  static let blocked = ["kill yourself", "kys"]
  public enum Verdict: Equatable { case ok(String), tooLong, empty, blocked, containsContact }

  public static func check(_ raw: String) -> Verdict {
    let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if t.isEmpty { return .empty }
    if t.count > maxLength { return .tooLong }
    let low = t.lowercased()
    if blocked.contains(where: { low.contains($0) }) { return .blocked }
    // phone numbers, e-mails and street addresses stay out of chat (people share those in person)
    if low.range(of: #"[\w.+-]+@[\w-]+\.[\w.]+"#, options: .regularExpression) != nil { return .containsContact }
    if low.range(of: #"(\+?\d[\d\s().-]{8,}\d)"#, options: .regularExpression) != nil { return .containsContact }
    return .ok(t)
  }
}

public enum Promo {
  /// Codes are redeemed by Apple (App Store offer codes), never checked or stored by the app.
  public static let redeemHint = "Have a code? Tap Redeem and enter it on Apple's sheet."
}
