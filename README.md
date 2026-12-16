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

The current firmware passkey `123456` is for internal bring-up only. Do not
release this app for production until the firmware uses per-device secure
provisioning.
