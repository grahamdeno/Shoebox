import Foundation
import SwiftData

/// The App Group every part of Shoebox shares: the app and the share sheet read one store.
enum AppGroup {
    static let id = "group.com.grahamdeno.shoebox"

    static var container: URL {
        if let group = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) { return group }
        let own = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
        return own
    }

    static var defaults: UserDefaults { UserDefaults(suiteName: id) ?? .standard }
}

/// Version 1 of the store: `Save` as of Shoebox 1.0 and 1.0.1, frozen here as a nested copy. Never edit it.
/// Before changing `Save` again (adding, renaming or removing a property), freeze today's `Save` the same way as the
/// next version, and add a stage to `ShoeboxMigrationPlan`. Never edit the model and ship without a new version: that
/// is how a store stops opening.
enum ShoeboxSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [ShoeboxSchemaV1.Save.self] }

    @Model
    final class Save {
        var id: UUID = UUID()
        var createdAt: Date = Date()
        var updatedAt: Date = Date()
        var deletedAt: Date?
        var title: String = ""
        var snippet: String = ""
        var body: String = ""
        var note: String = ""
        var source: String = ""
        var origin: String = ""
        var kindRaw: String = SaveKind.note.rawValue
        var urlString: String?
        var imageURL: String?
        @Attribute(.externalStorage) var imageData: Data?
        @Attribute(.externalStorage) var fileData: Data?
        var fileName: String?
        var fileType: String?
        var statusRaw: String = SaveStatus.today.rawValue
        var returnDate: Date?
        var seenOn: Date?
        var eventDate: Date?
        var eventHasTime: Bool = false
        var otherDatesRaw: String = ""
        var imageSource: String?
        var imageCredit: String?
        var imageCreditURL: String?
        var stockTriedAt: Date?
        var enrichedAt: Date?
        var enrichTries: Int = 0
        var emailFrom: String?
        var emailSubject: String?
        var emailReceivedAt: Date?
        var oldId: String?

        init(title: String) { self.title = title }
    }
}

/// Version 2 (Shoebox 1.1): `Save` gains `forWhom` and `forPeople`, both with empty defaults.
enum ShoeboxSchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { [Save.self] }
}

enum ShoeboxMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [ShoeboxSchemaV1.self, ShoeboxSchemaV2.self] }
    /// Two new text fields with defaults: SwiftData adds them on its own, nothing to copy.
    static var stages: [MigrationStage] { [.lightweight(fromVersion: ShoeboxSchemaV1.self, toVersion: ShoeboxSchemaV2.self)] }
}

enum Store {
    /// The file the store lives in, in the App Group.
    static var url: URL { AppGroup.container.appending(path: "Shoebox.store") }

    /// One SwiftData store in the App Group. CloudKit is off on purpose: the app has an iCloud
    /// entitlement for reading Shoebox 1's backups, and SwiftData would otherwise try to sync.
    /// `at` is for tests: a store somewhere else.
    static func make(inMemory: Bool = false, at location: URL? = nil) throws -> ModelContainer {
        let config: ModelConfiguration
        if inMemory {
            config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        } else {
            config = ModelConfiguration(url: location ?? url, cloudKitDatabase: .none)
        }
        do {
            return try ModelContainer(for: Schema(versionedSchema: ShoeboxSchemaV2.self), migrationPlan: ShoeboxMigrationPlan.self, configurations: config)
        } catch {
            // A store made before versions were recorded has none. It holds the same model, so open it the plain way.
            // Nothing is changed or deleted by trying.
            return try ModelContainer(for: Save.self, configurations: config)
        }
    }

    /// Copies the store files (the database, its journal and the pictures and files kept beside it) into a folder in
    /// Files, and only then removes them from `directory`, so a new empty store can start. Nothing is deleted unless
    /// the copy worked. Returns the folder.
    @discardableResult
    static func setAside(from directory: URL = AppGroup.container, into documents: URL? = nil, now: Date = Clock.now) throws -> URL {
        let fm = FileManager.default
        let docs = documents ?? fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let stamp = DateFormatter()
        stamp.locale = Locale(identifier: "en_US_POSIX")
        stamp.dateFormat = "yyyy-MM-dd HHmmss"
        let dest = docs.appending(path: "Recovered \(stamp.string(from: now))")
        try fm.createDirectory(at: dest, withIntermediateDirectories: true)
        let names = try fm.contentsOfDirectory(atPath: directory.path).filter { $0.hasPrefix("Shoebox.store") || $0 == ".Shoebox_SUPPORT" }
        for name in names { try fm.copyItem(at: directory.appending(path: name), to: dest.appending(path: name)) }
        for name in names { try fm.removeItem(at: directory.appending(path: name)) }
        return dest
    }
}

/// Small settings, shared with the share sheet.
enum Prefs {
    private static var d: UserDefaults { AppGroup.defaults }

    static var onboarded: Bool {
        get { d.bool(forKey: "onboarded") }
        set { d.set(newValue, forKey: "onboarded") }
    }

    /// How many come out of the box each day.
    /// Dates have been read from the saves kept before dates were read for every save.
    static var datesBackfilled: Bool {
        get { d.bool(forKey: "datesBackfilled1") }
        set { d.set(newValue, forKey: "datesBackfilled1") }
    }

    /// Find a stock picture for posts that have none. On unless turned off in Settings.
    static var stockPictures: Bool {
        get { d.object(forKey: "stockPictures") as? Bool ?? true }
        set { d.set(newValue, forKey: "stockPictures") }
    }

    /// How many come out each day: Int.max (noLimit) for All.
    static let noLimit = Int.max
    /// SPEC section 3: the daily limit is 10 unless you choose 5 or All (decided November 8; it was All). Someone who
    /// chose All has 0 stored and keeps it; someone who never chose has nothing stored and gets 10.
    static let defaultPerDay = 10
    static var perDay: Int {
        get {
            guard d.object(forKey: "dailyLimit") != nil else { return defaultPerDay }
            let n = d.integer(forKey: "dailyLimit")
            return n <= 0 ? noLimit : n
        }
        set { d.set(newValue == noLimit ? 0 : newValue, forKey: "dailyLimit") }
    }

    /// The colors: "pistachio" (the default) or "stone" (warm stone and graphite, as in Scales).
    static var colors: String {
        get { d.string(forKey: "colors") ?? "pistachio" }
        set { d.set(newValue, forKey: "colors") }
    }

    /// Where the last pass over the Shoebox stopped for each post without a picture, by count. On the phone only.
    static var pictureLog: [String: Int] {
        get { (d.dictionary(forKey: "pictureLog") as? [String: Int]) ?? [:] }
        set { d.set(newValue, forKey: "pictureLog") }
    }

    /// Set once the stock picture tries made under the narrow word rules have been forgotten.
    static var stockRulesWidened3: Bool {
        get { d.bool(forKey: "stockRulesWidened3") }
        set { d.set(newValue, forKey: "stockRulesWidened3") }
    }

    /// The colors the app behind Settings was last redrawn in. Settings changes `colors` at once and this when it closes,
    /// so choosing Stone never resets Today or closes Settings under your finger.
    static var colorsApplied: String {
        get { d.string(forKey: "colorsApplied") ?? colors }
        set { d.set(newValue, forKey: "colorsApplied") }
    }

    /// 0 follows the phone, 1 is always light, 2 is always dark.
    static var appearance: Int {
        get { d.integer(forKey: "appearance") }
        set { d.set(newValue, forKey: "appearance") }
    }

    /// When they come out: minutes after midnight. Default 7:30 AM.
    static var dailyMinute: Int {
        get { d.object(forKey: "dailyMinute") as? Int ?? 450 }
        set { d.set(newValue, forKey: "dailyMinute") }
    }

    /// The "Want a few each morning?" question is asked once, after the first real save (SPEC 7c story 6).
    static var askedNotifications: Bool {
        get { d.bool(forKey: "askedNotifications") }
        set { d.set(newValue, forKey: "askedNotifications") }
    }

    static var notificationsOn: Bool {
        get { d.bool(forKey: "notificationsOn") }
        set { d.set(newValue, forKey: "notificationsOn") }
    }

    /// The mailbox secret as earlier builds kept it, in plain defaults. Only `MailboxKeys.migrate` reads this, to move
    /// it into the Keychain. Nothing else may: the secret is read through `MailboxKeys`, never from here.
    static var legacyInboxKey: String? {
        get { d.string(forKey: "inboxKey") }
        set { d.set(newValue, forKey: "inboxKey") }
    }

    /// The address, for display only. The relay is the source of truth for whether it works.
    static var inboxAddress: String? {
        get { d.string(forKey: "inboxAddress") }
        set { d.set(newValue, forKey: "inboxAddress") }
    }

    /// Whether the relay holds this phone's current sealing key. False until the first mint or registration succeeds.
    static var sealingRegistered: Bool {
        get { d.bool(forKey: "sealingRegistered") }
        set { d.set(newValue, forKey: "sealingRegistered") }
    }

    /// When this phone first saw the relay holding a sealing key that is not its own. It waits a day before
    /// registering its own, so a key still on its way through iCloud Keychain is not replaced. Nil when they match.
    static var sealMismatchSince: Date? {
        get { d.object(forKey: "sealMismatchSince") as? Date }
        set { d.set(newValue, forKey: "sealMismatchSince") }
    }

    /// Mail that arrived sealed to a key this phone does not have (a new phone without iCloud Keychain). Counted and
    /// dropped; Settings shows one quiet line for a week after the last one.
    static var unopenedMail: Int {
        get { d.integer(forKey: "unopenedMail") }
        set { d.set(newValue, forKey: "unopenedMail") }
    }

    static var unopenedMailAt: Date? {
        get { d.object(forKey: "unopenedMailAt") as? Date }
        set { d.set(newValue, forKey: "unopenedMailAt") }
    }

    /// The first time this install opened. `.distantPast` for an install that was already in use before this was
    /// recorded. Shoebox Plus is offered a week after it (SPEC 9).
    static var firstOpened: Date? {
        get { d.object(forKey: "firstOpened") as? Date }
        set { d.set(newValue, forKey: "firstOpened") }
    }

    /// Who your mail is about, in your own words ("Sam, 4th grade: soccer, band").
    /// A newsletter with many dates makes posts only for the ones that match.
    static var mailFor: String {
        get { d.string(forKey: "mailFor") ?? "" }
        set { d.set(newValue, forKey: "mailFor") }
    }

    static var importChecked: Bool {
        get { d.bool(forKey: "importChecked") }
        set { d.set(newValue, forKey: "importChecked") }
    }

    static var importReport: String? {
        get { d.string(forKey: "importReport") }
        set { d.set(newValue, forKey: "importReport") }
    }

    /// The welcome post on an empty Today has been flicked up or pulled down (or this install has kept something), so it
    /// never shows again (SPEC 2.6; 1.0.1 item C). A setting, not a save: it is in no list, count or backup.
    static var welcomeSeen: Bool {
        get { d.bool(forKey: "welcomeSeen") }
        set { d.set(newValue, forKey: "welcomeSeen") }
    }

    /// Today's pick: the day it was made and the ids on it.
    static var pickDay: String? {
        get { d.string(forKey: "pickDay") }
        set { d.set(newValue, forKey: "pickDay") }
    }

    static var pickIds: [String] {
        get { d.stringArray(forKey: "pickIds") ?? [] }
        set { d.set(newValue, forKey: "pickIds") }
    }

    /// The last day Today was opened ("2026-11-19"), so coming back after time away can say what happened (GD-15).
    static var lastOpenDay: String? {
        get { d.string(forKey: "lastOpenDay") }
        set { d.set(newValue, forKey: "lastOpenDay") }
    }

    /// How many posts have been moved (Next, Put away, Delete) since the hints last started: the gesture hints show for
    /// the first 5, and start over after 14 days away (SPEC 7c story 3). A count, never a name or a post.
    static var postsSeen: Int {
        get { d.integer(forKey: "postsSeen") }
        set { d.set(newValue, forKey: "postsSeen") }
    }

    /// How many times the app has been opened (once per launch), so the lid can lift on the first three (SPEC 7c story 3).
    static var launchCount: Int {
        get { d.integer(forKey: "launchCount") }
        set { d.set(newValue, forKey: "launchCount") }
    }
}
