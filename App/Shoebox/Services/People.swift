import Foundation
import ShoeboxCore
import SwiftData

/// SPEC 6a (1.1): the people a newsletter is read for, one card each, and Whole school. Kept on this phone in the App
/// Group's settings as one versioned value, never in Shoebox's backup file, never sent anywhere (R1). Every reader goes
/// through `load()`, so 1.0.1's text lines become cards before any mail is read, even in the background (R3).
enum People {
    struct Stored: Codable, Equatable {
        var version = 1
        var people: [SchoolPerson]
        var wholeSchool: Bool

        static let empty = Stored(people: [], wholeSchool: true)
    }

    static let key = "people.v1"
    static let migratedKey = "people.migratedFrom101"
    /// The 1.0 and 1.0.1 text (`Prefs.mailFor`). Read once, by the migration; kept, unread, for one release.
    static let oldKey = "mailFor"
    /// The quiet "New: teams and levels" line on the Email screen, shown until the screen has been seen once.
    static let newLineSeenKey = "people.newLineSeen"

    static func load(_ defaults: UserDefaults = AppGroup.defaults) -> Stored {
        migrateIfNeeded(defaults)
        guard let data = defaults.data(forKey: key), let s = try? JSONDecoder().decode(Stored.self, from: data) else { return .empty }
        return s
    }

    static func save(_ s: Stored, _ defaults: UserDefaults = AppGroup.defaults) {
        var kept = s
        kept.people = s.people.filter { !$0.isEmpty }.map { p in
            var p = p
            p.name = SchoolPerson.cleanName(p.name)
            return p
        }
        guard let data = try? JSONEncoder().encode(kept) else { return }
        defaults.set(data, forKey: key)
    }

    /// Once, guarded by a stored flag (not by whether the cards are empty). Running it again changes nothing. Cards a
    /// later build already wrote are never replaced.
    static func migrateIfNeeded(_ defaults: UserDefaults) {
        guard !defaults.bool(forKey: migratedKey) else { return }
        if defaults.data(forKey: key) == nil {
            let cards = cards(fromLines: defaults.string(forKey: oldKey) ?? "")
            if let data = try? JSONEncoder().encode(Stored(people: cards, wholeSchool: true)) {
                defaults.set(data, forKey: key)
            }
        }
        defaults.set(true, forKey: migratedKey)
    }

    /// 1.0.1's lines ("Sam, 4th grade: boys soccer, band") as cards. A line the cards can't take apart becomes a card
    /// with no name and its whole text under Anything to watch for, so nothing is lost.
    static func cards(fromLines text: String) -> [SchoolPerson] {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map(card(fromLine:))
    }

    static func card(fromLine line: String) -> SchoolPerson {
        let old = MailPerson(line: line)
        guard !old.name.isEmpty || old.grade != nil else {
            let grades = EmailCalendar.Profile(line).grades
            return SchoolPerson(grade: grades.count == 1 ? grades.first : nil, watch: [line])
        }
        var p = SchoolPerson(name: SchoolPerson.cleanName(old.name), grade: old.grade)
        for piece in old.activities.split(separator: ",").map({ $0.trimmingCharacters(in: .whitespaces) }) where !piece.isEmpty {
            let lower = piece.lowercased()
            if let sport = EmailCalendar.knownSports.filter({ EmailCalendar.contains(lower, word: $0) }).max(by: { $0.count < $1.count }) {
                let team: SchoolPerson.Team? = EmailCalendar.teamAllows(lower, .boys) && !EmailCalendar.teamAllows(lower, .girls) ? .boys
                    : EmailCalendar.teamAllows(lower, .girls) && !EmailCalendar.teamAllows(lower, .boys) ? .girls : nil
                p.sports.append(.init(name: sport, team: team, level: EmailCalendar.levelNamed(in: lower)))
            } else {
                p.activities.append(piece)
            }
        }
        return p
    }

    /// Delete everything: the cards, the old text, and the line about what's new.
    static func clear(_ defaults: UserDefaults = AppGroup.defaults) {
        defaults.removeObject(forKey: key)
        defaults.set("", forKey: oldKey)
        defaults.set(true, forKey: migratedKey)
        defaults.removeObject(forKey: newLineSeenKey)
    }

    /// Words from the cards that must never be part of a stock picture search: names and school names, in pieces.
    static func privateWords(_ s: Stored = load()) -> Set<String> {
        let text = s.people.flatMap { [$0.name, $0.school] }.joined(separator: " ").lowercased()
        return Set(text.split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count >= 2 })
    }

    /// The name above each labeled post follows its cards: a renamed card renames it, a deleted card's name goes.
    /// Run after the cards change (for a delete, once Undo has passed).
    @MainActor
    static func refreshLabels(_ context: ModelContext, people: [SchoolPerson] = load().people) {
        let labeled = (try? context.fetch(FetchDescriptor<Save>(predicate: #Predicate { $0.forPeople != "" }))) ?? []
        var changed = false
        for s in labeled {
            guard let match = EmailCalendar.Match(stored: s.forPeople) else { continue }
            let label = EmailCalendar.label(match, people: people)
            if s.forWhom != label { s.forWhom = label; changed = true }
        }
        if changed { try? context.save() }
    }
}
