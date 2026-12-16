# Flutter for webOS

Flutter-webOS is an extension to the Flutter SDK for developing Flutter applications for webOS. 

It provides the necessary tools and libraries to build, package, and run Flutter apps on webOS-powered devices.


## Quick Start 

```
flutter-webos doctor -v
flutter-webos precache -f
flutter-webos devices 

flutter-webos create --platforms webos helloworld
helloworld$ flutter-webos build webos --release
helloworld$ flutter-webos run -d <your_device_id>
```

For detailed installation steps, please refer to the instructions below.

## Supported Versions

| Flutter | Target | webOS NDK |
|---------|--------|-----------|
| 3.47.9 | webOS 26 | 11.4.0 |
| 3.47.9 | webOS 27 | 12.0.0, 12.1.0 |

Upgrading from 3.38.10 (NDK 11.2.0): install a supported NDK, set `WEBOS_FLUTTER_NDK_ENV` to it, then run `flutter-webos precache -f`. See [Upgrading from 3.38.10](./doc/getting-started.md#4-upgrading-from-33810).

## Required Installations

[Getting Started with Flutter for webOS](./doc/getting-started.md)
- Flutter-webOS CLI
- Flutter-webOS SDK
- webOS NDK

## License
This project is licensed under the [LICENSE](./LICENSE) file.

