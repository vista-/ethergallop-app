# Passive packet capture

Capture observes Ethernet RX and successful TX visible at the tester. No address, active link, or diagnostic run required. Capture starts off. Subscribe to 06 and read 05 independently of [Report](report-v3.md) on the [secured tester](ble.md). A subscription never starts capture. Missing capability shows unavailable. No device filter commands.

## Session lifecycle

1. Show Packet capture with ACTIVE, STOPPED or DISCONNECTED, Start/Stop capture, [display filter and packet list](packets.md). Only allow Start in the foreground with a ready stream. Serialize actions. Distinguish unsupported, disconnected, pending and operation failure. Hide internal loss counters and session IDs.
2. On Start reset reassembly and per-start counters. Write `capture_start` on 03. Buffer at most the latest 256 early records provisionally, tagged by session. Read status to confirm active. Keep only matching provisionals. A write can succeed even if starting failed. Discard unconfirmed data, show failure and retain previous confirmed rows on rejection. Repeated start of an active session preserves session and rows.
3. On Stop immediately fence incoming fragments and any pending Start, discard partial and provisional data, write `capture_stop`, read status and recheck after 1.2 s for settling. Ignore old reads after a newer action. Allow 5 s per control write and status read. On refusal or still-active status show the error, restore reception if active and allow retry. Never present an unconfirmed stop as success.
4. Tab switches and Ethernet loss leave capture armed. On hidden, paused or detached request Stop once, including if Start completes late. Disconnect, lost authorization or lost subscription invalidates reception and partial work. Recheck status on reconnection or resume. Never auto-start. Do not mix tester IDs, session IDs or connection generations, even after a reboot reuses a number.
5. Keep the latest 2,000 confirmed records in memory, oldest evicted first. Preserve the first timestamp for relative display despite eviction. Retain inspection after Stop or disconnect. Clear rows, paused snapshots and detail selections when replaced by a new confirmed session or different tester. No packet persistence, logging or automatic sharing. [Explicit export](sharing.md) uses retained records, including payload prefixes.

## Binary contract

All framing integers unsigned little-endian. Ethernet contents retain network order.

| Value | Layout by byte offset |
| --- | --- |
| 05 status, exactly 32 bytes | 0 version u8=1, 1 active u8=0/1, 2 reserved u16=0, 4 session u32, 8 observed u32, 12 queued u32, 16 queue drops u32, 20 submitted records u32, 24 transport discards u32, 28 queue depth u16, 30 capacity u16 |
| 06 fragment | 0 version u8=1, 1 flags u8, 2 session u32, 6 batch sequence u32, 10 byte offset u16, 12 batch length u16, 14 reserved u16=0, then 1 to min(MTU − 19, 498) bytes |
| Concatenated records in a batch | 0 sequence u32, 4 tester uptime µs u64, 12 original length u16 (saturated), 14 captured length u16, 16 direction u8 (0 RX, 1 TX), 17 flags u8, then captured bytes |

Require coherent long reads at MTU 23. Reject short status, wrong version, invalid active, active session zero or depth above capacity. Retry inconsistent reads within bounds. A fresh session increments a nonzero session ID, packet and batch sequences start at zero.

- Fragment flag bit 0 iff offset zero, bit 1 iff payload ends at total. Validate bounds within 1–1024 bytes and consistent total. Reject unknown flags, inconsistent overlaps and foreign sessions. Ignore duplicate bytes. Support reordered ranges. Keep at most eight incomplete assemblies, evict oldest first and expire after 5 s even in silence. Suppress replay of the most recent 64 completed batches.
- Require full coverage and validate the entire batch before publishing or advancing continuity. Captured length ≤ 384, ≤ original and within remaining bytes. Direction and flag bits must be defined. Record bit 0 or shorter capture means truncated. Reject malformed tails without partial delivery.
- Count queue drops, transport discards, incomplete/malformed batches, batch/record gaps and local evictions separately. Use unsigned wrap-aware sequence differences. Preserve counts on teardown, reset on fresh start. Batch UI notifications at roughly 100 ms while receiving. Keep control and Report traffic responsive.

**Acceptance** — Test 23 and 517 MTU, split 402-byte record, mixed RX/TX, status arriving late, wrong session, stop/start race, failed stop retry, repeated starts, delayed status, bad lengths/flags, overlaps, wrap and silence. Flood beyond buffer limits. Verify no IP dependency, no stale rows on device switch, background during Start, no auto-resume and independent diagnostics during capture.
