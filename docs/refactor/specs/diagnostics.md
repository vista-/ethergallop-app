# IP diagnostics

The tester runs independent IPv4 and IPv6 passes. Status displays each family's current [report](report-v3.md) as it arrives. Firmware schedules automatic tests. Opening a page, pairing, foreground return, receiving a section or timing out never starts another pass.

## Actions and progress

- Show compact family summaries and one Run diagnostics action. Retain gateway ping, Cloudflare ping, Google DNS + TCP and IPv4 STUN summaries. Identify the family, pass progress and portal decision even while collapsed. Expand to see detailed rows below. Keep valid results visible while another test or family waits.
- Require a current secure tester, carrier and at least one usable family. Prevent duplicate requests during an outstanding request or eligible pending pass. Send one `netdiag` for both. Snapshot eligible address IDs and previous run IDs before writing. Accept progress that arrives during the write. Never infer completion from an unrelated revision, equal contents or write response.
- Observe each requested family independently until a new pass reaches complete, eligibility is lost or the request fails. An immediate terminal snapshot is sufficient. Firmware may coalesce triggers. Run IDs identify work, not individual write acknowledgments. Resolve progress on rejection/disconnect. Recover stalls with targeted refresh, bound the request wait (current guard 60 s) and report unavailable progress on exhaustion. Never discard later valid results solely because a timer fired.

| Family state | Interpretation |
| --- | --- |
| notApplicable | No usable address, zero address/run IDs, absent start and tests. Clear old results. |
| pending before first run | Nonzero current address ID, zero run, no start, tests waiting. |
| pending during run | New nonzero run ID and present startedMs since tester boot. Clear this family's prior metrics immediately. Show finished rows alongside waiting/running ones. |
| complete | Terminal for this run, even with skips, failures or portal. Show per-family start uptime in ms, preserving zero. |

## Rows and measurements

Use each test's explicit state. Waiting and running have no final measurement. Done is a completed observation. Failed means measurement unavailable (DNS, setup, timeout or I/O). Skipped explains missing gateway or captive portal. Preserve numeric errors where supplied. Use generic wording for unknown reasons. Never manufacture measurements from omitted objects or a non-done state.

| Test | Display |
| --- | --- |
| Gateway ping | IPv4 gateway or IPv6 router. No gateway is a skip. |
| Cloudflare ping | 1.1.1.1 or 2606:4700:4700::1111 according to family, both carried as ping1111. |
| Google ping and TCP | google.com ping, TCP port, ok and connect time where measured. A refused connection can be done with ok=false. DNS failure is a failed test. |
| Captive portal, IPv4 only | Distinguish missing verdict from explicit Unknown, Detected and Not detected. Show detection immediately. Only detection skips later IPv4 tests. Preserve measured gateway and independent IPv6 progress. |
| STUN, IPv4 only | Probe statistics plus out-of-order count and percentage. Retain packet distribution and accessible text. |
| External IP | Family's observed response bytes decoded as text, canonicalize IPv6 literals. |
| Path MTU | Successful PMTU in bytes or failure with reason and reported signed error. |

For ping and STUN show received/sent, loss percentage, RTT average, min–max and jitter in ms when measurable. Use one decimal for ms and percentages. Three sent with no replies is completed 100% loss without a fabricated RTT. Distinguish full, partial and zero replies with success, warning and error styling plus text. Preserve loss styling at 3% warning and 100% error. [Status exports](sharing.md) reflect this same snapshot even mid-pass.

**Acceptance** — Delay portal after gateway, then hold STUN after TCP. Verify earlier results are visible and IPv6 progresses. Reverse with IPv6 PMTU pending. Test portal redirect, unknown verdict, all loss, refusal, DNS failure, missing gateway, identical consecutive passes with new IDs, missing final notification and unplug during a pass. Verify the other family's valid data survives a single address loss and no automatic command is emitted.
