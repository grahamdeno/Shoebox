import Foundation
import ShoeboxCore
import SwiftData

/// Turns what you keep (pasted text, a shared page, a photo) into saves.
/// Several links pasted together become several saves.
enum Capture {
    /// Saves for text: a link, several links, a quote or a note.
    static func saves(fromText raw: String, note: String, origin: String, now: Date = Clock.now) -> [Save] {
        let drafts = Detection.drafts(fromText: raw)
        return drafts.map { make($0, note: note, origin: origin, now: now) }
    }

    static func save(fromURL url: URL, title: String?, note: String, origin: String, now: Date = Clock.now) -> Save {
        make(Detection.draft(fromURL: url, title: title), note: note, origin: origin, now: now)
    }

    static func save(photo data: Data, note: String, origin: String, now: Date = Clock.now) -> Save {
        let s = Save(title: "A photo", note: String(note.prefix(140)), origin: origin, kind: .photo, createdAt: now)
        s.imageData = Relay.thumbnail(data, maxWidth: 1600) ?? data
        s.enrichedAt = now
        place(s, note: note, now: now)
        return s
    }

    private static func make(_ d: Detection.Draft, note: String, origin: String, now: Date) -> Save {
        let kind: SaveKind
        switch d.kind {
        case .link: kind = .link
        case .quote: kind = .quote
        case .video: kind = .video
        case .photo: kind = .photo
        case .pdf, .file: kind = .file
        case .note: kind = .note
        }
        var title = d.title
        var snippet = ""
        var body = ""
        if kind == .note, let text = d.text {
            let lines = text.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: true)
            title = String((lines.first ?? "").prefix(90))
            body = text
            if lines.count > 1 { snippet = String(lines[1].prefix(200)) }
        } else if kind == .quote, let text = d.text {
            title = text
            if let a = d.author { snippet = a }
        }
        let s = Save(title: title, snippet: snippet, body: body, note: String(note.prefix(140)), origin: origin, kind: kind,
                     urlString: d.url, createdAt: now)
        s.imageURL = d.imageURL
        if s.url == nil { s.enrichedAt = now }
        place(s, note: note, now: now)
        return s
    }

    /// Where a new save goes (SPEC 3, rules 1 and 6; 1.0.1 item D, November 19).
    /// - A reason that names a time ("weekend", "Monday"): it waits until then, as the return line said. Never past the
    ///   day the post itself is about: then its own mornings hold.
    /// - Otherwise it is on Today now, the day it is kept. A dated one is then back 5 days before and every day until
    ///   put away; an undated one is back tomorrow once flicked up.
    static func place(_ s: Save, note: String, now: Date) {
        let planner = LaterPlanner()
        DateReader.apply(to: s)
        if let when = planner.match(words: note, now: now), !missesItsDay(s, back: when.date, now: now) {
            s.status = .away
            s.returnDate = when.date
            return
        }
        s.status = .today
        s.returnDate = nil
    }

    /// Keep with the day + New showed: the post is about that day, then it is placed. The day the post's own words name
    /// (`fromWords`) replaces one read elsewhere, such as in the note; any other only fills a gap.
    static func place(_ s: Save, about day: Date, hasTime: Bool, fromWords: Bool, note: String, now: Date) {
        let sameDay = s.eventDate.map { Calendar.current.isDate($0, inSameDayAs: day) } ?? false
        if s.eventDate == nil || (fromWords && (!sameDay || (hasTime && !s.eventHasTime))) {
            s.eventDate = day
            s.eventHasTime = hasTime
            s.otherDates = s.otherDates.filter { !Calendar.current.isDate($0, inSameDayAs: day) }
        }
        place(s, note: note, now: now)
    }

    private static func missesItsDay(_ s: Save, back: Date, now: Date) -> Bool {
        guard let event = s.eventDate else { return false }
        let day = Calendar.current.startOfDay(for: event)
        return day >= Calendar.current.startOfDay(for: now) && Calendar.current.startOfDay(for: back) > day
    }

    /// A page's own text arrived after the save was made: read its dates now. A save that is waiting
    /// comes back before the date; one that is on screen stays where it is.
    static func adoptDates(_ s: Save, now: Date) {
        guard s.deletedAt == nil, s.status != .kept, DateReader.apply(to: s), let event = s.eventDate else { return }
        guard s.status == .away, let due = s.returnDate, due > now,
              LaterPlanner().match(words: s.note, now: now) == nil,
              let first = SaveActions().reminders(for: event).first(where: { $0 > now }), first < due else { return }
        s.returnDate = first
        s.updatedAt = now
    }

    /// Same link already kept and not let go: don't keep it twice.
    static func isDuplicate(_ s: Save, in context: ModelContext) -> Bool {
        guard let link = s.urlString else { return false }
        let d = FetchDescriptor<Save>(predicate: #Predicate { $0.urlString == link && $0.deletedAt == nil })
        return ((try? context.fetchCount(d)) ?? 0) > 0
    }
}
