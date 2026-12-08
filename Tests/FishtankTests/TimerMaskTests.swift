import CoreGraphics
import CoreText
import Foundation
import Fishtank
import XCTest

final class TimerMaskTests: XCTestCase {
    /// Locates `Fonts/TimerMask-Regular.ttf` relative to this source file.
    private func fontURL() throws -> URL {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // FishtankTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // package root
            .appendingPathComponent("Fonts/\(TimerMaskFont.fileName)")
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: url.path])
        }
        return url
    }

    private func glyphInfo(in font: CTFont, character: Character) -> (advance: CGFloat, bounds: CGRect, hasPath: Bool) {
        var utf16 = Array(String(character).utf16)
        var glyphs = [CGGlyph](repeating: 0, count: utf16.count)
        let mapped = CTFontGetGlyphsForCharacters(font, &utf16, &glyphs, utf16.count)
        XCTAssertTrue(mapped, "Expected glyph mapping for '\(character)'")
        var advance = CGSize.zero
        CTFontGetAdvancesForGlyphs(font, .horizontal, [glyphs[0]], &advance, 1)
        let path = CTFontCreatePathForGlyph(font, glyphs[0], nil)
        let bounds = path?.boundingBoxOfPath ?? .zero
        return (advance.width, bounds, path != nil && !bounds.isEmpty)
    }

    func testTimerMaskFontLoadsInCoreTextWithUniformAdvances() throws {
        let url = try fontURL()
        let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor]
        let descriptor = try XCTUnwrap(descriptors?.first, "CoreText failed to parse \(TimerMaskFont.fileName)")
        let font = CTFontCreateWithFontDescriptor(descriptor, 100, nil)

        XCTAssertEqual(CTFontCopyPostScriptName(font) as String, TimerMaskFont.postScriptName)
        XCTAssertEqual(CTFontGetAscent(font), 100, accuracy: 0.5)
        XCTAssertEqual(CTFontGetDescent(font), 0, accuracy: 0.5)

        for even in ["0", "2", "4", "6", "8"] {
            let info = glyphInfo(in: font, character: Character(even))
            XCTAssertEqual(info.advance, 100, accuracy: 0.5)
            XCTAssertTrue(info.hasPath, "Even digit \(even) should be opaque")
            XCTAssertEqual(info.bounds.width, 100, accuracy: 1.0)
            XCTAssertEqual(info.bounds.height, 100, accuracy: 1.0)
        }

        for odd in ["1", "3", "5", "7", "9"] {
            let info = glyphInfo(in: font, character: Character(odd))
            XCTAssertEqual(info.advance, 100, accuracy: 0.5)
            XCTAssertFalse(info.hasPath, "Odd digit \(odd) should be transparent")
        }

        for punct in [":", " "] {
            let info = glyphInfo(in: font, character: Character(punct))
            XCTAssertEqual(info.advance, 100, accuracy: 0.5)
            XCTAssertFalse(info.hasPath)
        }
    }
}
