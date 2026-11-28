# EtherGallop

Flutter companion app for the EtherGallop ESP32-S3 network tester. The iOS app
uses the bundle identifier `horse.ip.ethergallop`; its dashboard adapts between
iPhone and iPad layouts.

## MVP

- Connect to the `EtherGallop` BLE peripheral and reconnect to the last tester.
- View Ethernet link, DHCPv4 lease, IP diagnostics, and LLDP neighbor details.
- Request a `netdiag` pass from the tester.
- Receive both direct JSON reports and chunked BLE report transfers.

See [the firmware handover](docs/handover-docs.md) for the BLE/GATT contract.

## Run on iOS

1. Install Flutter and Xcode, then open `ios/Runner.xcworkspace` in Xcode or run
   `flutter run` with an iPhone or iPad selected.
2. Power on an EtherGallop tester and allow Bluetooth access when prompted.
3. On first use, tap **Find tester**, then select the nearby tester. Later
   launches reconnect to the last selected tester.

The current firmware passkey `123456` is for internal bring-up only. Do not
release this app for production until the firmware uses per-device secure
provisioning.
