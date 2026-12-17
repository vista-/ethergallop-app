# Sharing and clipboard

The [app shell](app.md) opens a platform action sheet for the current tab. Offer Optional report name, Copy as Markdown, Share as PDF, and on Capture only, Share as PCAP. Cancel or dismiss produces no file, clipboard write or share. Report errors on the active platform and confirm successful clipboard copy. Anchor system file sharing to a valid on-screen rectangle for iPad.

- Trim the name. Use the tab label if blank. Append `-SYSTEM:PORT` only with a current LLDP system name and port description. Append local time `-YYYY-MM-DD-HH:mm:ss` with zero padding. Example `Status-core:Gi1-2026-12-16-09:05:07`.
- At action selection take one consistent snapshot of title inputs and data for the tab that opened the sheet. No background share, extra BLE command, secrets, stale network from another session or in-progress draft. Treat device names and packet text as untrusted text in documents and filenames.
- Replace path separators, wildcard characters, double quotes, angle brackets, vertical bar and control characters with hyphens in filenames. Collapse spaces and repeated hyphens, trim leading/trailing dots and hyphens. Preserve useful Unicode and use the selected extension. Keep display title separate.
- Copy Markdown text to the clipboard. Generate a paginated PDF of the same content with one title and wrapped plain text using bundled Noto Sans Mono, preserving units, line breaks and CLI columns. No Markdown heading or emphasis syntax. Share as application/pdf.

## Content regardless of panel expansion

| Tab | Markdown and PDF |
| --- | --- |
| Status | [Tester and connection](connectivity.md), enabled and carrier state, both families' addresses and configuration, DHCP values/options, [IP diagnostics](diagnostics.md) and LLDP. Include both families' current progress, available measurements, start times, skip/failure reasons, error codes, portal verdict and STUN where applicable. Distinguish no report, no neighbor, unavailable family and pending data. No v2-only IPv4 shortcut. |
| Route | Fenced CLI-style text with [MTR and Ping](route.md) when present. TTL-sorted MTR host and statistics table, Ping destination and numbered results in chronological order, transmitted, received, loss, min/avg/max/mdev and truncation notice. State when no results exist. |
| Capture | Fenced packet summaries from all retained records in store order, including filtered-out and newer-than-paused rows. Separate packets, show Ethernet endpoints, type and original length, captured length on truncation. Include available IPv4/IPv6 fields, TCP/UDP ports, ICMP type/code, ARP or LLDP summary. Label incomplete headers. Empty capture says No captured packets. |
| PTP | [Observation](ptp.md) state, context (Ethernet (L2) or IPv4), receive age, stale/error explanation, clock identities, profile, valid measurements with units, reported PTP timescale anchor at zero added elapsed time, optional Announce, counters and software accuracy caveat. No snapshot means explicit absence. |

## PCAP

Use all retained [records](capture.md) in store order. Share as application/vnd.tcpdump.pcap with .pcap suffix. Classic little-endian microsecond PCAP. Global 24 bytes include u32 magic 0xa1b2c3d4, u16 major 2, minor 4, zero zone and accuracy, u32 snap length 384 and network 1 (Ethernet). Empty export is a valid header only.

For each record write four u32 values (relative seconds, remaining microseconds, captured byte count, original frame length) then exact captured bytes. Subtract the earliest retained timestamp, including when rows are out of timestamp order. This is a synthetic 1970 origin. Reject negative timestamps, seconds or lengths outside field bounds, original shorter than captured and captured over 384. Never pad missing frame data.

**Acceptance** — Exercise cancel, successful copy, file share failure, anchored iPad sharing, custom unsafe names, missing LLDP and withdrawn data. Compare dual-stack mid-pass text to Status. Test empty tabs, long multi-page output, invalid PTP sample and a filtered, paused and truncated capture. Check exact PCAP bytes, order and microsecond rollover with a reader independent of the app.
