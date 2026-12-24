import SwiftData
import ShoeboxCore
import SwiftUI
import UIKit

/// The library: Today, Later, Done, All saved. Search looks at title, note, snippet, body, URL, date, child and source.
struct BoxView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Save.createdAt) private var all: [Save]
    @State private var search = ""
    @State private var tab: LibraryTab = .allSaved
    @State private var person = "All"
    @State private var opened: OpenedPost?
    @State private var toast: Toast?

    let planner: LaterPlanner
    var pull: BoxPull?
    var otherPostOpen = false
    var onClose: () -> Void = {}
    var onBringBack: (Save) -> Void
    var onBrowse: () -> Void = {}
    var onSettings: () -> Void = {}
    var onHandOff: (Toast) -> Void = { _ in }
    var pullGesture: AnyGesture<Void> = AnyGesture(DragGesture(minimumDistance: 100_000).map { _ in () })

    private let rules = TodayRules()
    private let actions = SaveActions()
    private var now: Date { Clock.now }

    private var live: [Save] { all.filter { $0.deletedAt == nil } }

    /// The same count as the lid, and Done beside it, so the two always agree.
    private var countLine: String {
        let open = rules.library(live, now: now).count
        let done = live.count - open
        return done > 0 ? "\(open) kept, \(done) done" : "\(open) kept"
    }

    private var people: [String] {
        var names: [String] = []
        var seen = Set<String>()
        for s in live {
            for n in s.peopleNames where seen.insert(n).inserted { names.append(n) }
        }
        return names
    }

    private func place(_ s: Save) -> PostPlace? {
        LibraryState.place(status: s.status.rawValue, onToday: rules.isOnToday(s, now: now), deleted: s.deletedAt != nil)
    }

    private func matches(_ s: Save) -> Bool {
        let q = search.trimmingCharacters(in: .whitespaces)
        if person != "All" {
            let hit = s.peopleNames.contains(person) || s.forWhom.localizedCaseInsensitiveContains(person)
            if !hit { return false }
        }
        guard !q.isEmpty else { return true }
        let date = s.eventDate.map { $0.formatted(.dateTime.month(.abbreviated).day().year()) } ?? ""
        let fields = [s.title, s.headline, s.note, s.snippet, s.body, s.urlString ?? "", date, s.forWhom, s.origin, s.sourceGroup, s.emailSubject ?? ""]
        return fields.contains { $0.localizedCaseInsensitiveContains(q) }
    }

    private var shown: [Save] {
        live.filter { s in
            guard let p = place(s) else { return false }
            return LibraryState.matches(tab: tab, place: p) && matches(s)
        }
    }

    private var groups: [(String, [Save])] {
        var order: [String] = []
        var map: [String: [Save]] = [:]
        for s in shown.sorted(by: { ($0.eventDate ?? $0.createdAt) < ($1.eventDate ?? $1.createdAt) }) {
            let key = s.sourceGroup
            if map[key] == nil { order.append(key) }
            map[key, default: []].append(s)
        }
        return order.map { ($0, map[$0] ?? []) }
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Button("Today") { onClose() }
                        .typeRole(.body, weight: .semibold)
                        .frame(minHeight: Metrics.touchMin)
                        .contentShape(Rectangle())
                    Spacer()
                    Button("Settings") { onSettings() }
                        .typeRole(.body)
                        .frame(minHeight: Metrics.touchMin)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .simultaneousGesture(pullGesture)

                HStack(alignment: .firstTextBaseline) {
                    Text("Shoebox")
                        .typeRole(.display, weight: .semibold)
                        .foregroundStyle(Theme.ink)
                        // One word: at the largest text sizes it shrinks rather than breaking.
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .layoutPriority(1)
                    Spacer()
                    Text(countLine)
                        .typeRole(.meta)
                        .foregroundStyle(Theme.quiet)
                }
                .padding(.horizontal, 20)

                Picker("Library", selection: $tab) {
                    ForEach(LibraryTab.allCases, id: \.self) { t in
                        Text(t.title).tag(t)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        personChip("All")
                        ForEach(people, id: \.self) { personChip($0) }
                    }
                    .padding(.horizontal, 20)
                }

                List {
                    // First, not last: the one way to see the whole Shoebox a post at a time.
                    if tab != .done, search.isEmpty, person == "All", !rules.library(live, now: now).isEmpty {
                        Button(action: onBrowse) {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Go through your Shoebox")
                                        .typeRole(.body, weight: .semibold)
                                        .foregroundStyle(Theme.lidInk)
                                    Text("One post at a time. Looking changes nothing.")
                                        .typeRole(.meta)
                                        .foregroundStyle(Theme.lidInk.opacity(0.8))
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(Theme.lidInk)
                                    .accessibilityHidden(true)
                            }
                            .padding(14)
                            .background(Theme.sunflower, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("box.goThrough")
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                    if shown.isEmpty {
                        Text(search.isEmpty ? "Nothing here yet." : "Nothing found.")
                            .foregroundStyle(Theme.quiet)
                            .listRowBackground(Color.clear)
                    }
                    ForEach(groups, id: \.0) { title, rows in
                        Section {
                            ForEach(rows, id: \.id) { s in
                                row(s)
                                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                        Button(role: .destructive) {
                                            perform(on: s) { actions.letGo($0, now: now); return "Deleted" }
                                        } label: { Text("Delete") }
                                        .tint(Theme.brick)
                                    }
                            }
                        } header: {
                            HStack {
                                Text(title.uppercased())
                                Spacer()
                                Text("\(rows.count) \(rows.count == 1 ? "item" : "items")")
                            }
                            .typeRole(.caption, weight: .semibold)
                            .foregroundStyle(Theme.quiet)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.ground)
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .safeAreaPadding(.bottom, 72)
            }
            .background(Theme.ground)
            .searchable(text: $search, prompt: "Search dates, kids, schools, or links")
            .navigationBarHidden(true)
        }
        .overlay(alignment: .bottomTrailing) {
            if let toast {
                UndoPill(text: toast.text) {
                    toast.undo?()
                    self.toast = nil
                }
                .padding(16)
            }
        }
        .fullScreenCover(item: $opened) { item in
            let save = item.save
            OpenedView(
                save: save,
                onClose: { opened = nil },
                onNotNow: { opened = nil; perform(on: save) { actions.next($0, planner: planner, now: now) } },
                onPutAway: { opened = nil; perform(on: save) { actions.done($0, now: now); return "Done" } },
                onBringBack: { opened = nil; onBringBack(save) },
                onDelete: { opened = nil; perform(on: save) { actions.letGo($0, now: now); return "Deleted" } }
            )
        }
        .onChange(of: pull?.closedTick ?? 0) { _, _ in
            if let toast { onHandOff(toast); self.toast = nil }
        }
    }

    private func personChip(_ name: String) -> some View {
        Button { person = name } label: {
            HStack(spacing: 6) {
                if name != "All" { Circle().fill(Theme.accent).frame(width: 8, height: 8) }
                Text(name).typeRole(.meta, weight: .semibold)
            }
            .foregroundStyle(person == name ? Theme.lidInk : Theme.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(person == name ? Theme.sunflower : Theme.card, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func row(_ s: Save) -> some View {
        Button { if opened == nil, !otherPostOpen { opened = OpenedPost(save: s) } } label: {
            HStack(spacing: 12) {
                if let day = s.eventDate {
                    VStack(spacing: 0) {
                        Text(day.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                            .typeRole(.caption, weight: .semibold)
                            .foregroundStyle(Theme.quiet)
                        Text(day.formatted(.dateTime.day()))
                            .typeRole(.title, weight: .medium)
                            .foregroundStyle(Theme.ink)
                    }
                    .frame(width: 40)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(s.listTitle.isEmpty ? s.headline : s.listTitle)
                        .typeRole(.body, weight: .semibold)
                        .foregroundStyle(Theme.ink)
                    HStack {
                        if !s.forWhom.isEmpty { PersonTag(name: s.forWhom) }
                        Text(s.whenLine ?? s.byline(now: now))
                            .typeRole(.meta)
                            .foregroundStyle(Theme.quiet)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(Theme.quiet)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
        .listRowBackground(Theme.sheet)
    }

    private func perform(on save: Save, _ change: (Save) -> String) {
        let snapshot = SaveSnapshot(save)
        let text = change(save)
        try? context.save()
        toast = Toast(text: text, undo: { snapshot.restore(save); try? context.save() })
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(5))
            if toast?.text == text { toast = nil }
        }
    }
}
