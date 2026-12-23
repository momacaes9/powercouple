import SwiftUI

/// Duo, the split heart, texts you. Bubbles appear one by one; you tap a reply to continue.
struct ChatIntro: View {
  @Environment(AppModel.self) var app
  let name: String; let done: () -> Void
  struct Beat { var lines: [String]; var replies: [String] }
  var beats: [Beat] { [
    Beat(lines: ["hey \(name) 👋", "does this sound familiar?", "you plan to train", "life happens", "you skip one day", "then a week", "then you start over. again."], replies: ["ok that's me 😅", "go on"]),
    Beat(lines: ["it's not a willpower thing", "motivation fades. habits stay.", "and habits stick better when someone's watching 👀"], replies: ["wait, who?"]),
    Beat(lines: ["your crew.", "your partner, your best friend, your group — or just future you", "you see each other's workouts. you nudge. you lock in together 🔒"], replies: ["i like that", "show me"]),
    Beat(lines: ["deal. a few quick questions and I'll build your week 💙🩷"], replies: ["let's go"]),
  ] }
  @State private var beat = 0
  @State private var shown: [(String, Bool)] = []
  @State private var typing = false
  @State private var showReplies = false

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 10) {
        Mascot(mood: .curious).frame(width: 42, height: 42)
        VStack(alignment: .leading) { Text("Duo").font(.headline); Label("online", systemImage: "circle.fill").font(.caption).foregroundStyle(.green).labelStyle(.titleAndIcon) }
        Spacer()
      }.padding(.vertical, 8)
      ScrollViewReader { proxy in
        ScrollView {
          VStack(alignment: .leading, spacing: 8) {
            ForEach(shown.indices, id: \.self) { i in
              let (t, me) = shown[i]
              Text(t).padding(.horizontal, 14).padding(.vertical, 10)
                .background(me ? app.theme.accent.opacity(0.18) : app.theme.card, in: RoundedRectangle(cornerRadius: 18))
                .foregroundStyle(me ? app.theme.accent : app.theme.text)
                .frame(maxWidth: .infinity, alignment: me ? .trailing : .leading).id(i)
                .transition(.scale(scale: 0.8, anchor: me ? .bottomTrailing : .bottomLeading).combined(with: .opacity))
            }
            if typing { Text("•••").padding(10).background(app.theme.card, in: Capsule()).id("typing") }
          }.padding(.vertical, 8)
        }
        .onChange(of: shown.count) { withAnimation { proxy.scrollTo(shown.count - 1, anchor: .bottom) } }
      }
      if showReplies {
        VStack(alignment: .trailing, spacing: 8) {
          Text("Tap to answer").font(.caption).foregroundStyle(app.theme.muted)
          ForEach(beats[beat].replies, id: \.self) { r in
            Button(r) { reply(r) }.padding(.horizontal, 14).padding(.vertical, 10)
              .background(app.theme.accent.opacity(0.18), in: RoundedRectangle(cornerRadius: 18)).foregroundStyle(app.theme.accent)
          }
        }.frame(maxWidth: .infinity, alignment: .trailing).padding(.bottom, 16)
      }
    }
    .task { await play() }
  }

  func play() async {
    showReplies = false
    for line in beats[beat].lines {
      typing = true; try? await Task.sleep(for: .milliseconds(min(1100, 350 + line.count * 18))); typing = false
      withAnimation(.spring(duration: 0.3)) { shown.append((line, false)) }
    }
    withAnimation { showReplies = true }
  }

  func reply(_ r: String) {
    withAnimation { shown.append((r, true)); showReplies = false }
    if beat + 1 < beats.count { beat += 1; Task { await play() } } else { Task { try? await Task.sleep(for: .milliseconds(400)); done() } }
  }
}

/// Original mascot drawn in code: a heart split in two halves (blue + pink) that beat together.
struct Mascot: View {
  enum Mood { case curious, proud, calm, sad }
  @Environment(AppModel.self) var app
  var mood: Mood = .curious
  @State private var beat = false
  var body: some View {
    GeometryReader { g in
      let s = min(g.size.width, g.size.height)
      ZStack {
        Image(systemName: "heart.fill").resizable().scaledToFit().frame(width: s * 0.78)
          .foregroundStyle(LinearGradient(stops: [.init(color: app.theme.accent, location: 0), .init(color: app.theme.accent, location: 0.5),
                                                  .init(color: app.theme.accent2, location: 0.5), .init(color: app.theme.accent2, location: 1)], startPoint: .leading, endPoint: .trailing))
          .overlay(Rectangle().fill(.black).frame(width: s * 0.025))
        HStack(spacing: s * 0.16) { eye(s); eye(s) }.offset(y: -s * 0.04)
        if mood == .proud { Image(systemName: "bolt.fill").font(.system(size: s * 0.14)).foregroundStyle(.yellow).offset(x: s * 0.34, y: -s * 0.3) }
      }
      .scaleEffect(beat ? 1.05 : 0.97).frame(width: s, height: s).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .onAppear { withAnimation(.easeInOut(duration: 0.55).repeatForever()) { beat = true } }
    .accessibilityHidden(true)
  }
  func eye(_ s: CGFloat) -> some View {
    Group { if mood == .calm { Capsule().frame(width: s * 0.08, height: s * 0.02) } else { Circle().frame(width: s * 0.08) } }.foregroundStyle(.white)
  }
}
