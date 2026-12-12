import SwiftUI

/// The one notification question, asked after the first real save, when the reason to say yes is plain (SPEC 7c story 6).
/// "Kept. Back Friday." then "Want a few each morning?", the time, Not now, Turn on. It is asked once.
enum FirstKeptAsk {
    /// Once only, and never when notifications are already on.
    static func shouldAsk(asked: Bool, notificationsOn: Bool) -> Bool { !asked && !notificationsOn }

    /// Called as a save is kept in the app. Marks the question as asked the moment it is shown, so closing the sheet
    /// any way at all never brings it back.
    @MainActor
    static func claim() -> Bool {
        guard shouldAsk(asked: Prefs.askedNotifications, notificationsOn: Prefs.notificationsOn) else { return false }
        Prefs.askedNotifications = true
        return true
    }
}

struct FirstKeptAskSheet: View {
    /// "Kept. Back Friday."
    let kept: String
    @Environment(\.dismiss) private var dismiss
    @State private var time = DailyTime.date(fromMinute: Prefs.dailyMinute)

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(kept)
                .scaledFont(size: 34, weight: .bold)
                .tracking(-0.8)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("ask.kept")
            Text("Want a few each morning?")
                .scaledFont(size: 22, weight: .semibold)
                .foregroundStyle(Theme.ink)
                .accessibilityIdentifier("ask.title")
            Text("One quiet notification when your posts are ready. Nothing else.")
                .scaledFont(size: 17)
                .foregroundStyle(Theme.quiet)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Text("Time")
                    .scaledFont(size: 17)
                    .foregroundStyle(Theme.ink)
                Spacer()
                DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .tint(Theme.accent)
            }
            .frame(minHeight: Metrics.touchMin)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 32)
        .padding(.top, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.ground.ignoresSafeArea())
        .presentationBackground(Theme.ground)
        .presentationDetents([.medium, .large])
        .safeAreaInset(edge: .bottom, spacing: 0) {
            BottomBar(leading: "Not now", leadingQuiet: true, onLeading: { dismiss() },
                      trailing: "Turn on", onTrailing: turnOn)
        }
    }

    private func turnOn() {
        Prefs.dailyMinute = DailyTime.minute(of: time)
        Task {
            _ = await Notifier.ask()
            dismiss()
        }
    }
}
