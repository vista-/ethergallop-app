# App refactor plan

## Purpose and status

This plan records the code review and guides the refactor on the `refactor` branch.
Update the progress table after each working commit.
Keep each commit small and keep all tests green.

The app is an iOS MVP. The Android project contains a default Flutter shell.
The Android manifest declares Bluetooth permissions. The app requests runtime permission before BLE operations.
The Android application ID is `horse.ip.ethergallop`.
Do not claim Android support until a device test confirms BLE and share behavior.

Baseline on 2026-11-29: 115 tests pass. The editor reports no problems.
Three handover documents had local changes before this plan started.
Keep those changes outside refactor commits unless the owner asks otherwise.

## Review method

I read the Dart source, tests, platform settings, and firmware handover documents.
I checked the public functions, state owners, asynchronous paths, and test cases.
I ran the full test suite and checked editor diagnostics.
The review does not prove physical BLE behavior or Android behavior.

## Code review findings

| Priority | Area | Evidence | Required change |
| --- | --- | --- | --- |
| High | Route state and view | `route_probe_page.dart` owns commands, report matching, statistics, report text, and widgets. | Move probe state and report formatting into a testable controller. Keep text input and layout in the page. |
| High | BLE responsibilities | `ethergallop_ble_client.dart` owns scanning, connection recovery, report transfer, commands, and capture storage. | Extract one coherent behavior at a time. Preserve generation checks, retries, and cleanup. |
| High | Android readiness | `android/app/src/main/AndroidManifest.xml` has no BLE permissions. `android/app/build.gradle.kts` uses a sample application ID. | Decide the Android view policy. Add platform configuration and device tests in a separate delivery phase. |
| Medium | Dashboard state | `main.dart` updates a timer and progress flags from `build`. It also holds share orchestration and all dashboard panels. | Move progress state into a controller. Move dashboard widgets into feature files without changing the layout. |
| Medium | Capture state and view | `capture_page.dart` owns lifecycle stop, display filter, paused rows, decoding cache, and widgets. | Move capture presentation state behind a controller. Keep scroll position and text input in the widget. |
| Medium | Capture lifecycle owner | `capture_page.dart` stops capture on background entry. The app keeps that page mounted through a tab wrapper. | Move the background rule to an app-owned controller before Android navigation changes. |
| Medium | Report data | `ethergallop_report.dart` validates the envelope, but `section()` returns dynamic maps. Views repeat key checks. | Add typed accessors only for fields used by several features. Keep raw sections for compatibility. |
| Medium | Route export coupling | `main.dart` reads route report text through a `GlobalKey` on `RouteProbePageState`. | Expose route report state through a feature controller when the route state moves. |
| Medium | Public documentation | Most public Dart classes and functions lack Dartdoc. Protocol limits and state transitions are hard to find. | Document public contracts and non-obvious state changes during each extraction. |
| Low | Shared formatting | `main.dart`, `share_report.dart`, and `capture_page.dart` format related fields separately. | Share a formatter only where output must be identical. Keep different display needs separate. |
| Low | Source layout | `lib/` has 27 Dart files in one folder. `test/` also keeps all tests in one folder. | Group files by feature and owner after Android views work. Move one boundary per commit. |

The capture parser, filter parser, report transfer, PCAP writer, and share formatters already have focused tests.
Keep their wire behavior stable. Do not rewrite them to match a folder pattern.
The current `EtherGallopClient` interface supports test clients. Keep that test seam.

### Baseline source map

| Source | Current owner | Main tests |
| --- | --- | --- |
| `main.dart` | App root, share actions, dashboard, connection controls, and report panels. | `widget_test.dart`, `share_report_test.dart` |
| `route_probe_page.dart` | Route commands, statistics, CLI text, and Route widgets. | `route_probe_page_test.dart`, `widget_test.dart` |
| `capture_page.dart` | Capture controls, lifecycle, display state, and packet details. | `widget_test.dart` |
| `ethergallop_ble_client.dart` | BLE connection, report transfer, capture sessions, and device commands. | `ethergallop_ble_client_test.dart` |
| `ethergallop_report.dart` | Report envelope and chunk protocol. | `ethergallop_report_test.dart` |
| `capture.dart` | Capture status, fragment assembly, and packet decoding. | `capture_test.dart` |
| `capture_filter.dart` | Display filter parsing and matching. | `capture_filter_test.dart` |
| `capture_dns.dart`, `capture_network_protocols.dart` | Protocol detail decoders. | `capture_dns_test.dart`, `capture_test.dart` |
| `share_report.dart`, `share_export.dart`, `pcap_export.dart` | Export text, PDF, share calls, and PCAP bytes. | Matching export tests and `widget_test.dart` |

### Change risks

- A route controller must ignore stale reports after a target change or disconnect.
- A capture controller must stop a session on background entry, even during a start request.
- A BLE extraction must keep connection generation and capture operation checks together.
- A report accessor must not treat an absent section as a failed test.
- Export text changes can affect files that users compare or process.
- Native Cupertino controls can need different behavior on Android.

The existing tests cover parsers and many widget paths.
They do not cover every BLE event order, a real bond, or Android permissions.
Add focused controller tests before moving asynchronous state.
Keep the current widget tests as integration checks.

## Target boundaries

Use one shared Dart feature layer for iOS and Android.
The feature layer owns report interpretation, probe state, capture state, and export text.
The BLE adapter owns plugin calls and GATT lifecycle.
Widgets own layout, input controls, navigation, and scroll position.
The app root owns client creation and disposal.

Use `ChangeNotifier` for this refactor.
The app has little stored state, and the current controllers already use it.
Do not add Riverpod or BLoC without a new state need.
Do not add a package for this refactor without a measured need.
Create a controller only when a page has state or behavior that needs a non-widget test.
Keep one source of truth for each state value.
Pass the existing client interface into controllers.

### Dependency direction

`widgets -> feature controllers -> EtherGallopClient -> BLE plugin`

`widgets -> pure report and capture models`

`feature controllers -> pure report and capture models`

Do not import Flutter widgets into pure models or protocol code.
Keep BLE plugin types at the client boundary where possible.
Keep platform layout choices outside the shared feature layer.

## Behavior that must stay stable

- Reconnect to the saved tester when Bluetooth becomes ready.
- Read a fresh report snapshot after reconnect. Do not use a prior notification as the snapshot.
- Match chunk frames by revision, index, count, and total length.
- Keep command writes and report completion separate.
- Stop capture when the app enters the background. Do not start it automatically later.
- Keep up to 2,000 capture records and preserve loss counters.
- Keep the current display filter syntax and its limits.
- Preserve ping stop behavior while one request is in flight.
- Preserve the existing iPhone and iPad layout during shared logic work.
- Keep report Markdown, PDF, and PCAP output compatible with current tests.

## Documentation rule

Use ASD-STE100 style in this plan and in new or changed inline documentation.
Use short active sentences. Use one term for one concept.
Keep each sentence at 20 words or fewer when practical.
Document every public function, class, and controller action that a caller uses.
For private helpers, document behavior only when code does not show the reason.
For state machines, record valid states, guards, timeouts, and cleanup rules.
For complex views, explain layout limits and accessibility rules near the code.
Do not write comments that repeat a function name or an obvious statement.

## Work chunks

Each chunk ends with a working commit. Run focused tests, all tests, and analyzer checks.
Update this plan in the same commit as the related code.
Do not edit the three pre-existing handover changes.

| ID | Work | Acceptance | Status |
| --- | --- | --- | --- |
| R0 | Record review, baseline, boundaries, and open decisions. | Plan names risks and checks. | Complete |
| R1 | Extract route statistics and CLI report formatting from the widget. | Output stays byte-for-byte compatible. Focused tests pass. | Complete |
| R2 | Move ping and MTR sequencing into a route controller. | Page holds only input and layout state. Stop and reconnect tests pass. | Complete |
| R3a | Move capture display filter and paused list into a capture controller. | Filter errors and live resume tests pass. | Complete |
| R3b | Give an app-owned controller the background stop rule. | Background and in-flight start tests pass. | Complete |
| R4a | Extract capture record storage and counters from the BLE client. | Session and record limit tests pass. No GATT behavior changes. | Complete |
| R4b | Extract report transfer orchestration from the BLE client. | Revision, retry, and reconnect tests pass. | Complete |
| R5a | Extract dashboard connectivity progress state. | Progress tests pass. The build method has no timer side effects. | Complete |
| R5b | Extract share title and action orchestration. | Share tests pass. App root keeps the sheet and navigation. | Complete |
| R5c | Move dashboard widgets out of the app root. | Layout tests pass without visible changes. | Complete |
| R5d | Split dashboard panels by feature. | Panel tests pass without visible changes. | Complete |
| R5e | Move shared dashboard widgets into a common view file. | Feature panels use common views without cross-feature imports. | Complete |
| R6 | Add typed report accessors where repeated dynamic reads remain. | Parsing rejects bad inputs. Existing report output stays stable. | Complete |
| R7 | Add missing Dartdoc and explain complex protocol and view code. | Public functions have useful contracts. Analyzer and tests pass. | Complete |
| R8a | Add a Material app shell on Android. | Platform widget tests pass. iOS shell stays stable. | Complete |
| R8b1 | Add Material controls for Status, Route, and Capture. | Feature tests pass on Android and iOS. | Complete |
| R8b2 | Review Android colors, typography, spacing, and scroll behavior. | Android views use Material theme values. Narrow view tests pass. | Complete |
| R8c1 | Declare Android Bluetooth permissions. | Manifest parses and matches plugin and Android guidance. | Complete |
| R8c2 | Add an Android runtime permission request flow. | Scan and connect wait for permission. Denial and retry tests pass. | Complete |
| R8d | Verify Android BLE, export, and release setup. | Device checks pass. Owner sets signing. | Application ID set; device and signing work needed |
| R9a | Move app and dashboard files into owner folders. | Imports resolve. App and dashboard tests pass. | Complete |
| R9b | Group route, capture, and sharing files by feature. | Imports resolve. Feature tests pass. | Complete |
| R9c | Group pure protocol files and the BLE adapter by owner. | Dependency direction stays stable. Protocol and BLE tests pass. | Complete |
| R9d | Align tests with moved source files and remove unused import shims. | All tests pass. Test names show ownership. | Complete |

## Verification for each chunk

1. Read callers and tests before changing a function.
2. Add or adjust a focused test for changed logic.
3. Run focused tests and the full test suite.
4. Check analyzer errors and formatting.
5. Review the diff for behavior changes and unrelated edits.
6. Update this plan and make one atomic commit on `refactor`.

Test real hardware before an Android release.
Check Bluetooth permission prompts, bonding, long GATT reads, MTU 23, reconnection, and capture start and stop.
Check PDF and PCAP sharing on both platforms.
Check large text, dark mode, screen reader labels, and narrow screens.

## Architecture decisions

- Android uses Material controls. iOS keeps Cupertino controls. Both views must look native.
- Shared feature logic keeps `ChangeNotifier`. State needs do not justify a new package.
- BLoC is outside this refactor.

## Folder structure decision

The flat source folders make feature ownership hard to see. Current imports mostly follow the target dependency direction.
Use feature folders first. Add a deeper folder only when it has a clear owner and enough files.
Keep app composition in `lib/app/`. Group dashboard, route, capture, and sharing files in `lib/features/`.
Keep pure report and capture code in `lib/domain/`. Keep the BLE adapter in `lib/data/ble/`.
Place shared view code in `lib/shared/` only when two features use it.
Move tests with the related source in small steps. Keep broad app tests as integration tests.
Use import shims only while callers move. Remove each shim when it has no callers.
Do not split a large source file only because it is large. Split it when one owner or contract is clear.
Do not mix these file moves with Android view changes.

### Current source layout

| Folder | Owner |
| --- | --- |
| `lib/app/` | App setup and navigation. |
| `lib/features/dashboard/` | Status views and connectivity progress. |
| `lib/features/route/` | Route view, controller, and report text. |
| `lib/features/capture/` | Capture view and session state. |
| `lib/features/sharing/` | Report export and share actions. |
| `lib/domain/` | Capture, report, and protocol data. |
| `lib/data/ble/` | Bluetooth access and report transfer. |

Focused tests use the same owners under `test/`. Broad app tests stay at the test root.
`lib/main.dart` stays as the Flutter entry point. No other import shim remains.

## Android delivery checks

The Android project has a Material shell and requests Bluetooth permission before BLE operations.
The application ID uses `horse.ip.ethergallop`. The release build uses a debug signing key.
Confirm the signing owner before a release build.
The [native control package metadata](https://pub.dev/api/packages/cupertino_native_better/versions/2.14.0) declares iOS and macOS plugins only.
Check each control's Dart fallback before the Android view is selected.
The manifest follows [Android Bluetooth guidance](https://developer.android.com/develop/connectivity/bluetooth/bt-permissions) and the [BLE plugin setup](https://pub.dev/packages/flutter_reactive_ble).
The app does not derive location from tester scan results.

1. Use Material controls on Android. Keep feature controllers independent of platform views.
2. Check each native Cupertino control on Android. Replace controls that do not work there.
3. Add the Bluetooth permissions that the selected Android API levels require.
4. Request runtime permissions before scanning. Test denial and later grant.
5. Test scan, bond, reconnect, report transfer, capture, and route commands on a device.
6. Test Markdown, PDF, and PCAP export with Android share targets.
7. Set the release application ID and signing configuration with the owner.

The current test suite cannot prove Android Bluetooth or share behavior.

## Progress log

- 2026-11-30: Built and launched the debug app on a connected iPhone 15 Pro. BLE connected and a report transfer completed. Manual view and export checks remain.
- 2026-11-29: Recorded the source map and change risks after the baseline review.
- 2026-11-29: Reviewed source and test folders. Added staged moves by feature and owner.
- 2026-11-29: Added a Material Android shell and share UI. All 140 tests pass. Feature pages still need Material controls.
- 2026-11-29: Added Material feature controls and narrow Route coverage. All 145 tests pass. Android style review remains.
- 2026-11-29: Used Material colors, fonts, icons, and scrollbars in Android feature views. Checked narrow Route layout.
- 2026-11-29: Added capture, report, and export API comments. Reviewed the comments against current behavior.
- 2026-11-29: Extracted route statistics and CLI formatting. An exact-output test and all 116 tests pass.
- 2026-11-29: Moved route sequencing into an app-owned controller. Removed the route page `GlobalKey`.
- 2026-11-29: Moved capture filter and paused list state into a widget-free controller.
- 2026-11-29: Moved capture rows and counters out of the BLE client. All 123 tests pass.
- 2026-11-29: Made capture lifecycle app-owned. Background and in-flight start tests pass.
- 2026-11-29: Moved report transfer coordination out of the BLE client. All 128 tests pass.
- 2026-11-29: Documented route controls and guarded wrapped report revisions. All 129 tests pass.
- 2026-11-29: Added route tests for stale reports, target changes, and repeated MTR rounds.
- 2026-11-29: Documented capture view purpose and two responsive layout limits.
- 2026-11-29: Moved connectivity progress and its timeout into a dashboard controller.
- 2026-11-29: Documented the BLE client interface and its command contracts.
- 2026-11-29: Added typed DHCP gateway and route activity reads. Raw sections remain available.
- 2026-11-29: Documented BLE snapshot, start operation, and provisional packet guards.
- 2026-11-29: Moved share title, Markdown, and export actions out of the app root.
- 2026-11-29: Documented DNS and network control decoders. All 36 focused capture tests pass.
- 2026-11-29: Moved the dashboard page and panels out of the app root.
- 2026-11-29: Documented the app entry point and app-owned client lifetime.
- 2026-11-29: Added the Android device checks and release configuration decisions.
- 2026-11-29: Moved connection, Ethernet, and shared dashboard widgets. All 137 tests pass.
- 2026-11-29: Moved diagnostics and LLDP panels. All 137 tests pass.
- 2026-11-29: Moved shared dashboard views and formatters into one common file. All 137 tests pass.
- 2026-11-29: Documented client state values and capture counters at the public interface.
- 2026-11-29: Audited the public Dart API. Documented capture and route fields and corrected a transfer contract.
- 2026-11-29: Checked native control platform metadata. Android needs a fallback review.
- 2026-11-29: Recorded Material for Android and ChangeNotifier for shared state.
- 2026-11-29: Added Android scan, connect, and legacy Bluetooth permission declarations.
- 2026-11-29: Added runtime permission gates for scan and connection. Denial and retry tests pass. Device checks remain.
- 2026-11-29: Set the Android application ID and namespace to `horse.ip.ethergallop` as the owner specified.
- 2026-11-29: Moved app composition and dashboard files into owner folders. All 149 tests pass.
- 2026-11-29: Moved Route, Capture, and sharing files into feature folders. All 149 tests pass.
- 2026-11-29: Moved protocol files into `lib/domain/` and BLE files into `lib/data/ble/`. All 149 tests pass.
- 2026-11-29: Moved focused tests to owner folders. No import shim remains beyond the app entry point. All 149 tests pass.
