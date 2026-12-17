# Capture app behavior

The Capture tab consumes the existing unfiltered BLE capture stream described in
[capture-handover.md](./capture-handover.md). Capture filtering and its BLE
configuration command are deferred to MVP+. The app must not send invented filter
commands or imply that display filtering reduces BLE traffic.

The app keeps a bounded in-memory packet list. Switching tabs keeps capture
running. Entering the background stops capture; returning to the foreground or
reconnecting never starts capture automatically. Received rows remain available
for inspection. Device timestamps are uptime, not wall-clock time. Captured
prefixes can contain payload bytes. DHCPv4, DHCPv6, LLDP, and CDP TLVs that fit
in the captured prefix appear as indented name/value rows in packet details;
incomplete TLVs remain marked as incomplete.

## Current display filters

Display filters use a documented subset of Wireshark-like syntax, not BPF:

- Protocols: `arp`, `ip`, `ipv6`, `icmp`, `icmpv6`, `tcp`, `udp`.
- Address comparisons: `ip.addr`, `ip.src`, `ip.dst`, `ipv6.addr`, `ipv6.src`,
  `ipv6.dst`, followed by `==` and a numeric address or CIDR prefix.
- Port comparisons: `tcp.port == 443`, `udp.port == 67` (either endpoint).
- ICMPv6 types: `icmpv6.type == 135`.
- Boolean operators: `&&`, `||`, `!`, and parentheses.

For example, `tcp && ip.src == 192.168.1.0/24` or
`ipv6.dst == 2001:db8::/32`. Unsupported syntax reports an error and keeps the
previous valid display filter. Expressions are limited to 512 characters,
128 tokens, and 16 nested parentheses. Presets cover ARP/ND, DHCP ports,
ICMP, TCP, and UDP. The app retains the latest 2,000 packets in memory. It tracks
buffer evictions separately from stream discontinuities internally; session and
loss counters are intentionally omitted from the Capture UI.

Packet rows prioritize Ethernet MAC and IP endpoints and the IP protocol, with
small colored protocol and RX/TX tags. Packet data and counts use SF Mono. The
detail byte viewer switches between hexadecimal and printable ASCII; nonprintable
bytes appear as dots. The byte display adapts its line width to the available
space and text size.

## Future device capture filters (MVP+)

Proposed small BPF subset, subject to a firmware contract:

- Protocol primitives: `arp`, `ip`, `ip6`, `icmp`, `icmp6`, `tcp`, `udp`.
- Numeric address matching: `host`, `src host`, `dst host`.
- IPv4 and IPv6 CIDR matching: `net`, `src net`, `dst net`; for example,
  `src net 192.168.1.0/24` and `dst net 2001:db8::/32`.
- Port matching: `port`, `src port`, `dst port`.
- Boolean composition: `and`, `or`, `not`, parentheses, with explicit bounds on
  expression length, nesting, and predicate count.
- A bounded ICMPv6-type predicate for Neighbor Discovery presets. Its exact syntax
  must be defined with firmware; `icmp6` alone is not an ND-only filter.

Reject unsupported expressions explicitly. Omit DNS resolution, arbitrary byte
access, and arithmetic. DHCP presets match UDP ports 67/68 and 546/547; a matching
port does not prove the packet carries DHCP.

Future capture options belong in a sheet configured before Start. The main list
filter controls only already-received records and uses its own documented display
syntax. The firmware filter command, capability discovery, validation responses,
and filter persistence remain undefined.

## Hardware acceptance

- Verify all 32 capture-status bytes reach the app, including at ATT MTU 23.
  The iOS BLE plugin delegates reads to CoreBluetooth; this still needs a device
  check. A short status value must produce an error rather than fabricated fields.
- Exercise MTU 23 fragmentation and a larger negotiated MTU with RX/TX traffic.
- Confirm truncation, VLAN, and IPv4/IPv6 fragments and extension headers decode
  safely. Check bounded handling of incomplete batches, overflow, and sequence
  discontinuities through the transport tests or device diagnostics; the app UI
  does not show loss counters.
- Check start/stop, backgrounding, pairing/security failure, disconnect/reconnect,
  and link loss. Reconnecting must not restart capture; Ethernet link loss must
  not disarm an otherwise active session.
- Confirm diagnostics remain usable during capture and capture needs no IP lease.
- Inspect native controls and subtle protocol tints on iPhone in light/dark mode
  and with larger text. Automated tests cannot establish physical BLE delivery.
