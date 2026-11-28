# Graph Report - ethergallop  (2026-10-10)

## Corpus Check
- cluster-only mode — file stats not available

## Summary
- 204 nodes · 238 edges · 13 communities (8 shown, 5 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- Community 0
- Community 1
- Community 2
- Community 3
- Community 4
- Community 5
- Community 6
- Community 7
- Community 8

## God Nodes (most connected - your core abstractions)
1. `AppDelegate` - 5 edges
2. `EtherGallopClient` - 5 edges
3. `RunnerTests` - 3 edges
4. `EtherGallopReport` - 3 edges
5. `Flutter` - 3 edges
6. `MyApp` - 3 edges
7. `_MyAppState` - 3 edges
8. `_RawDhcpOptions` - 3 edges
9. `_RawDhcpOptionsState` - 3 edges
10. `SceneDelegate` - 2 edges

## Surprising Connections (you probably didn't know these)
- `_FakeEtherGallopClient` --inherits--> `EtherGallopClient`  [EXTRACTED]
  test/widget_test.dart → lib/ethergallop_ble_client.dart

## Import Cycles
- None detected.

## Communities (13 total, 5 thin omitted)

### Community 0 - "Community 0"
Cohesion: 0.03
Nodes (49): _activeDeviceId, _autoReconnectStarted, _ble, bluetoothStatus, _bluetoothStatusMessage, _chunkFrames, _commandId, _commandUuid (+41 more)

### Community 1 - "Community 1"
Cohesion: 0.05
Nodes (39): build, _captivePortal, child, client, _ConnectionPanel, createState, DashboardPage, _DataRow (+31 more)

### Community 2 - "Community 2"
Cohesion: 0.08
Nodes (15): DeviceStatus, bluetoothStatus, connect, deviceName, devices, diagnosticsRequested, errorMessage, initialize (+7 more)

### Community 3 - "Community 3"
Cohesion: 0.08
Nodes (19): assemble, chunkCount, chunkRequest, data, EtherGallopReport, fromBytes, index, ipv4Configured (+11 more)

### Community 4 - "Community 4"
Cohesion: 0.11
Nodes (6): Flutter, AppDelegate, SceneDelegate, RunnerTests, UIKit, XCTest

### Community 5 - "Community 5"
Cohesion: 0.20
Nodes (5): bytes, _frame, json, main, parse

### Community 6 - "Community 6"
Cohesion: 0.40
Nodes (4): MyApp, _MyAppState, _RawDhcpOptions, _RawDhcpOptionsState

### Community 7 - "Community 7"
Cohesion: 0.50
Nodes (3): EtherGallopBleClient, EtherGallopClient, _FakeEtherGallopClient

## Knowledge Gaps
- **112 isolated node(s):** `_activeDeviceId`, `_autoReconnectStarted`, `_ble`, `bluetoothStatus`, `_bluetoothStatusMessage` (+107 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 145 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **5 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `EtherGallopClient` connect `Community 7` to `Community 0`, `Community 1`?**
  _High betweenness centrality (0.105) - this node is a cross-community bridge._
- **What connects `_activeDeviceId`, `_autoReconnectStarted`, `_ble` to the rest of the system?**
  _112 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Community 0` be split into smaller, more focused modules?**
  _Cohesion score 0.03389830508474576 - nodes in this community are weakly interconnected._
- **Why does `EtherGallopReport` connect `Community 3` to `Community 0`, `Community 1`?**
  _High betweenness centrality (0.105) - this node is a cross-community bridge._
- **Should `Community 1` be split into smaller, more focused modules?**
  _Cohesion score 0.05187074829931973 - nodes in this community are weakly interconnected._
- **Why does `_FakeEtherGallopClient` connect `Community 7` to `Community 2`?**
  _High betweenness centrality (0.053) - this node is a cross-community bridge._
- **Should `Community 2` be split into smaller, more focused modules?**
  _Cohesion score 0.08333333333333333 - nodes in this community are weakly interconnected._