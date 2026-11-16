import SwiftUI
import UIKit
import WidgetKit

/// Shoebox's widgets: today's first post and how many came out, on the Home Screen and the Lock Screen.
/// They read the snapshot the app writes (`WidgetSnapshot`); a tap opens Today. The post's words are marked private,
/// so a locked phone that hides private data shows them redacted.
@main
struct ShoeboxWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
    }
}

struct TodayEntry: TimelineEntry {
    let date: Date
    let day: WidgetSnapshot.Day?
    let colors: String
    /// Nothing written yet: Shoebox has not been opened since the widget was added.
    let empty: Bool

    static let sample = TodayEntry(
        date: .now,
        day: WidgetSnapshot.Day(start: .now, count: 4, headline: "Field trip form due Friday", why: "Sign before the bus leaves",
                                when: "Friday, Nov 20", post: nil),
        colors: "pistachio", empty: false)
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(context.isPreview ? .sample : entries(now: .now).first ?? .sample)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let list = entries(now: .now)
        let after = Calendar.current.date(byAdding: .day, value: 1, to: list.last?.date ?? .now) ?? .now
        completion(Timeline(entries: list, policy: .after(after)))
    }

    /// Today now, then each following day from its start.
    private func entries(now: Date) -> [TodayEntry] {
        guard let snap = WidgetSnapshot.read() else {
            return [TodayEntry(date: now, day: nil, colors: "pistachio", empty: true)]
        }
        let cal = Calendar.current
        var out: [TodayEntry] = []
        for day in snap.days {
            if cal.isDate(day.start, inSameDayAs: now) {
                out.append(TodayEntry(date: now, day: day, colors: snap.colors, empty: false))
            } else if day.start > now {
                out.append(TodayEntry(date: day.start, day: day, colors: snap.colors, empty: false))
            }
        }
        if out.isEmpty { out.append(TodayEntry(date: now, day: nil, colors: snap.colors, empty: true)) }
        return out
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshot.kind, provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
        }
        .configurationDisplayName("Today")
        .description("Your first post today and how many came out of the box.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline, .accessoryCircular])
        .contentMarginsDisabled()
    }
}

// MARK: Colors (SPEC 5.1)

private enum Ink {
    static func hex(_ v: UInt32) -> Color {
        Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
    static let plum = hex(0x3B2240)
    static let graphite = hex(0x23262B)
    static let bone = hex(0xF1E9D8)
    static let sunflower = hex(0xF9C93A)
    static let lip = hex(0xD4A21E)
    static let shade = hex(0x1A1020)

    static func ground(_ colors: String) -> Color { colors == "stone" ? graphite : plum }
}

// MARK: Views

struct TodayWidgetView: View {
    let entry: TodayEntry
    @Environment(\.widgetFamily) private var family

    private var count: Int { entry.day?.count ?? 0 }
    private var countLine: String {
        if entry.empty { return "Open Shoebox" }
        return count == 0 ? "Today is clear" : (count == 1 ? "1 today" : "\(count) today")
    }

    var body: some View {
        content
            .widgetURL(ShoeboxLink.today.url)
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryInline:
            Text(entry.empty || count == 0 ? "Shoebox: \(countLine.lowercased())" : "Shoebox: \(countLine)")
                .containerBackground(.clear, for: .widget)
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Text(entry.empty ? "–" : "\(count)").font(.title2.weight(.semibold))
                    Text("today").font(.caption2)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Shoebox, \(countLine)")
            .containerBackground(.clear, for: .widget)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text("Shoebox · \(countLine)").font(.caption.weight(.semibold))
                if let headline = entry.day?.headline {
                    Text(headline).font(.headline).lineLimit(2).privacySensitive()
                } else {
                    Text(entry.empty ? "Keep something to start." : "Nothing more today.").font(.caption)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(.clear, for: .widget)
        case .systemMedium:
            card(medium: true)
        default:
            card(medium: false)
        }
    }

    /// The Home Screen card: the post's picture (or Plum lit warm), its words on the lower part, and the lid.
    private func card(medium: Bool) -> some View {
        ZStack(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 4) {
                Spacer(minLength: 0)
                Text(countLine.uppercased())
                    .font(.caption2.weight(.semibold))
                    .tracking(0.6)
                    .foregroundStyle(Ink.bone.opacity(0.8))
                if let day = entry.day, let headline = day.headline {
                    if let when = day.when {
                        Text(when).font(.caption.weight(.semibold)).foregroundStyle(Ink.sunflower).lineLimit(1)
                    }
                    Text(headline)
                        .font(medium ? .headline : .subheadline.weight(.semibold))
                        .foregroundStyle(Ink.bone)
                        .lineLimit(medium ? 2 : 3)
                        .privacySensitive()
                    if medium, let why = day.why {
                        Text(why).font(.caption).foregroundStyle(Ink.sunflower).lineLimit(1).privacySensitive()
                    }
                } else {
                    Text(entry.empty ? "Keep something. It comes back to you." : "Nothing more today.")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Ink.bone)
                        .lineLimit(3)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 22)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)

            if medium && !entry.empty {
                Link(destination: ShoeboxLink.new.url) {
                    Text("Keep something")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Ink.bone)
                }
                .padding(.trailing, 14)
                .padding(.top, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            }

            lid
        }
        .containerBackground(for: .widget) { background }
        .accessibilityElement(children: .combine)
    }

    /// The Sunflower lid along the bottom edge, as on Today.
    private var lid: some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(Ink.sunflower)
            .overlay(alignment: .bottom) { Rectangle().fill(Ink.lip).frame(height: 1.5) }
            .frame(height: 8)
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
            .rotationEffect(.degrees(-1), anchor: .leading)
            .shadow(color: Ink.shade.opacity(0.35), radius: 3, y: 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var background: some View {
        let ground = Ink.ground(entry.colors)
        if let day = entry.day, day.hasPhoto, let post = day.post, let url = WidgetSnapshot.photoURL(for: post),
           let image = UIImage(contentsOfFile: url.path) {
            ZStack {
                ground
                Image(uiImage: image).resizable().scaledToFill()
                LinearGradient(colors: [Ink.shade.opacity(0), Ink.shade.opacity(0.75)], startPoint: .center, endPoint: .bottom)
            }
        } else {
            ZStack {
                ground
                RadialGradient(colors: [Ink.sunflower.opacity(0.28), .clear], center: .topTrailing, startRadius: 4, endRadius: 220)
            }
        }
    }
}
