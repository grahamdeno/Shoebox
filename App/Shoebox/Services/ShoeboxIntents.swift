import AppIntents
import Foundation
import SwiftData

/// Siri and Shortcuts: keep something without opening Shoebox, open Today, or open the Shoebox.
/// Everything runs on the phone, like the share sheet.
struct KeepIntent: AppIntent {
    static let title: LocalizedStringResource = "Keep in Shoebox"
    static let description = IntentDescription("Keeps a link or a note in Shoebox, with your reason. It comes back when your reason says, or tomorrow.")
    static let openAppWhenRun = false

    @Parameter(title: "Link or note", inputOptions: String.IntentInputOptions(multiline: true))
    var text: String

    @Parameter(title: "Why", default: "")
    var why: String

    static var parameterSummary: some ParameterSummary {
        Summary("Keep \(\.$text) in Shoebox") { \.$why }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .result(dialog: "There was nothing to keep.") }
        guard let container = SharedStore.container ?? (try? Store.make()) else {
            return .result(dialog: "Shoebox couldn't open your posts. Open the app to try again.")
        }
        if SharedStore.container == nil { SharedStore.container = container }
        let context = container.mainContext
        let reason = why.trimmingCharacters(in: .whitespacesAndNewlines)
        var kept = 0
        for s in Capture.saves(fromText: trimmed, note: reason, origin: "Shortcuts") where !Capture.isDuplicate(s, in: context) {
            context.insert(s)
            kept += 1
        }
        try? context.save()
        WidgetFeed.update(context)
        await Notifier.schedule(context)
        if kept == 0 { return .result(dialog: "That's already in your Shoebox.") }
        return .result(dialog: kept == 1 ? "Kept. It comes back to you." : "Kept \(kept). They come back to you.")
    }
}

struct OpenTodayIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Today"
    static let description = IntentDescription("Opens Shoebox to today's posts.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        Router.shared.pending = .today
        return .result()
    }
}

struct OpenShoeboxIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Your Shoebox"
    static let description = IntentDescription("Opens the Shoebox: everything not done, and search.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        Router.shared.pending = .box
        return .result()
    }
}

struct ShoeboxShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: KeepIntent(), phrases: ["Keep something in \(.applicationName)", "Save to \(.applicationName)"],
                    shortTitle: "Keep", systemImageName: "tray.and.arrow.down")
        AppShortcut(intent: OpenTodayIntent(), phrases: ["Open today in \(.applicationName)", "What's in my \(.applicationName) today"],
                    shortTitle: "Today", systemImageName: "rectangle.portrait")
        AppShortcut(intent: OpenShoeboxIntent(), phrases: ["Open my \(.applicationName)"],
                    shortTitle: "Your Shoebox", systemImageName: "archivebox")
    }
}
