import SwiftUI
import UIKit

/// One post, full screen: its picture fills the screen and the words sit on Liquid Glass near the bottom.
/// A post with no picture gets Plum lit warm from the top corner and is designed on its own (SPEC 7c story 1): a dated
/// post sets its day large above the panel, an undated one sets its headline large.
/// The panel keeps one order (SPEC 7c story 2): reason, headline, date line, snippet, source.
struct PostCard: View {
    let save: Save
    let now: Date
    /// The screen's safe area, because the card itself runs edge to edge.
    var insets: EdgeInsets
    /// Room left at the bottom for the box and the + New row above it.
    var bottomRoom: CGFloat

    /// The panel's own height, measured, so the photo is framed above the panel as it is, not above a guess.
    @State private var panelHeight: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var typeSize

    /// What the panel height is taken to be until it has been measured.
    static let assumedPanelHeight: CGFloat = 270

    private var hasPhoto: Bool { save.imageData != nil }
    private var dated: Bool { save.eventDate != nil }

    var body: some View {
        let grade = PhotoCache.grade(id: save.id, data: save.imageData)
        ZStack(alignment: .bottom) {
            // The subject sits in the clear space above the words, below the top buttons.
            PostPhoto(id: save.id, data: save.imageData,
                      topClear: insets.top + 64,
                      bottomClear: insets.bottom + bottomRoom + 16 + (panelHeight > 0 ? panelHeight : Self.assumedPanelHeight))
            if !hasPhoto {
                openSpace
            }
            words(grade)
                .padding(.horizontal, 12)
                .padding(.bottom, insets.bottom + bottomRoom + 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.plumNight)
        .environment(\.colorScheme, .dark)
        .onPreferenceChange(PanelHeightKey.self) { panelHeight = $0 }
    }

    // MARK: The open space of a post with no photo (SPEC 7c story 1)

    /// A dated post sets its day, left aligned at 24 pt: the weekday in Sunflower, the day number large in Bone, the month.
    /// An undated post sets its headline at 34 to 44 pt, the largest that fits in four lines.
    @ViewBuilder
    private var openSpace: some View {
        Group {
            if let event = save.eventDate {
                VStack(alignment: .leading, spacing: 0) {
                    Text(event.formatted(.dateTime.weekday(.wide)))
                        .scaledFont(.title, weight: .semibold)
                        .foregroundStyle(Theme.sunflower)
                    Text(event.formatted(.dateTime.day()))
                        .scaledFont(.day, weight: .bold)
                        .foregroundStyle(Theme.bone)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text(event.formatted(.dateTime.month(.wide)))
                        .scaledFont(.title)
                        .foregroundStyle(Theme.bone)
                }
                .accessibilityHidden(true)
            } else {
                Text(save.headline)
                    .scaledFont(fitting: 44, weight: .bold)
                    .tracking(-0.8)
                    .foregroundStyle(Theme.onPhoto)
                    .lineLimit(4)
                    .minimumScaleFactor(34.0 / 44.0)
                    .fixedSize(horizontal: false, vertical: true)
                    .shadow(color: Theme.shade.opacity(0.4), radius: 2, y: 1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.leading, 24)
        .padding(.trailing, 24)
        .padding(.top, insets.top + 56)
        // Clear of the panel below it, as measured.
        .padding(.bottom, insets.bottom + bottomRoom + 16 + (panelHeight > 0 ? panelHeight : Self.assumedPanelHeight) + 12)
    }

    // MARK: The panel

    /// The panel. At an accessibility text size it drops the snippet and scrolls inside 60% of the screen, so the words
    /// never run off it and the text is never capped (SPEC 7c story 11).
    @ViewBuilder
    private func words(_ grade: PhotoGrade) -> some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        if typeSize.isAccessibilitySize {
            ScrollView { panelContent }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
                .containerRelativeFrame(.vertical) { height, _ in height * 0.6 }
                .glassEffect(.regular.tint(Theme.shade.opacity(grade.glassTint)), in: shape)
                .accessibilityIdentifier("today.panel")
        } else {
            panelContent
                .glassEffect(.regular.tint(Theme.shade.opacity(grade.glassTint)), in: shape)
                .accessibilityIdentifier("today.panel")
        }
    }

    private var panelContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Who it's for, small, above everything (SPEC 6a): Sunflower on Plum, Bone on a photo.
            if !save.forWhom.isEmpty {
                Text(save.forWhom)
                    .scaledFont(.meta, weight: .semibold)
                    .foregroundStyle(hasPhoto ? Theme.onPhoto : Theme.sunflower)
                    .shadow(color: Theme.shade.opacity(0.35), radius: 1.5, y: 1)
                    .accessibilityLabel("For \(save.forWhom)")
            }
            // 1. The reason.
            if !save.note.isEmpty {
                Text(save.note)
                    .scaledFont(.body, weight: .semibold)
                    .foregroundStyle(Theme.lid)
                    .shadow(color: Theme.shade.opacity(0.35), radius: 1.5, y: 1)
            }
            // 2. The headline. An undated post with no photo has it large in the open space instead.
            if hasPhoto || dated {
                Text(save.headline)
                    .scaledFont(.headline, weight: .bold)
                    .tracking(-0.6)
                    .foregroundStyle(Theme.onPhoto)
                    .lineLimit(5)
                    .fixedSize(horizontal: false, vertical: true)
                    .shadow(color: Theme.shade.opacity(0.4), radius: 2, y: 1)
            }
            // 3. The date line: a countdown inside 5 days, the date beyond.
            if let line = save.panelDateLine(now: now) {
                Text(line)
                    .scaledFont(.body, weight: .semibold)
                    .foregroundStyle(Theme.onPhoto)
                    .shadow(color: Theme.shade.opacity(0.35), radius: 1.5, y: 1)
            }
            // 4. The snippet, two lines at most, without a date that only repeats the date line.
            if (hasPhoto || dated) && !typeSize.isAccessibilitySize {
                let snippet = save.panelSnippet
                if !snippet.isEmpty {
                    Text(snippet)
                        .scaledFont(.body)
                        .lineSpacing(3)
                        .foregroundStyle(Theme.onPhoto.opacity(0.95))
                        .lineLimit(2)
                        .shadow(color: Theme.shade.opacity(0.35), radius: 1.5, y: 1)
                }
            }
            // 5. The source.
            Text(save.panelSource(now: now))
                .scaledFont(.caption)
                .foregroundStyle(Theme.onPhoto.opacity(0.82))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(
            GeometryReader { g in Color.clear.preference(key: PanelHeightKey.self, value: g.size.height) }
        )
    }
}

/// The panel's measured height, passed up to the card so the photo is framed above it.
private struct PanelHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

extension Save {
    /// The day a dated post is about, leading with the weekday: "Thu, Nov 12 · 5:00 PM", or "Thu, Nov 12" with no time.
    var whenLine: String? {
        guard let event = eventDate else { return nil }
        let day = event.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        guard eventHasTime else { return day }
        return day + " · " + event.formatted(.dateTime.hour().minute())
    }

    /// The date line on Today's panel (SPEC 7c story 2): the countdown inside 5 days ("Today", "Tomorrow", "In 3 days",
    /// with the time if it has one), the date beyond. Nil for a post with no date.
    func panelDateLine(now: Date, calendar: Calendar = .current) -> String? {
        guard let event = eventDate else { return nil }
        return DateLine.countdown(for: event, hasTime: eventHasTime, now: now, calendar: calendar) ?? whenLine
    }

    /// The snippet as the panel shows it: a leading date that only repeats the date line is taken off.
    var panelSnippet: String {
        guard !snippet.isEmpty else { return "" }
        return SnippetText.strippingLeadingDate(snippet, event: eventDate)
    }

    /// The source line (SPEC 7c story 2): the byline without "You," and starting with a capital, like "Your Shoebox email",
    /// "Maple Grove newsletter", "Yesterday, from Safari".
    func panelSource(now: Date) -> String {
        SourceLine.panel(from: byline(now: now))
    }

    /// When a dated post shows, as the rules do it: once now, back 5 days before at 8 AM, then every day until put away.
    /// "Back Nov 7, then every day." Inside the 5 days: "Here every day until you put it away." Short enough for one line
    /// on the smallest phone at the default text size (the first wording was cut off on the App Store pictures).
    /// Today's panel no longer shows it (SPEC 7c story 2); the opened post and Edit do, until their own part of 7c.
    func returnsLine(now: Date, calendar: Calendar = .current) -> String? {
        guard let event = eventDate else { return nil }
        if calendar.isDate(event, inSameDayAs: now) { return "Today." }
        guard event > now else { return nil }
        if let start = SaveActions().reminders(for: event).first, start > now {
            return "Back \(start.formatted(.dateTime.month(.abbreviated).day())), then every day."
        }
        return "Here every day until you put it away."
    }
}

/// The source line of a post's panel.
enum SourceLine {
    /// Drops a leading "You," from a byline and starts it with a capital letter.
    static func panel(from byline: String) -> String {
        var text = byline
        if text.hasPrefix("You, ") { text = String(text.dropFirst(5)) }
        guard let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }
}

/// The snippet shown on a panel.
enum SnippetText {
    /// Takes a date off the front of a snippet when it is the post's own date, because the date line already says it:
    /// "Thu, Nov 12 · 5:00 PM: Picture day..." becomes "Picture day...". A different date stays. Nil event: unchanged.
    static func strippingLeadingDate(_ snippet: String, event: Date?, calendar: Calendar = .current) -> String {
        guard let event else { return snippet }
        guard let regex = leadingDate, !snippet.isEmpty else { return snippet }
        let text = snippet as NSString
        guard let match = regex.firstMatch(in: snippet, range: NSRange(location: 0, length: text.length)) else { return snippet }

        func group(_ i: Int) -> String? {
            let r = match.range(at: i)
            return r.location == NSNotFound ? nil : text.substring(with: r)
        }
        var month: Int?
        var day: Int?
        if let name = group(1), let d = group(2) {
            month = months[String(name.lowercased().prefix(3))]
            day = Int(d)
        } else if let m = group(3), let d = group(4) {
            month = Int(m)
            day = Int(d)
        }
        let c = calendar.dateComponents([.month, .day], from: event)
        guard let month, let day, month == c.month, day == c.day else { return snippet }

        var rest = text.substring(from: match.range.location + match.range.length)
        rest = rest.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        guard let first = rest.first else { return "" }
        return first.uppercased() + rest.dropFirst()
    }

    private static let months: [String: Int] = [
        "jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6,
        "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12,
    ]

    /// At the start: an optional weekday, then "Nov 12", "November 12th" or "11/12", an optional year, an optional time
    /// ("5 PM", "at 5:00 PM"), then the separators that join it to the rest.
    private static let leadingDate: NSRegularExpression? = {
        let weekday = #"(?:(?:mon(?:day)?|tue(?:s(?:day)?)?|wed(?:nesday)?|thu(?:r(?:s(?:day)?)?)?|fri(?:day)?|sat(?:urday)?|sun(?:day)?)\b\.?,?\s+)?"#
        let named = #"(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\b\.?\s+(\d{1,2})(?:st|nd|rd|th)?\b"#
        let numeric = #"(\d{1,2})/(\d{1,2})(?:/\d{2,4})?\b"#
        let year = #"(?:,?\s+\d{4}\b)?"#
        let time = #"(?:\s*(?:,|·|•|-|–|—|at|@)?\s*\d{1,2}(?::\d{2})?\s*(?:am|pm)\b\.?)?"#
        let tail = #"[\s,.:;·•|\-–—]*"#
        let pattern = "^\\s*" + weekday + "(?:" + named + "|" + numeric + ")" + year + time + tail
        return try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }()
}
