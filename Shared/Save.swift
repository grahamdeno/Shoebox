import Foundation
import ShoeboxCore
import SwiftData

enum SaveStatus: String, Codable {
    case today   // on the table, shown until seen
    case away    // put away until returnDate
    case kept    // done, in the archive
}

enum SaveKind: String, Codable {
    case link, note, photo, quote, video, file, email
}

/// A save. Every property has a default and every record has an id,
/// timestamps and a soft-delete marker, so sync can be added later
/// without a migration.
@Model
final class Save {
    var id: UUID = UUID()
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var deletedAt: Date?

    var title: String = ""
    /// One or two lines under the headline.
    var snippet: String = ""
    /// The full text shown when the post is opened (an email, a note, the page's text).
    var body: String = ""
    /// The user's own words: why they kept it. Shown as a Pistachio-tint highlight.
    var note: String = ""
    /// Legacy display line. New saves leave it empty and the line is built from `origin` and `createdAt`.
    var source: String = ""
    /// Where it came from, in words: "Safari", "your Shoebox email", "a note", "Shoebox 1".
    var origin: String = ""
    var kindRaw: String = SaveKind.note.rawValue
    var urlString: String?
    /// The page's picture on the web. The picture itself is kept in `imageData` once fetched.
    var imageURL: String?
    @Attribute(.externalStorage) var imageData: Data?
    /// A file you kept (a PDF, a document): the file itself, its name and its type, so it can be opened again.
    @Attribute(.externalStorage) var fileData: Data?
    var fileName: String?
    var fileType: String?

    var statusRaw: String = SaveStatus.today.rawValue
    var returnDate: Date?
    /// The day it was last shown. Once seen, it is gone until tomorrow.
    var seenOn: Date?
    /// For dated saves (school emails, events): comes back 5 days before,
    /// 1 day before and on the day.
    var eventDate: Date?
    /// True when the event date carries a time of day ("4:00 PM"), not just a day.
    var eventHasTime: Bool = false
    /// Other dates named in the words (a deadline, a second day), as epoch seconds, comma separated.
    var otherDatesRaw: String = ""

    /// Where the picture came from: "page" (the link's own), "photo" (yours) or "stock" (found for you).
    var imageSource: String?
    /// For a stock picture: who took it and where to see it, shown under the words.
    var imageCredit: String?
    var imageCreditURL: String?
    /// When a stock picture was last looked for, so a miss is retried tomorrow and not every launch.
    var stockTriedAt: Date?

    /// Link preview: when it was fetched, and how many times it failed.
    var enrichedAt: Date?
    var enrichTries: Int = 0

    /// Email details, so the same message is kept once.
    var emailFrom: String?
    var emailSubject: String?
    var emailReceivedAt: Date?

    /// The id this save had in Shoebox 1, so importing twice adds nothing.
    var oldId: String?

    /// Store version 2 (1.1, SPEC 6a). Who a newsletter date is for, as shown above the headline ("Sam", "Sam and
    /// Ava", "School"). Comes only from the person's card, never from the newsletter's text. Never written to the
    /// widget's data or a notification, never used for a picture search, left off a sent picture unless chosen.
    var forWhom: String = ""
    /// The cards it was matched to (ids, comma separated) or "school", so the name follows a renamed or deleted card.
    var forPeople: String = ""

    init(
        title: String,
        snippet: String = "",
        body: String = "",
        note: String = "",
        source: String = "",
        origin: String = "",
        kind: SaveKind = .note,
        urlString: String? = nil,
        imageData: Data? = nil,
        status: SaveStatus = .today,
        returnDate: Date? = nil,
        eventDate: Date? = nil,
        createdAt: Date = Clock.now
    ) {
        self.title = title
        self.snippet = snippet
        self.body = body
        self.note = note
        self.source = source
        self.origin = origin
        self.kindRaw = kind.rawValue
        self.urlString = urlString
        self.imageData = imageData
        self.statusRaw = status.rawValue
        self.returnDate = returnDate
        self.eventDate = eventDate
        self.createdAt = createdAt
        self.updatedAt = createdAt
    }

    var otherDates: [Date] {
        get { otherDatesRaw.split(separator: ",").compactMap { Double($0) }.map { Date(timeIntervalSince1970: $0) } }
        set { otherDatesRaw = newValue.map { String(Int($0.timeIntervalSince1970)) }.joined(separator: ",") }
    }

    var status: SaveStatus {
        get { SaveStatus(rawValue: statusRaw) ?? .today }
        set { statusRaw = newValue.rawValue }
    }

    var kind: SaveKind {
        get { SaveKind(rawValue: kindRaw) ?? .note }
        set { kindRaw = newValue.rawValue }
    }

    var url: URL? { urlString.flatMap(URL.init(string:)) }

    var host: String? { url?.host()?.replacingOccurrences(of: "www.", with: "") }

    /// What the tidy rules need (ShoeboxCore, Tidy).
    var tidyItem: Tidy.Item {
        Tidy.Item(id: id.uuidString, title: title, snippet: snippet, note: note, url: urlString,
                  origin: origin, emailSubject: emailSubject, kind: kindRaw,
                  text: kind == .email ? String(body.prefix(2_000)) : "")
    }

    /// Shown largest on a post. Never empty. A title that says nothing ("A photo", a bare link, "Id1120837655") is
    /// shown as what the post says or a plain name for the link. The kept title itself is not changed.
    var headline: String {
        let t = Tidy.title(tidyItem)
        return t == "Untitled" && !note.isEmpty ? note : t
    }

    /// The title in a list, where the reason is not shown: a photo with no words of its own takes your reason.
    var listTitle: String { Tidy.title(tidyItem, useNote: true) }

    /// "You, 2 weeks ago, from Safari"
    func byline(now: Date = Clock.now) -> String {
        if !source.isEmpty && origin.isEmpty { return source }
        let when = Self.relative(createdAt, now: now)
        var parts = ["You", when]
        if !origin.isEmpty { parts.append(origin.hasPrefix("via ") ? origin : "from \(origin)") }
        else if let host { parts.append("from \(host)") }
        return parts.joined(separator: ", ")
    }

    static func relative(_ date: Date, now: Date) -> String {
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: date), to: cal.startOfDay(for: now)).day ?? 0
        switch days {
        case ..<1: return "today"
        case 1: return "yesterday"
        case 2..<7: return "\(days) days ago"
        case 7..<14: return "last week"
        case 14..<31: return "\(days / 7) weeks ago"
        case 31..<62: return "a month ago"
        case 62..<365: return "\(days / 30) months ago"
        default: return days < 730 ? "a year ago" : "\(days / 365) years ago"
        }
    }
}
