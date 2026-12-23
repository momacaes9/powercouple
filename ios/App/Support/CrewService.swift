import CloudKit
import PowerCoupleCore
import SwiftUI

/// Crew sharing on Apple's iCloud (CloudKit). There is no PowerCouple server, no password and no database we run:
/// each crew is a zone in the creator's iCloud, shared only with people who open the invite link.
/// Shared per member: first name, the label they chose, streak, weekly km and the last 10 workouts (sport, date, time, distance).
/// Never shared: GPS routes, heart rate, places, birthday, e-mail or phone.
@Observable final class CrewService {
  static let shared = CrewService()
  private let container = CKContainer(identifier: "iCloud.app.powercouple")
  private let zoneName = "Crew"

  struct Member: Identifiable, Hashable { var id: String; var name: String; var label: String; var streak: Int; var weekKm: Double; var recent: [Workout] }
  struct Message: Identifiable, Hashable { var id: String; var from: String; var fromName: String; var text: String; var date: Date }

  var members: [Member] = []
  var messages: [Message] = []
  var share: CKShare?
  var myID = ""
  var blocked: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "crew.blocked") ?? [])
  var status = ""

  private var zoneID: CKRecordZone.ID?
  private var db: CKDatabase { zoneID?.ownerName == CKCurrentUserDefaultName ? container.privateCloudDatabase : container.sharedCloudDatabase }

  // MARK: create / join / leave

  func createCrew(name: String) async throws -> CKShare {
    let zone = CKRecordZone(zoneName: zoneName)
    _ = try await container.privateCloudDatabase.modifyRecordZones(saving: [zone], deleting: [])
    zoneID = zone.zoneID
    let s = CKShare(recordZoneID: zone.zoneID)
    s[CKShare.SystemFieldKey.title] = "\(name)'s PowerCouple crew" as CKRecordValue
    s.publicPermission = .none // only people the creator invites
    _ = try await container.privateCloudDatabase.modifyRecords(saving: [s], deleting: [])
    share = s
    return s
  }

  func accept(_ metadata: CKShare.Metadata) async {
    do { _ = try await container.accept([metadata]); zoneID = metadata.share.recordID.zoneID; await refresh() }
    catch { status = "Could not join: \(error.localizedDescription)" }
  }

  func leaveAndDelete() async {
    guard let zoneID else { return }
    if zoneID.ownerName == CKCurrentUserDefaultName { _ = try? await container.privateCloudDatabase.modifyRecordZones(saving: [], deleting: [zoneID]) }
    else { _ = try? await container.sharedCloudDatabase.modifyRecordZones(saving: [], deleting: [zoneID]) }
    self.zoneID = nil; members = []; messages = []; share = nil
  }

  // MARK: sync

  func findZone() async {
    if zoneID != nil { return }
    myID = (try? await container.userRecordID().recordName) ?? ""
    if let own = try? await container.privateCloudDatabase.allRecordZones().first(where: { $0.zoneID.zoneName == zoneName }) { zoneID = own.zoneID; return }
    if let joined = try? await container.sharedCloudDatabase.allRecordZones().first { zoneID = joined.zoneID }
  }

  func publish(name: String, label: RelationshipLabel, workouts: [Workout]) async {
    await findZone(); guard let zoneID else { return }
    let rec = CKRecord(recordType: "Member", recordID: CKRecord.ID(recordName: "member-\(myID)", zoneID: zoneID))
    rec["name"] = String(name.prefix(30))
    rec["label"] = label == .preferNot ? "" : label.title
    rec["streak"] = Stats.streak(workouts)
    let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: .now)!
    rec["weekKm"] = Stats.totalKm(workouts, from: weekAgo, to: .now)
    rec["recent"] = (try? JSONEncoder().encode(Array(workouts.prefix(10)))) ?? Data()
    _ = try? await db.modifyRecords(saving: [rec], deleting: [], savePolicy: .allKeys)
  }

  func refresh() async {
    await findZone(); guard let zoneID else { return }
    let all = CKQuery(recordType: "Member", predicate: NSPredicate(value: true))
    if let res = try? await db.records(matching: all, inZoneWith: zoneID).matchResults {
      members = res.compactMap { try? $0.1.get() }.map { r in
        Member(id: r.recordID.recordName, name: r["name"] as? String ?? "", label: r["label"] as? String ?? "", streak: r["streak"] as? Int ?? 0,
               weekKm: r["weekKm"] as? Double ?? 0, recent: (r["recent"] as? Data).flatMap { try? JSONDecoder().decode([Workout].self, from: $0) } ?? [])
      }
    }
    let mq = CKQuery(recordType: "Message", predicate: NSPredicate(value: true)); mq.sortDescriptors = [NSSortDescriptor(key: "date", ascending: true)]
    if let res = try? await db.records(matching: mq, inZoneWith: zoneID, resultsLimit: 200).matchResults {
      messages = res.compactMap { try? $0.1.get() }.map { r in
        Message(id: r.recordID.recordName, from: r["from"] as? String ?? "", fromName: r["fromName"] as? String ?? "", text: r["text"] as? String ?? "", date: r["date"] as? Date ?? .now)
      }.filter { !blocked.contains($0.from) }
    }
  }

  func send(_ raw: String, name: String) async -> MessageFilter.Verdict {
    let v = MessageFilter.check(raw)
    guard case .ok(let text) = v else { return v }
    await findZone(); guard let zoneID else { return v }
    let r = CKRecord(recordType: "Message", recordID: CKRecord.ID(recordName: UUID().uuidString, zoneID: zoneID))
    r["text"] = text; r["from"] = myID; r["fromName"] = String(name.prefix(30)); r["date"] = Date.now
    _ = try? await db.modifyRecords(saving: [r], deleting: [])
    await refresh()
    return v
  }

  // MARK: safety (App Store Guideline 1.2: report and block in any app with user content)

  func block(_ userID: String) {
    blocked.insert(userID); UserDefaults.standard.set(Array(blocked), forKey: "crew.blocked")
    messages.removeAll { $0.from == userID }
  }

  /// Reports go to the support inbox with the message text, so the team can act within 24 h.
  func reportURL(_ m: Message) -> URL {
    var c = URLComponents(string: "mailto:safety@powercouple.app")!
    c.queryItems = [.init(name: "subject", value: "PowerCouple report"), .init(name: "body", value: "Message: \(m.text)\nSender id: \(m.from)\nDate: \(m.date)")]
    return c.url!
  }
}

