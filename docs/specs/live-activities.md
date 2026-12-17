# Live Activities and Android notifications

Show the selected tester’s Ethernet status while the phone is locked. Tapping the Lock Screen card, expanded Dynamic Island or Android notification opens EtherGallop. The tester runs the [diagnostics](diagnostics.md). Opening or updating a card never starts a test.

## Session and reconnect

Use the [shared BLE connection](ble.md) and one card per tester. Start monitoring after the first protected refresh or when reconnecting to a saved tester. While reconnecting, clear both addresses and all measurements. Show “Reconnecting” and a grey logo where the logo is visible. Detailed status lights remain yellow.

Keep one connection pending across power cycles. After 30 continuous minutes offline, stop reconnecting and remove the card. Retain the saved tester for the next foreground visit. A successful secure reconnect resets the deadline. **Disconnect** cancels monitoring immediately and forgets the tester. Replacement or revoked access must clear the previous session. After force quit, system termination or reboot, reopen the app to resume.

## Status rules

Use the current [Report v3](report-v3.md) connection and family sections. Reject results from a previous tester, link, address or run, even when the IP string repeats. Only IPv4 determines the overall light and iOS failure gradient. Use each family’s direct IP ping (`ping1111`) to its configured destination. A private target only proves reachability to that network. Gateway ping results never affect these indicators.

The table describes the IPv4 state used for the overall light. DHCP affects the light. Both platforms show address pills and independent Internet pings without a DHCP column.

| Evidence | Light | Link | DHCP | Ping IPv4 |
| --- | --- | --- | --- | --- |
| Waiting for connection report | Yellow | Checking | — | — |
| Ethernet disabled | Neutral | Disabled | — | — |
| Ethernet enabled, no carrier | Red | Down | — | — |
| Carrier up, waiting for IPv4 | Yellow | Up | Acquiring | — |
| No IPv4 lease after 8 seconds | Red | Up | Timed out | — |
| Invalid IPv4 address | Red | Up | Invalid | — |
| Lease present, ping pending or running | Yellow | Up | OK | Waiting or Testing |
| Completed with at least one reply | Green | Up | OK | OK |
| Failed or completed with zero replies | Red | Up | OK | Failed |
| Ping skipped or unavailable after recovery | Red | Up | OK | Skipped or Unavailable |
| Connection report unavailable after recovery | Red | Unavailable | — | — |

Start the [DHCP](connectivity.md) wait when carrier is up without an IPv4 lease. Reset it on link change or lease loss. IPv6 readiness never ends the wait. Accept a late lease immediately. On iOS, for every red state, fade **dark orange at the bottom** to **transparent at the top**, leaving the system background visible. Remove the gradient on recovery. Keep labels readable in light and dark modes.

## Native presentation

Use the [EtherGallop logo](../../ios/TesterActivity/Assets.xcassets/EtherGallop.imageset/EtherGallop.svg) in the iOS Lock Screen header, compact and minimal Dynamic Island, and the Android system notification icon. The Android vector uses the same path centered in a square. Color the logo using the overall IPv4 light with two overrides.

- While the tester is connected and Ethernet is down or disabled, show white.
- While reconnecting to a disconnected tester, show grey `#888888` until the activity ends or the tester reconnects.

These overrides affect only the logo and notification accent. Keep the existing detailed lights, iOS failure gradient and reconnect deadline.

### iOS Lock Screen (16.1 and later) and Android notification

On iOS, show the same 23-point logo as the compact Dynamic Island beside **EtherGallop**. In light mode, use a black rounded background to keep the white logo visible. VoiceOver or TalkBack announces the current status.

Place **IPv4** and **IPv6** pills in the upper-right corner, in that order. Use white text on green when the family has a valid current address and white on grey otherwise. A failed or pending ping leaves a configured pill green. VoiceOver or TalkBack announces the family and configuration state. While the tester is offline, use this space for Reconnecting or Paused.

Show **Link**, **Ping IPv4** and **Ping IPv6** below the header. Each ping shows its own result. Use an em dash (—) when that family has no address, even if an old result exists. For a configured family, show Waiting, Testing, OK, Failed, Skipped or Unavailable. Keep a working IPv6 result visible through an IPv4 DHCP timeout.

### Other surfaces and lifecycle

In both expanded views, place each family label and dot above its address. In Dynamic Island, use body text for IPv4 and callout text for IPv6 (one point smaller at default size). Allow two lines for long addresses. Keep 4 points of horizontal padding and no extra bottom padding. Indent both address values by 6 additional points on the leading edge. On Android, fit each address on one line, shrinking long IPv6 values as needed. Use the same CIDR prefixes as [Connectivity](connectivity.md).

- **Dynamic Island** — Show a single tinted logo in compact and minimal Dynamic Island views. In the expanded view show IPv4 and IPv6 with separate status dots. Keep addresses visible during testing and show a dash for missing addresses. Mark addresses privacy-sensitive and give lights spoken labels.
- **iOS capabilities** — Under Background Modes, enable only Uses Bluetooth LE accessories (`bluetooth-central`) for tester events. Leave Background processing off. The app schedules no `BGProcessingTask` work. Keep `NSBluetoothAlwaysUsageDescription` for Bluetooth consent and `NSSupportsLiveActivities` for local Live Activities in [Runner’s Info.plist](../../ios/Runner/Info.plist).
- **iOS lifecycle** — Start locally in the foreground and update during Bluetooth wakes. Respect disabled activities and dismissal. After system expiry, a new activity can start on the next foreground visit. On iOS 16.2 and later, use the stale date to show a DHCP timeout or paused monitoring while suspended. Enforce the deadline on the next wake. Older iOS versions without Live Activities retain the in-app dashboard.
- **Android** — Use one ongoing, low-importance notification for the connected-device foreground service. Keep the native notification background in every state, without a gradient. Leave the app name and icon to the system header. Show the family pills and Link, Ping IPv4 and Ping IPv6 in the collapsed and expanded cards. Only the private expanded card includes address values and dots. Hide addresses while offline and on the public Lock Screen. Request immediate display with the full EtherGallop silhouette as the status bar icon. Request the same tint as the compact Dynamic Island logo. Android controls icon visibility and normally renders the status bar silhouette in monochrome. Keep status text on the card. Request notification permission separately on Android 13 and later. Denial must leave in-app testing usable.

## Acceptance checks

1. Lock each phone with a saved tester powered off. Power it on, off and on again. Verify fresh secured results without reopening the app, duplicate cards or stale green lights.
2. Drop carrier, withhold DHCP and block ping separately. Restore each and verify the light, labels and iOS-only gradient. Check partial replies and conflicting gateway and Internet results. On both platforms, test each family alone and both together. Confirm absent families show a grey pill and an em dash. Block Internet ping with a valid address and verify the pill stays green while its ping fails.
3. Check both tap targets on iOS, Android notification taps, long addresses, privacy, screen readers, dismissal and denied permissions.
4. Leave the tester offline for 30 minutes. Verify monitoring pauses, then resumes on foreground return. Disconnect manually and confirm another power cycle does not reconnect.
