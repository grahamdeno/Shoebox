import PhotosUI
import ShoeboxCore
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// + New: words, a live When preview, optional For and Note, Photo or file, Keep.
struct AddSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    var onKept: ([Save]) -> Void = { _ in }

    @State private var text = ""
    @State private var why = ""
    @State private var error = ""
    @State private var photo: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var pickedFile: PickedFile?
    @State private var showPhotos = false
    @State private var showFiles = false
    @State private var showCamera = false
    @State private var showDay = false
    @State private var choice: ReturnChoice = .auto
    @State private var who = ""
    @State private var groundID = UUID()
    @FocusState private var focused: Bool

    private var people: [String] {
        People.load().people.map(\.name).filter { !$0.isEmpty }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    TextField("Paste a link or write a note", text: $text, axis: .vertical)
                        .typeRole(.writing, weight: .semibold)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2...6)
                        .focused($focused)
                        .accessibilityIdentifier("write.words")
                        .padding(14)
                        .background(Theme.sheet, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    if let preview {
                        Text(preview)
                            .typeRole(.body, weight: .semibold)
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .fixedSize(horizontal: false, vertical: true)
                            .background(Theme.lid.opacity(0.4), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .accessibilityIdentifier("write.preview")
                        if let phrase = parsed?.phrase, !phrase.isEmpty {
                            Text("Found “\(phrase)” in what you typed")
                                .typeRole(.meta)
                                .foregroundStyle(Theme.quiet)
                        }
                    }

                    Text("WHEN")
                        .typeRole(.caption, weight: .semibold)
                        .foregroundStyle(Theme.quiet)
                    whenChips

                    HStack {
                        Text("FOR")
                            .typeRole(.caption, weight: .semibold)
                            .foregroundStyle(Theme.quiet)
                        Spacer()
                        Text("Optional").typeRole(.meta).foregroundStyle(Theme.quiet)
                    }
                    forChips

                    HStack {
                        Text("NOTE")
                            .typeRole(.caption, weight: .semibold)
                            .foregroundStyle(Theme.quiet)
                        Spacer()
                        Text("Optional").typeRole(.meta).foregroundStyle(Theme.quiet)
                    }
                    TextField("Just for you, like “bring cash”", text: $why)
                        .typeRole(.body)
                        .padding(14)
                        .background(Theme.sheet, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .accessibilityIdentifier("write.why")
                    Text("Your note shows on the post. Name a day in it, like “weekend”, and that is when it comes back.")
                        .typeRole(.meta)
                        .foregroundStyle(Theme.quiet)

                    if !error.isEmpty {
                        Text(error).typeRole(.meta).foregroundStyle(Theme.brick)
                    }

                    HStack(spacing: 12) {
                        photoOrFile
                        PasteButton(payloadType: String.self) { strings in
                            guard let first = strings.first else { return }
                            Task { @MainActor in text = first }
                        }
                        .labelStyle(.titleAndIcon)
                    }
                }
                .padding(20)
            }
            .background(Theme.ground)
            .navigationTitle("New")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Keep") { keep() }
                        .disabled(!canKeep)
                        .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.large])
        .onAppear { focused = true }
        .photosPicker(isPresented: $showPhotos, selection: $photo, matching: .images)
        .onChange(of: photo) { _, item in
            Task {
                guard let data = try? await item?.loadTransferable(type: Data.self) else { return }
                photoData = data
            }
        }
        .fileImporter(isPresented: $showFiles, allowedContentTypes: [.pdf, .image, .plainText, .rtf, .data],
                      allowsMultipleSelection: false) { result in
            guard case .success(let urls) = result, let url = urls.first else { return }
            Task {
                let (file, problem) = await FileKeeper.read(url)
                if let file { pickedFile = file; error = "" } else if let problem { error = problem }
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            SystemCamera { data in photoData = data }.ignoresSafeArea()
        }
        .sheet(isPresented: $showDay) {
            ReturnSheet(choice: $choice, autoLine: preview ?? "Your words decide")
                .presentationDetents([.height(420)])
        }
    }

    /// The day the post itself is about, from its words, else a date written out in the note ("by Jan 5"). A weekday or
    /// "weekend" in the note is only when it comes back: as an event it would move to Done on its own the day after.
    private var parsed: ParsedDate? {
        wordsDate ?? DateReader.writtenDate(inNote: why, created: Clock.now).map { parsedDate($0.event, $0.hasTime) }
    }

    private var wordsDate: ParsedDate? {
        DateParse.read(text, now: Clock.now)
            ?? DateReader.read(text, created: Clock.now).map { parsedDate($0.event, $0.hasTime) }
    }

    private func parsedDate(_ day: Date, _ hasTime: Bool) -> ParsedDate {
        ParsedDate(date: day, hasTime: hasTime, phrase: "", label: DateParse.previewLabel(day, now: Clock.now))
    }

    private var preview: String? {
        let now = Clock.now
        guard choice.start(now: now) != nil || canKeep else { return nil }
        return ReturnLine.text(choice, event: parsed?.date, why: why, now: now)
    }

    /// The first chip under When: the day the note names, or the day the words are about, which it comes back before.
    private var autoLabel: String? {
        let now = Clock.now
        if let said = LaterPlanner().match(words: why, now: now),
           parsed.map({ Calendar.current.startOfDay(for: said.date) <= Calendar.current.startOfDay(for: $0.date) }) ?? true { return DateParse.previewLabel(said.date, now: now) }
        return parsed.map { "Before \(DateParse.previewLabel($0.date, now: now))" }
    }

    private var whenChips: some View {
        let chips: [(String, ReturnChoice)] = [
            ("Tomorrow", .tomorrow),
            ("This weekend", .weekend),
            ("Next week", .nextWeek),
        ]
        return VStack(alignment: .leading, spacing: 8) {
            if let autoLabel {
                chip(autoLabel, on: choice == .auto) { choice = .auto }
            }
            HStack {
                ForEach(chips, id: \.0) { name, value in
                    chip(name, on: choice == value) { choice = value }
                }
            }
            Button { showDay = true } label: {
                Label("Pick a day", systemImage: "calendar")
                    .typeRole(.body, weight: .medium)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Theme.card, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private var forChips: some View {
        HStack {
            ForEach(people, id: \.self) { name in
                chip(name, on: who == name) { who = who == name ? "" : name }
            }
            chip("Everyone", on: who == "Everyone") { who = who == "Everyone" ? "" : "Everyone" }
        }
    }

    private func chip(_ name: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(name)
                .typeRole(.meta, weight: .semibold)
                .foregroundStyle(on ? Theme.lidInk : Theme.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(on ? Theme.sunflower : Theme.card, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var photoOrFile: some View {
        Menu {
            Button("Photo Library") { showPhotos = true }
            if SystemCamera.isAvailable { Button("Take Photo") { showCamera = true } }
            Button("Choose File") { showFiles = true }
        } label: {
            Label("Photo or file", systemImage: "photo")
                .typeRole(.body, weight: .medium)
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 14)
                .frame(minHeight: Metrics.touchMin)
                .background(Theme.card, in: Capsule())
        }
    }

    private var canKeep: Bool {
        photoData != nil || pickedFile != nil || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func keep() {
        let note = why.trimmingCharacters(in: .whitespacesAndNewlines)
        let now = Clock.now
        var saves: [Save] = []
        if let photoData {
            let s = Capture.save(photo: photoData, note: note, origin: "your photos", now: now)
            let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !words.isEmpty {
                s.title = String(words.prefix(90))
                Capture.place(s, note: note, now: now)
            }
            saves = [s]
        } else if let pickedFile {
            saves = [FileKeeper.save(pickedFile, note: note, now: now)]
        } else {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { error = "Add a link or a note first."; return }
            saves = Capture.saves(fromText: trimmed, note: note, origin: "", now: now)
            for s in saves where s.kind == .note || s.kind == .quote { s.origin = "a note" }
        }
        if let parsed, choice == .auto {
            // Several links share the words, so there the day only fills a gap.
            let fromWords = saves.count == 1 && pickedFile == nil && wordsDate != nil
            for s in saves {
                Capture.place(s, about: parsed.date, hasTime: parsed.hasTime, fromWords: fromWords, note: note, now: now)
            }
        }
        choice.apply(to: saves, now: now)
        if !who.isEmpty {
            for s in saves { s.forWhom = who == "Everyone" ? "" : who }
        }
        var added: [Save] = []
        for s in saves where !Capture.isDuplicate(s, in: context) {
            context.insert(s)
            added.append(s)
        }
        if added.isEmpty && !saves.isEmpty {
            error = "That's already in your Shoebox."
            return
        }
        try? context.save()
        for s in added where s.url != nil {
            Task { await Relay.enrich(s); try? context.save() }
        }
        onKept(added)
        dismiss()
    }
}
