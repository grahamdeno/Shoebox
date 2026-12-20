import SwiftUI

/// Asked after the first save, anchored to the user's real next date.
struct NotifyAskSheet: View {
    var onDone: () -> Void
    @State private var time = DailyTime.date(fromMinute: Prefs.dailyMinute)

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Want a few each morning?")
                .typeRole(.display, weight: .bold)
                .foregroundStyle(Theme.ink)
            Text("One quiet notification when your posts are ready. Nothing else.")
                .typeRole(.body)
                .foregroundStyle(Theme.quiet)
            DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                .tint(Theme.accent)
            Spacer()
            HStack {
                Button("Not now") { onDone() }
                    .foregroundStyle(Theme.quiet)
                Spacer()
                Button("Turn on") {
                    Prefs.dailyMinute = DailyTime.minute(of: time)
                    Task { _ = await Notifier.ask(); onDone() }
                }
                .fontWeight(.semibold)
                .foregroundStyle(Theme.accent)
            }
            .typeRole(.lead)
        }
        .padding(24)
        .background(Theme.ground.ignoresSafeArea())
        .presentationDetents([.medium])
    }
}
