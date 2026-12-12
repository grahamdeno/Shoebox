import QuickLook
import SwiftUI
import UIKit

/// A post opened full screen: the picture behind (darker than on Today, so the words lead), the words on
/// Liquid Glass, and the same two moves as Today as words at the bottom: Next and Put away.
/// A put away post has one word instead: Bring back. Edit is a word at the top right.
struct OpenedView: View {
    let save: Save
    var onClose: () -> Void
    var onNotNow: () -> Void
    var onPutAway: () -> Void
    var onBringBack: () -> Void
    var onDelete: () -> Void

    /// Close asks the host to clear its item. If the host's change is swallowed by another presentation in flight,
    /// this cover dismisses itself a moment later. It never does both at once: two dismissals in the same frame
    /// are what made Close unreliable, and a second tap on Close is ignored.
    @Environment(\.dismiss) private var dismiss
    @State private var closing = false
    @State private var gone = false
    @State private var showEdit = false
    @State private var savedFlash = false
    /// One move per opening. A second tap before the post closes would take its Undo copy after the first move,
    /// and Undo would put it back to the wrong place.
    @State private var acted = false
    @State private var previewFile: URL?

    private func once(_ move: @escaping () -> Void) -> () -> Void {
        { guard !acted else { return }; acted = true; move() }
    }

    /// The full text with links made tappable: the email, the note, or the page's text.
    private var reading: AttributedString {
        let text = save.body.isEmpty ? save.snippet : save.body
        var out = AttributedString(text)
        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
            for m in detector.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                guard let url = m.url, let r = Range(m.range, in: text), let ar = Range(r, in: out) else { continue }
                out[ar].link = url
                out[ar].underlineStyle = .single
            }
        }
        return out
    }

    /// The header, left aligned, in Today's order (SPEC 7c story 6): for whom, the reason in Sunflower (words, never a
    /// filled shape), the headline, the date line, when you'll see it again, the source.
    private var header: some View {
        let now = Clock.now
        return VStack(alignment: .leading, spacing: 8) {
            if !save.forWhom.isEmpty {
                Text(save.forWhom)
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(save.imageData == nil ? Theme.sunflower : Theme.onPhoto)
                    .accessibilityLabel("For \(save.forWhom)")
            }
            if !save.note.isEmpty {
                Text(save.note)
                    .scaledFont(size: 19, weight: .semibold)
                    .foregroundStyle(Theme.sunflower)
                    .accessibilityIdentifier("opened.reason")
            }
            Text(save.headline)
                .scaledFont(size: 34, weight: .bold)
                .tracking(-0.6)
                .foregroundStyle(Theme.onPhoto)
                .textSelection(.enabled)
            // The day it is about, right under the headline (GD-9).
            if let when = save.panelDateLine(now: now) {
                Text(when)
                    .scaledFont(size: 19, weight: .semibold)
                    .foregroundStyle(Theme.onPhoto)
            }
            if let again = ReturnLine.seeAgain(save, now: now) {
                Text(again)
                    .scaledFont(size: 17)
                    .foregroundStyle(Theme.onPhoto.opacity(0.9))
                    .accessibilityIdentifier("opened.again")
            }
            Text(save.panelSource(now: now))
                .scaledFont(size: 15)
                .foregroundStyle(Theme.onPhoto.opacity(0.8))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .shadow(color: Theme.shade.opacity(0.35), radius: 12, y: 2)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            backdrop

            ScrollView {
                VStack(spacing: 16) {
                    // The photo shows through first; the words sit low, like a poster.
                    Color.clear.frame(height: save.imageData == nil ? 120 : 330)

                    header
                        .padding(.horizontal, 12)

                    if save.fileData != nil {
                        Button { previewFile = FileKeeper.tempURL(for: save) } label: {
                            Text("Open \(save.fileName ?? "the file")")
                                .scaledFont(size: 16, weight: .semibold)
                                .foregroundStyle(Theme.onPhoto)
                                .lineLimit(1)
                                .padding(.horizontal, 18)
                                .frame(minHeight: Metrics.touchMin)
                                .glassEffect(.regular.tint(Theme.shade.opacity(0.35)), in: RoundedRectangle(cornerRadius: Metrics.wordRadius, style: .continuous))
                                .contentShape(RoundedRectangle(cornerRadius: Metrics.wordRadius, style: .continuous))
                        }
                        .buttonStyle(GlassPress())
                        // Attached here, not to the whole screen, so it does not compete with the Edit sheet.
                        .quickLookPreview($previewFile)
                    }

                    if let url = save.url {
                        Link(destination: url) {
                            Text("Open the page on \(save.host ?? "the web")")
                                .scaledFont(size: 16, weight: .semibold)
                                .foregroundStyle(Theme.onPhoto)
                                .padding(.horizontal, 18)
                                .frame(minHeight: Metrics.touchMin)
                                .glassEffect(.regular.tint(Theme.shade.opacity(0.35)), in: RoundedRectangle(cornerRadius: Metrics.wordRadius, style: .continuous))
                                .contentShape(RoundedRectangle(cornerRadius: Metrics.wordRadius, style: .continuous))
                        }
                        .buttonStyle(GlassPress())
                    }

                    if !reading.characters.isEmpty {
                        Text(reading)
                            .scaledFont(size: 18)
                            .lineSpacing(6)
                            .foregroundStyle(Theme.onPhoto)
                            .tint(Theme.onPhoto)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(22)
                            .glassEffect(.regular.tint(Theme.shade.opacity(min(0.7, grade.glassTint + 0.2))), in: RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
                    }

                    if save.imageSource == "stock", let credit = save.imageCredit {
                        creditLine(credit)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            // Pull down from the top to close, as in Photos (GD-10). Close at the top left stays.
            .onScrollGeometryChange(for: CGFloat.self) { geo in
                geo.contentOffset.y + geo.contentInsets.top
            } action: { _, pulled in
                if pulled < -Metrics.pullToClose, !closing {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    close()
                }
            }
            .accessibilityAction(.escape) { close() }
            .safeAreaInset(edge: .bottom, spacing: 0) { strip }

            topWords

            if savedFlash {
                VStack {
                    UndoPill(text: "Saved", action: nil).padding(.top, 10)
                    Spacer()
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
                .allowsHitTesting(false)
            }
        }
        .environment(\.colorScheme, .dark)
        .task { if save.enrichedAt == nil { await Relay.enrich(save) } }
        .onDisappear { gone = true }
        .onChange(of: previewFile) { old, new in if new == nil { FileKeeper.cleanUp(old) } }
        // Outside the dark override, so the edit screen follows the app's own look.
        .sheet(isPresented: $showEdit) {
            EditSheet(save: save, onSaved: flashSaved, onDelete: once(onDelete))
        }
    }

    /// The sure sign that an edit was kept.
    private func flashSaved() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(.snappy) { savedFlash = true }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation { savedFlash = false }
        }
    }

    /// The photo, full screen and still while the words scroll over it. Without one,
    /// Plum lit warm from the top corner so the glass still has something to sit on.
    private var backdrop: some View {
        GeometryReader { geo in
            // The words start about 330 pt down, so the subject sits in the space above them.
            ZStack {
                PostPhoto(id: save.id, data: save.imageData, topClear: 100, bottomClear: max(0, geo.size.height - 330))
                // Darker than on Today: a little over everything, a lot behind the words.
                Theme.shade.opacity(save.imageData == nil ? 0 : 0.22)
                if save.imageData != nil {
                    LinearGradient(stops: [.init(color: .clear, location: 0.0),
                                           .init(color: Theme.shade.opacity(0.28), location: 0.34),
                                           .init(color: Theme.shade.opacity(0.52), location: 0.7),
                                           .init(color: Theme.shade.opacity(0.62), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
            }
        }
        .ignoresSafeArea()
    }

    /// Pixabay's credit for a stock picture, small, under the words.
    @ViewBuilder
    private func creditLine(_ credit: String) -> some View {
        let text = Text(credit)
            .scaledFont(size: 13)
            .foregroundStyle(Theme.onPhoto.opacity(0.75))
            .shadow(color: Theme.shade.opacity(0.4), radius: 2, y: 1)
        if let s = save.imageCreditURL, let url = URL(string: s) {
            Link(destination: url) { text.underline() }
        } else {
            text
        }
    }

    private func close() {
        guard !closing else { return }
        closing = true
        onClose()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            if !gone { dismiss() }
        }
    }

    private var grade: PhotoGrade { PhotoCache.grade(id: save.id, data: save.imageData) }

    /// Close at the left, Edit at the right.
    private var topWords: some View {
        VStack {
            HStack {
                glassWord("Close") { close() }
                Spacer()
                glassWord("Edit") { showEdit = true }
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
    }

    private func glassWord(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.onPhoto)
                .padding(.horizontal, 16)
                .frame(minHeight: Metrics.touchMin)
                // Not .interactive(): interactive glass takes the touch for its own bounce, and the button
                // then often never gets the tap. That was the Close that pressed but did not close.
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: Metrics.wordRadius, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: Metrics.wordRadius, style: .continuous))
        }
        .buttonStyle(GlassPress())
    }

    /// The two moves, as words on glass. A put away post has one: Bring back.
    private var strip: some View {
        HStack {
            if save.status == .kept {
                Spacer()
                Button(action: once(onBringBack)) {
                    Text("Bring back").frame(minWidth: 88, minHeight: 52, alignment: .trailing).contentShape(Rectangle())
                }
            } else {
                Button(action: once(onNotNow)) {
                    Text("Next").frame(minWidth: 88, minHeight: 52, alignment: .leading).contentShape(Rectangle())
                }
                Spacer()
                Button(action: once(onPutAway)) {
                    Text("Put away").frame(minWidth: 88, minHeight: 52, alignment: .trailing).contentShape(Rectangle())
                }
            }
        }
        .scaledFont(size: 18, weight: .semibold)
        .foregroundStyle(Theme.onPhoto)
        .buttonStyle(.plain)
        .padding(.horizontal, 22)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }
}

/// A press you can see without interactive glass: the word dips a little while held.
private struct GlassPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}
