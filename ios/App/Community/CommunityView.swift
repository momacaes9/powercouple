import SwiftUI
import CloudKit
import PowerCoupleCore

/// Community challenges: everyone in the app races the same goals. Only an auto-generated nickname and a number are public:
/// no free text, no photos, no names, no messages — so nothing to moderate and nothing personal exposed. Opt-in; off by default under 18.
@Observable final class CommunityService {
  static let shared = CommunityService()
  private let db = CKContainer(identifier: "iCloud.app.powercouple").publicCloudDatabase
  struct Row: Identifiable, Hashable { var id: String; var handle: String; var progress: Double }
  var boards: [String: [Row]] = [:]
  var myHandle = UserDefaults.standard.string(forKey: "community.handle") ?? CommunityService.makeHandle()

  static func makeHandle() -> String {
    let a = ["Swift", "Steady", "Bold", "Calm", "Fierce", "Golden", "Lunar", "Solar", "Brave", "Electric"], b = ["Duo", "Pair", "Crew", "Spark", "Pulse", "Stride", "Wave", "Comet"]
    let h = "\(a.randomElement()!) \(b.randomElement()!) #\(Int.random(in: 100...999))"
    UserDefaults.standard.set(h, forKey: "community.handle"); return h
  }

  func post(_ c: Challenge, progress: Double) async {
    guard let me = try? await CKContainer(identifier: "iCloud.app.powercouple").userRecordID().recordName else { return }
    let r = CKRecord(recordType: "Entry", recordID: CKRecord.ID(recordName: "\(c.id)-\(me)"))
    r["challenge"] = c.id; r["handle"] = myHandle; r["progress"] = progress
    _ = try? await db.modifyRecords(saving: [r], deleting: [], savePolicy: .allKeys)
  }

  func remove(_ ids: [String]) async {
    guard let me = try? await CKContainer(identifier: "iCloud.app.powercouple").userRecordID().recordName else { return }
    _ = try? await db.modifyRecords(saving: [], deleting: ids.map { CKRecord.ID(recordName: "\($0)-\(me)") })
  }

  func load(_ c: Challenge) async {
    let q = CKQuery(recordType: "Entry", predicate: NSPredicate(format: "challenge == %@", c.id))
    q.sortDescriptors = [NSSortDescriptor(key: "progress", ascending: false)]
    guard let res = try? await db.records(matching: q, resultsLimit: 25).matchResults else { return }
    boards[c.id] = res.compactMap { try? $0.1.get() }.map { Row(id: $0.recordID.recordName, handle: $0["handle"] as? String ?? "", progress: $0["progress"] as? Double ?? 0) }
  }
}

struct CommunityView: View {
  @Environment(AppModel.self) var app
  @Environment(HealthStore.self) var health
  @State private var community = CommunityService.shared
  @AppStorage("community.on") private var on = false

  var body: some View {
    NavigationStack {
      ThemedScreen {
        ScrollView {
          VStack(alignment: .leading, spacing: 14) {
            Card {
              Toggle(isOn: $on) {
                VStack(alignment: .leading) { Text("Join community boards").font(.headline); Text("Shows only “\(community.myHandle)” and your number. No name, no photo, no chat.").font(.caption).foregroundStyle(app.theme.muted) }
              }.tint(app.theme.accent2)
            }
            ForEach(Challenge.catalog()) { c in
              Card {
                HStack { Text(c.emoji).font(.largeTitle); VStack(alignment: .leading) { Text(c.title).font(.headline); Text(c.subtitle).font(.caption).foregroundStyle(app.theme.muted) } }
                ProgressView(value: c.fraction(health.workouts)).tint(app.theme.accent)
                ForEach(Array((community.boards[c.id] ?? []).enumerated()), id: \.element.id) { i, r in
                  HStack {
                    Text("\(i + 1)").font(.caption.monospacedDigit()).frame(width: 22)
                    Text(r.handle).fontWeight(r.handle == community.myHandle ? .bold : .regular).foregroundStyle(r.handle == community.myHandle ? app.theme.accent2 : app.theme.text)
                    Spacer()
                    Text(c.metric == .km ? String(format: "%.0f %@", app.profile.units.distance(r.progress), app.profile.units.label) : "\(Int(r.progress))").font(.subheadline.monospacedDigit())
                  }
                }
              }
              .task(id: on) {
                if on { await community.post(c, progress: c.progress(health.workouts)) }
                await community.load(c)
              }
            }
          }.padding(20)
        }
        .navigationTitle("Community")
        .onChange(of: on) { _, v in if !v { Task { await community.remove(Challenge.catalog().map(\.id)); for c in Challenge.catalog() { await community.load(c) } } } }
      }
    }
  }
}
