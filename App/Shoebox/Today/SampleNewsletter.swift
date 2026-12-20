import Foundation
import ShoeboxCore
import SwiftData

/// A sample school newsletter that becomes real local posts, so Day 1 is never empty.
enum SampleNewsletter {
    static let origin = "Maple Grove newsletter"

    @discardableResult
    static func install(into context: ModelContext, now: Date = Clock.now) -> [Save] {
        let cal = Calendar.current
        func day(_ offset: Int, hour: Int? = nil) -> Date {
            let d = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: now)) ?? now
            if let hour { return cal.date(byAdding: .hour, value: hour, to: d) ?? d }
            return d
        }
        let items: [(String, String, String, Date, Bool, String)] = [
            ("Fall band concert", "Band students arrive by 4:30, dressed in black and white. Families welcome; doors open at 4:45.",
             "Bring the good camera", day(5, hour: 17), true, "Sam"),
            ("Picture day", "Picture day is all day. Wear something you like.", "", day(7), false, "Sam"),
            ("Early release day", "Out at 12:30 PM.", "", day(10, hour: 12), true, "Sam & Ava"),
            ("Field trip form due", "Signed, to Ms. Ortiz.", "", day(14), false, "Ava"),
        ]
        var made: [Save] = []
        for (title, snippet, note, event, hasTime, who) in items {
            let s = Save(title: title, snippet: snippet, body: snippet, note: note, origin: origin, kind: .email,
                         eventDate: event, createdAt: now)
            s.eventHasTime = hasTime
            s.forWhom = who
            s.status = .today
            context.insert(s)
            made.append(s)
        }
        try? context.save()
        return made
    }

    /// Pasted newsletter text: keep each dated line as its own post.
    static func fromPaste(_ text: String, into context: ModelContext, now: Date = Clock.now) -> [Save] {
        let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var made: [Save] = []
        for line in lines {
            guard let parsed = DateReader.read(line, created: now) ?? DateParseBridge.read(line, now: now) else { continue }
            let title = line.replacingOccurrences(of: parsed.phrase, with: "").trimmingCharacters(in: .whitespacesAndNewlines)
            let s = Save(title: title.isEmpty ? line : String(title.prefix(90)), snippet: line, body: line,
                         origin: "a pasted newsletter", kind: .email, eventDate: parsed.date, createdAt: now)
            s.eventHasTime = parsed.hasTime
            context.insert(s)
            made.append(s)
        }
        if made.isEmpty {
            let s = Save(title: String(text.prefix(90)), snippet: String(text.prefix(200)), body: text,
                         origin: "a pasted newsletter", kind: .email, createdAt: now)
            DateReader.apply(to: s)
            context.insert(s)
            made.append(s)
        }
        try? context.save()
        return made
    }
}

/// DateReader first, then Core DateParse, so paste uses the same reader as Add.
enum DateParseBridge {
    struct Hit { var date: Date; var hasTime: Bool; var phrase: String }
    static func read(_ text: String, now: Date) -> Hit? {
        if let r = DateReader.read(text, created: now) { return Hit(date: r.event, hasTime: r.hasTime, phrase: "") }
        if let p = ShoeboxCoreDate.read(text, now: now) { return p }
        return nil
    }
}

enum ShoeboxCoreDate {
    static func read(_ text: String, now: Date) -> DateParseBridge.Hit? {
        guard let p = DateParse.read(text, now: now) else { return nil }
        return DateParseBridge.Hit(date: p.date, hasTime: p.hasTime, phrase: p.phrase)
    }
}
