# Report v3 inputs

The firmware repository at revision `299b50e` owns the schema and test vectors. Copy `protocol/report.proto` and `docs/refactor/fixtures/report-v3.json` unchanged into this repository at `protocol/report.proto` and `test/fixtures/report-v3.json`. The JSON contains test frames and expectations only. The [wire contract](../docs/refactor/specs/report-v3.md) defines the BLE framing.

| Input | SHA-256 |
| --- | --- |
| report.proto | `e96f80341469501573dbdc9b32bf0e1de8bcce8be1eb495918abeebf85ac04f8` |
| report-v3.json | `d88e184197ae779deac75fae430b62f28bbeb7da4fa4ccb5675a954431fe877e` |

## Regeneration

Use protoc 37.0 and Dart protoc_plugin 25.1.0 from the Flutter app root. Keep generated files separate from handwritten code. Check in both inputs, generated Dart files and the lockfile together.

```sh
flutter pub get
dart pub global activate protoc_plugin 25.1.0
export PATH="$HOME/.pub-cache/bin:$PATH"
shasum -a 256 protocol/report.proto test/fixtures/report-v3.json
protoc -I protocol --dart_out=lib/data/ble/generated protocol/report.proto
flutter test test/data/ble/report_transfer_test.dart test/domain/ethergallop_report_test.dart
```

Check any changed hashes against the firmware release and review the [matched-pair migration plan](../docs/refactor/plan.md) before upgrading.
