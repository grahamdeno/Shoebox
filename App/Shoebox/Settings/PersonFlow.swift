import ShoeboxCore
import SwiftUI

/// SPEC 6a (1.1): one person's card. As guided setup it asks one question per screen and can add more people; as an
/// editor it shows every answer on one page. Words as choices, as in the rest of Settings. Nothing here leaves the phone.
struct PersonFlow: View {
    enum Mode { case setup, edit }

    let mode: Mode
    /// Setup: every person added. Edit: the one card, changed.
    var onDone: ([SchoolPerson]) -> Void
    /// Edit only: delete this card (Undo is offered on the Email screen).
    var onDelete: ((SchoolPerson) -> Void)?

    @Environment(\.dismiss) private var dismiss
    @State private var person: SchoolPerson
    @State private var added: [SchoolPerson] = []
    @State private var step: Step = .name
    @State private var activitiesText: String
    @State private var watchText: String

    enum Step: Int { case name, grade, sports, activities, watch, end }

    init(mode: Mode, person: SchoolPerson = SchoolPerson(), onDone: @escaping ([SchoolPerson]) -> Void,
         onDelete: ((SchoolPerson) -> Void)? = nil) {
        self.mode = mode
        self.onDone = onDone
        self.onDelete = onDelete
        _person = State(initialValue: person)
        _activitiesText = State(initialValue: person.activities.joined(separator: ", "))
        _watchText = State(initialValue: person.watch.joined(separator: ", "))
    }

    var body: some View {
        ZStack {
            Theme.ground.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Button(mode == .setup ? "Skip" : "Close") {
                            if mode == .setup { finish(keepingCurrent: true) } else { dismiss() }
                        }
                            .foregroundStyle(Theme.quiet)
                            .frame(minHeight: Metrics.touchMin)
                            .accessibilityIdentifier("person.skip")
                        Spacer()
                    }
                    if mode == .edit { editPage } else { setupPage }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .environment(\.colorScheme, .dark)
    }

    // MARK: Setup, one question per screen

    @ViewBuilder
    private var setupPage: some View {
        switch step {
        case .name:
            heading("Who is it for?")
            nameField
            choices { choice("This is me", person.isSelf) { person.isSelf.toggle() } }
                .padding(.top, 12)
            nextRow
        case .grade:
            heading("What grade?")
            gradeChoices
            heading("Which school?", small: true)
            field("School", text: $person.school)
            hint("Optional.")
            nextRow
        case .sports:
            heading("Sports?")
            sportsEditor
            nextRow
        case .activities:
            heading("Music, clubs, anything else?")
            field("Band, robotics, scouts", text: $activitiesText, axis: .vertical)
            nextRow
        case .watch:
            heading("Anything else to watch for?")
            field("A teacher, a bus number, a coach", text: $watchText, axis: .vertical)
            hint("Like a teacher, a bus number or a coach.")
            nextRow
        case .end:
            heading(current.name.isEmpty ? "Saved." : "\(current.name) is saved.")
            hint("Add someone else, or finish. You can change any answer in Settings › Email.")
            HStack(spacing: 22) {
                word("Add someone") {
                    if !current.isEmpty { added.append(current) }
                    person = SchoolPerson()
                    activitiesText = ""
                    watchText = ""
                    step = .name
                }
                Spacer()
                strongWord("Done") { finish(keepingCurrent: true) }
            }
            .padding(.top, 24)
        }
    }

    private var nextRow: some View {
        HStack {
            Spacer()
            strongWord("Next") { advance() }
                .accessibilityIdentifier("person.next")
        }
        .padding(.top, 28)
    }

    /// The next question; Myself skips grade, school, sports and activities.
    private func advance() {
        switch step {
        case .name: step = person.isSelf ? .watch : .grade
        case .grade: step = .sports
        case .sports: step = .activities
        case .activities: step = .watch
        case .watch: step = .end
        case .end: break
        }
    }

    /// Skip at any step keeps what was already answered.
    private func finish(keepingCurrent: Bool) {
        var all = added
        if keepingCurrent, !current.isEmpty { all.append(current) }
        onDone(all)
        dismiss()
    }

    // MARK: Edit, every answer on one page

    @ViewBuilder
    private var editPage: some View {
        heading(person.name.isEmpty ? "Someone" : person.name)
        label("First name")
        nameField
        choices { choice("This is me", person.isSelf) { person.isSelf.toggle() } }
            .padding(.top, 8)
        if !person.isSelf {
            label("Grade")
            gradeChoices
            label("School")
            field("Optional", text: $person.school)
            label("Sports")
            sportsEditor
            label("Music, clubs, anything else")
            field("Band, robotics, scouts", text: $activitiesText, axis: .vertical)
        }
        label("Anything else to watch for")
        field("A teacher, a bus number, a coach", text: $watchText, axis: .vertical)
        HStack(spacing: 22) {
            if let onDelete {
                word("Delete") {
                    onDelete(person)
                    dismiss()
                }
                .accessibilityIdentifier("person.delete")
            }
            Spacer()
            strongWord("Keep") {
                onDone([current])
                dismiss()
            }
            .accessibilityIdentifier("person.keep")
        }
        .padding(.top, 32)
    }

    // MARK: Pieces

    /// The card as answered so far, with the free-text answers split at commas and the name cleaned.
    private var current: SchoolPerson {
        var p = person
        p.name = SchoolPerson.cleanName(p.name)
        p.activities = p.isSelf ? [] : Self.pieces(activitiesText)
        p.watch = Self.pieces(watchText)
        p.sports = p.isSelf ? [] : p.sports.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        if p.isSelf { p.grade = nil; p.school = "" }
        return p
    }

    static func pieces(_ text: String) -> [String] {
        text.split(whereSeparator: { $0 == "," || $0 == "\n" }).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    private var nameField: some View {
        field("First name", text: $person.name)
            .textContentType(.givenName)
            .onChange(of: person.name) { _, new in
                let clean = String(new.prefix(SchoolPerson.nameLimit))
                if clean != new { person.name = clean }
            }
            .accessibilityIdentifier("person.name")
    }

    private var gradeChoices: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 6, alignment: .leading)], alignment: .leading, spacing: 4) {
            choice("None", person.grade == nil) { person.grade = nil }
            choice("K", person.grade == 0) { person.grade = 0 }
                .accessibilityLabel("Kindergarten")
            ForEach(MailPerson.grades, id: \.self) { g in
                choice(MailPerson.ordinal(g), person.grade == g) { person.grade = g }
                    .accessibilityLabel("\(MailPerson.ordinal(g)) grade")
            }
        }
    }

    private var sportsEditor: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach($person.sports) { $sport in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        field("Sport", text: $sport.name)
                        word("Remove") {
                            let id = sport.id
                            person.sports.removeAll { $0.id == id }
                        }
                    }
                    hint("Boys, girls or both?")
                    choices {
                        ForEach(SchoolPerson.Team.allCases, id: \.self) { t in
                            choice(Self.teamWord(t), sport.team == t) { sport.team = sport.team == t ? nil : t }
                        }
                    }
                    hint("Which level? Optional.")
                    choices {
                        ForEach(SchoolPerson.Level.allCases, id: \.self) { l in
                            choice(Self.levelWord(l), sport.level == l) { sport.level = sport.level == l ? nil : l }
                        }
                    }
                }
            }
            word(person.sports.isEmpty ? "Add a sport" : "Add another sport") {
                person.sports.append(.init(name: ""))
            }
            .accessibilityIdentifier("person.addSport")
        }
    }

    static func teamWord(_ t: SchoolPerson.Team) -> String {
        switch t {
        case .boys: return "Boys"
        case .girls: return "Girls"
        case .coed: return "Coed"
        }
    }

    static func levelWord(_ l: SchoolPerson.Level) -> String {
        switch l {
        case .jv: return "JV"
        case .varsity: return "Varsity"
        case .aTeam: return "A team"
        case .bTeam: return "B team"
        }
    }

    private func heading(_ text: String, small: Bool = false) -> some View {
        Text(text)
            .scaledFont(small ? TypeStyle.title : TypeStyle.display, weight: .semibold)
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, small ? 28 : 12)
            .padding(.bottom, 14)
            .accessibilityAddTraits(.isHeader)
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .scaledFont(.meta)
            .foregroundStyle(Theme.quiet)
            .padding(.top, 22).padding(.bottom, 6)
    }

    private func hint(_ text: String) -> some View {
        Text(text)
            .scaledFont(.meta)
            .foregroundStyle(Theme.quiet)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
    }

    private func field(_ prompt: String, text: Binding<String>, axis: Axis = .horizontal) -> some View {
        TextField(prompt, text: text, prompt: Text(prompt).foregroundStyle(Theme.quiet), axis: axis)
            .lineLimit(axis == .vertical ? 1...4 : 1...1)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: Metrics.touchMin)
            .background { GlassCard() }
    }

    private func choices<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 20) { content() }
            VStack(alignment: .leading, spacing: 4) { content() }
        }
    }

    /// A choice as a word: bold and underlined when chosen. VoiceOver says whether it is chosen.
    private func choice(_ text: String, _ on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .scaledFont(.lead, weight: on ? .bold : .regular)
                .foregroundStyle(on ? Theme.ink : Theme.quiet)
                .underline(on, color: Theme.ink)
                .frame(minWidth: Metrics.touchMin, minHeight: Metrics.touchMin, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func word(_ text: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .scaledFont(.body)
                .foregroundStyle(Theme.quiet)
                .frame(minHeight: Metrics.touchMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func strongWord(_ text: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .scaledFont(.body, weight: .semibold)
                .foregroundStyle(Theme.lidInk)
                .padding(.horizontal, 20)
                .frame(minHeight: Metrics.touchMin)
                .background(Theme.sunflower, in: RoundedRectangle(cornerRadius: Metrics.wordRadius, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: Metrics.wordRadius, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
