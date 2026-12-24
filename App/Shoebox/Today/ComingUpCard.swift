import SwiftUI

/// The opening Today card: upcoming dated posts, filterable by person, with Calendar and Share on each row.
struct ComingUpCard: View {
    let posts: [Save]
    let now: Date
    var insets: EdgeInsets
    var bottomRoom: CGFloat
    var remaining: Int
    var onOpen: (Save) -> Void
    var onCalendar: (Save) -> Void
    var onNext: () -> Void = {}

    @State private var filter = "All"

    private var people: [String] {
        var names: [String] = []
        var seen = Set<String>()
        for s in posts {
            for n in s.peopleNames where seen.insert(n).inserted { names.append(n) }
        }
        if posts.contains(where: { $0.forWhom.isEmpty }) { names.append("You") }
        return names
    }

    private var shown: [Save] {
        posts.filter { s in
            if filter == "All" { return true }
            if filter == "You" { return s.forWhom.isEmpty }
            return s.peopleNames.contains(filter) || s.forWhom.localizedCaseInsensitiveContains(filter)
        }
        .sorted { ($0.eventDate ?? .distantFuture) < ($1.eventDate ?? .distantFuture) }
    }

    private var groups: [(String, String, [Save])] {
        let cal = Calendar.current
        var order: [String] = []
        var map: [String: [Save]] = [:]
        for s in shown {
            guard let day = s.eventDate else { continue }
            let key = TodayRules().dayKey(day)
            if map[key] == nil { order.append(key) }
            map[key, default: []].append(s)
        }
        return order.compactMap { key in
            guard let rows = map[key], let day = rows.first?.eventDate else { return nil }
            let title = day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
            let days = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: day)).day ?? 0
            let cue: String
            if days <= 0 { cue = "Today" }
            else if days == 1 { cue = "Tomorrow" }
            else if days < 7 { cue = "In \(days) days" }
            else { cue = "Next week" }
            return (title, cue, rows)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Coming up")
                .typeRole(.display, weight: .bold)
                .foregroundStyle(Theme.ink)
            Text(now.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                .typeRole(.body)
                .foregroundStyle(Theme.quiet)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip("All")
                    ForEach(people, id: \.self) { chip($0) }
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(groups, id: \.0) { title, cue, rows in
                        HStack {
                            Text(title)
                                .typeRole(.body, weight: .semibold)
                                .foregroundStyle(Theme.ink)
                            Spacer()
                            Text(cue)
                                .typeRole(.meta)
                                .foregroundStyle(Theme.quiet)
                        }
                        ForEach(rows, id: \.id) { row($0) }
                    }
                }
                .padding(.bottom, 20)
            }
            .scrollIndicators(.visible)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [Theme.ground.opacity(0), Theme.ground],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 28)
                    .allowsHitTesting(false)
            }
            Button(action: onNext) {
                Text(remaining > 0 ? "See \(remaining) more in Today" : "See Today")
                    .typeRole(.body, weight: .semibold)
                    .foregroundStyle(Theme.lidInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Theme.sunflower, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("today.comingUp.next")
        }
        .padding(.horizontal, 20)
        .padding(.top, insets.top + 56)
        .padding(.bottom, insets.bottom + bottomRoom)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.ground)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("today.comingUp")
    }

    private func chip(_ name: String) -> some View {
        Button { filter = name } label: {
            HStack(spacing: 6) {
                if name != "All" {
                    Circle().fill(name == "You" ? Theme.quiet : Theme.accent).frame(width: 8, height: 8)
                }
                Text(name)
                    .typeRole(.meta, weight: .semibold)
            }
            .foregroundStyle(filter == name ? Theme.lidInk : Theme.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(filter == name ? Theme.sunflower : Theme.card, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(filter == name ? .isSelected : [])
    }

    private func row(_ s: Save) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Button { onOpen(s) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        if !s.forWhom.isEmpty {
                            PersonTag(name: s.forWhom)
                        }
                        if let when = s.whenLine {
                            Text(when.components(separatedBy: " · ").last ?? when)
                                .typeRole(.meta)
                                .foregroundStyle(Theme.quiet)
                        }
                    }
                    Text(s.headline)
                        .typeRole(.lead, weight: .semibold)
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                    if !s.note.isEmpty {
                        Text(s.note)
                            .typeRole(.meta)
                            .foregroundStyle(Theme.quiet)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            Button { onCalendar(s) } label: {
                Image(systemName: "calendar.badge.plus")
                    .typeRole(.body, weight: .semibold)
                    .foregroundStyle(Theme.ink)
                    .frame(width: Metrics.touchMin, height: Metrics.touchMin)
                    .background(Theme.card, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add to Calendar")
            ShareLink(item: s.shareText) {
                Image(systemName: "square.and.arrow.up")
                    .typeRole(.body, weight: .semibold)
                    .foregroundStyle(Theme.ink)
                    .frame(width: Metrics.touchMin, height: Metrics.touchMin)
                    .background(Theme.card, in: Circle())
            }
            .accessibilityLabel("Share")
        }
        .padding(12)
        .background(Theme.sheet, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
