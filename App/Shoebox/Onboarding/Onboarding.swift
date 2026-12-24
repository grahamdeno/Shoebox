import SwiftData
import SwiftUI

/// First run, two screens. Screen 1 is what Shoebox does. Screen 2 is how to save, with the first save one tap away.
/// Email is never offered here (SPEC 6); it is in Settings, with Shoebox Plus. The notification ask waits until after the first item is saved.
struct Onboarding: View {
    @Environment(\.modelContext) private var context
    var onFinish: () -> Void

    @State private var step = 0
    @State private var report = Prefs.importReport

    var body: some View {
        ZStack {
            Theme.ground.ignoresSafeArea()
            if step == 0 { welcome } else { saveFromAnywhere }
        }
        .animation(.snappy, value: step)
        .task { if report == nil { report = await Backups.autoImport(context) } }
    }

    private func finish() {
        Prefs.onboarded = true
        onFinish()
    }

    private var welcome: some View {
        page(1) {
            AppLogo(size: 72)
            Text("Keep it. It comes back to you.")
                .typeRole(.display, weight: .bold)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("Keep what you mean to come back to. Each morning a few come out of the box, with your reason on top.")
                .typeRole(.body)
                .foregroundStyle(Theme.quiet)
                .fixedSize(horizontal: false, vertical: true)
            examplePost
            if let report {
                Text(report)
                    .typeRole(.body)
                    .foregroundStyle(Theme.noteInk)
                    .padding(8)
                    .background(Theme.noteFill, in: RoundedRectangle(cornerRadius: 8))
            }
        } actions: {
            main("Start") { withAnimation(.snappy) { step = 1 } }
            Text("No account. Your posts stay on your phone.")
                .typeRole(.meta)
                .foregroundStyle(Theme.quiet)
                .frame(maxWidth: .infinity)
        }
    }

    private var saveFromAnywhere: some View {
        page(2) {
            Text("Save from anywhere.")
                .typeRole(.display, weight: .bold)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            numbered(1, "Tap Share in Safari or any app, then Shoebox.", "Not in the row? Swipe to the end, tap More, add Shoebox.")
            numbered(2, "Say why you kept it.", "Name a day, like \u{201C}weekend\u{201D}, and that is when it comes back.")
            numbered(3, "It comes back on Today.", "Each post says when it comes back, and why.")
        } actions: {
            main("Keep something now") {
                finish()
                Router.shared.pending = .new
            }
            Button { finish() } label: {
                Text("Go to Today")
                    .typeRole(.lead, weight: .semibold)
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(Theme.card, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    /// The words scroll at large text sizes; the buttons stay in view.
    private func page<Words: View, Actions: View>(_ n: Int, @ViewBuilder words: () -> Words,
                                                  @ViewBuilder actions: () -> Actions) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                progress(n)
                words()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.top, 56)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 12) { actions() }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 16)
                .background(Theme.ground)
        }
    }

    private func main(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .typeRole(.lead, weight: .semibold)
                .foregroundStyle(Theme.lidInk)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Theme.sunflower, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    /// One post as Today shows it: what was kept, your reason, and when it comes back.
    private var examplePost: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Pumpkin soup recipe")
                .typeRole(.title, weight: .semibold)
                .foregroundStyle(Theme.ink)
            VStack(alignment: .leading, spacing: 4) {
                Text("YOUR NOTE")
                    .typeRole(.caption, weight: .semibold)
                    .foregroundStyle(Theme.quiet)
                Text("Make it this weekend")
                    .typeRole(.lead, weight: .semibold)
                    .foregroundStyle(Theme.ink)
            }
            .padding(.leading, 12)
            .overlay(alignment: .leading) { Rectangle().fill(Theme.lid).frame(width: 3) }
            Label("Back Saturday: you said weekend.", systemImage: "bell")
                .typeRole(.meta)
                .foregroundStyle(Theme.quiet)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Theme.sheet, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("An example post. Pumpkin soup recipe. Your note: Make it this weekend. Back Saturday: you said weekend.")
    }

    private func numbered(_ n: Int, _ head: String, _ more: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text("\(n)")
                .typeRole(.title, weight: .semibold)
                .foregroundStyle(Theme.ink)
                .frame(minWidth: 24, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                Text(head).typeRole(.lead, weight: .semibold).foregroundStyle(Theme.ink)
                Text(more).typeRole(.body).foregroundStyle(Theme.quiet)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func progress(_ n: Int) -> some View {
        HStack {
            Capsule().fill(Theme.plum).frame(width: n == 1 ? 28 : 10, height: 6)
            Capsule().fill(n == 2 ? Theme.plum : Theme.line).frame(width: n == 2 ? 28 : 10, height: 6)
            Spacer()
            Text("\(n) of 2").typeRole(.meta).foregroundStyle(Theme.quiet)
        }
    }
}
