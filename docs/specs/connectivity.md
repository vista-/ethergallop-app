# Ethernet, addressing and LLDP

The Status screen renders [sections 1, 5 and 6](report-v3.md) independently of diagnostics. Connect to the tester over BLE even with Ethernet disabled or unplugged.

## Connectivity

Before section 1 show waiting, no invented addresses and no active Ethernet commands. Keep Link, DHCP IP and SLAAC IP visible when collapsed. The panel header expands both families if both closed, otherwise closes both. Each family heading toggles its own details independently.

| Enabled | Carrier | Display | Toggle |
| --- | --- | --- | --- |
| false | down | Disabled | Turn Link On |
| true | down | Enabled, no carrier | Turn Link Off |
| true | up | Up | Turn Link Off |

Use the reported administrative state for toggle direction. Require a secure, current connection. Serialize writes, disable duplicate actions and show Updating connectivity. Preserve amber Flush Address and red off action. Display pending state separately from confirmed state.

- **Turn Link On/Off** sends `link_set 1` or `link_set 0`. Wait for confirmed enabled state even when carrier stays down. A driver failure keeps the old value. On disable clear network-dependent data. Accept a later cable event without requiring another command.
- **Flush Address** sends `dhcp_flush` with carrier up. Expect IPv4 DHCP restart and dynamic IPv6 withdrawal and reacquisition, possibly coalesced. Link-local and static addresses may remain. Invalidate lost address contexts without assuming that carrier dropped. Observe section 1 and changed IDs. Never simulate new lease contents from an acknowledgment.
- Retain the bounded 8 s connectivity progress indication on initial wait, enable and acquisition. End on confirmation, rejection, disconnect or timeout as applicable. A confirmed enabled interface without carrier is a valid result. Recover missing reports via Refresh. Do not leave an IPv6-only user blocked waiting for IPv4.

## Addresses

Separate IPv4 and IPv6 inside Connectivity with a Material divider or Cupertino separator, even when both sections are collapsed. On Status, render IPv6 addresses one point smaller than body text. Keep each IPv6 address and any prefix right-aligned beside its label when they fit at the current text size. Otherwise place the value flush right, 4 logical pixels below its label. Wrap only if the value exceeds the full row width. Apply this to SLAAC, link-local, router, DNS and [External IPv6](diagnostics.md).

Use nonzero address IDs for family configuration. Show updates as soon as received. Retain the other family's valid results. Display absent details distinctly from empty lists and zero values. Format seconds as seconds under 60, minutes and seconds under 3600, hours and minutes thereafter.

- IPv4 lease presence replaces the old valid flag. Show DHCP IP in CIDR form using the contiguous lease netmask, including /0 and /32. Omit the prefix for missing or invalid masks. Show gateway, netmask, primary DNS, backup when available, lease, renew and rebind times. If option 114 was present show its reported captive/unrestricted state separately from the active portal check. Never open an observed URL. No lease means no gateway preset.
- Raw DHCP options are a nested expandable count and ordered list. Show each code/name, original byte length, truncation and value. Preserve repeats including identical entries. Decode known complete values using the same DHCP vocabulary as [packet details](packets.md). Fall back to hex for unknown, invalid or short data. Mark truncated when original length exceeds available bytes. A present empty list has count zero. Clear removes the data.
- IPv6 shows SLAAC and link-local addresses with their prefix lengths when present, including /0, router and lifetime, RA seen, managed and other flags, stateless DHCPv6 enabled and both DNS values. Use Yes/No for known flags. Link-local alone does not qualify for IPv6 tests. DHCPv6 enabled does not imply a lease. Show router/DNS changes independently of address changes.
- Render IPv6 literals lowercase without leading zeroes, compress the first longest run of at least two zero fields, use dotted decimal for mapped IPv4 and retain a zone suffix. Leave other text alone. Apply consistently to display and export.

## LLDP neighbor

A link alone suffices. Show System name, Port name (port description), VLAN ID and VLAN name. Use Neighbor field 7 (`vlan_name`, up to 32 bytes). Leave the name empty when absent, including on earlier firmware. The tester prefers a name matching the PVID and otherwise sends the first valid advertised name. Keep these rows in place when expanded. Append Description (system description) directly below VLAN name, then show advertised TTL as a formatted duration. The tester owns expiry. Label the value TTL because it provides no remaining-time estimate. Missing optional PVID means Not advertised. Use replacement characters for malformed observed text. Clear on withdrawal (including tester expiry) or link invalidation, including the neighbor suffix in [report titles](sharing.md). Show No LLDP neighbor detected when absent. Never let a delayed update restore a previous link's neighbor.

**Acceptance** — Toggle off and on without a cable, reject a failed toggle, plug in with delayed DHCP and inject LLDP first. Exercise IPv6 only, DNS-only change, flush with same IP/new ID, repeated and truncated options, empty vs clear, withdrawal without losing carrier and old-link fragments. Test optional prefix 0, missing prefix, tied compression runs and scoped addresses.
