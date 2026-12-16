# Packet inspection and display filters

[Capture](capture.md) supplies bounded immutable packet prefixes. Filtering is local and never reduces BLE traffic or narrows [export](sharing.md). No resolution or outbound request based on packet contents.

## Browse and inspect

- Show newest first. Scrolling away from the top freezes the displayed input, at most 2,000 records, while acquisition continues. Refilter that snapshot while paused. Returning within one logical pixel of the top or tapping Live returns to the current buffer. Distinguish No packets received from No packets match this filter.
- Use monospaced packet data, sequence and relative tester time, colored protocol and RX/TX tags, VLAN and TRUNC badges where applicable. Prioritize source/destination MACs, IPs, protocol and summary. Never treat uptime as local wall time.
- Tap to inspect a stable packet. Show sequence, timestamp, direction, MACs, IPs or ARP protocol addresses, IP version/protocol, VLANs, captured/original lengths, truncation, summary and protocol fields. Use indented name/value rows for TLVs. Toggle Hex and printable ASCII (0x20–0x7e, dot otherwise). Adapt bytes per line to width and text scale. Done dismisses.

## Display grammar

Parse case-insensitive fields with optional whitespace. Empty matches all. Precedence from highest to lowest is parenthesized expression, unary !, &&, then ||. Require complete input. Limit input to 512 characters, 128 tokens and 16 nested parentheses. On an error show a useful message and keep the last valid predicate. Clearing or a valid replacement clears the error.

| Form | Meaning |
| --- | --- |
| `arp`, `ip`, `ipv6`, `icmp`, `icmpv6`, `tcp`, `udp`, `mdns`, `lldp`, `cdp` | Decoded protocol. ip means IPv4. UDP includes IP protocol 17 even with a more specific application label. |
| `ip.src == 192.0.2.0/24`, `ipv6.addr == 2001:db8::1` | src, dst or addr (either endpoint), same-family numeric literal or CIDR, prefix 0–32 or 0–128. Compare address bits. |
| `tcp.port == 443`, `udp.port == 67` | Either decoded port, 0–65535 on matching transport. |
| `icmpv6.type == 135` | ICMPv6 with type 0–255. |

Presets replace the expression. All clears it. ARP / ND selects ARP or ICMPv6 types 133–137. DHCP ports selects UDP 67, 68, 546 or 547. ICMP selects either family. TCP and UDP select their respective transports. L2 Discovery Protocols selects LLDP or CDP. Port matching alone cannot prove application protocol. Reject unsupported fields, names, arbitrary byte access and BPF syntax.

## Decoder coverage

Read big-endian wire values inside both captured and declared parent bounds. Preserve safely decoded prefixes when incomplete. Distinguish unknown, malformed and truncated. Never infer ports from noninitial fragments, padding or absent bytes. No IP fragment reassembly. Unknown numbers remain visible in hex. Treat text, pointers and lengths as untrusted.

| Layer | Required recognition and detail |
| --- | --- |
| Ethernet | Partial MACs if available, EtherType, up to four stacked VLAN IDs (0x8100, 0x88a8, 0x9100), IEEE 802.3 length, LLC and SNAP. Strict Ethernet/IPv4 ARP operation, hardware and protocol endpoints. |
| Discovery and routing | LLDP chassis, port, TTL, system, capabilities, VLAN, aggregation and MED power TLVs. CDP version, TTL, device, port, platform, software and VLAN. Show duplicate and unknown TLVs. Decode STP/RSTP/MSTP BPDUs, IS-IS, OSPFv2/v3 and IGMP including v3 queries with bounded length and type-specific summaries. |
| IP | IPv4 header/total lengths, flags and fragment offset. IPv6 base and up to eight extension headers, fragments and final protocol. Canonical [IPv6 notation](connectivity.md). Keep a protocol label for unknown numbers. |
| Transport | TCP ports, sequence, acknowledgment, header size, flags and window. UDP ports and declared length. ICMP and ICMPv6 type/code and available message fields. Never expose application bytes outside the enclosing packet. |
| DHCP | IPv4 UDP 67↔68 or 67↔67, validate cookie, message type, addresses and options. Decode masks, router/DNS lists, host/domain, lease/renew/rebind seconds, server, requested address, parameter list and client ID. IPv6 UDP 546↔547 or 547↔547, handle relay and transaction formats, status, DNS, preference and elapsed time. Preserve duplicate codes and original order. Unknown or invalid values use bounded hex. Label incomplete options without inventing fields. |
| mDNS | UDP 5353. Header, questions, records and A, AAAA, PTR, SRV and TXT data within 256 bytes. Bound counts, reject pointer loops and out-of-range references, maximum 32 jumps, 63 bytes per label and 255 per name. |
| SSDP | UDP 1900. Within 256 bytes show start line and complete ST, NT, NTS, USN, LOCATION, CACHE-CONTROL and MAN headers. Mark incomplete input. |

**Acceptance** — Replay synthetic prefixes at every cut of representative headers and TLVs. Include stacked tags, invalid IP/UDP lengths, fragmented IPv4/IPv6, cyclic names and option 53 beyond byte 256. Assert no exceptions or guessed transport data. Test filter precedence, case, /0 and full masks, malformed fields, numeric bounds, previous-filter retention, every preset, pause during eviction, Live and both byte modes.
