import SwiftUI

/// The words along the bottom of first run: a quiet word on the left, the action on the right,
/// straight on the ground with no bar behind them. Same as Scales.
struct BottomBar: View {
    var leading: String?
    var leadingQuiet = false
    var onLeading: () -> Void = {}
    var trailing: String
    var onTrailing: () -> Void

    var body: some View {
        HStack {
            if let leading {
                Button(action: onLeading) {
                    Text(leading)
                        .foregroundStyle(Theme.quiet)
                        .frame(minWidth: 64, minHeight: Metrics.touchMin, alignment: .leading)
                        .contentShape(Rectangle())
                }
            }
            Spacer()
            Button(action: onTrailing) {
                Text(trailing)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.formAction)
                    .frame(minWidth: 64, minHeight: Metrics.touchMin, alignment: .trailing)
                    .contentShape(Rectangle())
            }
        }
        .scaledFont(.lead)
        .buttonStyle(.plain)
        .padding(.horizontal, 32)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background(Theme.ground)
    }
}


/// The chevron at the end of a row: the `chevron.right` symbol, hidden from VoiceOver (the row says it opens something).
struct Chevron: View {
    var color: Color = Theme.quiet

    var body: some View {
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(color)
            .accessibilityHidden(true)
    }
}

/// A message and, when there is one, a word to act on it ("Undo"): a word on glass, 16 pt corners, never a filled shape
/// (SPEC 7c story 11). Used for Undo after a move and for "Saved" after an edit, always over a photo or the Shoebox.
struct UndoWord: View {
    let text: String
    var action: String? = "Undo"
    var onAction: () -> Void = {}

    var body: some View {
        HStack(spacing: 2) {
            Text(text).opacity(0.85).padding(.leading, 16).padding(.trailing, action == nil ? 16 : 0)
            if let action {
                Button(action, action: onAction)
                    .fontWeight(.bold)
                    .padding(.horizontal, 14)
                    .frame(minHeight: Metrics.touchMin)
            }
        }
        .scaledFont(.meta)
        .frame(minHeight: Metrics.touchMin)
        .foregroundStyle(Theme.onPhoto)
        .glassEffect(.regular.tint(Theme.shade.opacity(0.35)), in: RoundedRectangle(cornerRadius: Metrics.wordRadius, style: .continuous))
    }
}

/// SF Pro at a named style's size at the default text size, growing with the person's text size (Dynamic Type) through
/// that style's own text style. Call sites name a style, never a number (SPEC 7c story 11, design/tokens.json `font.size`).
struct ScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight

    init(_ style: TypeStyle, weight: Font.Weight) {
        _size = ScaledMetric(wrappedValue: style.size, relativeTo: style.textStyle)
        self.weight = weight
    }

    /// The one size that is not a step: a headline set as large as it fits (34 to 44), scaling with Large Title.
    init(fitting size: CGFloat, weight: Font.Weight) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: TypeStyle.display.textStyle)
        self.weight = weight
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight))
    }
}

/// The named type styles, each tied to a Dynamic Type style: caption 13 (Footnote), meta 15 (Subheadline), body 17 (Body),
/// lead 19 (Title 3), title 22 (Title 2), writing 24 (Title 2), headline 28 (Title 1), display 34 (Large Title), day 120
/// (Large Title, scaled). Tracking is set only at 28 and up.
enum TypeStyle: CaseIterable {
    case caption, meta, body, lead, title, writing, headline, display, day

    var size: CGFloat {
        switch self {
        case .caption: TypeRamp.caption
        case .meta: TypeRamp.meta
        case .body: TypeRamp.body
        case .lead: TypeRamp.lead
        case .title: TypeRamp.title
        case .writing: TypeRamp.writing
        case .headline: TypeRamp.headline
        case .display: TypeRamp.display
        case .day: TypeRamp.day
        }
    }

    var textStyle: Font.TextStyle {
        switch self {
        case .caption: .footnote
        case .meta: .subheadline
        case .body: .body
        case .lead: .title3
        case .title, .writing: .title2
        case .headline: .title
        case .display, .day: .largeTitle
        }
    }

    /// Whether tracking may be set on this style: 28 pt and up only.
    var allowsTracking: Bool { size >= 28 }
}

/// The sizes of the named styles at the default text size. Matches design/tokens.json `font.size`.
enum TypeRamp {
    static let caption: CGFloat = 13
    static let meta: CGFloat = 15
    static let body: CGFloat = 17
    static let lead: CGFloat = 19
    static let title: CGFloat = 22
    static let writing: CGFloat = 24
    static let headline: CGFloat = 28
    static let display: CGFloat = 34
    static let day: CGFloat = 120
}

extension View {
    func scaledFont(_ style: TypeStyle, weight: Font.Weight = .regular) -> some View {
        modifier(ScaledFont(style, weight: weight))
    }

    /// For the one headline that is set as large as it fits.
    func scaledFont(fitting size: CGFloat, weight: Font.Weight = .regular) -> some View {
        modifier(ScaledFont(fitting: size, weight: weight))
    }
}
