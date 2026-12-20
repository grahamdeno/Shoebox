import Foundation

/// One post as the day's ranking sees it. No store, so Core can test the order.
public struct RankItem: Equatable, Sendable {
    public var id: String
    public var seenOn: Date?
    public var createdAt: Date
    public var eventDate: Date?
    public var returnDate: Date?
    /// Coming back now: put away until this morning, or dated within 5 days.
    public var returning: Bool

    public init(id: String, seenOn: Date? = nil, createdAt: Date, eventDate: Date? = nil,
                returnDate: Date? = nil, returning: Bool = false) {
        self.id = id
        self.seenOn = seenOn
        self.createdAt = createdAt
        self.eventDate = eventDate
        self.returnDate = returnDate
        self.returning = returning
    }
}

/// Today never turns into a treadmill: unseen posts rank before already-skipped ones.
public enum QueueRank {
    /// Returning posts first (soonest date), then unseen, then skipped. Oldest first inside each group.
    public static func order(_ items: [RankItem]) -> [RankItem] {
        items.sorted { a, b in
            if a.returning != b.returning { return a.returning && !b.returning }
            if a.returning && b.returning {
                let da = a.eventDate ?? a.returnDate ?? a.createdAt
                let db = b.eventDate ?? b.returnDate ?? b.createdAt
                if da != db { return da < db }
            }
            let aSeen = a.seenOn != nil
            let bSeen = b.seenOn != nil
            if aSeen != bSeen { return !aSeen && bSeen }
            if aSeen, bSeen, let x = a.seenOn, let y = b.seenOn, x != y { return x < y }
            return a.createdAt < b.createdAt
        }
    }
}

/// User-facing library tabs: Today, Later, Done, All saved.
public enum LibraryTab: String, CaseIterable, Sendable {
    case today, later, done, allSaved

    public var title: String {
        switch self {
        case .today: return "Today"
        case .later: return "Later"
        case .done: return "Done"
        case .allSaved: return "All saved"
        }
    }
}

/// Where a post sits, in the same words as the tabs.
public enum PostPlace: String, Sendable {
    case today, later, done
}

public enum LibraryState {
    /// Map stored status plus whether it is on Today now onto the unified vocabulary.
    public static func place(status: String, onToday: Bool, deleted: Bool = false) -> PostPlace? {
        if deleted { return nil }
        if status == "kept" { return .done }
        if onToday { return .today }
        return .later
    }

    public static func matches(tab: LibraryTab, place: PostPlace) -> Bool {
        switch tab {
        case .allSaved: return true
        case .today: return place == .today
        case .later: return place == .later
        case .done: return place == .done
        }
    }
}

/// The daily notification names the first post, never a generic count alone.
public enum NotificationCopy {
    public static func title(firstHeadline: String, count: Int) -> String {
        let name = firstHeadline.trimmingCharacters(in: .whitespacesAndNewlines)
        let lead = name.isEmpty ? "Today" : name
        if count <= 1 { return lead }
        return "\(lead), plus \(count - 1) more"
    }
}
