import Foundation

/// What the widgets show, written by the app into the App Group and read by the widget extension.
/// The widget never opens the store: it reads this small file, so it can't lock or change a post.
/// Everything stays on the phone.
struct WidgetSnapshot: Codable, Equatable {
    /// One day: how many come out, and the first one.
    struct Day: Codable, Equatable {
        /// The start of the day this entry is for.
        var start: Date
        /// How many are on Today (for today: how many are left).
        var count: Int
        /// The first post's headline, or nil when the day is clear.
        var headline: String?
        /// Your reason for keeping it, if you gave one.
        var why: String?
        /// Its date line, like "Saturday, Nov 14 · 5:00 PM", if it has a date.
        var when: String?
        /// The first post's id; its picture, if any, is `photoURL(for:)`.
        var post: String?
        var hasPhoto: Bool = false
    }

    var written: Date
    /// "pistachio" or "stone", as chosen in Settings.
    var colors: String
    var days: [Day]

    static let group = "group.com.grahamdeno.shoebox"
    static let kind = "ShoeboxToday"

    private static var folder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appending(path: "Widget", directoryHint: .isDirectory)
    }

    static var fileURL: URL? { folder?.appending(path: "today.json") }

    static func photoURL(for post: String) -> URL? { folder?.appending(path: "\(post).jpg") }

    static func read() -> WidgetSnapshot? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    /// Writes the snapshot and the pictures it names, and removes pictures it no longer names.
    static func write(_ snapshot: WidgetSnapshot, photos: [String: Data]) {
        guard let folder, let url = fileURL else { return }
        let fm = FileManager.default
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        for (post, data) in photos {
            if let photo = photoURL(for: post) { try? data.write(to: photo, options: .atomic) }
        }
        let keep = Set(snapshot.days.compactMap { $0.hasPhoto ? $0.post.map { "\($0).jpg" } : nil })
        for name in (try? fm.contentsOfDirectory(atPath: folder.path)) ?? [] where name.hasSuffix(".jpg") && !keep.contains(name) {
            try? fm.removeItem(at: folder.appending(path: name))
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        if let data = try? encoder.encode(snapshot) { try? data.write(to: url, options: .atomic) }
    }

    /// Removes everything the widget shows (Delete everything).
    static func clear() {
        guard let folder else { return }
        try? FileManager.default.removeItem(at: folder)
    }
}

/// The links Shoebox opens from a widget, a notification or Shortcuts: `shoebox://today`, `shoebox://new`, `shoebox://box`.
enum ShoeboxLink: String {
    case today, new, box

    var url: URL { URL(string: "shoebox://\(rawValue)")! }

    init?(_ url: URL) {
        guard url.scheme == "shoebox", let host = url.host(), let link = ShoeboxLink(rawValue: host) else { return nil }
        self = link
    }
}
