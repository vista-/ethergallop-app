# EtherGallop

Flutter companion for the EtherGallop ESP32-S3 network tester on iOS and Android. The app reconnects to the saved tester, displays live IPv4 and IPv6 diagnostics, runs Ping and MTR, inspects captured packets, shows PTP observations and installs firmware updates.

**Requires matching Report v3 firmware.** The app subscribes to binary Protobuf sections. A legacy JSON tester requires the previous app. To migrate over BLE, install v3 firmware with the old app before switching apps. Keep both versions and serial recovery available. See the [rollout and recovery plan](docs/refactor/plan.md).

## Development

Use Flutter with Xcode for iOS or the Android SDK for Android. The Dart bindings are checked in. Normal builds need no Protobuf generator.

```sh
flutter pub get
flutter analyze
flutter test
flutter test tool/preview_generator_test.dart
flutter run
```

See the [feature specifications](docs/refactor/plan.md#what-must-survive), [protocol inputs](protocol/README.md) and [platform previews](docs/previews/README.md). The app lives under `lib/app`, transport under `lib/data/ble`, device data and packet decoding under `lib/domain`, and screens, controllers and exports under `lib/features`.

## Connect

Power on a supported tester. Allow Bluetooth access, tap **Find tester**, select the tester and complete the OS pairing prompt. The app remembers the last compatible tester. Disconnect forgets that selection. The OS manages Bluetooth bonds.

### [Live tester status](docs/specs/live-activities.md)

Open EtherGallop with Bluetooth enabled. The saved tester can reconnect while the screen is locked. After 30 minutes offline, monitoring pauses until the next foreground visit. Tap **Disconnect** to stop and forget the tester immediately. Reopen the app after a force quit, restart or system termination.

On iOS 16.1 or later, allow Live Activities for the Lock Screen card. On supported iPhones, hold the Dynamic Island to see both IP addresses. Tap the activity to open EtherGallop. iOS decides when the app can wake, so the card may stay paused until the next wake. On Android, allow notifications for the ongoing tester card. Android controls the status bar icon color.

On the iOS Lock Screen, green IPv4 and IPv6 pills mean the tester has an address for that family. Grey pills mean no address. Each Internet ping shows its own result or an em dash when the address is missing.

The overall light turns yellow while reconnecting or testing. Green means at least one IPv4 ping reply from 1.1.1.1. Red and a dark orange gradient indicate a link, DHCP or ping problem. The app reports a DHCP timeout after eight seconds without an IPv4 lease and updates when a lease arrives. IPv6 has its own indicator.

The current firmware passkey `123456` is for internal bring-up only. Do not
release this app for production until the firmware uses per-device secure
provisioning.
