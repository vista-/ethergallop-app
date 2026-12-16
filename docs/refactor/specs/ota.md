# Firmware update over BLE

Preserve the deployed raw and compressed OTA paths for both S3 boards. [Discovery and security](ble.md) and [identity](identity.md) are prerequisites. No flash layout changes. The phone transfers one local application image. The existing file picker provides no authenticated release manifest. Board ID comes from the tester. SHA-256 proves transfer integrity only. Never claim publisher authenticity or that an arbitrary binary matches a named release.

## User flow

Show update next to firmware in tester details. If unavailable, explain that OTA-capable firmware needs serial installation. Enable one picker for a ready, supported tester. Restrict selection to one .bin file. Dismissal is a no-op. On selection validate readable stable content, size 1–2,097,152 bytes and current board. Calculate binary SHA-256 locally over the raw bytes. Do not start after a device/session change during preparation. Show preparation, committed progress, verification, restart and final outcome. Disable competing updates, identity changes and manual disconnect while busy. Offer Cancel before activation.

## Protocol

Read full 0A status before starting, during transfer, after reconnect, before activation and after reboot. Use authoritative reads for progress with the current plugin. Its shared read and notification stream can otherwise deliver an 11-byte summary in place of a full read. Use little-endian unsigned integers. Require current image boot confirmation and no conflicting operation. Validate length, field ranges, write capacity and status consistency. Do not split control into independent writes. Verify long reads and platform support for complete acknowledged control writes at small MTU. If unsupported, explain the limit before starting.

| Characteristic | Bytes |
| --- | --- |
| 08 START | u8 1, u8 board (1 v0.67-YB, 2 dev-WS-S3-ETH), u32 raw size, 32 SHA-256 bytes. Exactly 38 bytes. |
| 08 compressed START | u8 5 instead of 1, same metadata, append u32 encoded size. Exactly 42 bytes. |
| 08 other | One byte, 2 END, 3 ACTIVATE, 4 ABORT. All control writes acknowledged. |
| 0A status | u8 state, u8 error, u32 committed raw offset, u32 total raw size. Read includes 32-byte readback digest then u8 bootConfirmed (43 total). Notification omits digest (11 total). |
| 09 raw data | Acknowledged, u32 absolute raw offset and sequential payload. |
| 0B compressed | Unacknowledged, u32 absolute encoded offset and sequential encoded payload. Read exactly 8 bytes, u32 consumed encoded then u32 committed encoded checkpoint. |

State codes 0–6 mean Idle, Receiving, Verifying, Verified, Activating, Error, Starting respectively. Error codes 0–8 mean none, format, board, busy, offset, size, flash, hash, expired. Treat unknowns as unsupported and stop. Notifications are hints. Only use committed raw / total raw as progress for the matching transfer. Wait for Receiving after START (20 s). Validate committed ≤ declared size. No blind retries after ambiguous failure.

## Data paths

- Use raw when 0B is absent. Leave four bytes of value capacity for offset, with whole value ≤ min(ATT MTU − 3, 512). Send sequentially from committed offset. Keep the existing batch of up to four acknowledged writes within the eight-job queue. Poll for commit at 50 ms, bounded by 15 s. Retry a definite resource rejection at the unaccepted offset after progress. Reconcile other failures with status.
- Prefer 0B if present with read and write-without-response. Prepare independent zlib DEFLATE streams (current level 6) over consecutive 16,384-byte raw blocks, final block possibly shorter. Prefix each with its u16 compressed byte length (1–16,402). Include prefixes in encoded size, bounded by ceil(raw size / 16,384) × 16,404. Preserve exact encoded bytes through resume. Keep compression off the UI thread.
- An encoded packet may cross block boundaries. Firmware accepts ≤508 payload bytes, current phone caps at 491, always respect platform capacity minus offset. Pace up to six packets and ≤3,048 bytes beyond consumed. Read cursor to release credit, including when a write returns locally. Require checkpoint ≤ consumed ≤ encoded size. Never use partial consumption as a resume position. On stall drain and reread. If uncertain reconnect for a checkpoint. Preserve 40 ms poll, 5 s operation and 15 s stall bounds until measured.

## Resume, verification and outcome

1. During Starting/Receiving a disconnect opens a 30 s RAM-only resume window. Reconnect to the same tester, rediscover, secure, restore Report and capture subscriptions and repeat identical START metadata for resume. Wait for Receiving. Reread raw progress and, for compression, the post-reset encoded checkpoint. Queued work may have committed. Reject stale generations, mismatched sizes or mode and out-of-range cursors. Expiry or power loss requires a fresh transfer.
2. Require complete raw commitment and, if compressed, a fully committed encoded stream before END. Wait up to 60 s for Verified. Reread full status. Require Verified and equal 32-byte readback hash. Never activate on a summary, error, missing bytes or mismatch.
3. Before activation, Cancel must stop pending sends and synchronize with the running operation. If started, reconcile the same tester's status and ABORT unfinished work. Confirm idle or report that cancellation is uncertain. A verified but unactivated image remains inactive. Cancellation during preparation must prevent START. Release files and buffers on every exit.
4. Send ACTIVATE once after verification. No cancellation once activation begins. A lost acknowledgment leaves the outcome unknown. Wait up to 150 s for a fresh secure connection to the same ID. Read fresh identity and boot status. Require same board, changed firmware version and bootConfirmed=1 for the app's confirmation of a changed running version. If unchanged, report indeterminate or likely rollback where supported by evidence. A changed board is a failure. Missing confirmation, failed rediscovery or timeout never proves success. Do not resend ACTIVATE to find out.

**Acceptance** — Both boards, raw-only and compressed peers, invalid control lengths, small MTU, zero and oversized file, unsupported board, unconfirmed slot, incompressible final block, cursor stall, missing notifications, long-read failure, late commit, resume/expiry, cancellation races, hash mismatch, lost activation response, confirmed change, same-version ambiguity and rollback. Use recoverable hardware and verify bonds and identity survive.
