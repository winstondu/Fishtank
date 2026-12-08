# Fishtank 🐟

Continuous animation for iOS Home Screen widgets, without timeline reloads.

WidgetKit freezes `withAnimation` / `.repeatForever` on the Home Screen and rations timeline reloads. Fishtank works around this: SpringBoard ticks `Text(date, style: .timer)` itself, out of process, every second. Fishtank renders that timer in a tiny custom font where **even digits are solid squares and odd digits are blank**. Used as a SwiftUI `.mask`, the timer becomes a 2-second on/off switch that keeps running while your extension stays asleep. Stack several masks with staggered offsets and you get frame-by-frame animation at up to 8 FPS.

The technique comes from **Naoya Maeda, [Techniques for Displaying Loop Animations with WidgetKit in iOS](https://zenn.dev/naoya_maeda/articles/504cf511a1df1a?locale=en)**. Fishtank packages it as a reusable SwiftUI modifier, a deterministic 1 KB font, and an example widget.

## What's inside

| Path | What it is |
| --- | --- |
| `Sources/Fishtank/` | `TimerMask` view, `TimerMaskModifier`, and `View.timerMask(...)` |
| `Fonts/TimerMask-Regular.ttf` | The blinking mask font (1 KB) |
| `Scripts/generate_timer_mask_font.py` | Zero-dependency generator that reproduces the font byte for byte |
| `Tests/FishtankTests/` | CoreText checks on the font's metrics and glyphs |
| `Example/` | Xcode project (XcodeGen) with a widget: one fish swimming back and forth in a blue tank |
| `skills/ios-widget-timer-animation/` + `ios-widget-timer-animation.skill` | An agent skill that teaches the technique (folder and packaged `.skill`) |
| `BUILD.bazel`, `MODULE.bazel` | Bazel module `fishtank` |

## Installation

### Swift Package Manager

```swift
.package(url: "https://github.com/winstondu/Fishtank", from: "0.1.0")
```

Link the `Fishtank` product to your **widget extension**.

### Bazel (bzlmod)

```python
# MODULE.bazel
bazel_dep(name = "fishtank", version = "0.1.0")
git_override(
    module_name = "fishtank",
    remote = "https://github.com/winstondu/Fishtank.git",
    commit = "<commit sha>",
)
```

```python
# BUILD.bazel
swift_library(
    name = "MyWidgetLibrary",
    deps = ["@fishtank//:Fishtank"],
    # ...
)

ios_extension(
    name = "MyWidget",
    resources = ["@fishtank//:FishtankFontResources"],
    # ...
)
```

### Ship the font (required)

SpringBoard draws the timer text out of process, so the font must be a real bundled font of the extension:

1. Download `Fonts/TimerMask-Regular.ttf` from this repo, commit it to your own project, and add it to the widget extension so it sits at the **root of the `.appex`**. In Xcode, add it to the widget target's *Copy Bundle Resources*. With Bazel, use `@fishtank//:FishtankFontResources` as above.
2. Register it in the extension's `Info.plist`:

```xml
<key>UIAppFonts</key>
<array>
    <string>TimerMask-Regular.ttf</string>
</array>
```

Registering at runtime with `CTFontManagerRegisterFontsForURL` does **not** work.

## Usage

```swift
import Fishtank
import SwiftUI

// Blinks: visible for 1 s, hidden for 1 s, forever.
Circle()
    .fill(.orange)
    .timerMask(referenceDate: entry.date)

// Shift the phase by a fraction of a second.
Circle()
    .fill(.orange)
    .timerMask(referenceDate: entry.date, offset: -0.25)
```

`offset` shifts the 2-second cycle. Give every layer the **same `referenceDate`** (usually the timeline entry's date) so they share one clock.

### Frame-by-frame animation (the fish)

Sixteen opaque frames at 8 FPS fill one 2-second cycle:

```swift
let frameDuration = 2.0 / 16

ZStack {
    // First second: frames 0...7
    ForEach(0..<8, id: \.self) { i in
        if i == 0 {
            frame(i)
        } else {
            frame(i).timerMask(referenceDate: date, offset: -frameDuration * Double(i))
        }
    }
    // Second second: frames 8...15
    ZStack {
        ForEach(8..<16, id: \.self) { i in
            frame(i).timerMask(referenceDate: date, offset: -frameDuration * Double(i))
        }
    }
    .timerMask(referenceDate: date, offset: 1.0)
}
```

Each `frame(i)` must be opaque (background plus sprite) because the top-most visible layer is the one on screen. [`Example/FishtankWidget/FishtankWidget.swift`](Example/FishtankWidget/FishtankWidget.swift) is the complete version: the fish swims right in frames 0–7, turns around, and swims left in frames 8–15, eased so it slows at each wall.

### Accessibility and Always-On

When Reduce Motion is on or the display is luminance-reduced (Always-On), `timerMask` stops masking and shows the content at `staticFallbackOpacity` (default `1`). Pick fallbacks so a single sensible frame remains.

## Running the example

```bash
brew install xcodegen
cd Example
xcodegen generate
open FishtankExample.xcodeproj
```

Set your team under *Signing & Capabilities* for both targets (or pass `DEVELOPMENT_TEAM=...` to `xcodebuild`), run the app, then add the **Fishtank** widget from the Home Screen.

> **Test on a real iPhone.** On the iOS 27 simulator, Home Screen `Text(.timer)` does not tick, so the widget shows a single frozen frame there. The animation needs a device.

## How the mask works

- The font has `unitsPerEm = 1000`, `ascent = 1000`, `descent = 0`, and every glyph advances `1000`.
- Even digits are a full `1000 × 1000` square (opaque). Odd digits, `:`, space, `.`, `,`, and `-` are empty (transparent).
- `TimerMask` sets the timer at `side` points, gives it a `9 × side` frame, right-aligns it, and shifts it left by `8 × side` inside a clipped `side × side` box. Only the seconds ones-digit stays visible, so the mask is opaque on even seconds and clear on odd ones.
- The anchor date is skewed 60 s into the past so the timer always counts up and never crosses `0:00`. Locale is pinned to `en_US_POSIX` and layout to left-to-right.
- Never apply `.fixedSize(horizontal: true)` or `.contentTransition(.numericText())` to the mask. Both break SpringBoard's digit placement.

## Development

```bash
swift test                      # SwiftPM
bazel test //:FishtankTests     # Bazel
python3 Scripts/generate_timer_mask_font.py   # regenerate Fonts/TimerMask-Regular.ttf
```

## Agent skill

[`skills/ios-widget-timer-animation/SKILL.md`](skills/ios-widget-timer-animation/SKILL.md) teaches coding agents (Claude Code and others) how to use and debug the technique. [`ios-widget-timer-animation.skill`](ios-widget-timer-animation.skill) is the same skill packaged for one-click install.

## Credits & License

Technique: [Naoya Maeda](https://zenn.dev/naoya_maeda/articles/504cf511a1df1a?locale=en). Code is MIT licensed (see [LICENSE](LICENSE)).
