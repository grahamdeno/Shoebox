/// First run is two screens (SPEC 7c story 6). The first is this one: the icon, the promise, Start. The second is Today
/// itself, with the welcome post that teaches the moves by doing them. Nothing else is asked here: the notification
/// question comes after the first real save (`FirstKeptAsk`).
struct Onboarding: View {
    @Environment(\.modelContext) private var context
    var onFinish: () -> Void

    @State private var report = Prefs.importReport

    var body: some View {
        ZStack {
            Theme.ground.ignoresSafeArea()
            welcome
        }
        .task { if report == nil { report = await Backups.autoImport(context) } }
    }

    private func finish() {
        Prefs.onboarded = true
        onFinish()
    }

    // MARK: Screens

    private var welcome: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                AppLogo(size: 120).padding(.bottom, 16)
                title("Keep it.\nIt comes back to you.")
                para("Keep what you mean to come back to. Each morning a few come out of the box, with your reason on top.")
                if let report {
                    Text(report)
                        .scaledFont(size: 16)
                        .foregroundStyle(Theme.noteInk)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Theme.noteFill, in: RoundedRectangle(cornerRadius: 4))
                }
            }
            .padding(.horizontal, 32)
            .padding(.top, 80)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            BottomBar(trailing: "Start", onTrailing: finish)
        }
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .scaledFont(size: 34, weight: .semibold)
            .tracking(-0.8)
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func para(_ text: String) -> some View {
        Text(text)
            .scaledFont(size: 18)
            .lineSpacing(3)
            .foregroundStyle(Theme.quiet)
            .fixedSize(horizontal: false, vertical: true)
    }
}
