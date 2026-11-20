import SwiftUI
import UIKit

/// One post, full screen: its picture fills the screen and the words sit on Liquid Glass near the bottom.
/// A post with no picture gets Plum lit warm from the top corner so the glass still has something to sit on.
struct PostCard: View {
    let save: Save
    let now: Date
    /// The screen's safe area, because the card itself runs edge to edge.
    var insets: EdgeInsets
    /// Room left at the bottom for the box.
    var bottomRoom: CGFloat

    var body: some View {
        let grade = PhotoCache.grade(id: save.id, data: save.imageData)
        ZStack(alignment: .bottom) {
            // The subject sits in the clear space above the words, below the top buttons.
            PostPhoto(id: save.id, data: save.imageData,
                      topClear: insets.top + 64, bottomClear: insets.bottom + bottomRoom + 16 + 270)
            words(grade)
                .padding(.horizontal, 12)
                .padding(.bottom, insets.bottom + bottomRoom + 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.plumNight)
        .environment(\.colorScheme, .dark)
    }

    private func words(_ grade: PhotoGrade) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // Who it's for, small, above everything (SPEC 6a): Sunflower on Plum, Bone on a photo.
            if !save.forWhom.isEmpty {
                Text(save.forWhom)
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(save.imageData == nil ? Theme.sunflower : Theme.onPhoto)
                    .shadow(color: Theme.shade.opacity(0.35), radius: 1.5, y: 1)
                    .accessibilityLabel("For \(save.forWhom)")
            }
            if !save.note.isEmpty {
                Text(save.note)
                    .scaledFont(size: 17, weight: .semibold)
                    .foregroundStyle(Theme.lid)
                    .shadow(color: Theme.shade.opacity(0.35), radius: 1.5, y: 1)
            }
            Text(save.headline)
                .scaledFont(size: save.imageData == nil ? 34 : 30, weight: .bold)
                .tracking(-0.6)
                .foregroundStyle(Theme.onPhoto)
                .lineLimit(5)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
                .shadow(color: Theme.shade.opacity(0.4), radius: 2, y: 1)
            if !save.snippet.isEmpty {
                Text(save.snippet)
                    .scaledFont(size: 17)
                    .lineSpacing(3)
                    .foregroundStyle(Theme.onPhoto.opacity(0.95))
                    .lineLimit(3)
                    .shadow(color: Theme.shade.opacity(0.35), radius: 1.5, y: 1)
            }
            if save.eventDate != nil, let when = save.whenLine {
                // The day leads, in the post's own words color, because it is what a parent needs most (GD-8).
                VStack(alignment: .leading, spacing: 2) {
                    Text(when)
                        .scaledFont(size: 17, weight: .semibold)
                        .foregroundStyle(Theme.onPhoto)
                    if let back = save.returnsLine(now: now) {
                        Text(back)
                            .scaledFont(size: 15)
                            .foregroundStyle(Theme.onPhoto.opacity(0.9))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .shadow(color: Theme.shade.opacity(0.35), radius: 1.5, y: 1)
            }
            Text(save.byline(now: now))
                .scaledFont(size: 13)
                .foregroundStyle(Theme.onPhoto.opacity(0.82))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .glassEffect(.regular.tint(Theme.shade.opacity(grade.glassTint)), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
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

    /// When a dated post shows, as the rules do it: once now, back 5 days before at 8 AM, then every day until put away.
    /// "Back Nov 7, then every day." Inside the 5 days: "Here every day until you put it away." Short enough for one line
    /// on the smallest phone at the default text size (the first wording was cut off on the App Store pictures).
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
