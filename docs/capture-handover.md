# Flutter packet capture companion handover

## Scope

Add an on-demand, live-only packet viewer to the Flutter companion. Firmware streams bounded raw Ethernet prefixes; the app reassembles BLE batches and decodes Ethernet through transport headers. The captured prefix starts at the Ethernet header and contains up to 384 bytes, including Ethernet/IP/UDP headers and any application bytes that fit. Older firmware can send 256-byte prefixes. Larger DHCP packets can still be truncated; do not describe the stream as header-only.

Capture is best effort. It is not a lossless recorder, and batching does not promise a latency or throughput. The app should expose loss/discontinuities and avoid implying that a quiet display means the link is idle. Normal diagnostics remain available. Capture does not require DHCP/IP connectivity.

## GATT and security

Use the existing service `7B9E4D4E-1A6B-4E81-9A6D-454748000001` and its authenticated encrypted bonded connection. Existing characteristics are described in [flutter-app-handover.md](./flutter-app-handover.md). Capture adds:

| Characteristic | UUID | Properties | Purpose |
|---|---|---|---|
| Capture status | `7B9E4D4E-1A6B-4E81-9A6D-454748000005` | Read | Fixed binary status/counter snapshot |
| Capture stream | `7B9E4D4E-1A6B-4E81-9A6D-454748000006` | Notify | Fragmented binary capture batches |

Both characteristics require the same encrypted, authenticated security as the existing protected service. Enable stream notifications and wait for connection security before issuing capture commands or reading status. Capture commands are exact ASCII writes to the existing Command characteristic: `capture_start` and `capture_stop`, with no newline or payload. ATT write success means the command was accepted by the command dispatcher; it does not confirm capture data arrived at the phone.

## Status value

Capture status is a 32-byte little-endian value. Reject a value with any other length or unsupported version. At ATT MTU 23, a normal characteristic read returns only the first 22 value bytes; the BLE client must perform a GATT Read Blob for the remaining bytes. Verify the Flutter BLE plugin returns all 32 bytes for long reads. Prefer negotiating MTU 33 or higher so the status fits in one ATT read. If long-read fallback is needed during active capture, separate reads may observe different counter values; retry if the session or active flag changes, and treat the counters as an approximate snapshot.

| Offset | Width | Field |
|---:|---:|---|
| 0 | 1 | Version, currently `1` |
| 1 | 1 | Active (`0` or `1`) |
| 2 | 2 | Reserved |
| 4 | 4 | Session ID |
| 8 | 4 | Observed records, modulo 2^32 |
| 12 | 4 | Queued records, modulo 2^32 |
| 16 | 4 | Overflow-dropped records, modulo 2^32 |
| 20 | 4 | Transmitted records, modulo 2^32 |
| 24 | 4 | Transport-discarded records, modulo 2^32 |
| 28 | 2 | Current queue depth |
| 30 | 2 | Queue capacity |

Validate that `active` is 0 or 1; reserved fields should be ignored when reading and must not be assumed meaningful. Counter arithmetic must account for modulo-2^32 wraparound. These are device-side counters, not acknowledgements from the app. `transmitted` means all fragments for that record's batch were accepted by NimBLE's notification API; it does not mean the phone received or parsed them. A record sequence gap between received records indicates a discontinuity in the stream. It does not reveal losses before the device observation point or records lost after the last received sequence, so it is not a count of all missing traffic. Read status after start/stop and when presenting counter summaries; it is a snapshot and is not itself a live notification feed. Counters are scoped to a capture session; retain the session ID when interpreting them.

## Stream framing

Each notification begins with a 16-byte fragment header. All multibyte fields are unsigned little-endian. Fragment payload capacity is `ATT_MTU - 3 - 16`; at the default ATT MTU 23 this is only 4 bytes. Negotiate a larger MTU when supported, but parse the actual negotiated capacity and keep the 4-byte case correct.

| Offset | Width | Field |
|---:|---:|---|
| 0 | 1 | Version, currently `1` |
| 1 | 1 | Flags: bit 0 first fragment, bit 1 last fragment; other bits reserved |
| 2 | 4 | Capture session ID |
| 6 | 4 | Batch sequence, starts at zero per capture session |
| 10 | 2 | Byte offset in the complete batch |
| 12 | 2 | Total batch length, maximum 1024 bytes |
| 14 | 2 | Reserved |
| 16 | remainder | Fragment payload |

Do not depend on notification boundaries or arrival order for reconstruction. Key in-progress assemblies by `(session, batchSequence)`, place bytes using `byteOffset`, and validate version, flags (reject unknown bits), offsets, total length (1–1024 bytes), bounds, and consistent metadata. The header's first/last flags are useful consistency checks; offsets and total length define placement and completion. Bound in-progress storage and expire incomplete assemblies; discard incomplete batches rather than parsing partial records. A new session invalidates all old reassembly state. Detect gaps in batch sequences as an additional diagnostic; do not interpret a gap as an exact packet-loss count. Batch and record sequence comparisons must handle unsigned 32-bit wraparound.

Completed batch bodies contain consecutive records, with no count prefix or padding. Parse until exactly `totalBatchLength` bytes have been consumed. Each record is an 18-byte metadata header followed by exactly `capturedLength` bytes:

| Record offset | Width | Field |
|---:|---:|---|
| 0 | 4 | Record sequence, unsigned little-endian |
| 4 | 8 | Timestamp in microseconds since device boot, unsigned little-endian |
| 12 | 2 | Original Ethernet frame length, unsigned little-endian |
| 14 | 2 | Captured prefix length, unsigned little-endian, at most 384 |
| 16 | 1 | Direction: `0` RX, `1` TX |
| 17 | 1 | Flags: bit 0 means prefix truncated; other bits reserved |
| 18 | variable | Captured raw Ethernet prefix |

Validate that the complete record header is present, `capturedLength <= 384`, `capturedLength <= originalLength`, the direction is 0 or 1, only known flag bits are set, and the record bytes fit within the remaining batch. The largest encoded record is 402 bytes: 18 metadata bytes plus 384 captured bytes. Reject malformed batches without unbounded allocation or reads. `originalLength` is the RX length reported by the driver or the TX buffer length submitted by software; it excludes Ethernet FCS. On TX, the MAC can add Ethernet padding to short frames, so this value does not necessarily equal the on-wire frame length. RX timestamps are software observation times; TX timestamps are taken just before the MAC transmit attempt, and a TX record is observed/enqueued only when that attempt returns `ESP_OK`. Because TX is queued after the transmit attempt succeeds, record sequence order and timestamp order can differ; sort by timestamp only if the UI needs a time-ordered view, and preserve sequence for continuity diagnostics. These are software timestamps, not wire-time or hardware timestamps. There is no wall-clock origin in the record.

The prefix limit is fixed and may end within a protocol header or contain payload bytes. Mark a packet truncated when the record flag is set or when captured and original lengths show bytes are missing. Decode only fields safely present in the captured bytes. DHCPv4, DHCPv6, LLDP, and CDP TLV decoding must stay within the captured prefix and mark incomplete values; it cannot recover bytes beyond the prefix. Never infer absent transport fields. Handle VLAN tags, IPv4/IPv6 extension chains and fragments with strict bounds; malformed, unsupported, or incomplete headers should remain visible as undecoded records rather than causing parsing past the prefix.

## Capture lifecycle and loss reporting

The user starts and stops a live session explicitly. A start while inactive begins a new session ID and resets session counters. A repeated start while already active is idempotent: it keeps the current session and does not reset counters. Present active state from the status characteristic and handle the command result as acceptance only. Subscribe before starting so notifications are enabled. Read status after the start command to confirm active state, and again after stop to show final device-side counters.

Firmware uses a fixed 32-record queue and drops newest records on overflow. Record sequence numbers are assigned to observations before queue overflow, so a gap between received sequences exposes a stream discontinuity, including some queue losses. Hardware or driver loss before observation is not counted, and loss at the end of a session has no later sequence to expose it. The queue does not backpressure Ethernet receive. Counters help distinguish observed/queued/overflow loss from successful NimBLE submission and device-side transport discard, but none can prove phone receipt. Display gaps and counter differences as best-effort loss indicators, not exact network-interface loss counts.

Capture stops and pending capture data is discarded on explicit stop, BLE disconnect, stream unsubscribe, or loss of BLE security. Ethernet link loss leaves capture armed. BLE reconnect does not restart it: clear partial reassembly, reconnect and re-establish security, resubscribe, read status, and require an explicit user start for a new session. Do not automatically start capture after reconnect. A stop/disconnect can discard queued records; show the ending counters and do not promise a final drain. Notifications already accepted by the BLE stack can still arrive around a stop, so discard old-session fragments and do not treat them as a stopped-session drain.

The device batches records to make notification framing practical, targeting at most one notification payload (ATT MTU minus 3 and the 16-byte fragment header) per batch, and may hold a batch for up to 20 ms. A single record can exceed that target and be fragmented; at MTU 23, expect a single record per batch with many fragments. The worker retries transient notification allocation/backpressure failures at most 10 times with 5 ms delays per fragment, within a 1-second whole-batch deadline. If a fragment still fails, the entire batch's records are counted as `transportDiscarded`, including records from fragments already accepted by NimBLE; the app will have an incomplete batch and must discard it. Pending and in-flight records can still be accounted briefly after stop, so read final counters again after the worker settles. For app reassembly, use a timeout longer than the sender's 1-second retry budget plus BLE and phone scheduling slack; 5 seconds is a reasonable default, with no delivery guarantee. These are implementation batching and retry policies, not a guaranteed delivery deadline. BLE scheduling, phone behavior, traffic load, and negotiated MTU affect observed latency and throughput. Never advertise a minimum packet rate or latency based on this protocol.

## Decode and optional export

Decode Ethernet and bounded VLAN tags, ARP, IPv4/IPv6, ICMP/ICMPv6, TCP, and UDP where the captured prefix contains enough bytes. Do not reassemble IP fragments or TCP streams. Mark unavailable fields clearly; do not label application protocols based only on port numbers. The MVP has no device-side capture filter or filter configuration command; a companion display filter can filter records already received. Promiscuous receive can expose foreign unicast only when the switch or network tap forwards it to the tester; an ordinary switched port does not mirror other hosts' unicast traffic.

If adding export, use Ethernet link type (DLT_EN10MB / link type 1), set captured length to the raw prefix length, and set original length to the original Ethernet length. Preserve RX/TX direction in app metadata if the chosen capture file format cannot represent it directly. Timestamps are device uptime microseconds, not UTC or wall clock. Preserve them as relative time where the format permits, and label exported timestamps as relative/uptime; do not silently present them as real dates. Export is optional and must not be represented as a lossless capture.

## Manual acceptance checks

- Bond and establish authenticated encryption; read the exact 32-byte status value and verify version and bounded queue fields.
- Subscribe, start capture, generate RX and TX traffic, and verify distinct directions, monotonically advancing session record sequences, sensible uptime timestamps, and valid original/captured lengths.
- Exercise at MTU 23 and at a larger negotiated MTU. Reassemble batches by offsets, including multi-fragment batches, and verify the final parser consumes each complete batch exactly.
- Feed ordinary, VLAN, ARP, IPv4, IPv6, TCP, and UDP traffic. Confirm only fields present within the captured prefix are shown and malformed/truncated records do not overread.
- Cause sustained traffic or disconnect during a session. Confirm queue overflow or record gaps are visible, incomplete batches are discarded, and status distinguishes device counters from phone receipt.
- Stop, unsubscribe, disconnect, and remove BLE security in separate checks. Confirm the stream stops and pending data is discarded. Restore Ethernet link after link loss and confirm capture stays armed; reconnect and confirm it does not auto-restart.
- Verify diagnostics remain usable while capture is active, and capture works without DHCP/IP connectivity.

These are manual integration checks; this handover does not call for unit tests or Flutter source changes.
