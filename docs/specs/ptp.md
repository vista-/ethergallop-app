# PTP observation

Read-only Precision Time Protocol page. ESP32-S3 testers observe PTP with software timestamps over Ethernet (L2) or UDP/IPv4. No phone synchronization, master selection or UTC conversion. Show the [section 8](report-v3.md) context as **Ethernet (L2)** for a link ID or **IPv4** for an address ID. While listening, firmware may use the available IPv4 ID or fall back to the link ID before detecting any master.

## Panel order

1. **PTP observation** shows a large monospaced time, state, master detected, last receive age in seconds to one decimal, and signed status code for an error. Support listening, master observed, sync seen, estimating, stale observation, error and unavailable. Use warning and error styling appropriately. With no section show only this panel, a dash and an unavailable message.
2. **Observed clocks** shows local, optional selected master and its port, optional grandmaster, domain, transportSpecific, profile and timestamp mode. Display and share clock IDs in observed order as eight colon-separated lowercase hex bytes with leading zeros, e.g. `00:11:22:ff:fe:33:44:55`. TransportSpecific zero means default profile. Otherwise warn that the profile is unsupported. Explain observedBest as a partial best-master comparison and master observation as distinct from operating as a synchronized slave.
3. **Software estimates** shows offset residual and path delay in ns, rate in ppb. Explain that software timestamps limit accuracy and offset measures the residual between anchors. Require a valid current sample and individual presence for each metric. Preserve signed values and valid zero. A missing rate on the first sample is legitimate.
4. **Announce** displays the optional dataset or unavailable indication. Include both priorities, clock class, accuracy, offset scaled log variance, steps removed, UTC offset, time/frequency traceability and PTP timescale flags.
5. **Message counters** shows Sync, Follow_Up, Delay_Req, Delay_Resp and Announce, including zero. Retain reported counters even when timing estimates are invalid.

## Clock and freshness

Use integer arithmetic for all 64-bit ns values through decoding, comparison, formatting and [sharing](sharing.md). Never pass through double. Require sampleValid, a usable state and present localPtpTimeNs to advance. On a new valid anchor start monotonic elapsed time at receipt. Add elapsed microseconds × 1000. Truncate to tenths, wrap every 86,400 seconds and display HH:mm:ss.t. Refresh the visible clock every 100 ms. Age starts at lastRxAgeMs and advances by monotonic elapsed ms from that PTP observation. Do not re-anchor or reset age for another section or duplicate frame.

A failed PTP refresh, stale/error state, invalid sample or confirmed non-advancing estimate stops extrapolation. Label a frozen clock as the last estimate, hide invalid metrics and resume only on a fresh valid anchor. On clear, context change or session loss discard anchor, frozen value and age. The same timestamp in a new context starts a fresh clock. Keep an Ethernet estimate running across IPv4 changes on the same link. Pause hidden repaints and recompute from monotonic time on return. A foreground resync must establish freshness.

**Acceptance** — Check a value above 2^53 with its exact low digits, leading-zero ID, absent vs zero timing fields, negative offset, incomplete Announce, unsupported profile, midnight rollover and tab return. Deliver unrelated capture activity and connection updates, then a stale sample and a fresh anchor. Verify only PTP validity controls clock advancement. Compare shared snapshot with the last reported anchor.
