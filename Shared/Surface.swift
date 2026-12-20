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
        .scaledFont(size: 19)
        .buttonStyle(.plain)
        .padding(.horizontal, 32)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background(Theme.ground)
    }
}


/// A small pill with a message and, when there is one, a word to act on it ("Undo").
/// Used for Undo after a move and for "Saved" after an edit.
struct UndoPill: View {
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
        .scaledFont(size: 14)
        .frame(minHeight: action == nil ? 40 : 0)
        .foregroundStyle(Theme.ground)
        .background(Theme.ink, in: Capsule())
    }
}

/// SF Pro at the size it has at the default text size, growing with the person's text size (Dynamic Type).
/// The UX audit found every size fixed (docs/audit/08-ux-audit.md): `.font(.system(size:))` never grows.
struct ScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight

    init(size asked: CGFloat, weight: Font.Weight) {
        // Every size lands on the type ramp, so the app has a few sizes, not thirteen (GD-22).
        let size = TypeRamp.nearest(asked)
        // Titles grow more slowly than body text, as the system's own styles do.
        let style: Font.TextStyle = size >= 28 ? .largeTitle : size >= 20 ? .title3 : size <= 13 ? .footnote : .body
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
        self.weight = weight
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight))
    }
}

/// The type ramp, at the default text size: caption, meta, body, lead, title, writing, headline, display. Matches
/// design/tokens.json `font.size`.
enum TypeRole {
    case caption, meta, body, lead, title, writing, headline, display

    var size: CGFloat {
        switch self {
        case .caption: return TypeRamp.caption
        case .meta: return TypeRamp.meta
        case .body: return TypeRamp.body
        case .lead: return TypeRamp.lead
        case .title: return TypeRamp.title
        case .writing: return TypeRamp.writing
        case .headline: return TypeRamp.headline
        case .display: return TypeRamp.display
        }
    }
}

enum TypeRamp {
    static let caption: CGFloat = 13
    static let meta: CGFloat = 15
    static let body: CGFloat = 17
    static let lead: CGFloat = 19
    static let title: CGFloat = 22
    static let writing: CGFloat = 24
    static let headline: CGFloat = 28
    static let display: CGFloat = 34
    static let all: [CGFloat] = [caption, meta, body, lead, title, writing, headline, display]

    /// The ramp step nearest a size; between two, the larger, so nothing shrinks by rounding.
    static func nearest(_ size: CGFloat) -> CGFloat {
        all.min { a, b in
            let da = abs(a - size), db = abs(b - size)
            return da == db ? a > b : da < db
        } ?? size
    }
}

extension View {
    func scaledFont(size: CGFloat, weight: Font.Weight = .regular) -> some View {
        modifier(ScaledFont(size: size, weight: weight))
    }

    func typeRole(_ role: TypeRole, weight: Font.Weight = .regular) -> some View {
        modifier(ScaledFont(size: role.size, weight: weight))
    }
}
