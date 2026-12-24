import ShoeboxCore
import SwiftUI
import UIKit

/// One post, full screen. A real saved photo fills the screen. A text-only or email post uses a deliberate
/// typographic layout on the ground, with no empty void above a bottom-pushed panel.
struct PostCard: View {
    let save: Save
    let now: Date
    /// The screen's safe area, because the card itself runs edge to edge.
    var insets: EdgeInsets
    /// Room left at the bottom for the box and the Later / Done buttons.
    var bottomRoom: CGFloat
    var stillWantThis = false
    /// Going through the Shoebox: only looking, so the line leaves out what Later would do.
    var looking = false
    /// Not among the day's posts: the daily limit holds it until its turn.
    var waitsItsTurn = false

    /// A saved photo, a link preview, or a stock picture when pictures are on.
    private var showsPhoto: Bool {
        guard save.imageData != nil else { return false }
        if save.imageSource == "stock" { return Prefs.stockPictures }
        return true
    }

    var body: some View {
        let grade = PhotoCache.grade(id: save.id, data: showsPhoto ? save.imageData : nil)
        ZStack(alignment: showsPhoto ? .bottom : .top) {
            if showsPhoto {
                PostPhoto(id: save.id, data: save.imageData,
                          topClear: insets.top + 64, bottomClear: insets.bottom + bottomRoom + 16 + 220)
                words(grade, onPhoto: true)
                    .padding(.horizontal, 20)
                    .padding(.top, insets.top + 64)
                    .padding(.bottom, insets.bottom + bottomRoom + 16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            } else {
                Theme.ground
                words(grade, onPhoto: false)
                    .padding(.horizontal, 24)
                    .padding(.top, insets.top + 72)
                    .padding(.bottom, insets.bottom + bottomRoom + 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(showsPhoto ? Theme.plumNight : Theme.ground)
    }

    private func words(_ grade: PhotoGrade, onPhoto: Bool) -> some View {
        let ink = onPhoto ? Theme.onPhoto : Theme.ink
        let quiet = onPhoto ? Theme.onPhoto.opacity(0.9) : Theme.quiet
        return VStack(alignment: .leading, spacing: 12) {
            if !save.forWhom.isEmpty {
                PersonTag(name: save.forWhom)
            }
            Text(save.headline)
                .typeRole(.display, weight: .bold)
                .tracking(-0.6)
                .foregroundStyle(ink)
                .lineLimit(5)
                .fixedSize(horizontal: false, vertical: true)
            if save.eventDate != nil, let when = save.whenLine {
                DateChip(text: when)
            }
            if let place = placeLine {
                Label(place, systemImage: "mappin")
                    .typeRole(.body)
                    .foregroundStyle(quiet)
                    .labelStyle(.titleAndIcon)
            }
            if !save.note.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("YOUR NOTE")
                        .typeRole(.caption, weight: .semibold)
                        .foregroundStyle(quiet)
                    Text(save.note)
                        .typeRole(.lead, weight: .semibold)
                        .foregroundStyle(ink)
                }
                .padding(.leading, 12)
                .overlay(alignment: .leading) {
                    Rectangle().fill(Theme.lid).frame(width: 3)
                }
            }
            if !save.snippet.isEmpty {
                Text(save.snippet)
                    .typeRole(.body)
                    .lineSpacing(3)
                    .foregroundStyle(quiet)
                    .lineLimit(4)
            }
            if let back = save.returnsLine(now: now, offersLater: !looking, waitsItsTurn: waitsItsTurn) {
                Label(back, systemImage: "bell")
                    .typeRole(.meta)
                    .foregroundStyle(quiet)
            }
            if stillWantThis {
                Text("Still want this?")
                    .typeRole(.body, weight: .semibold)
                    .foregroundStyle(Theme.accent)
            }
            if showsPhoto { Spacer(minLength: 0) }
        }
        .frame(maxWidth: .infinity, maxHeight: showsPhoto ? nil : .infinity, alignment: .topLeading)
        .padding(onPhoto ? 20 : 0)
        .background {
            if onPhoto {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(.clear)
                    .glassEffect(.regular.tint(Theme.shade.opacity(grade.glassTint)), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    /// A short place from the snippet or body, when the words name one.
    private var placeLine: String? {
        let text = [save.snippet, save.body].joined(separator: " ")
        if let r = text.range(of: #"\b(?:at|in)\s+([A-Z][^.]{2,40})"#, options: .regularExpression) {
            return String(text[r]).replacingOccurrences(of: #"^(at|in)\s+"#, with: "", options: [.regularExpression, .caseInsensitive])
        }
        return nil
    }
}

struct PersonTag: View {
    let name: String
    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(Theme.accent).frame(width: 8, height: 8)
            Text(name.hasPrefix("For ") ? name : "For \(name)")
                .typeRole(.meta, weight: .semibold)
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Theme.card, in: Capsule())
        .accessibilityLabel("For \(name)")
    }
}

struct DateChip: View {
    let text: String
    var body: some View {
        Label(text, systemImage: "calendar")
            .typeRole(.body, weight: .semibold)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Theme.lid.opacity(0.35), in: Capsule())
    }
}

extension Save {
    /// The day a dated post is about, leading with the weekday: "Thu, Nov 12 · 5:00 PM", or "Thu, Nov 12" with no time.
    var whenLine: String? {
        guard let event = eventDate else { return nil }
        let day = event.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        guard eventHasTime else { return day }
        return day + " · " + event.formatted(.dateTime.hour().minute())
    }

    /// When this post comes back and why, in one line, for every post not Done. `offersLater` adds where Later sends an
    /// undated post; going through the Shoebox leaves it out, because looking changes nothing there.
    func returnsLine(now: Date, calendar: Calendar = .current, skips: SkipLog = .shared, offersLater: Bool = true,
                     waitsItsTurn: Bool = false) -> String? {
        guard status != .kept, deletedAt == nil else { return nil }
        let planner = LaterPlanner(calendar: calendar)
        let due = status == .away ? returnDate : nil
        // Its note named the day it was set aside for, on the day it was kept or last put off.
        let because = due.flatMap { due in
            [updatedAt, createdAt].lazy.compactMap { planner.match(words: self.note, now: $0) }
                .first { calendar.isDate($0.date, inSameDayAs: due) }?.reason
        }
        let count = skips.count(id)
        var facts = ReturnWords.Facts(event: eventDate, due: due, because: because, passed: count > 0)
        if offersLater, eventDate == nil {
            let said = planner.match(words: note, now: now)
            facts.ifLater = said?.date ?? Resurface.returnDate(afterSkip: count + 1, now: now, calendar: calendar)
            facts.ifLaterBecause = said?.reason
        }
        guard let line = ReturnWords(calendar: calendar).line(facts, now: now) else { return nil }
        guard line.isEmpty else { return line }
        return waitsItsTurn ? "On Today when its turn comes: the oldest come out first." : "On Today now."
    }

    /// Who this post is for, split into names. Empty when it is personal.
    var peopleNames: [String] {
        forWhom.split(separator: ",").flatMap { $0.split(separator: "&") }
            .map { $0.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: " and ", with: "") }
            .filter { !$0.isEmpty && $0 != "School" }
    }

    var shareText: String {
        var parts = [headline]
        if let when = whenLine { parts.append(when) }
        if !note.isEmpty { parts.append(note) }
        if !snippet.isEmpty { parts.append(snippet) }
        if let url { parts.append(url.absoluteString) }
        return parts.joined(separator: "\n")
    }

    /// The source label used to group the library.
    var sourceGroup: String {
        if origin.localizedCaseInsensitiveContains("newsletter") || origin.localizedCaseInsensitiveContains("email") {
            if let subject = emailSubject, !subject.isEmpty { return subject }
            return origin.replacingOccurrences(of: "via ", with: "").replacingOccurrences(of: "from ", with: "")
        }
        if origin.isEmpty { return "Saved by you" }
        return origin
    }
}
