# Flutter previews

These images show each app screen and each main panel on iOS and Android. The test uses fixed sample data. It does not need a Bluetooth device.
The PTP preview holds elapsed time at zero so its clock image stays stable.

| View | iOS | Android |
| --- | --- | --- |
| Status screen | [Open image](ios_status.png) | [Open image](android_status.png) |
| Route screen | [Open image](ios_route.png) | [Open image](android_route.png) |
| Capture screen | [Open image](ios_capture.png) | [Open image](android_capture.png) |
| PTP screen | [Open image](ios_ptp.png) | [Open image](android_ptp.png) |
| Packet details | [Open image](ios_packet_details.png) | [Open image](android_packet_details.png) |
| Connection panel | [Open image](ios_connection.png) | [Open image](android_connection.png) |
| Connectivity panel | [Open image](ios_connectivity.png) | [Open image](android_connectivity.png) |
| Diagnostics panel | [Open image](ios_diagnostics.png) | [Open image](android_diagnostics.png) |
| LLDP panel | [Open image](ios_lldp.png) | [Open image](android_lldp.png) |
| MTR panel | [Open image](ios_mtr_panel.png) | [Open image](android_mtr_panel.png) |
| Ping panel | [Open image](ios_ping_panel.png) | [Open image](android_ping_panel.png) |

To make the images again, run:

```sh
flutter test --update-goldens tool/preview_generator_test.dart
```

The test loads Noto Sans Mono as a substitute for the system text fonts. This makes text visible in Flutter's test renderer, but text width can differ from a device. The test cannot draw native iOS platform views. The iOS tab bar and other controls from `cupertino_native_better` need a device check.
