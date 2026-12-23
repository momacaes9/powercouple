import SwiftUI
import CloudKit
import PhotosUI
import PowerCoupleCore

struct CrewView: View {
  @Environment(AppModel.self) var app
  @Environment(HealthStore.self) var health
  @Environment(CrewService.self) var crew
  @State private var share: CKShare?
  @State private var inviting = false
  @State private var draft = ""
  @State private var warn: String?
  @State private var pick: PhotosPickerItem?
  @State private var photoMsg: String?

  var body: some View {
    NavigationStack {
      ThemedScreen {
        VStack(spacing: 0) {
          ScrollView {
            VStack(alignment: .leading, spacing: 12) {
              if crew.members.isEmpty {
                Card {
                  Text(app.profile.crew == .partner ? "Invite your partner 💞" : "Invite your crew 🤝").font(.headline)
                  Text("They get a private iCloud link. Only people with the link can join, and you can remove them anytime. They'll see your streak, weekly distance and last workouts — never your routes, heart rate or location.")
                    .font(.subheadline).foregroundStyle(app.theme.muted)
                  BigButton(title: "Create invite link") { Task { share = try? await crew.createCrew(name: app.profile.name); inviting = share != nil } }
                }
              }
              ForEach(crew.members) { m in
                Card {
                  HStack {
                    Circle().fill(app.theme.gradient).frame(width: 40, height: 40).overlay(Text(String(m.name.prefix(1))).font(.headline).foregroundStyle(.white))
                    VStack(alignment: .leading) { Text(m.name).font(.headline); if !m.label.isEmpty { Text(m.label).font(.caption).foregroundStyle(app.theme.muted) } }
                    Spacer()
                    VStack(alignment: .trailing) {
                      Text("🔥 \(m.streak)").font(.headline)
                      Text(String(format: "%.1f %@ this week", app.profile.units.distance(m.weekKm), app.profile.units.label)).font(.caption).foregroundStyle(app.theme.muted)
                    }
                  }
                  if let last = m.recent.first { Text("Last: \(last.sport.emoji) \(Stats.formatTime(last.seconds)) · \(last.start.formatted(.relative(presentation: .named)))").font(.caption) }
                }
              }
              if !crew.members.isEmpty {
                Card {
                  Text("💞 \(crew.coupleStreak(myWorkouts: health.workouts))").font(.system(size: 34, weight: .black, design: .rounded))
                  Text("couple streak · days you all showed up").font(.caption).foregroundStyle(app.theme.muted)
                }
                Card {
                  Text("📸 Daily check-in").font(.headline)
                  Text("A photo a day keeps the streak alive. Only your crew sees it, location data is removed, and it disappears after 7 days.").font(.caption).foregroundStyle(app.theme.muted)
                  PhotosPicker(selection: $pick, matching: .images) { Text("Post today's photo").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14).foregroundStyle(.white).background(app.theme.gradient, in: RoundedRectangle(cornerRadius: 16)) }
                  if let photoMsg { Text(photoMsg).font(.caption).foregroundStyle(.orange) }
                  LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ForEach(crew.photos) { p in
                      VStack(alignment: .leading, spacing: 2) {
                        Color.clear.aspectRatio(1, contentMode: .fit).overlay { if let i = p.image { Image(uiImage: i).resizable().scaledToFill() } else { app.theme.card2 } }.clipShape(RoundedRectangle(cornerRadius: 12))
                        Text("\(p.fromName) · \(p.date.formatted(.relative(presentation: .named)))").font(.caption2).foregroundStyle(app.theme.muted).lineLimit(1)
                      }
                      .contextMenu {
                        if p.from == crew.myID { Button(role: .destructive) { Task { await crew.deletePhoto(p) } } label: { Label("Delete", systemImage: "trash") } }
                        else {
                          Link(destination: crew.reportURL(p)) { Label("Report", systemImage: "exclamationmark.bubble") }
                          Button(role: .destructive) { crew.block(p.from) } label: { Label("Block \(p.fromName)", systemImage: "hand.raised") }
                        }
                      }
                    }
                  }
                }
              }
              if !crew.messages.isEmpty { Text("Messages").font(.headline).padding(.top, 8) }
              ForEach(crew.messages) { m in
                let mine = m.from == crew.myID
                VStack(alignment: mine ? .trailing : .leading, spacing: 2) {
                  if !mine { Text(m.fromName).font(.caption2).foregroundStyle(app.theme.muted) }
                  Text(m.text).padding(10).background(mine ? app.theme.accent.opacity(0.2) : app.theme.card, in: RoundedRectangle(cornerRadius: 16))
                }
                .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
                .contextMenu {
                  if !mine {
                    Link(destination: crew.reportURL(m)) { Label("Report", systemImage: "exclamationmark.bubble") }
                    Button(role: .destructive) { crew.block(m.from) } label: { Label("Block \(m.fromName)", systemImage: "hand.raised") }
                  }
                }
              }
            }.padding(20)
          }
          .refreshable { await crew.refresh() }
          if !crew.members.isEmpty {
            HStack(spacing: 8) {
              ForEach(["🔒 lock in", "💪 go!", "🏃 run today?"], id: \.self) { q in
                Button(q) { Task { _ = await crew.send(q, name: app.profile.name) } }.font(.caption).padding(8).background(app.theme.card, in: Capsule())
              }
            }.padding(.horizontal)
            if let warn { Text(warn).font(.caption).foregroundStyle(.orange) }
            HStack {
              TextField("Message", text: $draft).padding(12).background(app.theme.card, in: Capsule())
              Button { Task {
                switch await crew.send(draft, name: app.profile.name) {
                case .ok: draft = ""; warn = nil
                case .containsContact: warn = "Keep phone numbers and e-mails out of chat."
                case .tooLong: warn = "Keep it under 500 characters."
                case .blocked: warn = "Let's keep it kind."
                case .empty: break
                }
              } } label: { Image(systemName: "arrow.up.circle.fill").font(.largeTitle) }
            }.padding()
          }
        }
        .navigationTitle(app.profile.crew == .solo ? "Solo" : "Crew")
        .toolbar { if !crew.members.isEmpty { Button { Task { share = try? await crew.createCrew(name: app.profile.name); inviting = share != nil } } label: { Image(systemName: "person.badge.plus") } } }
        .sheet(isPresented: $inviting) { if let share { CloudSharingView(share: share) } }
        .task { await crew.publish(name: app.profile.name, label: app.profile.label, workouts: health.workouts); await crew.refresh(); await crew.refreshPhotos() }
        .onChange(of: pick) { _, item in
          guard let item else { return }
          Task {
            defer { pick = nil }
            guard let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) else { photoMsg = "Couldn't read that photo."; return }
            do { try await crew.postPhoto(img, name: app.profile.name); photoMsg = nil }
            catch CrewService.PhotoError.limit { photoMsg = "That's 3 today — come back tomorrow 📸" }
            catch { photoMsg = "Couldn't upload. Check iCloud and try again." }
          }
        }
      }
    }
  }
}

/// Apple's own share sheet for CloudKit: Messages, Mail, AirDrop, copy link; also manages and removes people.
struct CloudSharingView: UIViewControllerRepresentable {
  let share: CKShare
  func makeUIViewController(context: Context) -> UICloudSharingController {
    let c = UICloudSharingController(share: share, container: CKContainer(identifier: "iCloud.app.powercouple"))
    c.availablePermissions = [.allowPrivate, .allowReadWrite]
    return c
  }
  func updateUIViewController(_ c: UICloudSharingController, context: Context) {}
}
