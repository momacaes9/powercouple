import SwiftUI
import PowerCoupleCore

struct HomeView: View {
  @Environment(AppModel.self) var app
  @Environment(HealthStore.self) var health
  var w: [Workout] { health.workouts }
  var weekStart: Date { Calendar.current.dateInterval(of: .weekOfYear, for: .now)!.start }
  var thisWeek: [Workout] { w.filter { $0.start >= weekStart } }

  var body: some View {
    NavigationStack {
      ThemedScreen {
        ScrollView {
          VStack(alignment: .leading, spacing: 14) {
            Text("Hey \(app.profile.name) 👋").font(.system(.largeTitle, design: app.theme.titleFont, weight: .black))
            Text(thisWeek.count >= app.profile.daysPerWeek ? "Week locked in. 🔒" : "\(app.profile.daysPerWeek - thisWeek.count) to go this week").foregroundStyle(app.theme.muted)

            HStack(spacing: 12) {
              Card { stat("🔥", "\(Stats.streak(w))", "day streak") }
              Card { stat("📅", "\(Int(Stats.consistency(w) * 100))%", "consistency") }
            }
            Card {
              Text("This week").font(.headline)
              WeekDots(workouts: thisWeek, start: weekStart, goal: app.profile.daysPerWeek)
              HStack {
                stat("📏", String(format: "%.1f", app.profile.units.distance(thisWeek.reduce(0) { $0 + $1.km })), app.profile.units.label)
                Spacer()
                stat("⏱", Stats.formatTime(thisWeek.reduce(0) { $0 + $1.seconds }), "time")
                Spacer()
                stat("🏃", Stats.averagePace(w).map { Stats.formatPace($0, units: app.profile.units) } ?? "–", "avg pace*")
              }
              Text("*Runs over 1 \(app.profile.units == .km ? "km" : "km") between 5:00 and 7:00/km, so treadmill and GPS glitches don't count.").font(.caption2).foregroundStyle(app.theme.muted)
            }
            if !health.authorized {
              Card {
                Label("Connect Apple Health to see your workouts", systemImage: "heart.text.square.fill").font(.headline)
                BigButton(title: "Connect") { Task { await health.requestAccess() } }
              }
            }
            Text("Recent").font(.headline).padding(.top, 6)
            ForEach(w.prefix(8)) { WorkoutRow(w: $0) }
            if w.isEmpty { Text("No workouts yet. Go get the first one 💪").foregroundStyle(app.theme.muted) }
          }.padding(20)
        }
        .refreshable { await health.load() }
      }
    }
  }

  func stat(_ e: String, _ v: String, _ l: String) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text("\(e) \(v)").font(.system(.title2, design: app.theme.titleFont, weight: .bold)).contentTransition(.numericText())
      Text(l).font(.caption).foregroundStyle(app.theme.muted)
    }
  }
}

struct WeekDots: View {
  @Environment(AppModel.self) var app
  let workouts: [Workout]; let start: Date; let goal: Int
  var body: some View {
    HStack {
      ForEach(0..<7, id: \.self) { i in
        let d = Calendar.current.date(byAdding: .day, value: i, to: start)!
        let did = workouts.contains { Calendar.current.isDate($0.start, inSameDayAs: d) }
        VStack(spacing: 6) {
          Circle().fill(did ? AnyShapeStyle(app.theme.gradient) : AnyShapeStyle(app.theme.muted.opacity(0.18))).frame(width: 30, height: 30)
            .overlay(Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white).opacity(did ? 1 : 0))
          Text(d.formatted(.dateTime.weekday(.narrow))).font(.caption2).foregroundStyle(app.theme.muted)
        }.frame(maxWidth: .infinity)
      }
    }.padding(.vertical, 6)
  }
}

struct WorkoutRow: View {
  @Environment(AppModel.self) var app
  let w: Workout
  var body: some View {
    Card {
      HStack {
        Text(w.sport.emoji).font(.title2)
        VStack(alignment: .leading) {
          Text(w.start.formatted(.dateTime.weekday(.wide).day().month())).font(.subheadline.weight(.semibold))
          Text(Stats.formatTime(w.seconds)).font(.caption).foregroundStyle(app.theme.muted)
        }
        Spacer()
        if w.meters > 0 { Text(String(format: "%.2f %@", app.profile.units.distance(w.km), app.profile.units.label)).font(.headline) }
      }
    }
  }
}

struct ChallengesView: View {
  @Environment(AppModel.self) var app
  @Environment(HealthStore.self) var health
  var body: some View {
    NavigationStack {
      ThemedScreen {
        ScrollView {
          VStack(spacing: 14) {
            ForEach(Challenge.catalog()) { c in
              Card {
                HStack { Text(c.emoji).font(.largeTitle); VStack(alignment: .leading) { Text(c.title).font(.headline); Text(c.subtitle).font(.caption).foregroundStyle(app.theme.muted) } }
                ProgressView(value: c.fraction(health.workouts)).tint(app.theme.accent).scaleEffect(y: 2)
                HStack {
                  Text(progressText(c)).font(.subheadline.weight(.semibold))
                  Spacer()
                  if c.end > .now && c.fraction(health.workouts) < 1 {
                    Text(c.metric == .km ? String(format: "%.1f %@/day to finish", app.profile.units.distance(c.perDayNeeded(health.workouts)), app.profile.units.label) : "").font(.caption).foregroundStyle(app.theme.muted)
                  }
                }
              }
            }
          }.padding(20)
        }.navigationTitle("Challenges")
      }
    }
  }
  func progressText(_ c: Challenge) -> String {
    let p = c.progress(health.workouts)
    return c.metric == .km ? String(format: "%.0f / %.0f %@", app.profile.units.distance(p), app.profile.units.distance(c.target), app.profile.units.label) : "\(Int(p)) / \(Int(c.target))"
  }
}
