import SwiftUI
import XCTest
@testable import Shoebox

/// SPEC 7c stories 10 and 11 (the 1.2 design pass, the system): contrast of quiet text, the named type styles, no size
/// caps, one word-style for Undo. What can only be judged by eye is in the PR's phone checklist.
final class SystemTests: XCTestCase {
    private var root: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private func source(_ rel: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(rel), encoding: .utf8)
    }

    // MARK: Contrast, computed from the Theme values themselves

    /// The dark value of `static let <name> = adaptive(light:, dark:, ...)` in Theme.swift.
    private func darkHex(_ name: String, in theme: String) throws -> UInt32 {
        let pattern = "static let \(name) = adaptive\\(light: 0x[0-9A-Fa-f]{6}, dark: (0x[0-9A-Fa-f]{6})"
        let re = try NSRegularExpression(pattern: pattern)
        let m = try XCTUnwrap(re.firstMatch(in: theme, range: NSRange(theme.startIndex..., in: theme)), "no \(name) in Theme.swift")
        let hex = String(theme[Range(m.range(at: 1), in: theme)!].dropFirst(2))
        return try XCTUnwrap(UInt32(hex, radix: 16))
    }

    private func luminance(_ hex: UInt32) -> Double {
        func channel(_ shift: UInt32) -> Double {
            let c = Double((hex >> shift) & 0xFF) / 255
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
    }

    private func ratio(_ a: UInt32, _ b: UInt32) -> Double {
        let (hi, lo) = (max(luminance(a), luminance(b)), min(luminance(a), luminance(b)))
        return (hi + 0.05) / (lo + 0.05)
    }

    func testQuietTextMeetsAAOnEverySurfaceItSitsOn() throws {
        let theme = try source("Shared/Theme.swift")
        let quiet = try darkHex("quiet", in: theme)
        XCTAssertEqual(quiet, 0xD6C8D8, "quiet text is #D6C8D8 on sheets (SPEC 7c story 10)")
        for surface in ["ground", "sheet", "card"] {
            let bg = try darkHex(surface, in: theme)
            let r = ratio(quiet, bg)
            XCTAssertGreaterThanOrEqual(r, 4.5, "quiet on \(surface): \(String(format: "%.2f", r)) to 1")
        }
    }

    func testCardsUseTheSpecifiedColor() throws {
        XCTAssertEqual(try darkHex("card", in: source("Shared/Theme.swift")), 0x4A3352)
    }

    func testBoneOnTheBoxAndOnPhotoShadesReadsAtAA() {
        XCTAssertGreaterThanOrEqual(ratio(0xF1E9D8, 0x6A4F73), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(0xF1E9D8, 0x1A1020), 4.5)
    }

    // MARK: Named type styles

    func testEachStyleMapsToItsTextStyle() {
        let expected: [(TypeStyle, CGFloat, Font.TextStyle)] = [
            (.caption, 13, .footnote), (.meta, 15, .subheadline), (.body, 17, .body), (.lead, 19, .title3),
            (.title, 22, .title2), (.writing, 24, .title2), (.headline, 28, .title), (.display, 34, .largeTitle),
            (.day, 120, .largeTitle),
        ]
        XCTAssertEqual(expected.count, TypeStyle.allCases.count, "every style is covered")
        for (style, size, text) in expected {
            XCTAssertEqual(style.size, size, "\(style) size")
            XCTAssertEqual(style.textStyle, text, "\(style) text style")
        }
    }

    func testTrackingIsOnlyAllowedAt28AndUp() {
        for style in TypeStyle.allCases { XCTAssertEqual(style.allowsTracking, style.size >= 28, "\(style)") }
    }

    // MARK: Source scans

    private func swiftFiles(under dirs: [String]) -> [URL] {
        var out: [URL] = []
        for d in dirs {
            guard let e = FileManager.default.enumerator(at: root.appendingPathComponent(d), includingPropertiesForKeys: nil) else { continue }
            for case let url as URL in e where url.pathExtension == "swift" { out.append(url) }
        }
        return out
    }

    func testNoDynamicTypeCapRemains() throws {
        for url in swiftFiles(under: ["App/Shoebox", "Shared", "Share", "Widget"]) {
            let text = try String(contentsOf: url, encoding: .utf8)
            XCTAssertFalse(text.contains("dynamicTypeSize(..."), "\(url.lastPathComponent) still caps Dynamic Type")
        }
    }

    func testNoCallSiteNamesANumberForType() throws {
        for url in swiftFiles(under: ["App/Shoebox", "Shared", "Share", "Widget"]) {
            let text = try String(contentsOf: url, encoding: .utf8)
            XCTAssertFalse(text.contains("scaledFont(size:"), "\(url.lastPathComponent) still sets a type size by number")
        }
    }

    func testNoHeadlineIsScaledDownTo80Percent() throws {
        let card = try source("App/Shoebox/Today/PostCard.swift")
        XCTAssertFalse(card.contains("minimumScaleFactor(0.8)"))
    }

    func testChevronsAreTheSymbolAndNoTextArrowsRemain() throws {
        for url in swiftFiles(under: ["App/Shoebox", "Shared"]) {
            let text = try String(contentsOf: url, encoding: .utf8)
            XCTAssertFalse(text.contains("\\u{203A}") || text.contains("Text(\"›\")"), "\(url.lastPathComponent) draws a text chevron")
        }
        XCTAssertTrue(try source("Shared/Surface.swift").contains("chevron.right"))
    }

    func testUndoIsAWordNotAPill() throws {
        for url in swiftFiles(under: ["App/Shoebox", "Shared"]) {
            let text = try String(contentsOf: url, encoding: .utf8)
            XCTAssertFalse(text.contains("UndoPill"), "\(url.lastPathComponent) still uses UndoPill")
        }
        let surface = try source("Shared/Surface.swift")
        XCTAssertTrue(surface.contains("struct UndoWord"))
        XCTAssertFalse(surface.contains("Capsule()"))
    }

    func testNoFilledShapeBehindTheReason() throws {
        let opened = try source("App/Shoebox/Today/OpenedView.swift")
        XCTAssertFalse(opened.contains("tint(Theme.lid"), "the opened post's reason is never filled")
    }

    func testSettingsSaysPostsEachDay() throws {
        let settings = try source("App/Shoebox/Settings/SettingsView.swift")
        XCTAssertTrue(settings.contains("\"Posts each day\""))
        XCTAssertFalse(settings.contains("\"Each day\""))
    }
}
