import Foundation

/// One person a newsletter is read for: a first name, a grade and their teams and activities (GD-34). Kept as one line
/// each in `Prefs.mailFor` ("Sam, 4th grade: soccer, band"), the same text the newsletter rules have always read, so a
/// 1.0 answer needs no migration: each of its lines becomes a card, and a line the cards can't take apart stays whole.
struct MailPerson: Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var grade: Int?
    var activities = ""

    /// The grades offered as words.
    static let grades = Array(1...12)

    /// The line the newsletter rules read.
    var line: String {
        var head = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let grade { head += (head.isEmpty ? "" : ", ") + Self.ordinal(grade) + " grade" }
        let rest = activities.trimmingCharacters(in: .whitespacesAndNewlines)
        if head.isEmpty { return rest }
        return rest.isEmpty ? head : head + ": " + rest
    }

    var isEmpty: Bool { line.isEmpty }

    static func ordinal(_ n: Int) -> String {
        let suffix = (11...13).contains(n % 100) ? "th" : ([1: "st", 2: "nd", 3: "rd"][n % 10] ?? "th")
        return "\(n)\(suffix)"
    }

    init(name: String = "", grade: Int? = nil, activities: String = "") {
        self.name = name
        self.grade = grade
        self.activities = activities
    }

    /// "Sam, 4th grade: soccer, band" or "Sam, 4th grade" become a name, a grade and activities. Anything else stays
    /// whole in activities, so writing it back changes nothing.
    init(line: String) {
        let text = line.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = #"^([^,:\n]+),\s*(\d{1,2})(?:st|nd|rd|th)\s+grade(?:\s*:\s*(.*))?$"#
        if let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
           let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let nameRange = Range(m.range(at: 1), in: text),
           let gradeRange = Range(m.range(at: 2), in: text),
           let grade = Int(text[gradeRange]), Self.grades.contains(grade) {
            let rest = Range(m.range(at: 3), in: text).map { String(text[$0]) } ?? ""
            let parsed = MailPerson(name: String(text[nameRange]).trimmingCharacters(in: .whitespaces), grade: grade, activities: rest)
            // Only take it apart if it writes back the same, so nothing a person typed is changed by opening the screen.
            if parsed.line == text { self = parsed; return }
        }
        self = MailPerson(activities: text)
    }

    /// One card per line. With nothing yet, one empty card to fill in.
    static func people(from text: String) -> [MailPerson] {
        let people = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { MailPerson(line: $0) }
        return people.isEmpty ? [MailPerson()] : people
    }

    static func text(_ people: [MailPerson]) -> String {
        people.map(\.line).filter { !$0.isEmpty }.joined(separator: "\n")
    }
}
