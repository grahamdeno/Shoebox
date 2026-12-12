import PhotosUI
import SwiftData
import SwiftUI
import UIKit

/// Change a post, on the post itself (the Keep screen's surface). Everything saves on its own a moment after you stop typing
/// and again the moment you leave, so nothing is lost. Done is the one way out (SPEC 7c story 7): it saves, and the
/// word "Saved" sits under it. Change photo is at the bottom left of the panel; Delete is the last word, under it.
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
    /// "Saved" shows under Done once something is written; empty before that.
    @State private var status = ""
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
    @State private var showReturn = false
    @State private var editingDate = false
    /// Changes when the photo does, so the ground redraws.
    @State private var photoID: UUID
    @State private var showPhotos = false
    @State private var showCamera = false
    @State private var photoItem: PhotosPickerItem?
    /// Where the post was when Edit opened, so "Let my words decide" puts it back.
    private let startStatus: SaveStatus
    private let startReturn: Date?
    private let startSeen: Date?

    init(save: Save, onSaved: @escaping () -> Void, onDelete: @escaping () -> Void) {
        self.save = save
        self.onSaved = onSaved
        self.onDelete = onDelete
        _photoID = State(initialValue: save.id)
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
    }

    /// Your own writing can be edited in full. A page's text is the page's, so it is left alone.
    private var editsWords: Bool { save.kind == .note || save.kind == .quote }

    var body: some View {
        WritingSurface(leading: nil, onLeading: {}) {
            PostPhoto(id: photoID, data: save.imageData, topClear: 100, bottomClear: 330)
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

            SurfaceLine(label: WritingWords.isOn, tint: Theme.onPhoto) {
                dateRow
            }

            // Bring it back on a day you choose, for a post you already have (GD-7).
            SurfaceWhen(text: whenText) { showReturn = true }

            HStack(alignment: .top, spacing: 18) {
                changePhoto
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 4) {
                    SurfaceKeep(text: WritingWords.done, identifier: "edit.done", action: done)
                    Text(status)
                        .scaledFont(size: 13, weight: .semibold)
                        .foregroundStyle(Theme.sunflower)
                        .opacity(status.isEmpty ? 0 : 1)
                        .accessibilityIdentifier("edit.saved")
                }
            }
        } footer: {
            // The quiet last word, soft and under the panel, away from Done. The host shows Undo.
            HStack {
                Button(action: delete) { SurfaceWord(text: "Delete", quiet: true).frame(minHeight: Metrics.touchMin) }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("edit.delete")
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 4)
        }
        .sheet(isPresented: $showReturn) {
            ReturnSheet(choice: $choice, current: currentChoice, event: eventForChoices, eventHasTime: hasTime)
                .presentationDetents([.height(460)])
        }
        .onChange(of: choice) { _, c in applyWhen(c) }
        .presentationDetents([.large])
        .presentationBackground(Theme.plumNight)
        .photosPicker(isPresented: $showPhotos, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            Task {
                guard let data = try? await item?.loadTransferable(type: Data.self) else { return }
                setPhoto(data)
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            SystemCamera { data in setPhoto(data) }
                .ignoresSafeArea()
        }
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

    // MARK: Change photo

    private var hasPhoto: Bool { save.imageData != nil }

    /// Bottom left of the panel: a quiet word that opens Photo Library, Take Photo, Remove photo (SPEC 7c story 7).
    private var changePhoto: some View {
        Menu {
            Button("Photo Library") { showPhotos = true }
            if SystemCamera.isAvailable {
                Button("Take Photo") { showCamera = true }
            }
            if hasPhoto {
                Button("Remove photo", role: .destructive) { removePhoto() }
            }
        } label: {
            SurfaceWord(text: WritingWords.changePhoto).frame(minHeight: Metrics.touchMin)
        }
        .accessibilityIdentifier("edit.photo")
    }

    private func setPhoto(_ data: Data) {
        guard !deleted, save.deletedAt == nil, save.modelContext != nil else { return }
        save.imageData = Relay.thumbnail(data, maxWidth: 1600) ?? data
        save.imageURL = nil
        save.enrichedAt = Clock.now
        wrotePhoto()
    }

    private func removePhoto() {
        guard !deleted, save.deletedAt == nil, save.modelContext != nil else { return }
        save.imageData = nil
        save.imageURL = nil
        wrotePhoto()
    }

    private func wrotePhoto() {
        photoID = UUID()
        save.updatedAt = Clock.now
        try? context.save()
        anySaved = true
        status = "Saved"
    }

    // MARK: It's on

    /// "Sat, Nov 28 · 5:00 PM" as the value; a tap opens the date and time to change, and Clear date takes it off.
    private var dateRow: some View {
        VStack(alignment: .leading, spacing: 2) {
            if hasDate {
                Button { withAnimation(.snappy) { editingDate.toggle() } } label: {
                    Text(ReturnLine.isOn(date, hasTime: hasTime))
                        .frame(maxWidth: .infinity, minHeight: Metrics.touchMin, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(WritingWords.isOn): \(ReturnLine.isOn(date, hasTime: hasTime))")
                .accessibilityIdentifier("edit.ison")
                if editingDate {
                    DatePicker("", selection: $date, in: dateFloor..., displayedComponents: hasTime ? [.date, .hourAndMinute] : [.date])
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .tint(Theme.sunflower)
                    HStack(spacing: 22) {
                        word(hasTime ? "No time" : "Add a time") { hasTime.toggle() }
                        word("Clear date") { hasDate = false; hasTime = false; editingDate = false }
                    }
                }
            } else {
                word("Add a date") { hasDate = true; editingDate = true }
            }
        }
    }

    private func word(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { SurfaceWord(text: text).frame(minHeight: Metrics.touchMin) }
            .buttonStyle(.plain)
    }

    // MARK: Show me

    /// The post's own date while you edit it, for the choices that count from it (nil when it has none).
    private var eventForChoices: Date? {
        hasDate ? (hasTime ? date : Calendar.current.startOfDay(for: date)) : nil
    }

    /// The value on the Show me line: the choice you made, or where the post is now.
    private var whenText: String {
        let now = Clock.now
        if choice != .auto { return ReturnLine.showMe(choice, event: eventForChoices, why: note, now: now) }
        if startStatus == .kept { return "Put away" }
        if startStatus == .away, let r = startReturn, r > now { return ReturnLine.dayName(r, now: now) }
        return ReturnLine.showMe(.auto, event: eventForChoices, why: note, now: now)
    }

    /// The choice in force, for the sheet to show in Sunflower.
    private var currentChoice: ReturnChoice {
        let now = Clock.now
        if choice != .auto { return choice }
        if startStatus == .away, let r = startReturn, r > now { return .day(r) }
        return ReturnChoice.auto.effective(event: eventForChoices, why: note, now: now)
    }

    /// A choice: the post waits in the Shoebox until that morning (or is on Today now), and its date, if it has one,
    /// is kept. Automatic puts it back where it was when Edit opened.
    private func applyWhen(_ c: ReturnChoice) {
        guard !deleted, save.deletedAt == nil, save.modelContext != nil else { return }
        let now = Clock.now
        if c == .today {
            save.status = .today
            save.returnDate = nil
            save.seenOn = nil
        } else if let start = c.start(now: now, event: eventForChoices), start > now {
            save.status = .away
            save.returnDate = start
            save.seenOn = nil
        } else {
            save.status = startStatus
            save.returnDate = startReturn
            save.seenOn = startSeen
        }
        save.updatedAt = now
        try? context.save()
        anySaved = true
        status = "Saved"
    }

    // MARK: Saving

    /// Something changed: save it a moment after typing stops.
    private func changed() {
        status = ""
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
        status = "Saved"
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

    /// The one way out: saved, and gone back to the post.
    private func done() {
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
