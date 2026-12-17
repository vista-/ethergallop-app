# Finding, pairing and controlling a tester

## Permission and discovery

On launch observe adapter status and load the last tester ID from local preferences (`last_ethergallop_device_id`). When Bluetooth is ready and idle, try that ID once even if readiness precedes preference loading. Coalesce pending permission requests. A denial, adapter off, unsupported hardware or platform error leaves an actionable message and a way to retry. Never start BLE work on a denied path.

- Android API 31+ requires SCAN and CONNECT for discovery, CONNECT for direct and automatic connections. Older Android requests fine location for scanning and uses legacy Bluetooth permissions. Serialize native prompts, return each result once and recheck state after permission. Existing channel `horse.ip.ethergallop/ble_permissions` exposes `ensureScanPermission` and `ensureConnectPermission`.
- iOS uses the system Bluetooth prompt, the usage description in Info.plist and adapter authorization. Pair through the OS. Never solicit the current pairing PIN in a custom connection dialog.
- **Find tester** or **Find another tester** ends the previous attempt/session, cancels retries, clears candidates and scans at low latency for service 01. Show scanning, nearby/powered guidance and Stop scanning. Stop after 15 s. Retain selectable results. Show a no-results hint on timeout or a scan error when appropriate.
- One row per device ID, in discovery order. Update advertised name and RSSI in dBm in place. Fall back to EtherGallop for an empty name. A scan name may be shortened to 29 UTF-8 bytes. Selecting a row ends scanning and starts a connection (20 s connection timeout). Display connecting then connected, separately indicating when tester details are loading.
- Persist the ID of a compatible tester for later reconnection. On launch or unexpected loss, keep one direct OS connection pending for that ID. Back off errors and OTA recovery by 5 s. Stop after 30 minutes offline and re-arm on foreground return. Recheck the deadline on BLE wake because iOS can suspend timers. Respect newer selection, manual disconnect, permission loss and [identity changes](identity.md). Disconnect cancels attempts and forgets the ID. Forgetting the ID does not remove an OS bond. Surface storage failures.
- Use the existing BLE client for background monitoring. Enable iOS Bluetooth central events and keep the Android Flutter engine attached to a connected-device foreground service. Publish only validated addresses and display status after protected refresh. Clear measurements immediately on loss. See [Live Activities and Android notifications](live-activities.md) for status rules and phone checks.

## GATT contract

Append the two hex digits below to `7B9E4D4E-1A6B-4E81-9A6D-4547480000`. Both ESP32-S3 profiles support BLE. No P4 transport. Discover the actual services, characteristic instances and properties on every connection and after Service Changed.

| Service | Suffix | Required operation |
| --- | --- | --- |
| 01 advertised | 0C | Report v3, notify only |
| 01 | 0D | Refresh v3, write with response |
| 01 | 03 | UTF-8 Command, write with response |
| 01 | 05, 06 | Optional capture pair, read status and notify stream respectively |
| 07 OTA | 08, 09 | Control and raw data, both write with response |
| 07 | 0A | Status, read and notify |
| 07 | 0B | Optional compressed cursor read and data write without response |

Require 01 with 0C, 0D and 03. Reject a discovered incompatible database or protocol with clear matched-app/firmware guidance and block operational writes, including OTA. Distinguish discovery failure, authentication failure and optional feature absence. Missing capture or OTA capability disables that feature independently. Never infer compatibility from device name, version text or cached handles. Never read old 02 or write old 04.

## Session ordering and security

1. Scope all callbacks, operations and subscriptions to one tester ID and connection generation. Invalidate previous work before replacement, including a reconnect to the same ID. Negotiate up to ATT MTU 517. Honor actual per-operation limits, including iOS reporting maximum write length instead of Android's MTU. Handle minimum MTU 23. Warn on negotiation failure and use conservative limits. Never truncate a command.
2. Firmware initiates bonded, authenticated, encrypted LE Secure Connections with MITM protection. Reauthenticate every connection. Subscription restoration may precede security. A connected callback or CCCD alone is insufficient. Register the current notification listener, enable 0C and use the protected [refresh](report-v3.md) to establish synchronization. Verify protected access before enabling actions or exposing live values. If security is pending, wait for pairing and retry synchronization within bounds. Never rely on reading a notify-only characteristic. Give re-pair guidance on stale keys.
3. Match device, service and characteristic instances. Keep Report, capture and OTA subscriptions independent. Serialize acknowledged operations where the platform requires it. Do not lose notifications arriving before a write future returns. On service change, loss of security, changed MTU or disconnect invalidate pending transfers and readiness, then redo applicable discovery, protection and synchronization before reuse. No cross-session result or automatic reissue of a mutation. Preserve only explicitly retained [capture](capture.md) and [OTA recovery](ota.md) state.
4. Commands on 03 are single acknowledged writes, exact case, 1–264 UTF-8 bytes, no NUL or line ending, also bounded by available write size. Use only the commands in [identity](identity.md), [connectivity](connectivity.md), [diagnostics](diagnostics.md), [Route](route.md) and [Capture](capture.md). Acceptance queues work. Observe the corresponding state before reporting completion. Surface ATT invalid attribute value length for size, value not allowed for malformed arguments or an inapplicable stop, insufficient resources for busy state, insufficient authentication for unprotected access and unlikely error for storage/internal failures. Do not blindly retry mutations.

## Acceptance

Test readiness in either order, denial, scan timeout/stop, repeat sightings, cancellation while prompting, selection during retry, explicit forget and stale callbacks. Test security before and after subscription, notifications during setup, bonded reconnect, changed services, missing properties, old firmware, missing optional services and failed subscription. Verify zero operational writes before readiness or on mismatch. Exercise the real prompts and service cache on both OSes.
