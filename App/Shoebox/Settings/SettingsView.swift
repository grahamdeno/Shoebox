import ShoeboxCore
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Settings, laid out like Scales: short groups under small titles, each row showing its answer. A row opens one
/// small screen: a title and its choices.
struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var all: [Save]

    private enum Page: Hashable { case day, look, pictures, email, backups, help, privacy, deleteAll }

    @State private var page: Page?
    @State private var perDay = Prefs.perDay
    @State private var colors = Prefs.colors
    @State private var stock = Prefs.stockPictures
    @State private var time = DailyTime.date(fromMinute: Prefs.dailyMinute)
    @State private var notificationsOn = Prefs.notificationsOn
    @State private var pickingTime = false
    @State private var address = Prefs.inboxAddress
    @State private var firstName = ""
    @State private var addressNote = ""
    @State private var copied = false
    /// TestFlight only: hold the Email title to see the store's Plus offer, for the App Store review screenshot.
    @State private var previewOffer = false
    @State private var plusOwned = false
    @State private var plusPrice: String?
    @State private var plusNote = ""
    @State private var restoreNote = ""
    @State private var removing = MailboxKeys.pendingDelete() != nil
    @State private var sandbox = Plus.inSandbox || Plus.receiptSaysSandbox
    @State private var freeInBeta = Plus.freeInBeta
    @State private var plusBought = false
    /// Who a newsletter is read for, one card each, and Whole school (SPEC 6a). Kept on this phone only.
    @State private var cards = People.load()
    @State private var editing: SchoolPerson?
    @State private var setupOpen = false
    /// A card just deleted: Undo for 5 seconds, then the names on its posts go.
    @State private var removed: (person: SchoolPerson, index: Int)?
    @State private var showNewLine = false
    @State private var importing = false
    @State private var importNote = ""
    @State private var exportURL: URL?
    @State private var showPlus = false
    @State private var appearance = Prefs.appearance

    var body: some View {
        NavigationStack {
            ZStack {
                if let page {
                    screen(page)
                        .transition(.opacity)
                } else {
                    root
                        .transition(.opacity)
                }
            }
        }
        .sheet(isPresented: $showPlus) { PlusSheet() }
        // Settings shows a new set of colors the moment it is chosen. Only the drawing is rebuilt: which screen you are
        // on is kept here, outside it. The rest of the app follows when Settings closes.
        .id(colors)
        .onDisappear { if Prefs.colorsApplied != Prefs.colors { Prefs.colorsApplied = Prefs.colors } }
        .animation(.easeOut(duration: 0.18), value: page)
        .onAppear { removing = MailboxKeys.pendingDelete() != nil }
        .task { await Plus.checkStore(); sandbox = Plus.inSandbox; freeInBeta = Plus.freeInBeta }
        .scaledFont(size: 17)
        .onChange(of: time) { _, t in
            Prefs.dailyMinute = DailyTime.minute(of: t)
            Task { await Notifier.schedule(context) }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                do { importNote = try Backups.importFile(url, context) }
                catch { importNote = "That isn't a Shoebox backup." }
            case .failure: importNote = "Couldn't open that file."
            }
        }
    }

    // MARK: The list

    /// Native Settings: groups, SF Symbols, each row showing its answer. No developer diagnostics.
    private var root: some View {
        let email = Plus.emailRow(hasAddress: address != nil, owned: plusOwned)
        return Form {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Shoebox Plus", systemImage: "envelope")
                        .typeRole(.lead, weight: .semibold)
                    Text("Every school date, from one forward.")
                        .typeRole(.meta)
                        .foregroundStyle(Theme.quiet)
                    Button("Try one newsletter free") { showPlus = true }
                        .typeRole(.body, weight: .semibold)
                        .foregroundStyle(Theme.lidInk)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Theme.sunflower, in: Capsule())
                    Text("$9.99 once · Family Sharing · No subscription")
                        .typeRole(.caption)
                        .foregroundStyle(Theme.quiet)
                        .frame(maxWidth: .infinity)
                }
                .padding(.vertical, 6)
            }
            Section("Your day") {
                Button { page = .day } label: {
                    HStack {
                        Label("Posts each day", systemImage: "slider.horizontal.3")
                        Spacer()
                        Text(dayAnswer).foregroundStyle(Theme.quiet)
                    }
                }
                Button { page = .day } label: {
                    HStack {
                        Label("Morning reminder", systemImage: "bell.fill")
                        Spacer()
                        Text(notificationsOn ? time.formatted(date: .omitted, time: .shortened) : "Off")
                            .foregroundStyle(Theme.quiet)
                    }
                }
                Picker(selection: $appearance) {
                    Text("System").tag(0)
                    Text("Light").tag(1)
                    Text("Dark").tag(2)
                } label: {
                    Label("Appearance", systemImage: "circle.lefthalf.filled")
                }
                .onChange(of: appearance) { _, v in Prefs.appearance = v }
                Button { page = .look } label: {
                    HStack {
                        Label("Look", systemImage: "paintpalette")
                        Spacer()
                        Text(colors == "stone" ? "Stone" : "Plum").foregroundStyle(Theme.quiet)
                    }
                }
            }
            Section("Email") {
                Button { page = .email } label: {
                    HStack {
                        Label("Your Shoebox address", systemImage: "envelope")
                        Spacer()
                        Text(email.answer).foregroundStyle(Theme.quiet)
                    }
                }
            }
            Section("Your stuff") {
                Button { page = .backups } label: {
                    HStack {
                        Label("Backups", systemImage: "arrow.clockwise.circle")
                        Spacer()
                        Text("Daily").foregroundStyle(Theme.quiet)
                    }
                }
                Button { page = .privacy } label: {
                    Label("Privacy", systemImage: "lock.fill")
                }
            }
            Section("Help") {
                Button { page = .help } label: {
                    Label("How Shoebox works", systemImage: "book")
                }
                Link(destination: URL(string: "mailto:support@inmyshoebox.com?subject=Shoebox%20feedback")!) {
                    Label("Send feedback", systemImage: "bubble.left")
                }
                Button("Restore purchases") { restorePurchases() }
                LabeledContent("Version", value: version)
            }
            Section {
                Button("Delete everything", role: .destructive) { page = .deleteAll }
            } footer: {
                Text("Your posts stay on your phone.")
            }
            if !restoreNote.isEmpty { Text(restoreNote) }
            if removing { Text("Removing your address from the server.") }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground)
        .navigationTitle("Settings")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
        .task { await Plus.checkStore(); plusOwned = await Plus.proof() != nil || Plus.inSandbox }
    }

    private var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return "\(v) (\(b))"
    }

    /// Where and when the daily copy went, in one line.
    private var backupWhere: String {
        let place = Backups.usesICloud ? "Files and iCloud Drive" : "Files"
        guard let at = Backups.lastBackupAt else { return "Shoebox saves a copy to \(place) once a day, once you keep something." }
        let when = Calendar.current.isDateInToday(at) ? "today" : at.formatted(.dateTime.month(.abbreviated).day())
        return "Saved \(when) to \(place)."
    }

    private var dayAnswer: String {
        let n = perDay == Prefs.noLimit ? "All" : "\(perDay)"
        return notificationsOn ? "\(n) · \(time.formatted(date: .omitted, time: .shortened))" : n
    }

    // MARK: One question per screen

    /// Each screen goes back with "‹ Settings", a swipe in from the left edge as in any iPhone app (GD-18), or VoiceOver's
    /// two-finger scrub.
    @ViewBuilder
    private func screen(_ p: Page) -> some View {
        ZStack(alignment: .leading) {
            screenContent(p)
                .accessibilityAction(.escape) { page = nil }
            Color.clear
                .frame(width: 22)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 10).onEnded { v in
                    if v.translation.width > 60, abs(v.translation.height) < abs(v.translation.width) { page = nil }
                })
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private func screenContent(_ p: Page) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Button { page = nil } label: {
                        Text("‹ Settings")
                            .scaledFont(size: 17, weight: .medium)
                            .foregroundStyle(Theme.ink)
                            .frame(minHeight: Metrics.touchMin, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                .padding(.top, 20)

                switch p {
                case .day: dayScreen
                case .look: lookScreen
                case .pictures: picturesScreen
                case .email: emailScreen
                case .backups: backupsScreen
                case .help: helpScreen
                case .privacy: privacyScreen
                case .deleteAll: deleteScreen
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }

    private var dayScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            title("Each day")
            question("How many")
            choices {
                ForEach([5, 10, Prefs.noLimit], id: \.self) { n in
                    choice(n == Prefs.noLimit ? "All" : "\(n)", perDay == n) { perDay = n; Prefs.perDay = n }
                }
            }
            question("Remind me")
            choices {
                choice(time.formatted(date: .omitted, time: .shortened), notificationsOn) {
                    if notificationsOn {
                        withAnimation(.snappy) { pickingTime.toggle() }
                    } else {
                        Task {
                            notificationsOn = await Notifier.ask()
                            await Notifier.schedule(context)
                        }
                    }
                }
                choice("Off", !notificationsOn) {
                    Prefs.notificationsOn = false
                    notificationsOn = false
                    pickingTime = false
                    Task { await Notifier.schedule(context) }
                }
            }
            if pickingTime && notificationsOn {
                DatePicker("", selection: $time, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
            }
        }
    }

    private var lookScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            title("Look")
            question("Colors")
            choices {
                // The stored value stays "pistachio" so 1.0's choice carries over; the set is Plum (GD-17).
                choice("Plum", colors != "stone") { colors = "pistachio"; Prefs.colors = "pistachio" }
                choice("Stone", colors == "stone") { colors = "stone"; Prefs.colors = "stone" }
            }
            line("Plum and Sunflower, or graphite and warm grey.")
            question("Find a picture when a post has none")
            choices {
                choice("On", stock) { stock = true; Prefs.stockPictures = true }
                choice("Off", !stock) { stock = false; Prefs.stockPictures = false }
            }
            line("Your words stay on your phone.")
        }
    }

    private var picturesScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            title("Pictures")
            question("Find a picture when a post has none")
            choices {
                choice("On", stock) { stock = true; Prefs.stockPictures = true }
                choice("Off", !stock) { stock = false; Prefs.stockPictures = false }
            }
            line("Your words stay on your phone.")
        }
    }

    /// One quiet line on the last look through the Shoebox: what found a picture and where the rest stopped.
    private var pictureSummary: String? {
        let log = Prefs.pictureLog
        guard !log.isEmpty else { return nil }
        let names: [(StockPhoto.Outcome, String)] = [
            (.found, "found a picture"), (.notLookedUp, "not looked up (health, money or legal)"),
            (.noPlainWords, "no plain words to search"), (.notItsSubject, "dated email with nothing to picture"),
            (.noneFound, "nothing found"), (.serverBusy, "server busy"), (.serverNo, "server didn't answer"),
            (.downloadFailed, "picture didn't download"),
        ]
        let parts = names.compactMap { o, name -> String? in
            guard let n = log[o.rawValue] else { return nil }
            if o == .serverNo, let code = log["code"] { return "\(n) \(name) (\(code == 0 ? "no connection" : String(code)))" }
            return "\(n) \(name)"
        }
        return "Last look: " + parts.joined(separator: ", ") + "."
    }

    /// The store's Plus offer, as a customer sees it before buying.
    @ViewBuilder private var offerCard: some View {
        line("Forward an email to your own Shoebox address to keep it.")
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Plus.offerLines, id: \.self) { text in
                Text(text)
                    .scaledFont(size: 16)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 14).padding(.horizontal, 6)
        card {
            row {
                Button("Get your address with Shoebox Plus") { if !previewOffer { buyPlus() } }
                    .fontWeight(.semibold).foregroundStyle(Theme.ink)
                    .frame(minHeight: Metrics.touchMin)
                Spacer()
                if let plusPrice { Text(plusPrice).foregroundStyle(Theme.quiet).scaledFont(size: 15) }
            }
        }
        .padding(.top, 22)
        line(Plus.oneTimeLine)
        if !plusNote.isEmpty && !previewOffer { line(plusNote) }
        line("Posts from email read best on iPhones with Apple Intelligence.")
    }

    private var emailScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            title("Email")
                .onLongPressGesture(minimumDuration: 1) {
                    guard sandbox else { return }
                    previewOffer.toggle()
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                }
            if previewOffer {
                // Exactly what a customer sees before buying. Nothing changes; hold the title again to go back.
                // "Who it's about" is hidden too, so the screenshot carries no names.
                offerCard
            } else if let address {
                line("Forward an email here to keep it.")
                card {
                    row {
                        Text(address).foregroundStyle(Theme.ink).textSelection(.enabled).lineLimit(1).minimumScaleFactor(0.7)
                        Spacer()
                        Button(copied ? "Copied" : "Copy") {
                            UIPasteboard.general.string = address
                            copied = true
                        }
                        .fontWeight(.semibold).foregroundStyle(Theme.ink)
                        .frame(minWidth: Metrics.touchMin, minHeight: Metrics.touchMin)
                    }
                }
                .padding(.top, 22)
                // The relay holds no key for this phone yet, or another phone's: mail waits unopened until Plus is restored here.
                if !Prefs.sealingRegistered { line("Mail waits until Shoebox Plus is restored on this phone.") }
            } else if plusOwned {
                line(sandbox && !plusBought ? "Free while you test Shoebox. Get an address and forward an email to it to keep it." : "Get an address. Forward an email to it to keep it.")
                card {
                    row {
                        TextField("Your first name", text: $firstName)
                            .textContentType(.givenName)
                            .foregroundStyle(Theme.ink)
                        Button("Get address") {
                            Task {
                                switch await Inbox.makeAddress(firstName: firstName) {
                                case .success(let a):
                                    address = a; addressNote = ""
                                    // Guided setup runs once, when the first address arrives (SPEC 6a).
                                    if cards.people.isEmpty { setupOpen = true }
                                case .failure(let e): addressNote = Plus.addressProblem(e.localizedDescription, bought: plusBought)
                                }
                            }
                        }
                        .fontWeight(.semibold).foregroundStyle(Theme.ink)
                        .frame(minHeight: Metrics.touchMin)
                    }
                }
                .padding(.top, 22)
                if !addressNote.isEmpty { line(addressNote) }
                // App Review runs in the same sandbox as TestFlight and must still find the purchase, so it stays here as
                // a quiet second row. In TestFlight buying costs nothing.
                if sandbox && !plusBought {
                    card {
                        row {
                            Button("Buy Shoebox Plus") { buyPlus() }
                                .foregroundStyle(Theme.quiet)
                                .frame(minHeight: Metrics.touchMin)
                            Spacer()
                            if let plusPrice { Text(plusPrice).foregroundStyle(Theme.quiet).scaledFont(size: 15) }
                        }
                    }
                    .padding(.top, 12)
                    line(Plus.oneTimeLine)
                    if !plusNote.isEmpty { line(plusNote) }
                }
            } else {
                offerCard
            }
            if !previewOffer {
                question("Who it's about")
                if showNewLine { line("New: teams and levels. Tap a person to add them.") }
                if !cards.people.isEmpty {
                    card {
                        ForEach(Array(cards.people.enumerated()), id: \.element.id) { i, p in
                            if i > 0 { hair }
                            Button { editing = p } label: { rowLabel(Self.personTitle(p), Self.personSummary(p)) }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("email.person.\(i)")
                        }
                    }
                    .padding(.top, 10)
                }
                if let removed {
                    card {
                        row {
                            Text("Removed \(Self.personTitle(removed.person))").foregroundStyle(Theme.quiet)
                            Spacer()
                            Button("Undo") { undoRemove() }
                                .fontWeight(.semibold).foregroundStyle(Theme.ink)
                                .frame(minWidth: Metrics.touchMin, minHeight: Metrics.touchMin)
                        }
                    }
                    .padding(.top, 10)
                }
                Button { setupOpen = true } label: {
                    Text("Add someone")
                        .scaledFont(size: 17, weight: .semibold)
                        .foregroundStyle(Theme.ink)
                        .frame(minHeight: Metrics.touchMin)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 6)
                .padding(.top, 4)
                .accessibilityIdentifier("email.addSomeone")
                line("A newsletter makes posts only for their dates.")
                question("Whole school")
                choices {
                    choice("On", cards.wholeSchool) { cards.wholeSchool = true; People.save(cards) }
                    choice("Off", !cards.wholeSchool) { cards.wholeSchool = false; People.save(cards) }
                }
                line("Picture day, no-school days and other dates for every family.")
            }
            if let unopened = Inbox.unopenedLine() { line(unopened) }
        }
        .sheet(item: $editing) { p in
            PersonFlow(mode: .edit, person: p, onDone: { changed in
                guard let new = changed.first, let i = cards.people.firstIndex(where: { $0.id == new.id }) else { return }
                cards.people[i] = new
                saveCards()
            }, onDelete: { gone in remove(gone) })
        }
        .sheet(isPresented: $setupOpen) {
            PersonFlow(mode: .setup, onDone: { new in
                guard !new.isEmpty else { return }
                cards.people += new
                saveCards()
            })
        }
        .onAppear {
            cards = People.load()
            showNewLine = address != nil && !cards.people.isEmpty && !AppGroup.defaults.bool(forKey: People.newLineSeenKey)
        }
        .onDisappear {
            if showNewLine { AppGroup.defaults.set(true, forKey: People.newLineSeenKey) }
        }
        .task {
            plusBought = await Plus.proof() != nil
            // In TestFlight the name and Get address show even before StoreKit answers; tapping it asks again.
            plusOwned = await Plus.access() != nil || Plus.inSandbox
            freeInBeta = Plus.freeInBeta
            sandbox = Plus.inSandbox
            plusPrice = await Plus.price()
        }
    }

    /// Backups say they are automatic, like Scales: nothing to do, two plain choices if you want them.
    private var backupsScreen: some View {
        let place = Backups.usesICloud ? "Files and iCloud Drive" : "Files"
        let last = Backups.lastBackupAt.map {
            Calendar.current.isDateInToday($0) ? "today" : $0.formatted(.dateTime.month(.abbreviated).day())
        }
        return VStack(alignment: .leading, spacing: 0) {
            title("Backups")
            Text("Nothing to do here: Shoebox saves a copy once a day and keeps the last 7. Back up now adds a copy of your own that is never replaced." + (last.map { " Last saved \($0) to \(place), Shoebox." } ?? ""))
                .scaledFont(size: 16)
                .foregroundStyle(Theme.quiet)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14).padding(.horizontal, 6)
            card {
                if let exportURL {
                    ShareLink(item: exportURL) { rowLabel("Back up now", "Save a file", arrow: false) }
                        .buttonStyle(.plain)
                    hair
                }
                Button { importing = true } label: { rowLabel("Restore from a backup", "Choose a file", arrow: false) }
                    .buttonStyle(.plain)
            }
            .padding(.top, 22)
            note("Restoring only adds. It takes any Shoebox backup, old or new.")
            if !importNote.isEmpty { note(importNote) }
        }
        .onAppear(perform: prepareExport)
    }

    /// How Shoebox works, shown, like Scales: each move as a small moving picture, then the few rules that matter.
    private var helpScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            title("How Shoebox works")
            MoveDemo(move: .up).padding(.top, 22)
            howLine("**Flick up** for the next one.", "That is Later. It comes back on the day your note names, or tomorrow.")
            MoveDemo(move: .down).padding(.top, 26)
            howLine("**Pull down** to mark it Done.", "It stays in your Shoebox under Done, and search finds it.")
            MoveDemo(move: .tap).padding(.top, 26)
            howLine("**Tap** to open it.", "Edit is there too. Undo lasts five seconds after any move.")
            howLine("**Keep something new:** tap + New, or Share in any app, then Shoebox.",
                    "Not in the row? Swipe to the end, tap More, add Shoebox.")
                .padding(.top, 14)
            howLine("**Tap the lid:** everything you kept, and search.", "The yellow lid at the bottom of Today.")
                .padding(.top, 14)

            Text("Your note decides when it comes back.")
                .scaledFont(size: 22, weight: .semibold)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 34).padding(.horizontal, 6)
            VStack(alignment: .leading, spacing: 10) {
                rule("**weekend:** Saturday at 9 AM.")
                rule("**tonight** or **dinner:** this evening at 6.")
                rule("**tomorrow** or a day, like **Monday:** that morning at 8.")
                rule("**before Monday:** the evening before, at 6.")
                rule("**Nothing about a time:** on Today now. Later brings it back tomorrow, then after 3 days, a week and 3 weeks.")
                rule("**A date in what you keep:** back 5 days before, then every day until it's Done or the day is over.")
            }
            .padding(.top, 14).padding(.horizontal, 6)
        }
    }

    private func howLine(_ head: LocalizedStringKey, _ more: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(head).scaledFont(size: 18).foregroundStyle(Theme.ink)
            Text(more).scaledFont(size: 16).foregroundStyle(Theme.quiet)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 12).padding(.horizontal, 6)
    }

    private func rule(_ text: LocalizedStringKey) -> some View {
        Text(text).scaledFont(size: 17).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
    }

    private var privacyScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            title("Privacy")
            Text("Your posts stay on this phone.")
                .foregroundStyle(Theme.ink)
                .padding(.top, 24).padding(.horizontal, 6)
            line("No account. No ads. No tracking.")
            line("Link previews and stock pictures pass through our server and are not kept.")
            line("Forwarded mail is sealed to a key only your phone holds. We can't read it. It waits up to 7 days.")
            Link("Read the privacy policy", destination: URL(string: "https://inmyshoebox.com/privacy")!)
                .fontWeight(.semibold).foregroundStyle(Theme.ink)
                .frame(minHeight: Metrics.touchMin, alignment: .leading)
                .padding(.top, 16).padding(.horizontal, 6)
        }
    }

    private var deleteScreen: some View {
        VStack(alignment: .leading, spacing: 0) {
            title("Delete everything")
            question("Delete all \(liveCount) posts?")
            choices {
                choice("Delete all \(liveCount)", false) { deleteEverything() }
                choice("Keep them", true) { page = nil }
            }
            line("A copy is saved first. Your Shoebox email address is deleted too. Your backups stay in Files until you delete them.")
            if !importNote.isEmpty { line(importNote) }
        }
    }

    // MARK: Actions

    private func prepareExport() {
        // Once, when you open Backups. This copy carries your files too.
        guard exportURL == nil, let data = Backups.export(context, files: true) else { return }
        let url = FileManager.default.temporaryDirectory.appending(path: "shoebox-native-backup-\(TodayRules().dayKey(Clock.now)).json")
        if (try? data.write(to: url, options: .atomic)) != nil { exportURL = url }
    }

    /// Posts that are still there. Ones already deleted (and kept only so Undo works) are not counted.
    private var liveCount: Int { all.filter { $0.deletedAt == nil }.count }

    private func deleteEverything() {
        // 1. One last copy first, so this can be undone from Files. No copy, no delete. The copy never carries the mailbox key.
        guard let data = Backups.export(context, files: true),
              Backups.writeCopy(data, named: "shoebox-before-delete-\(Int(Clock.now.timeIntervalSince1970)).json") else {
            importNote = "Couldn't save a copy first, so nothing was deleted."
            return
        }
        // 2. The posts, "Who it's about", the address and the pick.
        for s in all { context.delete(s) }
        try? context.save()
        Prefs.pickIds = []
        Prefs.pickDay = nil
        WidgetFeed.clear()
        People.clear()
        cards = .empty
        Prefs.inboxAddress = nil
        Prefs.sealingRegistered = false
        Prefs.unopenedMail = 0
        Prefs.unopenedMailAt = nil
        address = nil
        // 3. The mailbox secret moves to a pending item and the sealing key goes: from here the app has no mailbox.
        guard MailboxKeys.beginDelete() else {
            importNote = "Your posts are deleted. Couldn't finish removing your address. Delete everything again to try."
            return
        }
        // 4. The relay is asked now, and again on every launch and return to the app until it answers 200.
        removing = MailboxKeys.pendingDelete() != nil
        Task { await Inbox.finishPendingDelete(); removing = MailboxKeys.pendingDelete() != nil }
        dismiss()
    }

    private func buyPlus() {
        Task {
            switch await Plus.buy() {
            case .bought: plusOwned = true; plusBought = true; plusNote = ""
            case .pending: plusNote = "Waiting for approval."
            case .cancelled: plusNote = ""
            case .failed: plusNote = "Couldn't reach the App Store. Try again in a minute."
            }
        }
    }

    private func restorePurchases() {
        Task {
            let found = await Plus.restore()
            plusOwned = found
            restoreNote = found ? "Shoebox Plus is on." : "No Shoebox Plus found for this Apple Account."
            // An address whose key the relay does not hold yet is registered the next time mail is collected.
            if found, address != nil { await Inbox.collect(context, forceSealing: true); address = Prefs.inboxAddress }
        }
    }

    // MARK: Pieces

    private func title(_ text: String) -> some View {
        Text(text)
            .scaledFont(size: 34, weight: .semibold)
            .tracking(-0.8)
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func question(_ text: String) -> some View {
        Text(text)
            .scaledFont(size: 17, weight: .semibold)
            .foregroundStyle(Theme.ink)
            .padding(.top, 28).padding(.bottom, 10).padding(.horizontal, 6)
    }

    private func line(_ text: String) -> some View {
        Text(text)
            .scaledFont(size: 15)
            .foregroundStyle(Theme.quiet)
            .padding(.top, 14).padding(.horizontal, 6)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: People (SPEC 6a)

    static func personTitle(_ p: SchoolPerson) -> String {
        if !p.name.isEmpty { return p.isSelf ? "\(p.name) (me)" : p.name }
        return p.isSelf ? "Me" : "Someone"
    }

    /// "4th grade · soccer (boys), band", short enough for one row.
    static func personSummary(_ p: SchoolPerson) -> String {
        var parts: [String] = []
        if let g = p.grade { parts.append(g == 0 ? "Kindergarten" : MailPerson.ordinal(g) + " grade") }
        var things: [String] = []
        for s in p.sports {
            if let team = s.team {
                things.append(s.name + " (" + PersonFlow.teamWord(team).lowercased() + ")")
            } else {
                things.append(s.name)
            }
        }
        things += p.activities
        things += p.watch
        if !things.isEmpty { parts.append(things.prefix(3).joined(separator: ", ")) }
        return parts.isEmpty ? "Add details" : parts.joined(separator: " · ")
    }

    private func saveCards() {
        People.save(cards)
        cards = People.load()
        People.refreshLabels(context, people: cards.people)
    }

    /// Delete with Undo: the card goes now, the names on its posts once Undo has passed.
    private func remove(_ p: SchoolPerson) {
        guard let i = cards.people.firstIndex(where: { $0.id == p.id }) else { return }
        cards.people.remove(at: i)
        People.save(cards)
        removed = (p, i)
        let id = p.id
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(5))
            guard removed?.person.id == id else { return }
            removed = nil
            People.refreshLabels(context, people: cards.people)
        }
    }

    private func undoRemove() {
        guard let r = removed else { return }
        cards.people.insert(r.person, at: min(r.index, cards.people.count))
        People.save(cards)
        removed = nil
    }

    private func choices<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        // Side by side while they fit; at large text sizes one above the other, never broken mid-word (UX audit).
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 26) { content() }
            VStack(alignment: .leading, spacing: 4) { content() }
        }
        .padding(.horizontal, 6)
    }

    private func choice(_ text: String, _ on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .scaledFont(size: 22, weight: on ? .bold : .regular)
                .foregroundStyle(on ? Theme.ink : Theme.quiet)
                .underline(on, color: Theme.ink)
                .frame(minWidth: Metrics.touchMin, minHeight: Metrics.touchMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func link(_ name: String, _ answer: String?, _ target: Page) -> some View {
        Button { page = target } label: { rowLabel(name, answer) }
            .buttonStyle(.plain)
    }

    /// A row that opens something outside the app: mail, or a page.
    private func outside(_ name: String, _ address: String) -> some View {
        Link(destination: URL(string: address)!) { rowLabel(name, nil) }
            .buttonStyle(.plain)
    }

    /// One row: its name, its answer in quiet words, and an arrow when it opens a screen.
    private func rowLabel(_ name: String, _ answer: String?, arrow: Bool = true) -> some View {
        // The answer sits beside the name while both fit; at large text sizes it goes under the name, never broken
        // mid-word (UX audit: "Automat ic", "Backu ps").
        HStack(spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    Text(name).foregroundStyle(Theme.ink).fixedSize()
                    Spacer(minLength: 8)
                    if let answer { Text(answer).foregroundStyle(Theme.quiet).scaledFont(size: 15).fixedSize() }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                    if let answer { Text(answer).foregroundStyle(Theme.quiet).scaledFont(size: 15).fixedSize(horizontal: false, vertical: true) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if arrow { Text("›").foregroundStyle(Theme.quiet).scaledFont(size: 20) }
        }
        .padding(.vertical, 4)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }

    /// A group's small title, above its card.
    private func group(_ text: String) -> some View {
        Text(text)
            .scaledFont(size: 15)
            .foregroundStyle(Theme.quiet)
            .padding(.top, 26).padding(.bottom, 8).padding(.horizontal, 6)
    }

    /// One quiet line under a card.
    private func note(_ text: String) -> some View {
        Text(text)
            .scaledFont(size: 14)
            .foregroundStyle(Theme.quiet)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8).padding(.horizontal, 6)
    }

    private var hair: some View { Theme.line.frame(height: 1) }

    private func quietWord(_ text: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .scaledFont(size: 15)
                .foregroundStyle(Theme.quiet)
                .frame(minHeight: Metrics.touchMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func card<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { GlassCard() }
    }

    private func row<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 12) { content() }
            .frame(minHeight: 52)
    }
}

/// A group's card on the glass: a faint Bone fill, a 1 pt highlight along the top, no outline. With Reduce Transparency
/// it is the solid card color.
struct GlassCard: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        if reduceTransparency {
            shape.fill(Theme.card)
        } else {
            shape.fill(Theme.bone.opacity(0.08))
                .overlay(alignment: .top) {
                    shape.stroke(LinearGradient(colors: [Theme.bone.opacity(0.16), .clear], startPoint: .top, endPoint: .center), lineWidth: 1)
                }
                .shadow(color: Theme.shade.opacity(0.18), radius: 9, y: 8)
        }
    }
}

enum DailyTime {
    static func date(fromMinute m: Int) -> Date {
        Calendar.current.date(byAdding: .minute, value: m, to: Calendar.current.startOfDay(for: Clock.now)) ?? Clock.now
    }

    static func minute(of date: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 7) * 60 + (c.minute ?? 30)
    }
}
