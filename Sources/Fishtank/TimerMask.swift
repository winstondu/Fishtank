import Foundation
import SwiftUI

/// Constants for the bundled blinking timer-mask font.
public enum TimerMaskFont {
    public static let postScriptName = "TimerMask-Regular"
    public static let fileName = "TimerMask-Regular.ttf"
    /// Skew applied behind `Date()` so `Text(..., style: .timer)` always counts up cleanly
    /// without crossing `0:00` when negative/positive phase offsets are applied.
    public static let defaultAnchorSkew: TimeInterval = 60
}

/// A SwiftUI mask view powered by `Text(..., style: .timer)` and `TimerMask-Regular.ttf`.
///
/// Even seconds render a solid 1em square (opaque mask) and odd seconds render an empty 1em glyph
/// (transparent mask), toggling visibility on a 2-second cycle (1s visible / 1s hidden).
/// Shifting `offset` across multiple stacked layers creates smooth multi-FPS animations on WidgetKit.
public struct TimerMask: View {
    public let anchorDate: Date
    public let offset: TimeInterval

    /// Creates a timer mask anchored `anchorSkew` seconds in the past from `referenceDate`.
    public init(
        referenceDate: Date = .now,
        anchorSkew: TimeInterval = TimerMaskFont.defaultAnchorSkew,
        offset: TimeInterval = 0
    ) {
        self.anchorDate = referenceDate.addingTimeInterval(-anchorSkew)
        self.offset = offset
    }

    public var body: some View {
        GeometryReader { geometry in
            let side = max(1, max(geometry.size.width, geometry.size.height))
            Text(anchorDate.addingTimeInterval(-offset), style: .timer)
                .font(.custom(TimerMaskFont.postScriptName, size: side))
                .foregroundStyle(.white)
                .frame(width: side * 9, height: side)
                .multilineTextAlignment(.trailing)
                .offset(x: -side * 8)
                .environment(\.locale, Locale(identifier: "en_US_POSIX"))
                .environment(\.layoutDirection, .leftToRight)
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

/// Applies `TimerMask` over any SwiftUI view, degrading gracefully to a static opacity
/// on Always-On Displays (`isLuminanceReduced`) or when Reduce Motion is enabled.
public struct TimerMaskModifier: ViewModifier {
    public let referenceDate: Date
    public let offset: TimeInterval
    public let staticFallbackOpacity: Double

    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        referenceDate: Date = .now,
        offset: TimeInterval = 0,
        staticFallbackOpacity: Double = 1.0
    ) {
        self.referenceDate = referenceDate
        self.offset = offset
        self.staticFallbackOpacity = staticFallbackOpacity
    }

    public func body(content: Content) -> some View {
        if isLuminanceReduced || reduceMotion {
            content.opacity(staticFallbackOpacity)
        } else {
            content.mask(
                TimerMask(referenceDate: referenceDate, offset: offset)
            )
        }
    }
}

public extension View {
    /// Masks this view using `TimerMask` (1s opaque / 1s transparent, shifted by `offset` seconds).
    ///
    /// - Important: The host widget extension must bundle `TimerMask-Regular.ttf` (shipped in `Fonts/`) at its `.appex`
    ///   root and list `"TimerMask-Regular.ttf"` under `UIAppFonts` in `Info.plist`.
    func timerMask(
        referenceDate: Date = .now,
        offset: TimeInterval = 0,
        staticFallbackOpacity: Double = 1.0
    ) -> some View {
        modifier(
            TimerMaskModifier(
                referenceDate: referenceDate,
                offset: offset,
                staticFallbackOpacity: staticFallbackOpacity
            )
        )
    }
}
