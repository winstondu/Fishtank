---
name: ios-widget-timer-animation
description: Animate iOS WidgetKit Home Screen widgets continuously (swimming sprites, pulsing dots, ripples, frame loops) using the Fishtank package — a blinking TrueType mask font + Text(..., style: .timer) + SwiftUI .mask(). Use when adding or debugging live widget animations that must run without timeline reloads.
---

# iOS WidgetKit Timer-Mask Animation (Fishtank)

WidgetKit freezes standard SwiftUI animations (`withAnimation`, `.repeatForever`) on the Home Screen and throttles timeline reloads. To animate continuously at up to 8 FPS without waking the widget extension, pair SpringBoard's out-of-process `Text(..., style: .timer)` with a custom blinking mask font. The [Fishtank](https://github.com/winstondu/Fishtank) package packages this up.

Reference technique: [Naoya Maeda — Techniques for Displaying Loop Animations with WidgetKit in iOS](https://zenn.dev/naoya_maeda/articles/504cf511a1df1a?locale=en).

## Package Layout

- `Sources/Fishtank/TimerMask.swift` — `TimerMask`, `TimerMaskModifier`, `TimerMaskFont`, and `View.timerMask(referenceDate:offset:staticFallbackOpacity:)`
- `Fonts/TimerMask-Regular.ttf` — 1 KB TrueType blinking mask font (PostScript name `TimerMask-Regular`)
- `Scripts/generate_timer_mask_font.py` — zero-dependency deterministic `.ttf` generator
- `Tests/FishtankTests/TimerMaskTests.swift` — CoreText validation of font metrics and glyph bounds
- `BUILD.bazel` / `MODULE.bazel` — Bazel module `fishtank`: `@fishtank//:Fishtank` and `@fishtank//:FishtankFontResources`
- `Example/` — XcodeGen project with a widget that swims one fish back and forth (`Example/FishtankWidget/FishtankWidget.swift`)

## How the Mask Works

1. **Glyph design** (`unitsPerEm = 1000`, `ascent = 1000`, `descent = 0`):
   - Even digits (`0, 2, 4, 6, 8`): solid `1000 × 1000` square → **opaque mask (visible)**.
   - Odd digits (`1, 3, 5, 7, 9`) and punctuation (`:`, space, `.`, `,`, `-`): empty glyph → **transparent mask (hidden)**.
   - Every glyph advances `1000`, so nothing jitters across minute/hour rollovers.
2. **Isolating the seconds ones-digit:** `Text(anchorDate - offset, style: .timer)` ticks at 1 Hz in SpringBoard. Inside a `.clipped()` `GeometryReader`, the text gets a `9 × side` frame, right alignment, and `.offset(x: -side * 8)`, so only the last digit lands inside `[0, side]`.
3. **2-second cycle per mask:** each `TimerMask` is ~1 s visible / ~1 s hidden. Staggering `offset` across stacked layers produces motion (`0.125 s` step = **8 FPS**).

## Usage

### 1. Add the dependency

**SwiftPM / Xcode:** add `https://github.com/winstondu/Fishtank` and link the `Fishtank` product to the widget extension target. Copy `Fonts/TimerMask-Regular.ttf` from the repo into your project and add it to the widget target's *Copy Bundle Resources* (SwiftPM resources land in a sub-bundle, not the `.appex` root).

**Bazel (bzlmod):**
```python
# MODULE.bazel
bazel_dep(name = "fishtank", version = "0.1.0")
git_override(
    module_name = "fishtank",
    remote = "https://github.com/winstondu/Fishtank.git",
    commit = "<commit sha>",
)

# BUILD.bazel
swift_library(name = "WidgetLibrary", deps = ["@fishtank//:Fishtank"], ...)
ios_extension(name = "Widget", resources = ["@fishtank//:FishtankFontResources"], ...)
```

**Either way**, register the font in the widget extension's `Info.plist`:
```xml
<key>UIAppFonts</key>
<array>
    <string>TimerMask-Regular.ttf</string>
</array>
```

### 2. Pulsing ripple (8 FPS, translucent layers)

```swift
import Fishtank

ForEach(0..<rings.count, id: \.self) { idx in
    Circle()
        .fill(accent.opacity(rings[idx].opacity))
        .frame(width: d * rings[idx].scale, height: d * rings[idx].scale)
        .timerMask(referenceDate: entry.date, offset: -0.125 * Double(idx))
}
```

### 3. Opaque frame loop (16 frames across 2 s) — e.g. a swimming fish

Each frame must be an **opaque full-size layer** (background + sprite), because the top-most visible layer is the frame on screen.

- **Early half (`0 ..< 8`):** frame `0` is unmasked; frames `1 ..< 8` use `.timerMask(referenceDate: date, offset: -0.125 * Double(i))`.
- **Late half (`8 ..< 16`):** each frame uses `.timerMask(referenceDate: date, offset: -0.125 * Double(i))`, and the whole late-half `ZStack` is wrapped in `.timerMask(referenceDate: date, offset: 1.0)` so it only shows during the second half of the cycle.

See `Example/FishtankWidget/FishtankWidget.swift` for the complete fish: left → right in frames 0–7, mirrored right → left in frames 8–15, eased with a half cosine.

## Non-Negotiable Rules & Pitfalls

- **Never use `.fixedSize(horizontal: true)` or `.contentTransition(.numericText())` on the mask:** both break SpringBoard's trailing-digit placement and stall or misalign the mask.
- **Skew `anchorDate` into the past (`-60 s`):** `TimerMask` subtracts `TimerMaskFont.defaultAnchorSkew` so the timer counts up from `1:00` and never crosses `0:00` when negative offsets apply.
- **Force `en_US_POSIX` and `.leftToRight`** (already done inside `TimerMask`) so locale digits or RTL don't break alignment.
- **Bundle the `.ttf` at the `.appex` root AND list it in `UIAppFonts`:** SpringBoard renders the timer out of process; `CTFontManagerRegisterFontsForURL` at runtime is not enough.
- **Pass the same `referenceDate`** (the timeline entry date) to every layer so they share one phase.
- **Always-On Display & Reduce Motion:** `TimerMaskModifier` swaps to `staticFallbackOpacity` when `isLuminanceReduced` or `accessibilityReduceMotion` is true. Choose fallbacks so one sensible static frame remains.

## Verification Checklist

1. Font tests: `swift test` or `bazel test //:FishtankTests` in a Fishtank checkout; `bazel test @fishtank//:FishtankTests` from a repo that depends on it.
2. The built `.appex` contains `TimerMask-Regular.ttf` at its root and lists it under `UIAppFonts`.
3. **Check on a physical iPhone.** Simulator SpringBoard may not tick `Text(.timer)` on the Home Screen (seen on the iOS 27 simulator), so a simulator can show a frozen frame even when the code is correct.
