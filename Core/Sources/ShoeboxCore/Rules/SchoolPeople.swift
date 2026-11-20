import Foundation

/// SPEC 6a (1.1): one card per person a newsletter is read for, matched on their own, with teams and levels, plus the
/// dates for the whole school. Plain rules, on the phone: the same email always makes the same posts.
public struct SchoolPerson: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    /// "Myself": only a first name and anything to watch for.
    public var isSelf: Bool
    /// 0 is kindergarten; nil is no grade (matched by words only).
    public var grade: Int?
    public var school: String
    public var sports: [Sport]
    public var activities: [String]
    public var watch: [String]

    public init(id: UUID = UUID(), name: String = "", isSelf: Bool = false, grade: Int? = nil, school: String = "",
                sports: [Sport] = [], activities: [String] = [], watch: [String] = []) {
        self.id = id
        self.name = name
        self.isSelf = isSelf
        self.grade = grade
        self.school = school
        self.sports = sports
        self.activities = activities
        self.watch = watch
    }

    public struct Sport: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var name: String
        public var team: Team?
        public var level: Level?

        public init(id: UUID = UUID(), name: String, team: Team? = nil, level: Level? = nil) {
            self.id = id
            self.name = name
            self.team = team
            self.level = level
        }
    }

    public enum Team: String, Codable, Sendable, CaseIterable { case boys, girls, coed }
    public enum Level: String, Codable, Sendable, CaseIterable { case jv, varsity, aTeam, bTeam }

    /// The longest first name a card takes.
    public static let nameLimit = 30

    /// A first name as the card keeps it: letters, spaces, hyphens and apostrophes, at most 30 characters.
    public static func cleanName(_ raw: String) -> String {
        let kept = raw.unicodeScalars.filter { CharacterSet.letters.contains($0) || " -'’".unicodeScalars.contains($0) }
        let text = String(kept).replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        return String(text.trimmingCharacters(in: .whitespaces).prefix(nameLimit))
    }

    /// Nothing filled in: the rules skip it and it is never saved.
    public var isEmpty: Bool {
        name.trimmingCharacters(in: .whitespaces).isEmpty && grade == nil && school.trimmingCharacters(in: .whitespaces).isEmpty
            && sports.isEmpty && activities.allSatisfy(\.isEmpty) && watch.allSatisfy(\.isEmpty)
    }

    /// The words a line can name for this person: their first name, sports, activities and anything to watch for,
    /// each broken into the pieces a newsletter would use ("band (trumpet)" gives band and trumpet).
    public var words: [String] {
        let sources = (isSelf ? [] : activities + sports.map(\.name)) + watch + [name]
        var seen = Set<String>()
        return sources.flatMap { EmailCalendar.Profile($0).words }.filter { seen.insert($0).inserted }
    }
}

extension EmailCalendar {
    /// Who a kept line is for: one or more people (by card id), or every family at the school.
    public enum Match: Equatable, Sendable {
        case people([UUID])
        case school

        /// How it is stored on a post: card ids, comma separated, or "school".
        public var stored: String {
            switch self {
            case .people(let ids): return ids.map(\.uuidString).joined(separator: ",")
            case .school: return "school"
            }
        }

        public init?(stored: String) {
            if stored == "school" { self = .school; return }
            let ids = stored.split(separator: ",").compactMap { UUID(uuidString: String($0)) }
            guard !ids.isEmpty else { return nil }
            self = .people(ids)
        }
    }

    /// The dates that matter, each with who it is for. Each person is matched on their own, so one child's activities
    /// never pull in another child's dates. With `wholeSchool` on, dates for every family are kept too.
    public static func matches(_ items: [Item], people: [SchoolPerson], wholeSchool: Bool) -> [(item: Item, match: Match)] {
        let people = people.filter { !$0.isEmpty }
        return items.compactMap { item -> (item: Item, match: Match)? in
            guard let m = match(item, people: people, wholeSchool: wholeSchool) else { return nil }
            return (item: item, match: m)
        }
    }

    static func match(_ item: Item, people: [SchoolPerson], wholeSchool: Bool) -> Match? {
        let line = item.line.lowercased()
        let section = (item.section ?? "").lowercased()
        let lineGrades = EmailCalendar.grades(in: line)
        let forGrades = lineGrades.isEmpty ? EmailCalendar.grades(in: section) : lineGrades
        let named = knownActivities.filter { contains(line, word: $0) }

        var ids: [UUID] = []
        for p in people {
            if !forGrades.isEmpty {
                guard let g = p.grade, forGrades.contains(g) else { continue }
            }
            if namesOwnWord(line, p) {
                ids.append(p.id)
            } else if !forGrades.isEmpty, named.isEmpty {
                // A date for their grade that names no activity: a field trip, a course night.
                ids.append(p.id)
            }
        }
        if !ids.isEmpty { return .people(ids) }

        guard wholeSchool, forGrades.isEmpty, named.isEmpty, !isActivityHeading(section) else { return nil }
        if schoolWide.contains(where: { contains(line, word: $0) }) { return .school }
        if item.section == nil || generalHeadings.contains(where: { section.contains($0) }) { return .school }
        return nil
    }

    /// The line names one of the person's words, and for a sport, their team and level allow it.
    static func namesOwnWord(_ line: String, _ p: SchoolPerson) -> Bool {
        if !p.isSelf {
            for sport in p.sports {
                let names = EmailCalendar.Profile(sport.name).words
                if names.contains(where: { contains(line, word: $0) }) {
                    if teamAllows(line, sport.team) && levelAllows(line, sport.level) { return true }
                }
            }
        }
        let sportWords = Set(p.isSelf ? [] : p.sports.flatMap { EmailCalendar.Profile($0.name).words })
        return p.words.filter { !sportWords.contains($0) }.contains(where: { contains(line, word: $0) })
    }

    /// "Girls soccer game" is not for the boys' team; a coed team skips lines for either.
    public static func teamAllows(_ line: String, _ team: SchoolPerson.Team?) -> Bool {
        guard let team else { return true }
        let girls = line.range(of: #"\b(girls?|girl's|girls'|women'?s|ladies|lady)\b"#, options: .regularExpression) != nil
        let boys = line.range(of: #"\b(boys?|boy's|boys'|men'?s)\b"#, options: .regularExpression) != nil
        switch team {
        case .boys: return !girls || boys
        case .girls: return !boys || girls
        case .coed: return !(boys || girls) || line.contains("coed")
        }
    }

    /// A line for another level of the same sport is dropped; with no level set, every level is kept.
    static func levelAllows(_ line: String, _ level: SchoolPerson.Level?) -> Bool {
        guard let level else { return true }
        guard let named = levelNamed(in: line) else { return true }
        return named == level
    }

    public static func levelNamed(in line: String) -> SchoolPerson.Level? {
        if line.range(of: #"\b(jv|junior varsity)\b"#, options: .regularExpression) != nil { return .jv }
        if line.range(of: #"\bvarsity\b"#, options: .regularExpression) != nil { return .varsity }
        // "A team" alone is everyday English ("join a team"), so only the hyphenated or "team A" forms count.
        if line.range(of: #"\b(a-team|team a)\b"#, options: .regularExpression) != nil { return .aTeam }
        if line.range(of: #"\b(b-team|b team|team b)\b"#, options: .regularExpression) != nil { return .bTeam }
        return nil
    }

    /// A heading for an activity ("Wrestling", "Band"), not one for everyone.
    static func isActivityHeading(_ section: String) -> Bool {
        guard !section.isEmpty, !generalHeadings.contains(where: { section.contains($0) }) else { return false }
        return knownActivities.contains(where: { contains(section, word: $0) })
    }

    /// Sports, music and clubs a newsletter groups dates under. Words that are also whole-school events ("dance",
    /// "yearbook", "cheer") are left off on purpose.
    public static let knownActivities: [String] = knownSports + [
        "band", "marching band", "jazz band", "orchestra", "strings", "chorus", "choir", "glee",
        "drama", "theater", "theatre", "robotics", "chess", "student council", "debate", "math club", "science olympiad",
        "art club", "scouts", "girl scouts", "boy scouts", "cub scouts", "beta club", "honor society", "key club",
        "esports", "model un", "mock trial", "battle of the books", "lego league",
    ]

    /// The sports among them: a team (Boys, Girls, Coed) and a level make sense for these.
    public static let knownSports: [String] = [
        "soccer", "football", "flag football", "basketball", "baseball", "softball", "volleyball", "lacrosse", "track",
        "track and field", "cross country", "swim", "swimming", "diving", "tennis", "golf", "wrestling", "cheerleading",
        "gymnastics", "hockey", "field hockey", "rugby", "bowling", "rowing", "pickleball",
    ]

    /// The words shown above a post's headline: "Sam", "Sam and Ava", or the school's name (or "School").
    /// A card that no longer exists is left out; nothing left gives "".
    public static func label(_ match: Match, people: [SchoolPerson]) -> String {
        switch match {
        case .school:
            let schools = Set(people.map { $0.school.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })
            return schools.count == 1 ? schools.first! : "School"
        case .people(let ids):
            let names = ids.compactMap { id in people.first(where: { $0.id == id }) }
                .map { $0.name.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            switch names.count {
            case 0: return ""
            case 1: return names[0]
            default: return names.dropLast().joined(separator: ", ") + " and " + names[names.count - 1]
            }
        }
    }
}
