import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif

/// Reads the old app's backup (`{app:"edition", version:1|2, items, meta, files, settings}`)
/// and maps it as docs/SPEC.md section 11.4 says. Pure: it returns values and writes nothing.
public enum BackupImporter {

    public struct Options: Sendable {
        public var now: Date
        public var calendar: Calendar
        /// Issue time on weekdays and weekends (SPEC 1.6).
        public var weekdayIssue: (hour: Int, minute: Int)
        public var weekendIssue: (hour: Int, minute: Int)
        /// Old ids already in the store, so importing twice adds nothing.
        public var existingOldIds: Set<String>

        public init(now: Date = Date(), calendar: Calendar = .current,
                    weekdayIssue: (hour: Int, minute: Int) = (7, 0), weekendIssue: (hour: Int, minute: Int) = (8, 0),
                    existingOldIds: Set<String> = []) {
            self.now = now; self.calendar = calendar
            self.weekdayIssue = weekdayIssue; self.weekendIssue = weekendIssue
            self.existingOldIds = existingOldIds
        }
    }

    public struct Report: Equatable, Sendable {
        public var saves = 0
        public var alreadyHere = 0
        public var samplesSkipped = 0
        public var files = 0
        public var missingFiles = 0
        public var settings = 0
        public var emailAddress = false
        public var aiSignUp = false
    }

    public struct SchoolSettings: Codable, Equatable, Sendable {
        public var on: Bool?; public var child: String?; public var school: String?; public var about: String?
        public var words: [String]?; public var days: [Int]?
    }

    public struct Settings: Equatable, Sendable {
        public var inboxKey: String?
        public var inboxAddress: String?
        public var aiConsent: String?
        public var aiDevice: String?
        public var aiToken: String?
        public var aiAttested: String?
        public var statsOff: Bool
        public var school: SchoolSettings?
        public var raw: [String: String]
    }

    public struct Result: Sendable {
        public var saves: [SaveValue]
        public var attachments: [AttachmentValue]
        public var fileData: [UUID: Data]      // attachment id -> bytes
        public var moments: [MomentValue]
        public var events: [EventValue]
        public var settings: Settings
        public var report: Report
    }

    public enum Failure: Error, LocalizedError, Equatable {
        case notABackup
        public var errorDescription: String? { "That file isn't a Shoebox backup." }
    }

    // MARK: Entry

    public static func read(_ data: Data, options: Options = Options()) throws -> Result {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              (root["app"] as? String) == "edition",
              let items = root["items"] as? [[String: Any]] else { throw Failure.notABackup }

        var report = Report()
        var files: [String: (mime: String, data: Data)] = [:]
        for f in (root["files"] as? [[String: Any]]) ?? [] {
            guard let id = f["id"] as? String, let b64 = f["data"] as? String,
                  let bytes = Data(base64Encoded: b64) else { continue }
            files[id] = ((f["type"] as? String) ?? "", bytes)
        }

        var out = Result(saves: [], attachments: [], fileData: [:], moments: [], events: [],
                         settings: readSettings(root["settings"] as? [String: Any] ?? [:]), report: report)

        for item in items {
            guard let oldId = item["id"].flatMap(asString) else { continue }
            if bool(item["sample"]) { report.samplesSkipped += 1; continue }
            if options.existingOldIds.contains(oldId) { report.alreadyHere += 1; continue }
            map(item, oldId: oldId, files: files, options: options, into: &out, report: &report)
        }
        report.settings = out.settings.raw.count
        report.emailAddress = out.settings.inboxAddress != nil
        report.aiSignUp = out.settings.aiToken != nil
        out.report = report
        return out
    }

    // MARK: One item

    private static let day: TimeInterval = 86_400
    private static let fadeDays: TimeInterval = 21

    private static func map(_ item: [String: Any], oldId: String, files: [String: (mime: String, data: Data)],
                            options: Options, into out: inout Result, report: inout Report) {
        let now = options.now
        let created = date(item["created"]) ?? now
        var s = SaveValue(now: now, kind: kind(item["kind"] as? String), reason: "", source: .import, status: .unplanned)
        s.createdAt = created
        s.oldId = oldId

        let why = clip((item["why"] as? String) ?? "", 140)
        s.reason = why
        s.reasonSource = .imported
        s.title = clip((item["title"] as? String) ?? "Untitled", 140)
        s.text = item["text"] as? String
        s.url = item["url"] as? String
        s.author = item["author"] as? String
        s.videoId = item["videoId"] as? String
        s.imageURL = item["imageUrl"] as? String
        s.summary = clip((item["summary"] as? String) ?? "", 200)
        s.hook = clip((item["hook"] as? String) ?? "", 70)
        s.points = Array(((item["points"] as? [Any]) ?? []).compactMap(asString).prefix(3))
        s.extended = clip((item["extended"] as? String) ?? "", 1800)
        s.transcript = clip((item["transcript"] as? String) ?? "", 1500)
        s.tags = Array(((item["tags"] as? [Any]) ?? []).compactMap(asString).map { clip($0.lowercased(), 32) }.prefix(6))
        s.minutes = (item["minutes"] as? NSNumber).map { $0.intValue }
        s.intent = (item["intent"] as? String).flatMap(Intent.init(rawValue:))
        if let b = item["book"] as? [String: Any], let t = b["title"] as? String {
            s.book = Book(title: t, author: (b["author"] as? String) ?? "")
        }
        if let f = item["focus"] as? [String: Any], let x = double(f["x"]), let y = double(f["y"]) {
            s.pictureFocus = PictureFocus(x: x, y: y)
        }
        s.alt = clip((item["imageAlt"] as? String) ?? "", 160)
        s.loved = bool(item["loved"])
        s.thoughts = ((item["replies"] as? [[String: Any]]) ?? []).compactMap { r in
            guard let t = r["text"] as? String else { return nil }
            return Thought(at: date(r["at"]) ?? created, text: t)
        }
        if bool(item["titleMine"]) || item["editedAt"] != nil { s.edited.insert(.title) }
        if bool(item["tagsMine"]) { s.edited.insert(.tags) }
        if let school = item["school"], JSONSerialization.isValidJSONObject(school),
           let d = try? JSONSerialization.data(withJSONObject: school, options: [.sortedKeys]) {
            s.schoolJSON = String(data: d, encoding: .utf8)
        }
        if let e = item["email"] as? [String: Any] {
            s.email = EmailInfo(from: e["from"] as? String, fromName: e["fromName"] as? String,
                                subject: e["subject"] as? String, receivedAt: date(e["receivedAt"]))
        }

        // Status (SPEC 11.4).
        let old = (item["status"] as? String) ?? "inbox"
        let touched = max(num(item["queuedAt"]), num(item["deferredAt"]), num(item["created"]))
        let faded = item["fadedAt"] != nil || (now.timeIntervalSince1970 * 1000 - touched) >= fadeDays * day * 1000
        var asideMoment: MomentValue?
        switch old {
        case "done":
            s.status = .done; s.doneAt = date(item["doneAt"]) ?? now
        case "archived":
            if bool(item["washedOut"]) { s.status = .quiet; s.quietAt = date(item["archivedAt"]) ?? now }
            else { s.status = .dropped; s.droppedAt = date(item["archivedAt"]) ?? now }
        case "queued":
            if faded { s.status = .quiet; s.quietAt = now } else { s.status = .unplanned }
        case "aside":
            let start = issueStart(onOrAfter: date(item["until"]) ?? now, options: options)
            s.status = .planned
            asideMoment = moment(for: s.id, start: start, options: options)
        default:
            s.status = .unplanned
        }
        // Suggestions from the old top stories and suggestions are not in v1.
        if bool(item["suggested"]) && s.status != .done {
            s.status = .dropped; s.droppedAt = s.droppedAt ?? now; s.quietAt = nil
        }
        // A school post whose date has passed is no longer worth offering.
        if let school = item["school"] as? [String: Any], let d = school["date"] as? String, !d.isEmpty,
           d < dayString(now, options.calendar), s.status == .unplanned || s.status == .planned {
            s.status = .quiet; s.quietAt = now; asideMoment = nil
        }
        if let m = asideMoment { out.moments.append(m) }

        // History -> events.
        for h in (item["history"] as? [[String: Any]]) ?? [] {
            guard let v = h["v"] as? String, let type = eventType(v) else { continue }
            out.events.append(EventValue(id: UUID(), saveId: s.id, momentId: nil, type: type,
                                         at: date(h["at"]) ?? created, detail: nil))
        }

        // Files: original, then thumbnail.
        for (key, role) in [("blobId", AttachmentRole.original), ("thumbId", .thumbnail)] {
            guard let fid = item[key].flatMap(asString) else { continue }
            guard let f = files[fid] else { report.missingFiles += 1; continue }
            let aid = UUID()
            let ext = fileExtension(mime: f.mime, name: item["fileName"] as? String)
            out.attachments.append(AttachmentValue(id: aid, saveId: s.id, role: role,
                fileName: "Files/\(aid.uuidString.lowercased()).\(ext)", mime: f.mime, size: f.data.count,
                sha256: sha256Hex(f.data), createdAt: created))
            out.fileData[aid] = f.data
            report.files += 1
        }

        out.saves.append(s)
        report.saves += 1
    }

    // MARK: Settings

    private static func readSettings(_ raw: [String: Any]) -> Settings {
        var strings: [String: String] = [:]
        for (k, v) in raw where k.hasPrefix("edition.") { if let s = v as? String { strings[k] = s } }
        var school: SchoolSettings?
        if let j = strings["edition.school"]?.data(using: .utf8) { school = try? JSONDecoder().decode(SchoolSettings.self, from: j) }
        func nonEmpty(_ k: String) -> String? { strings[k].flatMap { $0.isEmpty ? nil : $0 } }
        return Settings(inboxKey: nonEmpty("edition.inboxKey"), inboxAddress: nonEmpty("edition.inboxAddress"),
                        aiConsent: nonEmpty("edition.aiConsent"), aiDevice: nonEmpty("edition.aiDevice"),
                        aiToken: nonEmpty("edition.aiToken"), aiAttested: nonEmpty("edition.aiAttested"),
                        statsOff: ["1", "true"].contains(strings["edition.statsOff"] ?? ""), school: school, raw: strings)
    }

    // MARK: Helpers

    static func kind(_ s: String?) -> SaveKind { s.flatMap(SaveKind.init(rawValue:)) ?? .file }  // text and audio become file

    static func eventType(_ v: String) -> EventType? {
        switch v {
        case "let-go": return .dropped
        case "later", "aside": return .later
        case "done", "read-now": return .done
        default: return nil
        }
    }

    /// The Issue time on `day` if it is today or later, otherwise the next Issue after now.
    static func issueStart(onOrAfter target: Date, options: Options) -> Date {
        let cal = options.calendar
        func issue(on d: Date) -> Date {
            let weekend = cal.isDateInWeekend(d)
            let t = weekend ? options.weekendIssue : options.weekdayIssue
            return cal.date(bySettingHour: t.hour, minute: t.minute, second: 0, of: d) ?? d
        }
        var candidate = issue(on: max(target, options.now))
        if candidate <= options.now {
            candidate = issue(on: cal.date(byAdding: .day, value: 1, to: candidate) ?? candidate)
        }
        return candidate
    }

    private static func moment(for saveId: UUID, start: Date, options: Options) -> MomentValue {
        let f = DateFormatter(); f.dateFormat = "EEEE"; f.calendar = options.calendar; f.timeZone = options.calendar.timeZone
        return MomentValue(id: UUID(), saveId: saveId, start: start, end: start.addingTimeInterval(day),
                           surface: .issue, place: .any, ruleId: "imported", confidence: .guess,
                           explanation: "Comes back \(f.string(from: start))", laterLabel: "Tomorrow",
                           state: .scheduled, createdAt: options.now)
    }

    private static func dayString(_ d: Date, _ cal: Calendar) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    private static func fileExtension(mime: String, name: String?) -> String {
        if let n = name, let e = n.split(separator: ".").last, e.count <= 5, n.contains(".") { return e.lowercased() }
        switch mime {
        case "image/jpeg": return "jpg"
        case "image/png": return "png"
        case "image/heic": return "heic"
        case "application/pdf": return "pdf"
        case "text/plain": return "txt"
        default: return "bin"
        }
    }

    private static func clip(_ s: String, _ n: Int) -> String { s.count > n ? String(s.prefix(n)) : s }
    private static func asString(_ v: Any) -> String? { if let s = v as? String { return s }; if let n = v as? NSNumber { return n.stringValue }; return nil }
    private static func bool(_ v: Any?) -> Bool { (v as? Bool) ?? ((v as? NSNumber)?.boolValue ?? false) }
    private static func num(_ v: Any?) -> Double { (v as? NSNumber)?.doubleValue ?? 0 }
    private static func double(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue }
    private static func date(_ v: Any?) -> Date? {
        guard let n = v as? NSNumber, n.doubleValue > 0 else { return nil }
        return Date(timeIntervalSince1970: n.doubleValue / 1000)
    }

    private static func sha256Hex(_ data: Data) -> String {
        #if canImport(CryptoKit)
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        #else
        SHA256Linux.hash(data).map { String(format: "%02x", $0) }.joined()
        #endif
    }
}

#if !canImport(CryptoKit)
/// SHA-256 for Linux, where CryptoKit is not available. Same digest as Apple's SHA256.hash.
private enum SHA256Linux {
    static func hash(_ data: Data) -> [UInt8] {
        var h: [UInt32] = [
            0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
            0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
        ]
        let k: [UInt32] = [
            0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
            0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
            0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
            0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
            0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
            0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
            0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
            0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
        ]
        var bytes = [UInt8](data)
        let bitLen = UInt64(bytes.count) * 8
        bytes.append(0x80)
        while bytes.count % 64 != 56 { bytes.append(0) }
        for i in (0..<8).reversed() { bytes.append(UInt8((bitLen >> (i * 8)) & 0xff)) }
        for chunk in stride(from: 0, to: bytes.count, by: 64) {
            var w = [UInt32](repeating: 0, count: 64)
            for i in 0..<16 {
                let j = chunk + i * 4
                w[i] = (UInt32(bytes[j]) << 24) | (UInt32(bytes[j + 1]) << 16) | (UInt32(bytes[j + 2]) << 8) | UInt32(bytes[j + 3])
            }
            for i in 16..<64 {
                let s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3)
                let s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10)
                w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
            }
            var a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], hh = h[7]
            for i in 0..<64 {
                let s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)
                let ch = (e & f) ^ ((~e) & g)
                let t1 = hh &+ s1 &+ ch &+ k[i] &+ w[i]
                let s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)
                let maj = (a & b) ^ (a & c) ^ (b & c)
                let t2 = s0 &+ maj
                hh = g; g = f; f = e; e = d &+ t1; d = c; c = b; b = a; a = t1 &+ t2
            }
            h[0] = h[0] &+ a; h[1] = h[1] &+ b; h[2] = h[2] &+ c; h[3] = h[3] &+ d
            h[4] = h[4] &+ e; h[5] = h[5] &+ f; h[6] = h[6] &+ g; h[7] = h[7] &+ hh
        }
        return h.flatMap { v in [UInt8((v >> 24) & 0xff), UInt8((v >> 16) & 0xff), UInt8((v >> 8) & 0xff), UInt8(v & 0xff)] }
    }

    private static func rotr(_ x: UInt32, _ n: UInt32) -> UInt32 { (x >> n) | (x << (32 - n)) }
}
#endif
