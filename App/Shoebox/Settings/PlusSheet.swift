import Contacts
import SwiftUI
import UIKit

/// Shoebox Plus at a moment of intent: first newsletter free, paste demo, contacts, forwarding.
struct PlusSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var paste = ""
    @State private var showPaste = false
    @State private var price: String?
    @State private var note = ""
    @State private var walkthrough: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("One newsletter in.\nEvery date out.")
                        .typeRole(.display, weight: .bold)
                        .foregroundStyle(Theme.ink)
                    Text("Forward school email to your own Shoebox address. Your first newsletter is free.")
                        .typeRole(.body)
                        .foregroundStyle(Theme.quiet)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("SET UP ONCE")
                            .typeRole(.caption, weight: .semibold)
                            .foregroundStyle(Theme.quiet)
                        // Only once there is an address to put on the card.
                        if let address = Prefs.inboxAddress {
                            setupRow("Add Shoebox to Contacts", "So Mail fills in your address", "person.crop.circle.badge.plus") {
                                shareContact(address)
                            }
                        }
                        setupRow("Auto-forward from Gmail", "Step by step, about 2 minutes", "envelope") {
                            walkthrough = "gmail"
                        }
                        setupRow("Mail rule for iCloud", "Only the school's email moves", "icloud") {
                            walkthrough = "icloud"
                        }
                    }

                    Button("Try one newsletter free") {
                        SampleNewsletter.install(into: context)
                        dismiss()
                    }
                    .typeRole(.lead, weight: .semibold)
                    .foregroundStyle(Theme.lidInk)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(Theme.sunflower, in: Capsule())

                    Button("Paste a newsletter to see it work") { showPaste = true }
                        .typeRole(.lead, weight: .semibold)
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .background(Theme.card, in: Capsule())

                    Text("Then \(price ?? "$9.99") once · Family Sharing · No subscription")
                        .typeRole(.meta)
                        .foregroundStyle(Theme.quiet)
                        .frame(maxWidth: .infinity)
                    Text("Email posts read best with Apple Intelligence on this iPhone. Everything still works without it.")
                        .typeRole(.meta)
                        .foregroundStyle(Theme.quiet)
                    if !note.isEmpty { Text(note).typeRole(.meta).foregroundStyle(Theme.quiet) }

                    Button("Buy Shoebox Plus") {
                        Task {
                            switch await Plus.buy() {
                            case .bought: note = "Shoebox Plus is on."
                            case .pending: note = "Waiting for approval."
                            case .cancelled: break
                            case .failed: note = "Couldn't reach the App Store. Try again in a minute."
                            }
                        }
                    }
                    .typeRole(.body, weight: .semibold)
                    .foregroundStyle(Theme.accent)
                }
                .padding(24)
            }
            .background(Theme.ground)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                }
            }
            .sheet(isPresented: $showPaste) { pasteSheet }
            .sheet(item: Binding(
                get: { walkthrough.map { Walk(id: $0) } },
                set: { walkthrough = $0?.id }
            )) { item in
                walkSheet(item.id)
            }
            .task { price = await Plus.price() }
        }
    }

    private func setupRow(_ title: String, _ sub: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: symbol)
                    .frame(width: 28)
                    .foregroundStyle(Theme.accent)
                VStack(alignment: .leading) {
                    Text(title).typeRole(.body, weight: .semibold).foregroundStyle(Theme.ink)
                    Text(sub).typeRole(.meta).foregroundStyle(Theme.quiet)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Theme.quiet)
            }
            .padding(12)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var pasteSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                TextEditor(text: $paste)
                    .frame(minHeight: 200)
                    .overlay(alignment: .topLeading) {
                        if paste.isEmpty {
                            Text("Paste the newsletter's words here. Each date becomes its own post.")
                                .typeRole(.body)
                                .foregroundStyle(Theme.quiet)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 8)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                    .accessibilityLabel("The newsletter's words")
                Button("Make the posts") {
                    _ = SampleNewsletter.fromPaste(paste, into: context)
                    showPaste = false
                    dismiss()
                }
                .disabled(paste.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Spacer()
            }
            .padding()
            .navigationTitle("Paste a newsletter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showPaste = false } }
            }
        }
    }

    private func walkSheet(_ kind: String) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if kind == "gmail" {
                        Text("In Gmail on the web: Settings, See all settings, Forwarding and POP/IMAP, Add a forwarding address. Paste your Shoebox address. Then make a filter for the school's email and choose Forward it.")
                    } else {
                        Text("In iCloud Mail: Rules, Add a rule. If From contains the school's address, Forward to your Shoebox address. Only that school's mail moves.")
                    }
                }
                .padding()
            }
            .navigationTitle(kind == "gmail" ? "Gmail" : "iCloud")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { walkthrough = nil } }
            }
        }
    }

    private func shareContact(_ address: String) {
        let card = """
        BEGIN:VCARD
        VERSION:3.0
        FN:Shoebox
        EMAIL;TYPE=INTERNET:\(address)
        END:VCARD
        """
        let url = FileManager.default.temporaryDirectory.appending(path: "Shoebox.vcf")
        try? card.write(to: url, atomically: true, encoding: .utf8)
        let av = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .rootViewController?
            .present(av, animated: true)
    }
}

private struct Walk: Identifiable { var id: String }
