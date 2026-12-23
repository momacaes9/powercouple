import SwiftUI

/// PowerCouple is all black: one look, two accents (blue + pink) from the split-heart logo.
enum ThemeID: String, Codable, CaseIterable, Identifiable { case black
  var id: String { rawValue }
}

struct Theme {
  let name = "Black"
  let background = Color.black
  let card = Color(hex: 0x111114)
  let card2 = Color(hex: 0x1A1A20)
  let text = Color.white
  let muted = Color(hex: 0x8C8C99)
  let accent = Color(hex: 0x2FA4E7)   // blue half
  let accent2 = Color(hex: 0xEC4D93)  // pink half
  let scheme: ColorScheme = .dark
  let titleFont: Font.Design = .rounded
  var gradient: LinearGradient { LinearGradient(colors: [accent, accent2], startPoint: .leading, endPoint: .trailing) }
  static let all: [ThemeID: Theme] = [.black: Theme()]
}

extension Color {
  init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) }
}

struct Card<C: View>: View {
  @Environment(AppModel.self) var app
  @ViewBuilder var content: C
  var body: some View {
    VStack(alignment: .leading, spacing: 10) { content }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
      .background(app.theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(.white.opacity(0.06)))
  }
}

struct BigButton: View {
  @Environment(AppModel.self) var app
  let title: String; var enabled = true; let action: () -> Void
  var body: some View {
    Button(action: action) {
      Text(title).font(.headline).frame(maxWidth: .infinity).padding(.vertical, 18).foregroundStyle(.white)
        .background(app.theme.gradient.opacity(enabled ? 1 : 0.35), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
    .disabled(!enabled).sensoryFeedback(.impact(weight: .light), trigger: enabled)
  }
}

struct ThemedScreen<C: View>: View {
  @Environment(AppModel.self) var app
  @ViewBuilder var content: C
  var body: some View { ZStack { app.theme.background.ignoresSafeArea(); content }.foregroundStyle(app.theme.text) }
}
