import EventKit
import EventKitUI
import SwiftUI
import UIKit

/// Adds a dated post to Calendar. Asks for write-only access on iOS 17+ and never crashes when access is denied
/// or EventKit is unavailable (tests, missing entitlements).
enum CalendarAdd {
    @MainActor
    static func present(for save: Save, from presenter: UIViewController? = nil) {
        guard save.eventDate != nil else { return }
        Task { @MainActor in
            let store = EKEventStore()
            let allowed = await requestAccess(store)
            guard allowed else { return }
            let event = EKEvent(eventStore: store)
            event.title = save.headline
            event.notes = [save.note, save.snippet].filter { !$0.isEmpty }.joined(separator: "\n")
            if let url = save.url { event.url = url }
            let start = save.eventDate ?? Clock.now
            event.startDate = start
            event.endDate = save.eventHasTime ? start.addingTimeInterval(3600) : start.addingTimeInterval(86_400)
            event.isAllDay = !save.eventHasTime
            event.calendar = store.defaultCalendarForNewEvents
            let editor = EKEventEditViewController()
            editor.eventStore = store
            editor.event = event
            editor.editViewDelegate = EditorDelegate.shared
            let host = presenter ?? topController()
            host?.present(editor, animated: true)
        }
    }

    private static func requestAccess(_ store: EKEventStore) async -> Bool {
        if #available(iOS 17.0, *) {
            do { return try await store.requestWriteOnlyAccessToEvents() }
            catch { return false }
        }
        return await withCheckedContinuation { cont in
            store.requestAccess(to: .event) { ok, _ in cont.resume(returning: ok) }
        }
    }

    @MainActor
    private static func topController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let root = scenes.flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController
        var top = root
        while let shown = top?.presentedViewController { top = shown }
        return top
    }

    private final class EditorDelegate: NSObject, EKEventEditViewDelegate {
        static let shared = EditorDelegate()
        func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) {
            controller.dismiss(animated: true)
        }
    }
}
