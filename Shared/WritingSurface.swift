import SwiftUI
import UIKit

/// The words the writing screens use for the same thing everywhere (SPEC 7c story 8): "It's on" is what the post is
/// about (its date), "Show me" is when it comes back. "Why" stays the field's own label.
enum WritingWords {
    static let isOn = "It's on"
    static let showMe = "Show me"
    static let showMeTitle = "When do you want to see it?"
    static let done = "Done"
    static let changePhoto = "Change photo"
}

// The writing surface: every screen where you write is the post you are making.
// The post's picture (or Plum lit warm) is the ground, Cancel and Keep are glass words at the top,
// and one Liquid Glass panel holds the words. The panel rides the keyboard. SPEC 2.5.

/// The ground behind a writing screen when there is no post to borrow it from: a picture graded plain
/// and shaded so the glass reads, or Plum lit warm with Sunflower.
struct SurfaceGround: View {
    var picture: UIImage?

    var body: some View {
        ZStack {
            if let picture {
                Color.clear
                    .overlay { Image(uiImage: picture).resizable().scaledToFill() }
                    .clipped()
                Theme.shade.opacity(0.30)
                Theme.plum.opacity(0.30).blendMode(.softLight)
            } else {
                ZStack {
                    Theme.plumNight
                    RadialGradient(colors: [Theme.lid.opacity(0.30), Theme.lid.opacity(0.06), .clear],
                                   center: .topLeading, startRadius: 0, endRadius: 620)
                }
            }
            LinearGradient(stops: [.init(color: Theme.shade.opacity(0.30), location: 0),
                                   .init(color: .clear, location: 0.25),
                                   .init(color: .clear, location: 0.45),
                                   .init(color: Theme.shade.opacity(picture == nil ? 0.15 : 0.5), location: 1)],
                           startPoint: .top, endPoint: .bottom)
        }
        .accessibilityHidden(true)
    }
}

/// A word on glass: pressed it shrinks a little. Plain glass, because interactive glass can swallow taps.
struct SurfacePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Cancel (or Close) at the top left, a word on glass like the opened post. Keep lives in the panel's bottom row,
/// in the thumb's reach with the keyboard up (GD-12), as `SurfaceKeep`.
struct SurfaceBar: View {
    var leading: String
    var onLeading: () -> Void

    var body: some View {
        HStack {
            Button(action: onLeading) {
                Text(leading)
                    .scaledFont(size: 17)
                    .foregroundStyle(Theme.onPhoto)
                    .padding(.horizontal, 16)
                    .frame(minHeight: Metrics.touchMin)
                    .glassEffect(.regular.tint(Theme.shade.opacity(0.35)), in: RoundedRectangle(cornerRadius: Metrics.wordRadius, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: Metrics.wordRadius, style: .continuous))
            }
            .buttonStyle(SurfacePress())
            Spacer()
        }
    }
}

/// Keep, at the right of the panel's bottom row: Sunflower when there is something to keep.
struct SurfaceKeep: View {
    var text = "Keep"
    var enabled = true
    var identifier = "write.keep"
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .scaledFont(size: 17, weight: .semibold)
                .foregroundStyle(enabled ? Theme.lidInk : Theme.onPhoto.opacity(0.45))
                .padding(.horizontal, 20)
                .frame(minHeight: Metrics.touchMin)
                .background(enabled ? Theme.sunflower : Theme.onPhoto.opacity(0.12),
                            in: RoundedRectangle(cornerRadius: Metrics.wordRadius, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: Metrics.wordRadius, style: .continuous))
        }
        .buttonStyle(SurfacePress())
        .disabled(!enabled)
        .accessibilityIdentifier(identifier)
    }
}

/// When it comes back, on its own line in the panel: "Show me  Saturday ›". A tap opens the Show me sheet.
struct SurfaceWhen: View {
    var text: String
    var action: () -> Void

    var body: some View {
        SurfaceLine(label: WritingWords.showMe, tint: Theme.onPhoto) {
            Button(action: action) {
                HStack(spacing: 6) {
                    Text(text).fixedSize(horizontal: false, vertical: true)
                    Text("\u{203A}").foregroundStyle(Theme.onPhoto.opacity(0.6))
                    Spacer(minLength: 0)
                }
                .frame(minHeight: Metrics.touchMin)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(WritingWords.showMe): \(text)")
            .accessibilityIdentifier("write.when")
        }
    }
}

/// What the post is about, on its own line in the panel: "It's on  Sat, Nov 28 · 5:00 PM". Shown where the date is read from
/// the words (Keep something, the share sheet); Edit makes it a field.
struct SurfaceIsOn: View {
    var text: String

    var body: some View {
        SurfaceLine(label: WritingWords.isOn, tint: Theme.onPhoto) {
            Text(text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel("\(WritingWords.isOn): \(text)")
        }
    }
}

/// The one glass panel. It is as tall as its words; when they outgrow the room above the keyboard it scrolls.
struct SurfacePanel<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var height: CGFloat = 200

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) { content }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .frame(maxHeight: height)
        .glassEffect(.regular.tint(Theme.shade.opacity(0.42)), in: RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
    }
}

/// The whole screen. The ground fills it; the panel sits at the bottom, in thumb reach, and rises with the keyboard.
/// A footer, when there is one, sits under the panel (Edit's Delete). With no leading word there is no bar at the top.
struct WritingSurface<Ground: View, Panel: View, Footer: View>: View {
    var leading: String?
    var onLeading: () -> Void
    let ground: Ground
    let panel: Panel
    let footer: Footer

    init(leading: String? = "Cancel", onLeading: @escaping () -> Void,
         @ViewBuilder ground: () -> Ground, @ViewBuilder panel: () -> Panel, @ViewBuilder footer: () -> Footer) {
        self.leading = leading
        self.onLeading = onLeading
        self.ground = ground()
        self.panel = panel()
        self.footer = footer()
    }

    var body: some View {
        ZStack {
            ground.ignoresSafeArea()
            VStack(spacing: 0) {
                if let leading {
                    SurfaceBar(leading: leading, onLeading: onLeading)
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                }
                Spacer(minLength: 0)
                SurfacePanel { panel }
                    .padding(.horizontal, 12)
                    .padding(.bottom, Footer.self == EmptyView.self ? 8 : 0)
                footer
                    .padding(.horizontal, 24)
            }
        }
        // Posts are the same in light and dark, so is the surface.
        .environment(\.colorScheme, .dark)
        .tint(Theme.sunflower)
        // The panel rides the keyboard; past the largest standard size it no longer fits above it (UX audit: the Why
        // field clipped, the words ran under the top words).
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

extension WritingSurface where Footer == EmptyView {
    init(leading: String? = "Cancel", onLeading: @escaping () -> Void,
         @ViewBuilder ground: () -> Ground, @ViewBuilder panel: () -> Panel) {
        self.init(leading: leading, onLeading: onLeading, ground: ground, panel: panel, footer: { EmptyView() })
    }
}

/// A quiet label and the field beside it, on one line: "Why  Sign up for a dish first".
struct SurfaceLine<Field: View>: View {
    var label: String
    /// Your why is Sunflower; other fields are Bone.
    var tint: Color = Theme.sunflower
    @ViewBuilder var field: Field

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label)
                .scaledFont(size: 15)
                .foregroundStyle(Theme.onPhoto.opacity(0.6))
                // The field carries the same name, so VoiceOver says it once (UX audit: a tap on the word missed the field).
                .accessibilityHidden(true)
            field
                .scaledFont(size: 17)
                .foregroundStyle(tint)
                .tint(Theme.sunflower)
        }
        .padding(.top, 12)
        .overlay(alignment: .top) { Rectangle().fill(Theme.onPhoto.opacity(0.22)).frame(height: 0.5) }
    }
}

/// A word in the bottom row of the panel: the first of the two action styles, quiet Bone 17 medium, no underline and no
/// capsule (SPEC 7c story 9). The other is the one Sunflower action (`SurfaceKeep`).
struct SurfaceWord: View {
    var text: String
    var quiet = false

    var body: some View {
        Text(text)
            .scaledFont(size: 17, weight: .medium)
            .foregroundStyle(quiet ? Theme.onPhoto.opacity(0.6) : Theme.onPhoto)
            .frame(minHeight: Metrics.touchMin)
            .contentShape(Rectangle())
    }
}

// MARK: When it comes back

/// Where you chose to start showing a save. Automatic means your words decide: your reason, a date in the words,
/// or tomorrow.
enum ReturnChoice: Hashable {
    case auto, tomorrow, weekend, nextWeek
    case day(Date)
    /// The Show me choices of SPEC 7c: today, and the three days a dated post comes back by itself.
    case today, fiveBefore, dayBefore, onDay

    /// The morning it starts coming back, or nil to let the words decide (or, for Today, to show it now).
    /// `event` is the post's date, for the choices that count from it.
    func start(now: Date, calendar: Calendar = .current, event: Date? = nil) -> Date? {
        let planner = LaterPlanner(calendar: calendar)
        func reminder(_ i: Int) -> Date? {
            guard let event else { return nil }
            let all = SaveActions(calendar: calendar).reminders(for: event)
            return all.indices.contains(i) ? all[i] : nil
        }
        switch self {
        case .auto, .today: return nil
        case .fiveBefore: return reminder(0)
        case .dayBefore: return reminder(1)
        case .onDay: return reminder(2)
        case .tomorrow: return planner.match(words: "tomorrow", now: now)?.date
        case .weekend: return planner.fixedOptions(now: now).first?.date
        case .nextWeek: return planner.fixedOptions(now: now).last?.date
        case .day(let d):
            return calendar.date(byAdding: .hour, value: 8, to: calendar.startOfDay(for: d))
        }
    }

    /// A start day you chose wins: the save waits in the Shoebox, out of Today, until that morning.
    func apply(to saves: [Save], now: Date, calendar: Calendar = .current) {
        // Today: show it now, whatever the words say.
        if self == .today {
            for s in saves { s.status = .today; s.returnDate = nil; s.seenOn = nil }
            return
        }
        for s in saves {
            guard let start = start(now: now, calendar: calendar, event: s.eventDate), start > now else { continue }
            s.status = .away
            s.returnDate = start
            s.seenOn = nil
            // A date read from the words that falls before the day you chose would retire the post
            // before it ever shows. The day you chose is the one that counts.
            if let event = s.eventDate, event < start {
                s.eventDate = nil
                s.eventHasTime = false
                s.otherDatesRaw = ""
            }
        }
    }
}

/// The line at the bottom right of the panel: when it comes back.
enum ReturnLine {
    static func text(_ choice: ReturnChoice, event: Date?, why: String, now: Date = Clock.now) -> String {
        if let start = choice.start(now: now) { return back(start, now: now) }
        let planner = LaterPlanner()
        if let m = planner.match(words: why, now: now) { return back(m.date, now: now) }
        if let event, let first = SaveActions().reminders(for: event).first(where: { $0 > now }) {
            return back(first, now: now) + " · 5 days before"
        }
        // Nothing names a time: it is on Today the day it is kept (SPEC 3, rule 6; 1.0.1 item D).
        return "On Today now"
    }

    /// After Keep, for the share sheet's confirmation and Today's Undo: where the save actually went, from the save
    /// itself. "On Today now", "Back Saturday", "Back Nov 9", "Back tomorrow".
    static func kept(_ s: Save, now: Date = Clock.now) -> String {
        if s.status == .away, let r = s.returnDate, r > now { return back(r, now: now) }
        return "On Today now"
    }

    static func back(_ date: Date, now: Date) -> String {
        let label = LaterPlanner().label(for: date, now: now)
        let soft = ["Today", "Tomorrow", "This weekend"].contains(label)
        return "Back " + (soft ? label.lowercased() : label)
    }

    /// A day as Show me names it: Today, Tomorrow, the weekday inside the week ("Saturday", never "This weekend"), else
    /// "Nov 23".
    static func dayName(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
        if days <= 0 { return "Today" }
        if days == 1 { return "Tomorrow" }
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.locale = calendar.locale ?? Locale(identifier: "en_US")
        f.dateFormat = days <= 7 ? "EEEE" : "MMM d"
        return f.string(from: date)
    }

    /// The value of "Show me" (SPEC 7c story 7): "Today", "Tomorrow", "Saturday", "5 days before", "The day before",
    /// "On the day". Automatic reads it from the reason, then the date, else it is Today.
    static func showMe(_ choice: ReturnChoice, event: Date?, why: String, now: Date = Clock.now,
                       calendar: Calendar = .current) -> String {
        let planner = LaterPlanner(calendar: calendar)
        switch choice {
        case .today: return "Today"
        case .tomorrow: return "Tomorrow"
        case .fiveBefore: return "5 days before"
        case .dayBefore: return "The day before"
        case .onDay: return "On the day"
        case .weekend, .nextWeek, .day:
            guard let start = choice.start(now: now, calendar: calendar, event: event) else { return "Today" }
            return dayName(start, now: now, calendar: calendar)
        case .auto:
            if let m = planner.match(words: why, now: now) { return dayName(m.date, now: now, calendar: calendar) }
            if let event {
                let all = SaveActions(calendar: calendar).reminders(for: event)
                if let first = all.first(where: { $0 > now }), let i = all.firstIndex(of: first) {
                    return ["5 days before", "The day before", "On the day"][min(i, 2)]
                }
            }
            return "Today"
        }
    }

    /// What the opened post says about coming back: "You'll see this again Nov 23, then daily." for a dated post that is
    /// waiting, "You'll see this again Nov 23." for an undated one. Nil when it is on Today now or put away, where the
    /// 7c words are not given.
    static func seeAgain(_ s: Save, now: Date = Clock.now, calendar: Calendar = .current) -> String? {
        guard s.status == .away, let r = s.returnDate, r > now else { return nil }
        let day = r.formatted(Date.FormatStyle(locale: calendar.locale ?? .current, calendar: calendar, timeZone: calendar.timeZone)
            .month(.abbreviated).day())
        return "You'll see this again " + day + (s.eventDate != nil ? ", then daily." : ".")
    }

    /// The value of "It's on": "Sat, Nov 28 · 5:00 PM", or "Sat, Nov 28" with no time.
    static func isOn(_ date: Date, hasTime: Bool, calendar: Calendar = .current) -> String {
        let style = Date.FormatStyle(date: .omitted, time: .omitted, locale: calendar.locale ?? .current,
                                     calendar: calendar, timeZone: calendar.timeZone)
            .weekday(.abbreviated).month(.abbreviated).day()
        let day = date.formatted(style)
        return hasTime ? day + " · " + DateLine.time(date, calendar: calendar) : day
    }
}

extension ReturnChoice {
    /// The choice that is in force: the one you made, or, for automatic, the one the reason or the date comes to.
    /// It is the one shown in Sunflower on the Show me sheet.
    func effective(event: Date?, why: String, now: Date = Clock.now, calendar: Calendar = .current) -> ReturnChoice {
        guard self == .auto else { return self }
        let planner = LaterPlanner(calendar: calendar)
        if let m = planner.match(words: why, now: now) {
            if let tomorrow = ReturnChoice.tomorrow.start(now: now, calendar: calendar), calendar.isDate(m.date, inSameDayAs: tomorrow) {
                return .tomorrow
            }
            return .day(m.date)
        }
        if let event {
            let all = SaveActions(calendar: calendar).reminders(for: event)
            if let first = all.first(where: { $0 > now }), let i = all.firstIndex(of: first) {
                return [ReturnChoice.fiveBefore, .dayBefore, .onDay][min(i, 2)]
            }
        }
        return .today
    }
}

/// "When do you want to see it?": one small screen of choices as words (SPEC 7c story 7). The post's date is under the
/// title, the choice in force is Sunflower, and a dated post also offers the days it counts from.
struct ReturnSheet: View {
    @Binding var choice: ReturnChoice
    /// The choice in force, shown in Sunflower (`ReturnChoice.effective`).
    var current: ReturnChoice
    var event: Date?
    var eventHasTime = false
    @Environment(\.dismiss) private var dismiss
    @State private var picking = false
    @State private var day = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Clock.now)) ?? Clock.now

    /// The choices a post is offered: Today and Tomorrow always, the three days around its date when it has a date still
    /// ahead of them, then Pick a day.
    static func choices(event: Date?, now: Date = Clock.now, calendar: Calendar = .current) -> [ReturnChoice] {
        var out: [ReturnChoice] = [.today, .tomorrow]
        if let event {
            let all = SaveActions(calendar: calendar).reminders(for: event)
            let pairs: [(ReturnChoice, Int)] = [(.fiveBefore, 0), (.dayBefore, 1), (.onDay, 2)]
            for (c, i) in pairs where all.indices.contains(i) && all[i] > now { out.append(c) }
        }
        return out
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(WritingWords.showMeTitle)
                .scaledFont(size: 22, weight: .bold)
                .foregroundStyle(Theme.ink)
                .padding(.top, 28)
            if let event {
                Text(WritingWords.isOn + " " + ReturnLine.isOn(event, hasTime: eventHasTime))
                    .scaledFont(size: 15)
                    .foregroundStyle(Theme.quiet)
                    .padding(.top, 4)
            }

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Self.choices(event: event), id: \.self) { c in
                    row(ReturnLine.showMe(c, event: event, why: ""), picked: current == c) { choice = c; dismiss() }
                }
                row("Pick a day", picked: { if case .day = current { return true } else { return false } }()) {
                    withAnimation(.snappy) { picking.toggle() }
                }
                if picking {
                    HStack {
                        DatePicker("", selection: $day, in: tomorrowOn..., displayedComponents: .date)
                            .labelsHidden()
                            .datePickerStyle(.compact)
                            .tint(Theme.accent)
                        Spacer()
                        Button("Use this day") { choice = .day(day); dismiss() }
                            .scaledFont(size: 17, weight: .semibold)
                            .foregroundStyle(Theme.accent)
                            .frame(minHeight: Metrics.touchMin)
                    }
                }
            }
            .padding(.top, 14)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.ground.ignoresSafeArea())
        .presentationBackground(Theme.ground)
        .onAppear { if case .day(let d) = current { day = d; picking = true } }
    }

    private var tomorrowOn: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Clock.now)) ?? Clock.now
    }

    private func row(_ text: String, picked: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .scaledFont(size: 19, weight: picked ? .bold : .regular)
                .foregroundStyle(picked ? Theme.accent : Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
