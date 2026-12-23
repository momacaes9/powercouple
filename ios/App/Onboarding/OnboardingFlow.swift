import SwiftUI
import PowerCoupleCore
import UserNotifications

/// Short, friendly onboarding: a chat with Wings (the winged sneaker), a few standard questions,
/// permissions with a reason before each system prompt, a hold-to-commit, then the Pro offer (skippable).
struct OnboardingFlow: View {
  @Environment(AppModel.self) var app
  @Environment(HealthStore.self) var health
  enum Step: Int, CaseIterable { case name, birthday, tooYoung, heard, chat, sports, goal, days, feelings, crew, label, look, health, notify, commit, setup, paywall }
  @State private var step: Step = .name
  @State private var history: [Step] = []

  var body: some View {
    @Bindable var app = app
    ThemedScreen {
      VStack(spacing: 0) {
        HStack {
          if !history.isEmpty && step != .setup && step != .tooYoung {
            Button { step = history.removeLast() } label: { Image(systemName: "arrow.left").font(.title3.bold()) }.accessibilityLabel("Back")
          }
          Spacer()
          if step.rawValue < Step.commit.rawValue {
            ProgressView(value: Double(step.rawValue), total: Double(Step.commit.rawValue)).frame(width: 140).tint(app.theme.accent)
          }
        }.padding(.horizontal, 20).frame(height: 44)

        Group {
          switch step {
          case .name: NameStep(next: go)
          case .birthday: BirthdayStep { allowed in go(allowed ? .heard : .tooYoung) }
          case .tooYoung: TooYoungStep()
          case .heard: PickOne(title: "Where did you hear about us?", options: ["Friends", "TikTok", "Instagram", "App Store", "Strava", "Other"], value: $app.profile.heardFrom) { go() }
          case .chat: ChatIntro(name: app.profile.name) { go() }
          case .sports: SportsStep(next: go)
          case .goal: GoalStep(next: go)
          case .days: DaysStep(next: go)
          case .feelings: PickMany(title: "When you skip a workout, you feel…", options: ["😣 Guilty", "😶 Empty", "😰 Anxious", "🪫 Low energy", "😴 Fine, honestly", "🔥 Ready to come back"], value: $app.profile.feelings) { go() }
          case .crew: CrewStep { go(app.profile.crew == .partner ? .label : .look) }
          case .label: LabelStep(next: go)
          case .look: LookStep(next: go)
          case .health: Permission(icon: "heart.text.square.fill", title: "Bring your workouts", text: "PowerCouple reads workouts from Apple Health. Strava, Garmin, Apple Watch and most running apps save there. We only read; your routes and heart rate stay on your phone.", button: "Connect Apple Health") {
              await health.requestAccess(); go()
            } skip: { go() }
          case .notify: Permission(icon: "bell.badge.fill", title: "Gentle nudges", text: "One reminder a day if you haven't moved yet, and a ping when your crew sends you a message.", button: "Allow notifications") {
              _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]); go()
            } skip: { go() }
          case .commit: HoldToCommit(name: app.profile.name) { go() }
          case .setup: SettingUp { go() }
          case .paywall: PaywallView(onboarding: true) { app.profile.onboarded = true }
          }
        }
        .padding(.horizontal, 20)
        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
      }
    }
  }

  func go() { go(Step(rawValue: step.rawValue + 1)!) }
  func go(_ s: Step) { withAnimation(.snappy) { history.append(step); step = s } }
}

// MARK: steps

struct Title: View {
  @Environment(AppModel.self) var app
  let text: String; var sub: String? = nil
  var body: some View {
    VStack(spacing: 8) {
      Text(text).font(.system(.title, design: app.theme.titleFont, weight: .bold)).multilineTextAlignment(.center)
      if let sub { Text(sub).font(.subheadline).foregroundStyle(app.theme.muted).multilineTextAlignment(.center) }
    }.padding(.top, 24).padding(.bottom, 20)
  }
}

struct NameStep: View {
  @Environment(AppModel.self) var app
  let next: () -> Void
  @FocusState private var focused: Bool
  var body: some View {
    @Bindable var app = app
    VStack {
      Title(text: "What's your name?", sub: "Just a first name. It's what your crew will see.")
      TextField("Your name", text: $app.profile.name).font(.title2).textContentType(.givenName).focused($focused)
        .padding().background(app.theme.card, in: RoundedRectangle(cornerRadius: 16)).onAppear { focused = true }
      Spacer()
      BigButton(title: "Continue", enabled: !app.profile.name.trimmingCharacters(in: .whitespaces).isEmpty) {
        app.profile.name = String(app.profile.name.trimmingCharacters(in: .whitespaces).prefix(30)); next()
      }.padding(.bottom, 12)
    }
  }
}

struct BirthdayStep: View {
  @Environment(AppModel.self) var app
  let next: (Bool) -> Void
  var body: some View {
    @Bindable var app = app
    VStack {
      Title(text: "When's your birthday?", sub: "PowerCouple is for people 13 and older. We only keep it on this phone.")
      DatePicker("Birthday", selection: $app.profile.birth, in: ...Date.now, displayedComponents: .date).datePickerStyle(.wheel).labelsHidden()
      Spacer()
      BigButton(title: "Continue") { next(AgeGate.allowed(birth: app.profile.birth)) }.padding(.bottom, 12)
    }
  }
}

struct TooYoungStep: View {
  var body: some View {
    VStack(spacing: 16) {
      Spacer(); Text("🌱").font(.system(size: 80))
      Title(text: "See you soon!", sub: "PowerCouple is for ages 13 and up. Keep moving, playing and having fun — we'll be here.")
      Spacer()
    }
  }
}

struct PickOne: View {
  @Environment(AppModel.self) var app
  let title: String; let options: [String]; @Binding var value: String; let next: () -> Void
  var body: some View {
    VStack {
      Title(text: title)
      ScrollView { VStack(spacing: 10) { ForEach(options, id: \.self) { o in Option(text: o, on: value == o) { value = o } } } }
      BigButton(title: "Continue", enabled: !value.isEmpty, action: next).padding(.bottom, 12)
    }
  }
}

struct PickMany: View {
  let title: String; let options: [String]; @Binding var value: Set<String>; let next: () -> Void
  var body: some View {
    VStack {
      Title(text: title, sub: "Select all that apply")
      ScrollView { VStack(spacing: 10) { ForEach(options, id: \.self) { o in Option(text: o, on: value.contains(o)) { if value.contains(o) { value.remove(o) } else { value.insert(o) } } } } }
      BigButton(title: "Continue", action: next).padding(.bottom, 12)
    }
  }
}

struct Option: View {
  @Environment(AppModel.self) var app
  let text: String; let on: Bool; let tap: () -> Void
  var body: some View {
    Button(action: tap) {
      HStack { Text(text).font(.body.weight(.medium)); Spacer(); Image(systemName: on ? "checkmark.circle.fill" : "circle").foregroundStyle(on ? app.theme.accent : app.theme.muted) }
        .padding(16).background(app.theme.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(on ? app.theme.accent : .clear, lineWidth: 2))
    }.buttonStyle(.plain).sensoryFeedback(.selection, trigger: on)
  }
}

struct SportsStep: View {
  @Environment(AppModel.self) var app
  let next: () -> Void
  var body: some View {
    @Bindable var app = app
    VStack {
      Title(text: "What do you train?", sub: "You can change this later.")
      ScrollView { VStack(spacing: 10) {
        ForEach(Sport.allCases, id: \.self) { s in
          Option(text: "\(s.emoji)  \(["run": "Running", "ride": "Cycling", "swim": "Swimming", "walk": "Walking & hiking", "strength": "Strength", "other": "Yoga & more"][s.rawValue]!)", on: app.profile.sports.contains(s)) {
            if app.profile.sports.contains(s) { app.profile.sports.remove(s) } else { app.profile.sports.insert(s) }
          }
        }
      } }
      BigButton(title: "Continue", enabled: !app.profile.sports.isEmpty, action: next).padding(.bottom, 12)
    }
  }
}

struct GoalStep: View {
  @Environment(AppModel.self) var app
  let next: () -> Void
  var body: some View {
    VStack {
      Title(text: "What are you locking in for?")
      ScrollView { VStack(spacing: 10) { ForEach(Goal.allCases, id: \.self) { g in Option(text: g.title, on: app.profile.goal == g) { app.profile.goal = g } } } }
      BigButton(title: "Continue", action: next).padding(.bottom, 12)
    }
  }
}

struct DaysStep: View {
  @Environment(AppModel.self) var app
  let next: () -> Void
  var body: some View {
    @Bindable var app = app
    VStack {
      Title(text: "How many days a week can you train?", sub: "Be honest. Consistency beats intensity.")
      Text("\(app.profile.daysPerWeek)").font(.system(size: 96, weight: .black, design: app.theme.titleFont)).contentTransition(.numericText())
      Stepper("Days per week", value: $app.profile.daysPerWeek.animation(), in: 2...6).labelsHidden()
      Spacer()
      BigButton(title: "Continue", action: next).padding(.bottom, 12)
    }
  }
}

struct CrewStep: View {
  @Environment(AppModel.self) var app
  let next: () -> Void
  let items: [(CrewKind, String, String)] = [
    (.solo, "🧍 Solo", "Just me and my goals"),
    (.partner, "💞 With my partner", "Power couple mode — any couple"),
    (.friends, "🤝 With friends", "Keep each other honest"),
    (.group, "👥 Group", "Family, team, roommates, polycules — any crew"),
  ]
  var body: some View {
    VStack {
      Title(text: "Who\u{2019}s your power couple?", sub: "Everyone's welcome. You can invite people later.")
      ScrollView { VStack(spacing: 10) {
        ForEach(items, id: \.0) { k, t, s in
          Button { app.profile.crew = k } label: {
            VStack(alignment: .leading, spacing: 4) { Text(t).font(.headline); Text(s).font(.subheadline).foregroundStyle(app.theme.muted) }
              .frame(maxWidth: .infinity, alignment: .leading).padding(16).background(app.theme.card, in: RoundedRectangle(cornerRadius: 16))
              .overlay(RoundedRectangle(cornerRadius: 16).stroke(app.profile.crew == k ? app.theme.accent : .clear, lineWidth: 2))
          }.buttonStyle(.plain)
        }
      } }
      BigButton(title: "Continue", action: next).padding(.bottom, 12)
    }
  }
}

struct LabelStep: View {
  @Environment(AppModel.self) var app
  let next: () -> Void
  var body: some View {
    VStack {
      Title(text: "How should we call them?", sub: "Optional. Only your crew sees it.")
      ScrollView { LazyVGrid(columns: [GridItem(.adaptive(minimum: 150))], spacing: 10) {
        ForEach(RelationshipLabel.allCases, id: \.self) { l in Option(text: l.title, on: app.profile.label == l) { app.profile.label = l } }
      } }
      BigButton(title: "Continue", action: next).padding(.bottom, 12)
    }
  }
}

struct LookStep: View {
  @Environment(AppModel.self) var app
  let next: () -> Void
  var body: some View {
    @Bindable var app = app
    VStack {
      Title(text: "Kilometers or miles?")
      Picker("Units", selection: $app.profile.units) { Text("Kilometers").tag(Units.km); Text("Miles").tag(Units.mi) }.pickerStyle(.segmented)
      Spacer()
      BigButton(title: "Continue", action: next).padding(.vertical, 12)
    }
  }
}

struct Permission: View {
  @Environment(AppModel.self) var app
  let icon: String; let title: String; let text: String; let button: String
  let allow: () async -> Void; let skip: () -> Void
  var body: some View {
    VStack(spacing: 18) {
      Spacer()
      Image(systemName: icon).font(.system(size: 72)).foregroundStyle(app.theme.gradient)
      Title(text: title, sub: text)
      Spacer()
      BigButton(title: button) { Task { await allow() } }
      Button("Not now", action: skip).foregroundStyle(app.theme.muted).padding(.bottom, 12)
    }
  }
}

struct HoldToCommit: View {
  @Environment(AppModel.self) var app
  let name: String; let done: () -> Void
  @State private var progress = 0.0
  @State private var holding = false
  var body: some View {
    VStack {
      Title(text: "Ready to lock in, \(name)?")
      Mascot(mood: holding ? .proud : .curious).frame(height: 200)
      Spacer()
      Text("Hold the button to commit").font(.footnote).foregroundStyle(app.theme.muted)
      ZStack {
        Circle().stroke(app.theme.muted.opacity(0.2), lineWidth: 8)
        Circle().trim(from: 0, to: progress).stroke(app.theme.accent, style: StrokeStyle(lineWidth: 8, lineCap: .round)).rotationEffect(.degrees(-90))
        Image(systemName: "lock.fill").font(.title).foregroundStyle(app.theme.accent)
      }
      .frame(width: 96, height: 96).padding(.bottom, 24)
      .onLongPressGesture(minimumDuration: 1.6, maximumDistance: 40) { done() } onPressingChanged: { on in
        holding = on; withAnimation(on ? .linear(duration: 1.6) : .easeOut(duration: 0.2)) { progress = on ? 1 : 0 }
      }
      .sensoryFeedback(.success, trigger: progress == 1)
      .accessibilityLabel("Hold to commit").accessibilityAddTraits(.isButton).accessibilityAction { done() }
    }
  }
}

struct SettingUp: View {
  @Environment(AppModel.self) var app
  let done: () -> Void
  @State private var shown = 0
  let lines = ["Reading your answers", "Building your week", "Setting up challenges"]
  var body: some View {
    VStack(spacing: 18) {
      Spacer()
      Mascot(mood: .calm).frame(height: 180)
      Text("Setting things up…").font(.system(.title2, design: app.theme.titleFont, weight: .bold))
      VStack(alignment: .leading, spacing: 12) {
        ForEach(lines.indices, id: \.self) { i in
          Label(lines[i], systemImage: i < shown ? "checkmark.circle.fill" : "circle").foregroundStyle(i < shown ? app.theme.text : app.theme.muted)
        }
      }
      Spacer()
    }
    .task { for i in 1...3 { try? await Task.sleep(for: .milliseconds(700)); withAnimation { shown = i } }; try? await Task.sleep(for: .milliseconds(400)); done() }
  }
}
