import Foundation

/// How many times each post was put off with Later. Lives in the App Group, so the store does not migrate.
struct SkipLog {
    static let shared = SkipLog()
    private let key = "skipLog"
    private var d: UserDefaults { AppGroup.defaults }

    func count(_ id: UUID) -> Int {
        (d.dictionary(forKey: key) as? [String: Int])?[id.uuidString] ?? 0
    }

    @discardableResult
    func bump(_ id: UUID) -> Int {
        var all = (d.dictionary(forKey: key) as? [String: Int]) ?? [:]
        let n = (all[id.uuidString] ?? 0) + 1
        all[id.uuidString] = n
        d.set(all, forKey: key)
        return n
    }

    func set(_ id: UUID, _ n: Int?) {
        var all = (d.dictionary(forKey: key) as? [String: Int]) ?? [:]
        if let n, n > 0 { all[id.uuidString] = n } else { all.removeValue(forKey: id.uuidString) }
        d.set(all, forKey: key)
    }

    func clear() { d.removeObject(forKey: key) }
}
