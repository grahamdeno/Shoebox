import SwiftData
import SwiftUI

/// First run, two screens. Screen 1 is the value and a sample. Screen 2 is the first save or the sample walkthrough.
/// The notification ask waits until after the first item is saved.
struct Onboarding: View {
    @Environment(\.modelContext) private var context
    var onFinish: () -> Void

    @State private var step = 0
    @State private var report = Prefs.importReport
    @State private var paste = ""
    @State private var showPaste = false

    var body: some View {
        ZStack {
            Theme.ground.ignoresSafeArea()
            if step == 0 { welcome } else { walkthrough }
        }
        .animation(.snappy, value: step)
        .task { if report == nil { report = await Backups.autoImport(context) } }
        .sheet(isPresented: $showPaste) { pasteSheet }
    }

    private func finish() {
        Prefs.onboarded = true
        onFinish()
    }

    private var welcome: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                progress(1)
                AppLogo(size: 56)
                Text("Forward the school newsletter. Every date comes back before the day.")
                    .typeRole(.display, weight: .bold)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text("One email in. Each date becomes its own reminder, for the right kid. Links, notes and things to come back to live here too.")
                    .typeRole(.body)
                    .foregroundStyle(Theme.quiet)
                previewCard
                if let report {
                    Text(report)
                        .typeRole(.body)
                        .foregroundStyle(Theme.noteInk)
                        .padding(8)
                        .background(Theme.noteFill, in: RoundedRectangle(cornerRadius: 8))
                }
                Button {
                    SampleNewsletter.install(into: context)
                    withAnimation(.snappy) { step = 1 }
                } label: {
                    Text("Try a sample newsletter free")
                        .typeRole(.lead, weight: .semibold)
                        .foregroundStyle(Theme.lidInk)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(Theme.sunflower, in: Capsule())
                }
                .buttonStyle(.plain)
                Button {
                    withAnimation(.snappy) { step = 1 }
                } label: {
                    Text("Start saving links")
                        .typeRole(.lead, weight: .semibold)
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(Theme.card, in: Capsule())
                }
                .buttonStyle(.plain)
                Text("No account. Nothing leaves your phone.")
                    .typeRole(.meta)
                    .foregroundStyle(Theme.quiet)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 24)
            .padding(.top, 56)
            .padding(.bottom, 32)
        }
    }

    private var walkthrough: some View {
        VStack(alignment: .leading, spacing: 18) {
            progress(2)
            Text("You're in.")
                .typeRole(.display, weight: .bold)
                .foregroundStyle(Theme.ink)
            Text("Today shows what is coming up. Later puts a post off. Done means you are finished. Tap a post to open it, add it to Calendar, or send it to a partner.")
                .typeRole(.body)
                .foregroundStyle(Theme.quiet)
            Spacer()
            Button("Paste a newsletter") { showPaste = true }
                .typeRole(.lead, weight: .semibold)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Theme.card, in: Capsule())
            Button("Go to Today") { finish() }
                .typeRole(.lead, weight: .semibold)
                .foregroundStyle(Theme.lidInk)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Theme.sunflower, in: Capsule())
        }
        .padding(.horizontal, 24)
        .padding(.top, 56)
        .padding(.bottom, 32)
    }

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "envelope")
                VStack(alignment: .leading) {
                    Text("Maple Grove Elementary").typeRole(.body, weight: .semibold)
                    Text("This week at Maple Grove · Nov 19").typeRole(.meta).foregroundStyle(Theme.quiet)
                }
            }
            Text("BECOMES 3 DATED POSTS")
                .typeRole(.caption, weight: .semibold)
                .foregroundStyle(Theme.quiet)
                .frame(maxWidth: .infinity)
            previewRow("MON", "30", "Picture day", "Sam")
            previewRow("THU", "3", "Early release", "Sam")
            previewRow("MON", "7", "Field trip form due", "Ava")
        }
        .padding(16)
        .background(Theme.sheet, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func previewRow(_ dow: String, _ day: String, _ title: String, _ who: String) -> some View {
        HStack {
            VStack {
                Text(dow).typeRole(.caption, weight: .semibold).foregroundStyle(Theme.quiet)
                Text(day).typeRole(.title, weight: .semibold).foregroundStyle(Theme.ink)
            }
            .frame(width: 44)
            Text(title).typeRole(.body, weight: .semibold).foregroundStyle(Theme.ink)
            Spacer()
            PersonTag(name: who)
        }
    }

    private func progress(_ n: Int) -> some View {
        HStack {
            Capsule().fill(Theme.plum).frame(width: n == 1 ? 28 : 10, height: 6)
            Capsule().fill(n == 2 ? Theme.plum : Theme.line).frame(width: n == 2 ? 28 : 10, height: 6)
            Spacer()
            Text("\(n) of 2").typeRole(.meta).foregroundStyle(Theme.quiet)
        }
    }

    private var pasteSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("Paste a newsletter to see it work")
                    .typeRole(.title, weight: .semibold)
                TextEditor(text: $paste)
                    .frame(minHeight: 180)
                    .padding(8)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
                Button("Make the posts") {
                    _ = SampleNewsletter.fromPaste(paste, into: context)
                    showPaste = false
                    finish()
                }
                .disabled(paste.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Spacer()
            }
            .padding(20)
            .background(Theme.ground)
        }
    }
}
