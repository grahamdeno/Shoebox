import QuickLook
import SwiftUI
import UIKit

/// A post opened full screen. Photo at the top when there is one, then title, date, actions, and the words
/// on a solid surface so nothing floats raw over a busy picture. Bring back and Done sit in a clear footer.
struct OpenedView: View {
    let save: Save
    var onClose: () -> Void
    var onNotNow: () -> Void
    var onPutAway: () -> Void
    var onBringBack: () -> Void
    var onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var closing = false
    @State private var gone = false
    @State private var showEdit = false
    @State private var savedFlash = false
    @State private var acted = false
    @State private var previewFile: URL?
    @State private var showPhoto = false

    private func once(_ move: @escaping () -> Void) -> () -> Void {
        { guard !acted else { return }; acted = true; move() }
    }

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

    private var showsPhoto: Bool {
        guard save.imageData != nil else { return false }
        if save.imageSource == "stock" { return Prefs.stockPictures }
        return true
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.ground.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if showsPhoto, let data = save.imageData, let image = UIImage(data: data) {
                        Button { showPhoto = true } label: {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(maxWidth: .infinity)
                                .frame(height: 220)
                                .clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("View photo")
                    }

                    if !save.forWhom.isEmpty { PersonTag(name: save.forWhom) }
                    Text(save.headline)
                        .typeRole(.display, weight: .bold)
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let when = save.whenLine { DateChip(text: when) }

                    if !save.note.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("YOUR NOTE")
                                .typeRole(.caption, weight: .semibold)
                                .foregroundStyle(Theme.quiet)
                            Text(save.note)
                                .typeRole(.lead, weight: .semibold)
                                .foregroundStyle(Theme.ink)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.lid.opacity(0.28), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    HStack(spacing: 10) {
                        if save.eventDate != nil {
                            Button { CalendarAdd.present(for: save) } label: {
                                Label("Add to Calendar", systemImage: "calendar.badge.plus")
                                    .typeRole(.body, weight: .semibold)
                                    .foregroundStyle(Theme.lidInk)
                                    .lineLimit(1)
                                    .padding(.horizontal, 12)
                                    .frame(maxWidth: .infinity, minHeight: Metrics.touchMin)
                                    .background(Theme.sunflower, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        ShareLink(item: save.shareText) {
                            Label(save.eventDate != nil ? "Share" : "Send to Partner", systemImage: "square.and.arrow.up")
                                .typeRole(.body, weight: .semibold)
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                                .padding(.horizontal, 12)
                                .frame(maxWidth: .infinity, minHeight: Metrics.touchMin)
                                .background(Theme.card, in: Capsule())
                        }
                    }

                    if save.fileData != nil {
                        Button { previewFile = FileKeeper.tempURL(for: save) } label: {
                            Text("Open \(save.fileName ?? "the file")")
                                .typeRole(.body, weight: .semibold)
                                .foregroundStyle(Theme.ink)
                        }
                        .quickLookPreview($previewFile)
                    }

                    if let url = save.url {
                        Link(destination: url) {
                            Text("Open the page on \(save.host ?? "the web")")
                                .typeRole(.body, weight: .semibold)
                                .foregroundStyle(Theme.ink)
                        }
                    }

                    if !reading.characters.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(save.kind == .email ? "FROM THE NEWSLETTER" : "THE POST")
                                .typeRole(.caption, weight: .semibold)
                                .foregroundStyle(Theme.quiet)
                            Text(reading)
                                .typeRole(.body)
                                .foregroundStyle(Theme.ink)
                                .textSelection(.enabled)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.sheet, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    if let back = save.returnsLine(now: Clock.now) {
                        Label(back, systemImage: "bell")
                            .typeRole(.body)
                            .foregroundStyle(Theme.quiet)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    if !save.forWhom.isEmpty {
                        HStack {
                            Label("For", systemImage: "person.2")
                            Spacer()
                            Text(save.forWhom)
                        }
                        .typeRole(.body)
                        .foregroundStyle(Theme.ink)
                        .padding(14)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    Text(save.byline())
                        .typeRole(.caption)
                        .foregroundStyle(Theme.quiet)

                    if save.imageSource == "stock", let credit = save.imageCredit {
                        Text(credit).typeRole(.caption).foregroundStyle(Theme.quiet)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 64)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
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
                .allowsHitTesting(false)
            }
        }
        .background(Theme.ground.ignoresSafeArea())
        .task { if save.enrichedAt == nil { await Relay.enrich(save) } }
        .onDisappear { gone = true }
        .onChange(of: previewFile) { old, new in if new == nil { FileKeeper.cleanUp(old) } }
        .sheet(isPresented: $showEdit) {
            EditSheet(save: save, onSaved: flashSaved, onDelete: once(onDelete))
        }
        .fullScreenCover(isPresented: $showPhoto) {
            photoViewer
        }
    }

    private func flashSaved() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(.snappy) { savedFlash = true }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation { savedFlash = false }
        }
    }

    private var photoViewer: some View {
        ZStack(alignment: .topTrailing) {
            Theme.shade.ignoresSafeArea()
            if let data = save.imageData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Button("Close") { showPhoto = false }
                .typeRole(.body, weight: .semibold)
                .foregroundStyle(Theme.bone)
                .padding(16)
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

    private var topWords: some View {
        VStack {
            HStack {
                Button(action: close) {
                    Image(systemName: "chevron.down")
                        .typeRole(.body, weight: .semibold)
                        .foregroundStyle(Theme.ink)
                        .frame(width: Metrics.touchMin, height: Metrics.touchMin)
                        .background(Theme.card, in: Circle())
                }
                .accessibilityLabel("Close")
                Spacer()
                Button { showEdit = true } label: {
                    Label("Edit", systemImage: "pencil")
                        .typeRole(.body, weight: .semibold)
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 14)
                        .frame(minHeight: Metrics.touchMin)
                        .background(Theme.card, in: Capsule())
                }
                .accessibilityLabel("Edit")
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
    }

    private var strip: some View {
        HStack(spacing: 12) {
            if save.status == .kept {
                Button(action: once(onBringBack)) {
                    Text("Bring back")
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.sunflower, in: Capsule())
                        .foregroundStyle(Theme.lidInk)
                }
            } else {
                Button(action: once(onNotNow)) {
                    Label("Later", systemImage: "clock")
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.card, in: Capsule())
                }
                Button(action: once(onPutAway)) {
                    Label("Done", systemImage: "checkmark")
                        .lineLimit(1)
                        .foregroundStyle(Theme.lidInk)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.sunflower, in: Capsule())
                }
            }
        }
        .typeRole(.body, weight: .semibold)
        .foregroundStyle(Theme.ink)
        .buttonStyle(.plain)
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
        .background(Theme.ground)
    }
}
