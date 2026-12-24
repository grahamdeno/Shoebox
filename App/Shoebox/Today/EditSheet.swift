import PhotosUI
import SwiftData
import SwiftUI
import UIKit

/// Change a post, on the post itself (the Keep screen's surface). Everything saves on its own a moment after you stop typing
/// and again the moment you leave, so nothing is lost. Keep is the sure way out: it saves, taps a haptic and
/// the post shows "Saved". Delete is the last word, at the bottom left, within the thumb's reach.
struct EditSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase

    let save: Save
    /// Called once as the screen closes, when anything was changed.
    var onSaved: () -> Void
    /// Delete: the host closes the post and shows Undo.
    var onDelete: () -> Void

    @State private var title: String
    @State private var note: String
    @State private var words: String
    @State private var hasDate: Bool
    @State private var hasTime: Bool
    @State private var date: Date
    @State private var anySaved = false
    @State private var deleted = false
    @State private var pending: Task<Void, Never>?
    /// What each field held when last written, so only what you changed is written. A page preview or a date
    /// read in the background while the screen is open is never overwritten by the screen's older copy.
    @State private var startTitle: String
    @State private var startNote: String
    @State private var startWords: String
    @State private var startHasDate: Bool
    @State private var startHasTime: Bool
    @State private var startDate: Date

    private let hadDate: Bool
    private let dateFloor: Date
    /// When it comes back. Let my words decide keeps where it is now.
    @State private var choice: ReturnChoice = .auto
    @State private var who: String
    @State private var photoItem: PhotosPickerItem?
    @State private var photoData: Data?
    /// Where the post was when Edit opened, so "Let my words decide" puts it back.
    private let startStatus: SaveStatus
    private let startReturn: Date?
    private let startSeen: Date?

    init(save: Save, onSaved: @escaping () -> Void, onDelete: @escaping () -> Void) {
        self.save = save
        self.onSaved = onSaved
        self.onDelete = onDelete
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Clock.now)) ?? Clock.now
        _title = State(initialValue: save.title)
        _note = State(initialValue: save.note)
        _words = State(initialValue: save.body)
        _hasDate = State(initialValue: save.eventDate != nil)
        _hasTime = State(initialValue: save.eventHasTime)
        _date = State(initialValue: save.eventDate ?? tomorrow)
        _startTitle = State(initialValue: save.title)
        _startNote = State(initialValue: save.note)
        _startWords = State(initialValue: save.body)
        _startHasDate = State(initialValue: save.eventDate != nil)
        _startHasTime = State(initialValue: save.eventHasTime)
        _startDate = State(initialValue: save.eventDate ?? tomorrow)
        hadDate = save.eventDate != nil
        startStatus = save.status
        startReturn = save.returnDate
        startSeen = save.seenOn
        dateFloor = Calendar.current.startOfDay(for: min(save.eventDate ?? Clock.now, Clock.now))
        _who = State(initialValue: save.forWhom)
        _photoData = State(initialValue: save.imageData)
    }

    private var people: [String] {
        People.load().people.map(\.name).filter { !$0.isEmpty }
    }

    /// Your own writing can be edited in full. A page's text is the page's, so it is left alone.
    private var editsWords: Bool { save.kind == .note || save.kind == .quote }

    var body: some View {
        WritingSurface(leading: "Close", onLeading: { dismiss() }) {
            PostPhoto(id: save.id, data: photoData, topClear: 100, bottomClear: 330)
        } panel: {
            TextField("Title", text: $title,
                      prompt: Text("Title").foregroundStyle(Theme.onPhoto.opacity(0.45)), axis: .vertical)
                .scaledFont(size: 24, weight: .semibold)
                .foregroundStyle(Theme.onPhoto)
                .lineLimit(1...3)
                .accessibilityIdentifier("edit.title")

            if editsWords {
                SurfaceLine(label: "Words", tint: Theme.onPhoto) {
                    TextField("Words", text: $words,
                              prompt: Text("What you wrote").foregroundStyle(Theme.onPhoto.opacity(0.4)), axis: .vertical)
                        .lineLimit(1...6)
                }
            }

            SurfaceLine(label: "Why") {
                TextField("Why", text: $note,
                          prompt: Text("Optional. Before the trip").foregroundStyle(Theme.onPhoto.opacity(0.4)))
            }

            SurfaceLine(label: "Date", tint: Theme.onPhoto) {
                dateRow
            }

            whenChips
            whoChips
            photoRow

            HStack {
                Button(action: delete) {
                    Text("Delete")
                        .scaledFont(size: 17, weight: .medium)
                        .foregroundStyle(Theme.brick)
                        .frame(minHeight: Metrics.touchMin)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer(minLength: 0)
                SurfaceKeep(text: "Done", action: keep)
            }
        }
        .onChange(of: photoItem) { _, item in
            Task {
                guard let data = try? await item?.loadTransferable(type: Data.self) else { return }
                photoData = data
                save.imageData = data
                save.imageSource = "photo"
                save.updatedAt = Clock.now
                try? context.save()
                anySaved = true
            }
        }
        .presentationDetents([.large])
        .presentationBackground(Theme.plumNight)
        .onChange(of: title) { _, _ in changed() }
        .onChange(of: note) { _, _ in changed() }
        .onChange(of: words) { _, _ in changed() }
        .onChange(of: hasDate) { _, _ in changed() }
        .onChange(of: hasTime) { _, _ in changed() }
        .onChange(of: date) { _, _ in changed() }
        .onChange(of: phase) { _, p in if p != .active { commit() } }
        .onDisappear {
            pending?.cancel()
            commit()
            if anySaved && !deleted { onSaved() }
        }
    }

    private var dateRow: some View {
        VStack(alignment: .leading, spacing: 2) {
            if hasDate {
                DatePicker("", selection: $date, in: dateFloor..., displayedComponents: hasTime ? [.date, .hourAndMinute] : [.date])
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    .tint(Theme.sunflower)
                HStack(spacing: 8) {
                    pill(hasTime ? "No time" : "Add a time") { hasTime.toggle() }
                    pill("Clear date") { hasDate = false; hasTime = false }
                }
            } else {
                pill("Add a date") { hasDate = true }
            }
        }
    }

    private var whenChips: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("When")
                .scaledFont(size: 15)
                .foregroundStyle(Theme.onPhoto.opacity(0.6))
            HStack(spacing: 8) {
                pill("Today", on: save.status == .today && choice == .auto) { setWhen(.today) }
                pill("Tomorrow", on: choice == .tomorrow) { setWhen(.tomorrow) }
                pill("Next week", on: choice == .nextWeek) { setWhen(.nextWeek) }
                pill("Put away", on: save.status == .kept) { setWhen(.kept) }
            }
            if let back = save.returnsLine(now: Clock.now) {
                Text(back)
                    .scaledFont(size: 15)
                    .foregroundStyle(Theme.onPhoto.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("edit.returns")
            }
        }
        .padding(.top, 8)
    }

    private var whoChips: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("For")
                .scaledFont(size: 15)
                .foregroundStyle(Theme.onPhoto.opacity(0.6))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(people, id: \.self) { name in
                        pill(name, on: who == name) {
                            who = who == name ? "" : name
                            save.forWhom = who
                            save.updatedAt = Clock.now
                            try? context.save()
                            anySaved = true
                        }
                    }
                    pill("You", on: who.isEmpty) {
                        who = ""
                        save.forWhom = ""
                        save.updatedAt = Clock.now
                        try? context.save()
                        anySaved = true
                    }
                }
            }
        }
    }

    private var photoRow: some View {
        HStack(spacing: 8) {
            PhotosPicker(selection: $photoItem, matching: .images) {
                Text(photoData == nil ? "Add a photo" : "Swap photo")
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.onPhoto)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Theme.onPhoto.opacity(0.12), in: Capsule())
            }
            if photoData != nil {
                Button {
                    photoData = nil
                    photoItem = nil
                    save.imageData = nil
                    save.imageSource = nil
                    save.updatedAt = Clock.now
                    try? context.save()
                    anySaved = true
                } label: {
                    Text("Clear photo")
                        .scaledFont(size: 15, weight: .semibold)
                        .foregroundStyle(Theme.onPhoto)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Theme.onPhoto.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 4)
    }

    private func pill(_ text: String, on: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(on ? Theme.lidInk : Theme.onPhoto)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(on ? Theme.sunflower : Theme.onPhoto.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func setWhen(_ place: SaveStatus) {
        let now = Clock.now
        switch place {
        case .today:
            choice = .auto
            save.status = .today
            save.returnDate = nil
            save.seenOn = nil
        case .away:
            break
        case .kept:
            choice = .auto
            SaveActions().done(save, now: now)
        }
        save.updatedAt = now
        try? context.save()
        anySaved = true
    }

    private func setWhen(_ c: ReturnChoice) {
        // A date just changed on screen counts now, not a second later.
        commit()
        let now = Clock.now
        // Held to the day the post is about: no choice stays lit, and the line under them says when it is back.
        choice = c.start(now: now, about: save.eventDate) == c.start(now: now) ? c : .auto
        applyWhen(c)
    }

    // MARK: When it comes back

    /// A day you chose: the post waits in the Shoebox until that morning, then comes out on Today. Its date, if it
    /// has one, is kept, and it never waits past that date. "Let my words decide" puts it back where it was.
    private func applyWhen(_ c: ReturnChoice) {
        guard !deleted, save.deletedAt == nil, save.modelContext != nil else { return }
        let now = Clock.now
        if let start = c.start(now: now, about: save.eventDate) {
            save.status = start > now ? .away : .today
            save.returnDate = start > now ? start : nil
            save.seenOn = nil
        } else {
            save.status = startStatus
            save.returnDate = startReturn
            save.seenOn = startSeen
        }
        save.updatedAt = now
        try? context.save()
        anySaved = true
    }

    // MARK: Saving

    /// Something changed: save it a moment after typing stops.
    private func changed() {
        pending?.cancel()
        pending = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { commit() }
        }
    }

    /// Writes what is on screen into the post, only if it differs. Returns true when something was written.
    @discardableResult
    private func commit() -> Bool {
        guard !deleted, save.deletedAt == nil, save.modelContext != nil else { return false }
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let n = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let w = words.trimmingCharacters(in: .whitespacesAndNewlines)
        var wrote = false
        var textChanged = false

        if title != startTitle { save.title = t; startTitle = title; wrote = true; textChanged = true }
        if note != startNote { save.note = n; startNote = note; wrote = true; textChanged = true }
        if editsWords, words != startWords { save.body = w; startWords = words; wrote = true; textChanged = true }

        let dateEdited = hasDate != startHasDate || hasTime != startHasTime || (hasDate && date != startDate)
        if dateEdited {
            let newHasTime = hasDate && hasTime
            save.eventDate = hasDate ? (newHasTime ? date : Calendar.current.startOfDay(for: date)) : nil
            save.eventHasTime = newHasTime
            if !hasDate { save.otherDatesRaw = "" }
            startHasDate = hasDate; startHasTime = hasTime; startDate = date
            comeBackBeforeTheDate()
            wrote = true
        } else if textChanged, !hadDate, !hasDate, save.eventDate == nil, DateReader.apply(to: save, asOf: Clock.now) {
            // New words that name a date still ahead, and you did not clear one: read it, as when a post is kept.
            let e = save.eventDate ?? date
            startHasDate = true; startHasTime = save.eventHasTime; startDate = e
            hasDate = true; hasTime = save.eventHasTime; date = e
            comeBackBeforeTheDate()
        }

        guard wrote else { return false }
        save.updatedAt = Clock.now
        try? context.save()
        anySaved = true
        return true
    }

    /// A post that is waiting comes back before its date.
    private func comeBackBeforeTheDate() {
        guard let event = save.eventDate, save.status == .away, let due = save.returnDate else { return }
        let now = Clock.now
        if let first = SaveActions().reminders(for: event).first(where: { $0 > now }), first < due {
            save.returnDate = first
        }
    }

    /// The sure way out: saved, a tap you can feel, and the post says "Saved".
    private func keep() {
        guard !deleted else { return }
        pending?.cancel()
        commit()
        anySaved = true
        dismiss()
    }

    private func delete() {
        // Once only: a second tap would take its Undo copy after the delete, and Undo would do nothing.
        guard !deleted else { return }
        pending?.cancel()
        deleted = true
        onDelete()
        dismiss()
    }
}
