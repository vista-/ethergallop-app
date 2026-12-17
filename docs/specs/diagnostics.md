# IP diagnostics

The tester runs independent IPv4 and IPv6 passes. Status displays each family's current [report](report-v3.md) as it arrives. Firmware schedules automatic tests. Opening a page, pairing, foreground return, receiving a section or timing out never starts another pass.

## Actions and progress

- Use a native divider between IPv4 and IPv6 in the summary and between the two expanded detail groups when both are present. Show **IPv4 tests** and **IPv6 tests** in white on dark surfaces and in the primary text color on light surfaces.
- Place **Captive portal** last in the summary, after both families and before Run diagnostics. This is the IPv4 result. Display it as soon as reported, regardless of IPv6 progress.
- Show compact family summaries and one Run diagnostics action. Show **Gateway ping**, **Internet ping**, **DNS TCP :80** and IPv4 STUN summaries. Identify the family, pass progress and portal decision even while collapsed. Expand to see detailed rows below. Keep valid results visible while another test or family waits.
- Require a current secure tester, carrier and at least one usable family. Prevent duplicate requests during an outstanding request or eligible pending pass. Send one `netdiag` for both. Snapshot eligible address IDs and previous run IDs before writing. Accept progress that arrives during the write. Never infer completion from an unrelated revision, equal contents or write response.
- Observe each requested family independently until a new pass reaches complete, eligibility is lost or the request fails. An immediate terminal snapshot is sufficient. Firmware may coalesce triggers. Run IDs identify work, not individual write acknowledgments. Resolve progress on rejection/disconnect. Recover stalls with targeted refresh, bound the request wait (current guard 60 s) and report unavailable progress on exhaustion. Never discard later valid results solely because a timer fired.

| Family state | Interpretation |
| --- | --- |
| notApplicable | No usable address, zero address/run IDs, absent start and tests. Clear old results. |
| pending before first run | Nonzero current address ID, zero run, no start, tests waiting. |
| pending during run | New nonzero run ID and present startedMs since tester boot. Clear this family's prior metrics immediately. Show finished rows alongside waiting/running ones. |
| complete | Terminal for this run, even with skips, failures or portal. Retain the start uptime for this run. |

## Rows and measurements

When startedMs is present, show **Uptime at test** as seconds since tester boot with three decimals, including 0.000 s. Use the same units and family-specific external address labels in [Status exports](sharing.md).

Use each test's explicit state. Waiting and running have no final measurement. Done is a completed observation. Failed means measurement unavailable (DNS, setup, timeout or I/O). Skipped explains missing gateway or captive portal. Preserve numeric errors where supplied. Use generic wording for unknown reasons. Never manufacture measurements from omitted objects or a non-done state.

| Test | Display |
| --- | --- |
| Gateway ping | IPv4 gateway or IPv6 router. No gateway is a skip. |
| Internet ping | Use **Internet ping** for both families. Show the run’s `pingTarget` under **Target** in details. Legacy defaults are 1.1.1.1 and 2606:4700:4700::1111. |
| DNS Ping | Use **DNS Ping** as the detail heading. Show the run’s `dnsTcpHost` under **Domain** for ping and TCP. Legacy firmware uses google.com. |
| DNS TCP :80 | Use **DNS TCP :80** in the summary and details. Show the TCP result and measured connect time when available. A refused connection can be done with ok=false. DNS failure is a failed test. |
| Captive portal, IPv4 only | Distinguish missing verdict from explicit Unknown, Detected and Not detected. Show detection immediately. Only detection skips later IPv4 tests. Preserve measured gateway and independent IPv6 progress. |
| STUN, IPv4 only | Probe statistics plus out-of-order count and percentage. Retain packet distribution and accessible text. |
| External IPv4 / External IPv6 | Decode the family's observed response bytes as text. Canonicalize IPv6 literals and follow the [address layout](connectivity.md#addresses). |
| Path MTU | Successful PMTU in bytes or failure with reason and reported signed error. |

Keep these labels in [Status exports](sharing.md) and include each target alongside its test. Read targets from the run, never from newer [tester settings](identity.md).

For ping and STUN show received/sent, loss percentage, RTT average, min–max and jitter in ms when measurable. Use one decimal for ms and percentages. Three sent with no replies is completed 100% loss without a fabricated RTT. Distinguish full, partial and zero replies with success, warning and error styling plus text. Preserve loss styling at 3% warning and 100% error. [Status exports](sharing.md) reflect this same snapshot even mid-pass.

**Acceptance** — Delay portal after gateway, then hold STUN after TCP. Verify earlier results are visible and IPv6 progresses. Reverse with IPv6 PMTU pending. Test portal redirect, unknown verdict, all loss, refusal, DNS failure, missing gateway, identical consecutive passes with new IDs, missing final notification and unplug during a pass. Verify the other family's valid data survives a single address loss and no automatic command is emitted.
