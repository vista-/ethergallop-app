# Report v3 synchronization

Use the [pinned handover, schema and fixture](../refactor/plan.md#protocol-inputs). This replaces the complete v1/v2 JSON path, descriptor reads, chunk requests, global revision and scheduled read loop. Commands, capture and OTA retain their own encodings. Firmware version strings are display data.

## Start and refresh

After [secure discovery](ble.md), track expected sections, subscribe to 0C and explicitly write `03 00` once with response to 0D. The first byte is version 3 and the second is 0 for all or a single ID 1–8. All means eight independent responses, including clears. The firmware may also push immediately. Accept interleaved notifications, including before write completion, in the current protected session. Never use write success as proof of data. Repeated valid snapshots satisfy refresh even with unchanged revision. Never trigger a network test to fetch data.

## Notification format

One fragment per 0C notification, length 11 through min(ATT MTU − 3, 512). Unsigned little-endian header followed by binary data.

| Offset | Bytes | Value |
| --- | --- | --- |
| 0 | 1 | 03 |
| 1 | 1 | Section ID |
| 2 | 4 | Independent nonzero revision |
| 6 | 2 | Byte offset in serialized Section |
| 8 | 2 | Total serialized length, 1–8192 |
| 10 | remainder | Nonempty range, offset + size ≤ total |

1. Validate source, version, ID, lengths, bounds and consistent total before allocation or copy. Isolate by connection generation, section and revision. Bound memory to the current replacement per section and last accepted state. Allow gaps, reordered ranges and interleaving. Count distinct covered bytes. Ignore identical duplicates, reject conflicting overlaps and discard the damaged assembly.
2. Compare revisions only within a section and generation. For d = (incoming − current) modulo 2³², zero is the same, 0 < d < 2³¹ is newer. Discard older traffic. Treat half-range ambiguity as uncertain and resynchronize. A newer revision can supersede an incomplete one. No consecutive revision requirement. Preserve the last valid value until a complete replacement, withdrawal or context change. Keep revision history across clears to reject late packets.
3. At full coverage decode exactly one proto3 `eg.Section` with generated Dart bindings. No length prefix, delimiter, JSON, text decoding of fragments or per-fragment write. Validate the selected oneof against the header and the section's context before publishing atomically. Ignore additive unknown fields. Reject malformed protobuf, missing/wrong choice, clear=false and clears for IDs 1–4. A true clear is field 9, bytes `48 01`, legal only for 5–8. Example LLDP revision 7 withdrawal `03 06 07 00 00 00 00 00 02 00 48 01`. Refresh it with `03 06`.
4. Replace a section wholesale. Missing optional fields remove previous values. Preserve explicit zero and false, implicit proto3 defaults, integer precision, repeated order and duplicates. Decode observed text bytes with malformed UTF-8 replacement, render as untrusted text and retain raw binary values where specified. Handle unknown enum values without asserting success. Notify only affected consumers. Equal resends must not count as new measurements.

## Context and invalidation

| ID | Payload | Required context and consumer |
| --- | --- | --- |
| 1 | connection | [Ethernet and addresses](connectivity.md), establishes current context |
| 2 | identity | [Tester details](identity.md), independent of carrier. Field 7 (`ethernet_mac`) contains six raw bytes. Accept an empty value for older firmware. Reject any other length and refresh section 2. |
| 3 | ipv4 | [IPv4 pass](diagnostics.md), current IPv4 address ID |
| 4 | ipv6 | [IPv6 pass](diagnostics.md), current IPv6 address ID |
| 5 | options | [Ordered DHCP options](connectivity.md), live IPv4 address ID |
| 6 | lldp | [Neighbor](connectivity.md#lldp-neighbor), live link ID |
| 7 | route | [Probe](route.md), current link and route run |
| 8 | ptp | [PTP](ptp.md), current Ethernet link ID or IPv4 address ID |

IDs are unsigned 32-bit and boot-local. Zero denotes no context. New carrier, reacquired addresses (even identical literals) and actual runs change the corresponding IDs. Firmware sends connection first, then identity on sync. Never rely on arrival order or infer continuity from strings.

- On carrier loss/change remove dependent samples, partial work and live histories immediately. Keep identity. On a family's address loss/replacement invalidate its pass and, for IPv4, options and IPv4 PTP. Preserve unrelated valid sections. Accept a matching no-address family as not applicable. A new offline job may carry a link-zero error. A previous job cannot follow a carrier change.
- Section 8 requires exactly one nonzero ID. Ethernet PTP uses `link_id` (field 25) matching the current link, even before DHCP. IPv4 PTP uses `address_id` matching the current IPv4 address ID, including on earlier v3 firmware. Reject both IDs set, neither set, or a stale ID. Keep Ethernet PTP across IPv4 acquisition, replacement and loss. A link change or loss invalidates both contexts.
- New run replaces previous measurements immediately. Ignore old revisions and obsolete contexts even if the bytes finish later. When context is missing or mismatched request 1 and the affected section again. Validate against current context at completion. Apply a valid clear to its section alone. Notify dependent views and exports together.

## Recovery and proof

Track missing expected sections, gaps in partial transfers and progress deadlines for requested or active work separately. A whole final update may vanish without any incomplete bytes. On silence, bad fragments or missing completion request the affected ID again. Unrelated traffic cannot extend the deadline. Request all after reconnect, foreground return or uncertain context. Reset buffers, pending requests and timers on security, MTU, service or connection changes. Restore subscriptions and synchronize before displaying live data. Bound retries, coalesce concurrent recovery and mark affected values stale or unavailable on exhaustion. Never repeat an invalid request or loop a mutation. Set and test deadlines against measured device behavior, as the wire contract gives no retry interval.

**Acceptance** — Feed original hex frames from `initial`, then `dualStack`, then `linkLoss`. Separately replay `initial` then `lldpWithdrawal`. Compare values, oneof and presence against expected ProtoJSON (base64 bytes, decimal 64-bit strings, omitted defaults). Do not require byte-identical reserialization. Test MTU 23 and 517, 8192 vs 8193, empty payload, truncated header, split varint/text, changing totals, bad choice, overlapping ranges, wrap from 0xffffffff to 1, same-revision resends, full missing section and lost terminal update. Interleave PTP and MTR with bulk options. Reconnect halfway and inject old callbacks. Prove bounded memory, isolated recovery and no reruns.
