# PTP tab implementation plan

## Goal

Add a PTP tab to the Flutter app for the ESP32-S3 network tester.
Show the tester's PTPv2 observations and software estimates.
Keep the tab useful when the tester has no PTP data.

Use [ptp-handover.md](./ptp-handover.md) as the protocol and field reference.
Use GPT-6 Luna agents for the implementation work.

## Decisions

1. Use the existing iOS tab bar and Android navigation layout.
   Add PTP as a fourth page tab.
   Keep Share as an action on iOS and Android.
2. Reuse the app's platform colors, text styles, and dashboard panels.
   Use a large monospace clock at the top of the PTP page.
3. Let the clock run freely from the last valid `localPtpTimeNs` snapshot.
   Show tenths of a second while the PTP tab is visible.
   Update the clock display every 1 second while another tab is visible.
   Use elapsed monotonic time so wall clock changes do not move the PTP clock.
   Run the clock until the next 10-second report refresh.
   Stop the clock if that refresh fails or the new PTP sample is invalid.
4. Mark an old observation as stale.
   Do not present the clock as synchronized or as UTC.
   Clear the clock when the connection loses its report.
5. Read the secured Report characteristic after each connection.
   Use Report notifications for new snapshots.
   Read the current Report at most once every 10 seconds while connected.
   Do not send a PTP command or use the netdiag command for PTP.

## Work

1. Add the PTP page to `lib/app/main.dart` on both platforms.
   Update tab indexes, labels, icons, page bounds, and share action routing.
2. Add a small PTP data model for `data.ptp`.
   Parse the decimal nanosecond time without loss of precision.
   Check types and validity flags before showing identities or measurements.
   Show “—” for unavailable values.
3. Add report polling to the BLE client.
   Reuse its secured read, complete-report decoding, and chunk transfer.
   Prevent overlapping reads or transfers.
   Stop polling on disconnect and restart it after reconnect.
   Keep newer revisions from notifications ahead of older read results.
4. Build the PTP page with a good empty state.
   Show state and receive age first.
   Show local, selected master, master port, and grandmaster identities.
   Show domain, profile, offset residual, path delay, rate, and estimated PTP time.
   Show valid Announce fields and message counters.
   Label `observedBest` as a partial observed candidate result.
   Explain that software timestamps limit precision.
5. Add PTP Markdown and PDF content through the existing Share action.
   Include the visible diagnostic fields in both formats.
   Keep PCAP available only on Capture.
6. Add focused tests for parsing, validity, clock advance, stale display, polling, and both tab bars.
   Run formatting, analysis, and relevant Flutter tests.

## Display rules

- `data.ptp == null` means no PTP snapshot is available.
  Do not claim that PTP is absent from the network.
- Show a master identity only when `masterValid` is true.
  Show a grandmaster identity only when `gmValid` is true.
- Show offset, delay, rate, and clock time only when their matching validity flags are true.
  Also check `sampleValid` before claiming a current sample.
- Show Announce fields only when `announceValid` is true and `announce` is an object.
- Label `stale` and `error` states clearly.
  Show `statusCode` in the error state.
  Never describe `masterObserved` as the protocol SLAVE state.
- Keep the clock running between valid snapshots.
  Stop its advance when the next 10-second refresh fails or returns an invalid PTP sample.
  Mark a stopped value as the last estimate, not as current PTP time.
  Never label PTP timescale time as UTC.

## Confirmed choices

Show tenths of a second on the active tab and update once per second elsewhere.
Share the visible PTP diagnostics through the existing Markdown and PDF actions.

## Limits

Do not add firmware control, a PTP synchronization command, or a new package for the clock.
Do not add support for Layer-2 gPTP, peer delay, or other PTP profiles.
The device uses software timestamps, so the displayed time remains an estimate.
