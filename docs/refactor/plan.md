# EtherGallop companion refactor plan

**Scope** — Flutter app for iOS and Android. Planning baseline is app `04ccac9`. Use the feature specs below as the behavioral contract for the result. They describe the target, including the deliberate changes below. Use current tests and [previews](../previews/README.md) to fill in presentation details. [Previous refactor notes](../refactor-plan.md), JSON handovers and historical test counts are context only. For example, the manifest and Android permission bridge already exist, and Route already has a controller.

## Implementation handoff

The numbered tasks below record the migration from the baseline. On `refactor-2` start with the checked-in [schema, fixtures and regeneration instructions](../../protocol/README.md). Protocol ownership is now split as follows.

- `data/ble/ethergallop_ble_client.dart` owns the connection, permissions, generation and secure discovery. Its capture and OTA parts own the separate long-running transfers. They share the same connection.
- `data/ble/report_transfer.dart` checks frames and freezes complete messages. `report_session.dart` checks context, rejects obsolete runs, manages withdrawals and publishes immutable snapshots. Four seconds for a missing section, ten seconds for stalled progress and two targeted retries are initial choices for device testing.
- `domain/ethergallop_report.dart` exposes the current sections. Status, Route, PTP and sharing read them directly. `domain/capture.dart` exports framing and packet decoding. Feature shell tests share `test/fixtures/fake_tester_client.dart`.
- The Flutter BLE plugin multiplexes reads and notifications. Keep full OTA status reads for progress and verification. The Report subscription stays independent. The plugin does not expose a distinct Service Changed callback here. Test rediscovery, security, cache invalidation and MTU handling on both platforms before release.

Local verification used Flutter 3.47.7, Dart 3.13.5 and the locked dependencies. `flutter analyze --no-pub` found no issues. `flutter test --no-pub test tool/preview_generator_test.dart` passed 201 tests including four preview tests. The unsigned iOS debug build succeeded. The Android debug build stopped before compilation because Flutter found no Android SDK.

Remaining release work is the Android build on an SDK-equipped host, the physical-device matrix, rollback, profile measurements and comparative timing below. Fake BLE and screenshot tests cannot establish those results.

## What must survive

| Contract | Baseline implementation to trace | Main proof (tests relative to test/ unless noted) |
| --- | --- | --- |
| [Shell, navigation and visual behavior](../specs/app.md) | lib/main.dart, lib/app/main.dart, dashboard_page.dart, dashboard_common.dart | android_shell_test.dart, widget_test.dart and the app’s tool/preview_generator_test.dart |
| [Scan, pair, reconnect and secure operations](../specs/ble.md) | lib/data/ble/ethergallop_ble_client.dart, ble_permission_gate.dart, Android MainActivity.kt and manifests, iOS Info.plist | data/ble/ethergallop_ble_client_test.dart plus real phones |
| [Live Activities and Android notifications](../specs/live-activities.md) | lib/features/live_status/, ios/Runner/LiveStatus.swift, ios/TesterActivity/, Android TesterService.kt | features/live_status/, data/ble/ethergallop_ble_client_test.dart and locked phones |
| [Identity and settings](../specs/identity.md) | ConnectionPanel in tester_panel.dart, identity command paths | widget_test.dart, data/ble/ |
| [Report v3](../specs/report-v3.md) | lib/domain/ethergallop_report.dart, lib/data/ble/report_transfer.dart, client setup and timers | replace domain/ethergallop_report_test.dart and data/ble/report_transfer_test.dart coverage with v3 cases |
| [Ethernet, DHCP, IPv6 and LLDP](../specs/connectivity.md) | EthernetPanel, dashboard_controller.dart, LldpPanel, ipv6_format.dart | features/dashboard/, domain/ipv6_format_test.dart |
| [Dual-stack diagnostics](../specs/diagnostics.md) | dashboard_page.dart, dashboard_diagnostics_panels.dart and client request tracking | features/dashboard/, widget_test.dart, data/ble/ |
| [Ping and MTR](../specs/route.md) | lib/features/route/ including route_probe_logic.dart | features/route/ and sharing tests |
| [PTP](../specs/ptp.md) | lib/domain/ptp.dart and lib/features/ptp/ptp_page.dart | domain/ptp_test.dart, features/ptp/ |
| [Capture lifecycle and wire format](../specs/capture.md) | capture_transport.dart in data/ble and domain, capture_session_controller.dart and capture_store.dart | data/ble/, domain/capture_store_test.dart, features/capture/ |
| [Packet display, decoders and filters](../specs/packets.md) | lib/domain/capture*.dart, capture_display_controller.dart, capture_page.dart | domain/capture*_test.dart, features/capture/ |
| [Firmware update](../specs/ota.md) | tester details, lib/data/ble/ota_protocol.dart, OTA state in client | data/ble/ota*_test.dart plus client transfer tests |
| [Markdown, PDF and PCAP](../specs/sharing.md) | app/main.dart, lib/features/sharing/, route CLI | features/sharing/, widget_test.dart |

Preserve installed app IDs, last-tester preference key, OS bonds, native prompts, platform styling, layout, tab state, existing commands, packet capture v1 and both OTA modes. No firmware edits, added destinations, new discovery permissions, cloud services or unrelated dependency updates.

**Intentional changes**

- Coordinate a single v3 protocol with both S3 builds. Replace legacy direct and chunked JSON completely. Show independent updates while tests run. Clear obsolete data on link, address and job changes, including the dashboard's retained previous IPv4 pass. Keep valid unaffected sections.
- Use administrative enabled state separately from carrier. Replace the misleading LLDP “Expires in” label with advertised TTL. Give each family its own progress, measured values and terminal reasons. Replace whole-report refresh timing and client-side automatic test triggers with section recovery.
- Owner decision overrides the firmware companion example. Only Ping and MTR appear in Route and exports. Decode the fixture's TRACEROUTE value at the protocol boundary. Never show it or send a traceroute command.
- Owner decision expands Status Markdown and PDF to both families including progress and current results. Preserve the existing style and formats. Treat new states, validation fixes and new export fields as explicit changes in tests, separate from mechanical moves.

## Protocol inputs

Read-only firmware checkout at `~/dev/ethergallop`, inspected revision `299b50e`. Read `docs/refactor/handover.md` before touching BLE. Its v3 rules supersede `docs/refactor/specs/report.md` (v2). Consult sibling specs `ble.md`, `companion.md`, `connectivity.md`, `diagnostics.md`, `portal.md`, `lldp.md`, `routes.md`, `ptp.md`, `capture.md`, `ota.md` and `compression.md`. Cross-check with `components/ble_gatt/{ble_gatt,identity,report_encode}.c` and `components/ble_ota/ble_ota.c`. Never run generators into that checkout.

| Firmware input | SHA-256 at planning time |
| --- | --- |
| docs/refactor/handover.md | `bc5d1610cd463f6319194ca6b40f9eccc410da97d6a8b896a99bdfb7c0904dd0` |
| protocol/report.proto | `e96f80341469501573dbdc9b32bf0e1de8bcce8be1eb495918abeebf85ac04f8` |
| docs/refactor/fixtures/report-v3.json | `d88e184197ae779deac75fae430b62f28bbeb7da4fa4ccb5675a954431fe877e` |

Treat schema, handover and fixture as a matched set. If hashes drift, inspect the diff against the pinned revision before importing. Preserve the matched contract or resolve actual conflicts with the owner. During implementation copy the schema and shared test fixture verbatim into the app. Document source revision, hashes, compiler and plugin versions alongside regeneration instructions. Never require a sibling checkout for a normal app build or test run.

## Ownership and issues to fix

Keep the existing app, data, domain and feature directories. Favor immutable Dart values, constructor injection, ChangeNotifier and small Listenable consumers. Follow one data path from BLE bytes through validation and typed state to a panel and its export. User actions flow back through the client. No second mutable copy of a report in a widget. Keep raw observations separate from localized strings, colors and UI progress.

| Finding in the baseline | Change and boundary |
| --- | --- |
| The roughly 2,870-line BLE client handles everything from scanning to compression recovery. Cleanup is repeated across scan, connect, disconnect and dispose. | Keep one radio/session owner for adapter, saved ID, generation, discovered capabilities, negotiated limits and teardown. Let Report, capture and OTA each own their protocol state, timers and operations. Pass the session's actual operations to those collaborators. No second BLE client. |
| Setup sets connected before configuration, saves an ID before the protected read, assumes 02/04 and relies on a read to pair. Multiple code paths use low-level platform streams. | Separate physical connection from readiness. Route every operational write through the current protected session. Prefer flutter_reactive_ble's public methods. Retain low-level subscription completion or instance filtering where the high-level API cannot prove ordering. Verify Service Changed and security behavior on hardware. |
| `EtherGallopReport.data`, `section()` and ad hoc maps leak old versions into UI, exports and command state. JSON fingerprints, one global revision and a 10 s polling loop cannot distinguish simultaneous jobs. | Generated protobuf at the boundary, typed read-only section state with context validation in one place. Freeze messages before publishing if using generated values directly. Add derived domain values only for actual invariants or presentation needs. No ProtoJSON bridge, duplicated schema hierarchy or mutable protobuf in a widget. |
| Dashboard remembers only completed IPv4, conflates carrier and enabled, and tracks IPv4 acquisition. Route deduplicates by global revision and target. PTP observes all report refreshes. | Move invalidation and freshness into report state. Keep family command tracking, route series and PTP extrapolation in their respective owners. Use the same values for export. |
| The shell duplicates page construction and share dispatch. Controls infer platform several ways. Identity validation, PTP time formatting and capture parsing recur in separate files. | Share page construction, action dispatch and pure rules. Keep native sheets, indicators, color choices and navigation where they differ. Reuse the canonical packet decoder for export while preserving existing text and bounds. |
| Capture snapshots copy the entire list, removeAt(0) shifts it when full, display filtering can decode 2,000 records on unrelated changes, and broad notifications wake inactive pages. | First isolate rebuilds and profile. If still significant use dart:collection ListQueue for bounded FIFO and cache one immutable display snapshot per change. Keep paused/export snapshots stable. Measure before adding isolates or changing BLE pacing. |
| Tracked backup Dart files, default no-op client methods and permissive noSuchMethod test doubles can mask unused code or missing wiring. | Audit references including tools, fixtures and exports. Replace permissive fakes where they hide required calls, keep one reusable stateful tester fake with explicit operation history. Delete only proven obsolete code. |

Use the installed BLE, preferences, crypto, pickers, PDF, share and native controls unless a measured problem demonstrates a gap. Dart protobuf is required. `pubspec.lock` already contains transitive protobuf 6.1.0 and fixnum 1.1.1. Declare directly imported packages explicitly and check the BLE plugin's constraints before selecting a compatible generator. Prefer SDK bytes, queues, clocks and zlib over hand-written codecs. Keep the existing bounded protocol-specific parsers unless a replacement passes the same truncation, loss and presentation tests. No blanket state management, routing, BLE or packet-library migration.

## Execution rules for each agent

1. Take one numbered task below. Read its linked specs, check `git status --short`, trace all callers and tests with `rg` in lib, test, tool and native hosts. Preserve unrelated work, including locally edited or untracked handovers. Do not edit the firmware repository.
2. Run focused tests before changes. Add a failing case for each corrected behavior or a characterization test before moving ownership. Keep pending timers, errors, cancellations and stale callbacks in the proof. Use deterministic clocks and fake streams for races. Avoid sleeps as synchronization.
3. Keep each landed change buildable. Update affected callers, fakes, fixtures, previews and tests together. Keep the public app entry and client injection usable until replacements are wired. Run the same focused tests, format touched handwritten Dart, analyze and check the diff. No broad lint suppressions or hand edits to generated files.
4. Hand off changed paths, tests and results, remaining hardware checks and the next dependency. Record genuine contract decisions in the relevant spec. Do not silently relax a test or infer an unanswered product choice. Avoid concurrent edits to the client, shell, test fake or shared fixture.

## Ordered work

Assign 0 first. After baseline, tasks 1 and 2 can proceed independently. Follow 2 → 3 → 4 for typed reports. Task 5 joins both paths. Finish with 6, 7 and the device gate. Each numbered task is a handoff point. If a change fails its exit checks, keep the last passing boundary and fix that change before continuing.

### 0. Establish the baseline

Before any structural change, record Flutter/Dart, OS, app and firmware revisions and test status. Run the commands under Verification. Save v2 phone measurements before replacing either endpoint. Preserve a matching prior app, firmware and recovery path. If phones are unavailable, proceed with independent unit work and label the hardware gate outstanding.

Capture both shells, all panels collapsed and expanded, permission and reconnect states, in-progress capture, route table, stale PTP, errors, and example exports using synthetic data. Map existing assertions to the table above. Add missing cases for session replacement during an await, a denied permission, draft retention and invalidation on tester switch. Record existing failures separately. **Exit** — repeatable baseline and known gaps with no product change.

### 1. Isolate unchanged BLE behavior

Work on v2 here. Keep the client API intact. Extract one responsibility per reviewed change.

1. Centralize generation checks and idempotent teardown before switching tester or retrying. Cancel owned listeners, subscription attempts and timers. Confirm permission futures, preference writes, old reads and scheduled callbacks cannot attach to a replacement session. Preserve the current pairing flow until task 5.
2. Move capture transport, provisional buffering, status races and expiry out of the client. Retain CaptureStore, CaptureSessionController and display controller roles. Keep capture teardown separate from clearing retained records.
3. Move OTA discovery, status, transfer, resume, cancel and post-boot checking together behind existing methods. Keep encoding in ota_protocol.dart. Bind ongoing work to tester ID, generation and board while allowing intentional resume on a fresh same-device generation. Do not change flow control or verification gates as part of the move.

**Exit** — existing client, permissions, capture and both OTA test sets pass after each extraction. Check no duplicate radio listener, late notification, restarted OTA or changed command bytes. The old matched pair still works.

### 2. Bring in the v3 schema and decoder

Depends on 0. Can be prepared separately from 1. Copy matched inputs, add direct dependencies, check in generated Dart and document how to reproduce it. Use pinned compatible versions of protoc and protoc-gen-dart. A clean regeneration must give an empty diff. Example from the app root once the Dart plugin is on PATH.

```sh
firmware="$HOME/dev/ethergallop"
mkdir -p protocol test/fixtures lib/data/ble/generated
cp "$firmware/protocol/report.proto" protocol/report.proto
cp "$firmware/docs/refactor/fixtures/report-v3.json" test/fixtures/report-v3.json
protoc -I protocol --dart_out=lib/data/ble/generated protocol/report.proto
```

Build a bounded binary assembler in lib/data/ble, independent of Flutter and plugin state. Expose completed validated sections and explicit failure information for recovery. Keep generation and per-section revision ordering distinct from capture sequence accounting. Do not share a reassembler just because both use offsets. **Exit** — [all wire cases](../specs/report-v3.md) and shared fixture decode tests pass offline. Verify initial gateway 3 sent/0 replies, present empty options, malformed LLDP text, TRACEROUTE recognition, present zero PTP offset and exact 9007199254740993 ns. Also verify the provided invalidWrites vectors are rejected by request validation. The fixture lacks sampleValid=true for that PTP observation, so it must not start a live clock.

### 3. Implement section state and recovery

Depends on 2. Implement one typed snapshot owner and test it without widgets or a live transport. Apply connection invalidation before notifying dependents. Track expected sections, independent revisions, carrier/address/run IDs, freshness and per-request recovery. Use monotonic time and cancellable deadlines. Refresh must never call netdiag. Keep displayable last data only while context remains valid. Handle a terminal first observation and resends satisfying pending refreshes without double-counting.

Build synthetic fixtures for each test state/reason, repeated target, missing entire final update, interleaved streams, unchanged retry, MTU change and old generation. Keep the firmware fixture byte-exact. **Exit** — replay all sequences, permutation and silence tests. One stalled section neither blocks nor refreshes healthy sections except on explicitly uncertain context. No growth after repeated disconnects.

### 4. Prepare feature consumers against typed fixtures

Depends on 3. Implement the items below as independently testable feature changes, retaining the current production entry until task 5. Use typed feature inputs and test harnesses. Where replacing an existing constructor would break the live app, land that wiring in task 5 with its callers. Keep one implementation of each view. Avoid temporary runtime version switches.

- **Status** — split tester settings and firmware controls from Ethernet details. Move name and PIN validation to one command source. Replace the stale IPv4 cache, link inversion and DHCP-only progress with [reported state](../specs/connectivity.md). Share a family panel between IPv4 and IPv6 with capability-specific rows. Replace JSON fingerprints with [pass tracking](../specs/diagnostics.md). Verify panel expansion, delayed partial updates, portal detection, failure vs negative result, repeat actions and same-address reacquisition.
- **Route** — retain [destination and statistics behavior](../specs/route.md). Bind progress to job identity. Handle failed or inactive MTR, final-before-ack Ping, duplicate round, target reuse, missing terminal report, invalidation and history limits. Keep monotonic section ordering out of the page.
- **PTP** — replace legacy validity maps and global refresh flags with section presence and freshness. Share anchor formatting between page and export. Use a monotonic elapsed source and update only the visible clock/age. Check [exact values and freezing](../specs/ptp.md).
- **Sharing** — use the same validated snapshots as the panels. Capture once before asynchronous rendering. Replace the IPv4-only writer, retain each other tab's text conventions, ensure untrusted text cannot alter markup and verify [formats](../specs/sharing.md) including PCAP bytes.

**Exit** — typed fixtures drive feature proofs without a BLE device. Existing production behavior continues to build until the coordinated switch. Avoid two complete UI implementations during staging.

### 5. Switch the app to v3 in one integration change

Requires 1–4. One agent owns the shared client, production wiring, fakes, tools and old protocol deletion. Sequence the work locally and land it together. No shippable half-migration.

1. Change connection discovery filters and discovered property checks to 01/03/0C/0D. Keep optional capture and OTA discovery intact. The current connection hint omits 0B. Verify optional compressed discovery with and without it on iOS, including raw-only firmware. Retire the 02 pairing read and the dependency on snapshot-read readiness. Install the notification listener before enabling notifications. Handle restoration before security and security before subscription. Explicitly refresh all through a protected 0D write. Verify actual library behavior for subscription completion, service changes and MTU. If an event is unavailable, test rediscovery on reconnect and failures. Do not equate elapsed time with security or subscription readiness.
2. Connect notifications to tasks 2–3. Match device and characteristic instances, guard every await and preserve early valid data until protection is established. Wire foreground recovery without double-registering lifecycle observers or restarting capture. Require fresh identity before edits or OTA confirmation. Handle incompatibility as a stable visible state, with no mutation or automatic fallback loop.
3. Attach feature consumers from task 4, including diagnostic action state, route controller, PTP, all exports and native shells. Ensure a first partial result paints before initial sync finishes. Update the injected client, widget fakes, fake GATT database, test fixture builders and the app’s tool/preview_generator_test.dart in the same change.
4. Replace the v2 `ReportTransfer` implementation and remove `ReportTransferDescriptor`, `ReportChunkFrame`, `ReportProtocol`, direct JSON detection and parsing, old notification/chunk subscriptions, polling, scheduled-refresh counters, deferred snapshot handling, shared netdiag uptime and fingerprint logic, version-specific getters and v1 automatic reruns. Delete obsolete files and replace obsolete tests with their v3 equivalents. Keep a negative test for discovered legacy characteristics. The fixture JSON is a test container only.
5. Exercise the fake GATT path from scan through complete or interrupted sync to rendered rows, export and disconnect. Include security denial, re-pair, listener failure, loss of a terminal notification, supersession, zero reply loss, same-target Ping and simultaneous capture, PTP and MTR. Verify old hardware cannot receive operations. Confirm capture readiness and OTA resume no longer rely on a Report read.

**Exit** — all automated checks pass. No old protocol route is reachable in the application. New installation and upgrade pairing checks are recorded for the device gate. Mark README and old protocol notes with links to the current contract, preserving unrelated edits.

### 6. Simplify presentation and capture internals

After 5, work in small independent changes. Keep equivalent layouts and data outside the explicit changes. Do not bundle visual redesign with performance work.

1. In lib/app/main.dart share page order, controller ownership and share-result handling across shells. Keep distinct platform presentation. Narrow listeners so a capture batch cannot rebuild the dashboard, change a route or reset a PTP sample. Check keyboard, modal dismissal, native bars, large text, tablet relayout and disposal. Move shared widgets out of dashboard only where another feature consumes them.
2. Separate capture framing/record validation from Ethernet/IP parsing and DHCP option formatting in lib/domain/capture.dart. Keep existing capture_dns.dart, capture_network_protocols.dart and capture_filter.dart roles. Separate packet list, presets and inspector in capture_page.dart where that gives each a clear owner. Preserve protocol-specific error labels, ordering, limits and display filter semantics. Add synthetic prefix/invalid-field tests **before** consolidating duplicate network parsing in share_report.dart. Check invalid repeated CIDR separators and wrong transport port matches.
3. Profile scrolling a full capture, pending diagnostics with sustained capture, hidden PTP and large exports in profile mode. Measure frame times, allocations, retained memory and listener rebuilds before and after each optimization. Fix verified hot paths. Avoid decoding every packet for an empty filter, repeated full-buffer copies per build and synchronous expensive work on the UI isolate. Keep a bounded, stable selection across eviction and clear frozen views on tester/session replacement. Preserve unfiltered PCAP content and UI cadence.

**Exit** — feature suites and previews reviewed, no regression in readability, packet coverage, memory bounds, export determinism or session responsiveness. Report measurements or explicitly leave unverified optimizations out.

### 7. Remove obsolete paths and finish documentation

- Search app, tests, tools, build assets and exports. Check `main-old.dart.bkp` and `route_probe_page-old.dart.bkp` for unique behavior before removing the tracked backups. Git retains history. Do not delete user handovers, generated native registration, bundled fonts or platform declarations based on Dart reference counts.
- Audit stale re-exports, unused controls and no-op defaults in EtherGallopClient. For example, `clearCaptureRecords` has test callers but no current button. Preserve the store's clearing and counter semantics even if the unused client entry is retired. Keep test seams that protect real behavior. Verify both direct and low-level BLE imports before removing a dependency.
- Keep generated code isolated, preserve pubspec.lock, split large mixed tests by feature while retaining end-to-end shell and client tests. Document generation, commands, ownership, platform requirements, support matrix, security limitations and recovery. Update obsolete README claims about JSON and platform reach. Preserve the internal-use provisioning warning.
- Confirm no old logic remains. Review every hit, including historical documentation or a negative compatibility fixture, instead of deleting blindly.

```sh
rg -n 'ReportTransfer|ReportChunkFrame|ReportProtocol|reportRefreshGeneration|lastReportWasScheduledRefresh|_diagnosticsFingerprint|_readReportSnapshot|45474800000[24]' lib test tool
rg -n 'EtherGallopReport|\.section\(|\.data\[|jsonDecode|jsonEncode|noSuchMethod|clearCaptureRecords' lib test tool
git status --short
git diff --check
```

**Exit** — one obvious owner per behavior, no unexplained legacy references or unrelated churn. Complete the release gate below before describing the migration as device-verified.

## Verification

Run the smallest affected suite during development and the full suite before integration and release. Baseline commands from the app root follow.

```sh
flutter --version
flutter pub get
flutter analyze
flutter test test/data/ble
flutter test test/domain
flutter test test/features
flutter test test/android_shell_test.dart test/widget_test.dart
flutter test
flutter test tool/preview_generator_test.dart
```

Use `dart format --output=none --set-exit-if-changed` with changed handwritten Dart paths. In a separate clean checkout regenerate previews with `flutter test --update-goldens tool/preview_generator_test.dart`. Compare both platforms at 393×852 to [baseline images](../previews/README.md), review intentional differences before replacing anything and add wide/large-text widget checks. The preview generator substitutes fonts and cannot verify native iOS views. Build with `flutter build apk --debug` and `flutter build ios --debug --no-codesign` on a configured Mac. Record environment failures separately from test failures.

### Device and performance gate

Use both S3 profiles (v0.67-YB and dev-WS-S3-ETH), iOS and Android. Include Android legacy location vs newer Nearby Devices permission paths and iPad share anchoring. Record hardware, OS, app/firmware commits, connection state, MTU, test conditions and evidence. Use synthetic traffic and redact names, addresses, payloads and credentials in shared logs.

| Exercise | Required result |
| --- | --- |
| New pair, bonded launch, denied permission, failed subscription, rename, PIN change, stale bond, cached services after update, background and reconnect | Correct guidance, no credential exposure, no leaked listeners, protected refresh and all eight sections or explicit recovery. |
| MTU 23 and 517 or actual platform maximum | Safe capacity calculation, fragment reassembly and complete 32/43-byte reads. Exercise unsupported write limits explicitly. Verify using fakes where a platform cannot force an MTU. |
| Cable out, administrative off/on, delayed DHCP with LLDP, same-address reacquisition, IPv6-only, abrupt unplug during transfer | Correct enabled vs carrier, no previous context displayed or exported. |
| Delayed portal, redirect, withheld STUN, slow PMTU, repeated manual runs and late subscription | First measured row visible before the delayed test ends. Hold IPv4 and observe IPv6, then reverse. Fast runs may complete immediately. |
| Continuous Ping, MTR rounds, PTP changes and saturated capture during large DHCP options | Correct statistics, no unrelated download restart, bounded memory and responsive UI. Stop, background and reconnect races pass. |
| Each share action on each applicable tab | Clipboard confirmation, readable PDF, PCAP readable in an independent tool, cancellation and OS failures handled. |
| Recoverable OTA device | Raw and compressed preparation, progress, resume, cancellation, verification, activation, lost acknowledgment, confirmed boot and rollback. Preserve tester identity and bonds. |

Compare the matched v2 baseline with the matched v3 candidate under identical network delays, phone, board, MTU and competing traffic. Separate cold bonded boot with cable, hot plug and manual rerun. The owner's approximately 4 s IPv4 and 8 s IPv6 are observations from **one boot origin**, never additive or a performance budget. Use a common external timeline or separate device uptime and phone monotonic intervals. Never subtract unsynchronized clocks or use v2 uptimeS for delivery latency.

For each family record first address, first rendered measurement, whether still pending, final rendered result, transferred bytes, retries/restarts, missed deliveries and peak memory. Correlate by section, revision and run. Use repeated trials and report count, median and worst case. Require earlier median first measurement for **both** families on controlled slow cases and correct final results. A spinner or acknowledged write cannot count. Investigate final-delivery regressions and missing results before acceptance.

### Coordinated upgrade and rollback

1. Keep a known-good v2 app/firmware pair, the matched v3 pair and serial recovery available. Do not replace the only working updater first. For BLE migration use the **old app** to transfer, verify and activate the v3 firmware.
2. After reboot use the **new app** to rediscover, authenticate and confirm board, expected firmware identity, bootConfirmed and retained bond. A mismatched app and tester must not issue operational writes. Do not add a fallback or erase NVS. Check P4 wired/console behavior separately with the firmware team. P4 has no companion BLE scope.
3. Exercise an automatic rollback on recoverable test hardware. The new app must remain incompatible after rollback. Restore the old app and verify its original operations without re-provisioning. Use serial recovery if no matched BLE pair works. Do not change partition tables in this refactor.
4. Keep release engineering separate. The existing Android release build uses debug signing, README warns about factory pairing credentials, and loose .bin selection lacks trusted release metadata. These limit production assurance. Do not silently add signing keys, provision devices or treat a matching transfer digest as publisher verification.

**Done** when the checked-in contracts, tests, generated inputs, live UI and exports agree, the matched hardware evidence meets these gates and the previous pair can recover. Report any gate that could not be exercised, including the precise platform or hardware gap.
