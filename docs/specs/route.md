# Route

Expose only Ping and MTR. No traceroute control, results or export. Firmware may still report other work as active. Block conflicting starts without adopting or stopping that work.

## Destination and ownership

Place the shared destination picker inside the MTR panel, above the MTR action and results. Place the Ping panel below MTR. Use native segmented selection on iOS. Android switches to a dropdown below 540 logical pixels or when scaled 14-point text reaches 17. Default to the current DHCP gateway. Require a present lease and usable gateway for that option. Other choices are Cloudflare (1.1.1.1), Google (google.com) and Custom (trim surrounding whitespace). Accept a hostname or numeric address, 1–253 bytes of non-space printable ASCII (0x21–0x7e). Validate the full [command](ble.md) against write capacity and show an actionable error. Resolution belongs to the tester. A custom job may return a local error without carrier.

Require a ready connection, valid destination and no competing route operation. Lock the target for the run. Show progress and errors. A new start resets that mode's statistics. Keep the two modes' results independently for [sharing](sharing.md) on the same connection and link.

Use [section 7](report-v3.md) with link ID, nonzero run ID, mode, target bytes, family (unknown before resolution), active state, round, ordered completed hops and signed errors. Record the previous run before writing. Accept the new matching job even if the first observation is terminal or arrives before the write response. Never use target alone as proof. Do not count duplicates, older jobs, section refreshes or other report traffic. Stop loops on loss, clear or context change. Clear invalid history and never resume an old job automatically. On missing progress refresh section 7 within bounds, then surface uncertainty and release pending UI without blindly starting another probe.

## Ping

- Start the first `ping HOST 64` immediately. The app spaces continuous ping starts at least 500 ms apart. Send the next only after acceptance and one matching completed result, regardless of arrival order. A result taking 500 ms or longer needs no further delay. Keep one request outstanding at most. Rejection ends the loop.
- **Stop** finishes any outstanding result and cancels the next command immediately when between probes. Send no stop write for Ping. Cancel scheduled repeats on disconnect, link change, loss of route results or controller disposal.
- Each completed run counts once. Number results from 1, capture local observation time, show responder and RTT in ms for echo reply. Count timeout, TTL exceeded, destination unreachable, DNS resolution failure, send failure, ICMP error and no reply as unsuccessful. Preserve distinct statuses and numeric errors.
- Show received/sent, loss to one decimal and min/avg/max RTT in ms above the ten most recent results, newest first. Keep the first 10,000 in chronological order for export and mark truncation on overflow. Maintain totals over the entire series.

## MTR

- Send `mtr HOST` once. Firmware sends successive rounds from 1, probing TTLs 1 through at most 30 and trimming to the terminal hop. Request asynchronous cancellation with `stop` only for active MTR. Keep Stop available after rejection. Wait for inactive before permitting conflicting work. Retain the last completed round, including one delivered at stop.
- Show a horizontally accessible monospace table by ascending TTL with latest known responder, Loss%, Snt, Last, Avg, Best, Wrst and StDev. Count each finalized hop once per run/round/TTL. No synthetic losses for unreported rounds, missing hops or in-flight probes. A terminal error can have zero hops. Display its code.
- A response with RTT counts for echo, TTL exceeded, destination unreachable or other ICMP error. Timeout, send failure and resolution failure count as losses. Do not turn unknown statuses into successful replies.

For both modes, loss is 100 × (sent − received) / sent. Last becomes absent after loss. Min, max, mean and deviation use replies only. Use sample deviation for MTR (at least two replies), population deviation for Ping mdev. Use whole percent for CLI MTR loss, one decimal for Ping loss and RTT statistics and an asterisk for missing statistics.

**Acceptance** — Reject invalid targets, excessive command length and stale gateway. Test completion before write return, two jobs for the same host, duplicated last round, repeated TTL with changed responder, offline failure, missing terminal update, stop during a write, disconnect/replug and foreign active work. RTTs 10, loss, 20 yield 3 sent, 2 received, 33.3% loss, 15 ms mean, 5 ms population and 7.1 ms sample deviation. Test both history caps.
