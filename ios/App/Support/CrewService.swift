import CloudKit
import PowerCoupleCore
import SwiftUI
import UIKit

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

  struct Photo: Identifiable, Hashable { var id: String; var from: String; var fromName: String; var date: Date; var image: UIImage? }
  var photos: [Photo] = []
  static let photoTTL: TimeInterval = 7 * 86400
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
    else {
      let mine = photos.filter { $0.from == myID }.map { CKRecord.ID(recordName: $0.id, zoneID: zoneID) } + [CKRecord.ID(recordName: "member-\(myID)", zoneID: zoneID)]
      _ = try? await container.sharedCloudDatabase.modifyRecords(saving: [], deleting: mine)
      _ = try? await container.sharedCloudDatabase.modifyRecordZones(saving: [], deleting: [zoneID])
    }
    self.zoneID = nil; members = []; messages = []; photos = []; share = nil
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

  // MARK: daily photo check-ins
  // The photo is redrawn at most 1280 px and saved as a new JPEG, which drops EXIF (GPS, camera, time).
  // It lives in the crew's private iCloud zone, readable only by crew members, and is deleted after 7 days.

  static func safeJPEG(_ image: UIImage) -> Data? {
    let s = min(1, 1280 / max(image.size.width, image.size.height))
    let size = CGSize(width: image.size.width * s, height: image.size.height * s)
    let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1
    return UIGraphicsImageRenderer(size: size, format: fmt).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }.jpegData(compressionQuality: 0.8)
  }

  enum PhotoError: Error { case limit, notInCrew, unreadable }

  func postPhoto(_ image: UIImage, name: String) async throws {
    await findZone(); guard let zoneID else { throw PhotoError.notInCrew }
    let today = Calendar.current.startOfDay(for: .now)
    if photos.filter({ $0.from == myID && $0.date >= today }).count >= 3 { throw PhotoError.limit }
    guard let data = Self.safeJPEG(image) else { throw PhotoError.unreadable }
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
    try data.write(to: url, options: [.atomic, .completeFileProtection]); defer { try? FileManager.default.removeItem(at: url) }
    let r = CKRecord(recordType: "Photo", recordID: CKRecord.ID(recordName: UUID().uuidString, zoneID: zoneID))
    r["image"] = CKAsset(fileURL: url); r["from"] = myID; r["fromName"] = String(name.prefix(30)); r["date"] = Date.now
    _ = try await db.modifyRecords(saving: [r], deleting: [])
    await refreshPhotos()
  }

  func refreshPhotos() async {
    await findZone(); guard let zoneID else { return }
    let since = Date.now.addingTimeInterval(-Self.photoTTL)
    let q = CKQuery(recordType: "Photo", predicate: NSPredicate(format: "date > %@", since as NSDate)); q.sortDescriptors = [NSSortDescriptor(key: "date", ascending: false)]
    guard let res = try? await db.records(matching: q, inZoneWith: zoneID, resultsLimit: 60).matchResults else { return }
    photos = res.compactMap { try? $0.1.get() }.compactMap { r in
      let from = r["from"] as? String ?? ""
      guard !blocked.contains(from) else { return nil }
      let img = (r["image"] as? CKAsset)?.fileURL.flatMap { try? Data(contentsOf: $0) }.flatMap(UIImage.init(data:))
      return Photo(id: r.recordID.recordName, from: from, fromName: r["fromName"] as? String ?? "", date: r["date"] as? Date ?? .now, image: img)
    }
    await deleteExpiredPhotos()
  }

  /// Each person deletes their own expired photos; the crew owner also sweeps everyone's.
  func deleteExpiredPhotos() async {
    guard let zoneID else { return }
    let old = CKQuery(recordType: "Photo", predicate: NSPredicate(format: "date < %@", Date.now.addingTimeInterval(-Self.photoTTL) as NSDate))
    guard let res = try? await db.records(matching: old, inZoneWith: zoneID).matchResults else { return }
    let owner = zoneID.ownerName == CKCurrentUserDefaultName
    let ids = res.compactMap { try? $0.1.get() }.filter { owner || ($0["from"] as? String) == myID }.map(\.recordID)
    if !ids.isEmpty { _ = try? await db.modifyRecords(saving: [], deleting: ids) }
  }

  func deletePhoto(_ p: Photo) async {
    guard let zoneID, p.from == myID else { return }
    _ = try? await db.modifyRecords(saving: [], deleting: [CKRecord.ID(recordName: p.id, zoneID: zoneID)])
    photos.removeAll { $0.id == p.id }
  }

  func reportURL(_ p: Photo) -> URL {
    var c = URLComponents(string: "mailto:safety@powercouple.app")!
    c.queryItems = [.init(name: "subject", value: "PowerCouple photo report"), .init(name: "body", value: "Photo id: \(p.id)\nSender id: \(p.from)\nDate: \(p.date)")]
    return c.url!
  }

  /// Days in a row where everyone in the crew showed up (a workout or a photo).
  func coupleStreak(myWorkouts: [Workout]) -> Int {
    let cal = Calendar.current
    var sets = members.map { m in Set((m.id == "member-\(myID)" ? myWorkouts : m.recent).map { cal.startOfDay(for: $0.start) }) }
    for (i, m) in members.enumerated() { let uid = String(m.id.dropFirst("member-".count)); sets[i].formUnion(photos.filter { $0.from == uid }.map { cal.startOfDay(for: $0.date) }) }
    guard sets.count > 1 else { return 0 }
    var d = cal.startOfDay(for: .now); if !sets.allSatisfy({ $0.contains(d) }) { d = cal.date(byAdding: .day, value: -1, to: d)! }
    var n = 0; while sets.allSatisfy({ $0.contains(d) }) { n += 1; d = cal.date(byAdding: .day, value: -1, to: d)! }
    return n
  }

  // MARK: safety (App Store Guideline 1.2: report and block in any app with user content)

  func block(_ userID: String) {
    blocked.insert(userID); UserDefaults.standard.set(Array(blocked), forKey: "crew.blocked")
    messages.removeAll { $0.from == userID }; photos.removeAll { $0.from == userID }
  }

  /// Reports go to the support inbox with the message text, so the team can act within 24 h.
  func reportURL(_ m: Message) -> URL {
    var c = URLComponents(string: "mailto:safety@powercouple.app")!
    c.queryItems = [.init(name: "subject", value: "PowerCouple report"), .init(name: "body", value: "Message: \(m.text)\nSender id: \(m.from)\nDate: \(m.date)")]
    return c.url!
  }
}

