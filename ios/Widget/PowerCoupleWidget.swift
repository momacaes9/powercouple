import WidgetKit
import SwiftUI

struct Entry: TimelineEntry { let date: Date; let s: CoupleSnapshot }

struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> Entry { Entry(date: .now, s: .preview) }
  func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Entry(date: .now, s: context.isPreview ? .preview : .load())) }
  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
    // the app pushes fresh data; refresh hourly so "today" rolls over
    completion(Timeline(entries: [Entry(date: .now, s: .load())], policy: .after(.now.addingTimeInterval(3600))))
  }
}

let blue = Color(red: 0.18, green: 0.64, blue: 0.91), pink = Color(red: 0.93, green: 0.30, blue: 0.58)

struct CoupleWidgetView: View {
  @Environment(\.widgetFamily) var family
  let e: Entry
  var body: some View {
    switch family {
    case .accessoryCircular:
      ZStack { AccessoryWidgetBackground(); VStack(spacing: 0) { Image(systemName: "flame.fill"); Text("\(e.s.myStreak)").font(.title3.bold()) } }
    case .accessoryRectangular:
      VStack(alignment: .leading) {
        Text("🔥 \(e.s.myStreak) · \(e.s.myName)").font(.headline)
        if let p = e.s.partnerName { Text("🔥 \(e.s.partnerStreak) · \(p)") }
        Text("\(e.s.myWeek.filter { $0 }.count)/\(e.s.goalDays) this week").font(.caption)
      }
    case .systemMedium:
      HStack(spacing: 14) { person(e.s.myName, e.s.myStreak, e.s.myWeekKm, blue); Rectangle().fill(.white.opacity(0.1)).frame(width: 1)
        if let p = e.s.partnerName { person(p, e.s.partnerStreak, e.s.partnerWeekKm, pink) } else { invite } }
    default:
      VStack(alignment: .leading, spacing: 6) {
        HStack { Image(systemName: "heart.fill").foregroundStyle(LinearGradient(colors: [blue, pink], startPoint: .leading, endPoint: .trailing)); Spacer(); Text("🔥 \(e.s.myStreak)").font(.headline) }
        Spacer()
        Text("\(e.s.myWeek.filter { $0 }.count)/\(e.s.goalDays)").font(.system(size: 34, weight: .black, design: .rounded))
        Text("this week").font(.caption).foregroundStyle(.secondary)
        HStack(spacing: 3) { ForEach(0..<7, id: \.self) { i in Circle().fill(e.s.myWeek[i] ? blue : .white.opacity(0.15)).frame(width: 12, height: 12) } }
      }
    }
  }
  func person(_ n: String, _ st: Int, _ km: Double, _ c: Color) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(n).font(.headline).foregroundStyle(c).lineLimit(1)
      Text("🔥 \(st)").font(.system(size: 30, weight: .black, design: .rounded))
      Text(String(format: "%.1f %@ this week", km, e.s.units)).font(.caption).foregroundStyle(.secondary)
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
  var invite: some View { VStack(alignment: .leading) { Text("💞").font(.title); Text("Invite your person in the app").font(.caption).foregroundStyle(.secondary) }.frame(maxWidth: .infinity, alignment: .leading) }
}

@main
struct PowerCoupleWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "PowerCouple", provider: Provider()) { e in
      CoupleWidgetView(e: e).foregroundStyle(.white).containerBackground(.black, for: .widget)
    }
    .configurationDisplayName("PowerCouple")
    .description("Your streak and your person's, side by side.")
    .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
  }
}

#Preview(as: .systemMedium) { PowerCoupleWidget() } timeline: { Entry(date: .now, s: .preview) }
