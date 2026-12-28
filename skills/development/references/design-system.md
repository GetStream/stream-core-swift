# StreamCoreUI design system

Shared design tokens live on `DesignSystemTokens`. Product SDKs pass the same instance into their appearance types, so Chat and Video reskin together. The rule labels are explained in the [development](../SKILL.md) skill.

## Types and ownership

- `DesignSystemTokens` has `colors` (semantic colors and `palette`), `layout` (spacing, radii, strokes, elevations) and `fonts` (shared SwiftUI typography).
- `convention` Tokens that only Chat or Video uses stay in that SDK (`ChatAppearance.colors`, `VideoAppearance.colors`). Icons and images stay there too.
- `convention` Colors use `UIColor` and fonts use SwiftUI `Font`. `UIFont` faces stay in the UIKit SDKs.
- `convention` Font style names match the ones in Chat (`Appearance.FontsSwiftUI`) and Video (`Fonts`).

## Changing tokens

Token ownership lives in `design-system-tokens` (`tokens/core`, `tokens/chat`, `tokens/video`). StreamCoreUI consumes only `build/ios/core`. To regenerate:

```sh
IOS_CORE_OUTPUT_DIR=../stream-core-swift/Sources/StreamCoreUI/DesignSystem \
  npm run build:ios
```

Then run SwiftFormat.

- `required` Do not edit the files marked "This file is auto-generated". Typography is the exception: `DesignSystemTokens+Fonts.swift` is written by hand.
- `required` The token classes stay `@unchecked Sendable`. Making them `@MainActor` breaks the Video SDK. When a regeneration drops the conformance, restore it and tell the user.
- `pitfall` Color tokens are `lazy` and derive from the palette. An override of the palette has no effect on tokens that were already read, so set it before the first read, in tests too.
- `required` `UIColor(light:dark:)` stays `internal`, because Chat has its own public helper.
- `convention` Do not link `StreamCore` separately into a target that already gets it through `StreamCoreUI`.
