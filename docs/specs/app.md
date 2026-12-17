# Application shell and interaction

EtherGallop is a phone companion for one BLE Ethernet tester at a time. The tester runs all measurements. The phone uses system DNS to [convert ping domains to addresses](identity.md#ping-domain-lookup) during editing. No account or cloud sync. There are four destinations in order, Status (initial), Route, Capture and PTP. [Visual references](../previews/README.md) define panel shapes, typography, spacing, symbols, button prominence and color hierarchy for each platform. Use the same visual language for new states.

The Android launcher label is **EtherGallop**. Use the [EtherGallop silhouette](../../ios/Runner/EtherGallop.icon/Assets/EtherGallop-smooth.svg) in white on orange (`#FF8F00`) in light mode and orange on black in dark mode. Themed icons use the silhouette alone, with colors supplied by the launcher.

Android follows system brightness at launch and while running. Keep the selected tab when brightness changes. Dark mode uses the iOS black background, charcoal panels and blue accents, with brighter blue and amber for contrast on Material controls. Use green for successful diagnostics, connected states and active capture in both themes. Reserve blue accents for actions and navigation.

## Navigation

On iOS, keep the tab bar anchored to the screen bottom behind the software keyboard. Only the page resizes. Let the scroll view reveal the focused field. Dismissing the keyboard restores the page height and leaves the selected tab unchanged.

- Tap to move horizontally between pages (260 ms ease-in-out cubic). Swiping pages updates selection too. Reselecting the active tab is a no-op. Share operates on the current tab and never becomes a fifth page.
- iOS uses Cupertino styling, active blue, system brightness including native controls, and a floating native bottom bar. Use gauge, connected points, list and clock symbols, then the share action. Android uses Material, EtherGallop app bar with share action and four labeled bottom destinations. Retain safe areas, scroll clearance for the bar and keyboard, platform sheets, feedback and back/dismiss behavior.
- One session spans the app. Preserve each page's scroll, expansion, field drafts, route history and capture selection across tab switches. Leaving a tab never stops work. Pause invisible PTP animation. On return use current data. On foreground revalidate the [session](ble.md) and [refresh](report-v3.md) before calling values live.
- Keep slow work asynchronous. Taps, scrolling, field edits and sharing must remain possible while data arrives. Prevent duplicate in-flight actions. Dispose owned timers, subscriptions and editing resources on removal. An obsolete completion cannot affect a new page or tester.
- Retain explicit labels and units, screen-reader names for icon actions, expanded state, progress announcements, disabled states and text alongside status colors. Respect text scaling. Allow long names, IPv6 addresses and observed text to wrap or scroll without hiding controls.

## Status layout

Scrollable centered content, 20 logical pixels of side padding, 1080 maximum content width. Show a session error above panels. At widths below 760 use tester, Connectivity, IP diagnostics, LLDP neighbor in order, with 14 pixels between panels. From 760 use equal columns with tester, Connectivity and LLDP on the left and diagnostics on the right, gap 18. Retain expansion across data updates and relayout. No overlay blocking independent results.

Start with panel details collapsed. Keep connection status, connectivity addresses, diagnostics summary, LLDP summary and applicable actions visible. Tappable headers reveal details. Use a dash for missing values and distinguish waiting, unavailable, known empty, stale and genuine zero. Report an error near its action. Unrelated successful updates must not erase the explanation.

## Acceptance

1. On each platform navigate by tap and swipe through all pages. Share and cancel from each. Return to a draft, expanded panel and running session. Verify no duplicate connection or listener.
2. Exercise phone, landscape and both sides of the layout threshold, large text, screen reader and supported light/dark appearances. Compare fixed data to previews. Check iOS native controls on device because test renders substitute fonts and omit platform views.
3. Background mid-transfer, resume and disconnect during a modal action. No stale controls, late mutations or timer after disposal. Verify the [feature checks](../refactor/plan.md) for each page.
