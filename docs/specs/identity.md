# Tester identity and settings

Use [BLE](ble.md) and [Report section 2](report-v3.md). Show the full reported device name once available. The default name is EtherGallop- followed by the last three Ethernet MAC bytes in lowercase hex. The advertised name is only a discovery hint. Expanded connected details show board, firmware version with [firmware update](ota.md), Ethernet MAC, editable name, optional replacement PIN, supported diagnostic targets, save and disconnect.

Display **Ethernet MAC** directly below Firmware on both platforms. Render the six bytes of `Identity.ethernet_mac` in order, as lowercase hex pairs separated by colons, including leading zeroes (for example `02:00:0a:bc:de:ff`). Keep this row read-only and available without Ethernet carrier. Hide it on older firmware that omits the field. Never infer the address from the BLE identifier or device name.

- Initialize name from the current identity once available. Preserve edits through refreshes and collapse. Discard drafts on session replacement. Show a masked numeric PIN input. Empty PIN leaves it unchanged. Never prefill from a report, persist, export or log a PIN or raw identity command.
- Require a name of 1–31 UTF-8 bytes, well-formed Unicode without C0, DEL or C1 controls. Spaces are data, including at the edges. PIN must be exactly six ASCII digits, including leading zeroes. Validate the entire encoded command against write capacity.
- Enable save only for a valid change with current identity and secure connection, no pending save, post-save warning or OTA conflict. Send exactly one acknowledged command. Name only uses `set_name NAME`, PIN only `set_pin PIN`, both `set_name_pin NAME PIN` (last ASCII space separates PIN). `get_identity` requests section 2 without mutation.
- On acceptance clear the PIN, prevent resubmission and expect a deliberate disconnect after about 250 ms, possibly earlier. Suppress automatic retry. Name-only retains the saved ID and bond. Tell the user to reconnect and authenticate. A PIN change clears the saved ID and tester bonds. Tell the user to pair with the new PIN and remove the old pairing in OS settings if necessary. Clear the warning after reconnecting.
- Handle disconnect racing the write response in either order. If confirmation is lost, tell the user to reconnect and check. Never claim success on an ambiguous failure. On a definite rejection show the failure and allow correction.

## Diagnostic targets

Show editable targets when Identity includes all three settings. Each changed value uses one acknowledged Command write before any name or PIN change. Stop on failure. Earlier successful writes remain in effect. Target writes alone preserve the connection and pairing. Use the refreshed Identity values to confirm settings, and each family’s own values to [label results](diagnostics.md). No automatic rerun.

| Setting | Identity field | Command | Default |
| --- | --- | --- | --- |
| IPv4 ping | `ping_ipv4` | `set_ping4 ADDRESS` | `1.1.1.1` |
| IPv6 ping | `ping_ipv6` | `set_ping6 ADDRESS` | `2606:4700:4700::1111` |
| DNS/TCP :80 test target | `dns_tcp_host` | `set_dns80 HOST` | `google.com` |

Require matching unicast literals without zones or IPv6 link-local or mapped addresses. The shared hostname is 1–253 ASCII bytes with 1–63 byte DNS labels. Reject IP literals, schemes, ports and paths. Check the negotiated write limit before sending. Write a default to restore it.

**Acceptance** — Test delayed identity, shortened advertisement, unchanged form, byte lengths 31 and 32 with multibyte names, spaces, controls, PIN 000001, non-ASCII digits, MTU overflow and all three command bytes. Verify failed writes, response/disconnect races, reconnect guidance, retained versus forgotten ID and no credentials in traces or shares.

### Ping domain lookup

Show IPv4 ping, IPv6 ping and DNS/TCP :80 below Name and PIN. Accept either a matching IP literal or a hostname in each ping field. Validate literals locally. Reject wrong-family addresses, prohibited addresses, URLs and ports without a lookup. Keep the DNS/TCP :80 hostname unchanged for the tester to resolve on each run.

When the user submits a ping hostname or leaves its field, use the phone’s system resolver for that address family. Never look up partial input while typing. The phone and tester may use different DNS servers. Android release builds need `android.permission.INTERNET` for this lookup.

For IPv6 ping domains on iOS, call Swift’s `getaddrinfo` with `AF_INET6` and `AI_UNUSABLE` off the main thread. This allows IPv6 answers over IPv4 DNS when the phone lacks an IPv6 route. The tester uses its own network. Keep the standard Dart lookup for IPv4 and Android.

Show progress beside the field. Replace the hostname with the first address that passes the corresponding ping validator. If lookup fails, returns no usable result or takes longer than five seconds, clear only that field and show an inline error for its address family. Keep other edits. Clear the error on the next edit. Ignore stale results after edits, disconnect, tester replacement or disposal.

Keep Save disabled until all ping drafts contain valid literals. Compare the resolved IPs with Identity. Only Save writes changes. The tester keeps the fixed addresses until the user changes them. [Previous results](diagnostics.md) retain their original targets.

**Acceptance** — `test/features/dashboard/tester_targets_test.dart` covers both platforms, family selection, literal bypass, multiple answers, unchanged addresses, field isolation, timeouts, errors, stale replies and explicit Save. On an IPv4-only iPhone network, verify that a dual-stack domain yields an IPv6 target and an IPv4-only domain clears the IPv6 field with an error. Check release Android and retry with DNS unavailable.
