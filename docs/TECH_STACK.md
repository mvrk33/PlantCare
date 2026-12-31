# Technology stack

Versions were checked on 31 December 2026.

## Chosen stack

| Part | Choice | Why |
|---|---|---|
| App | **Flutter 3.50**, Dart 3.14 | Installed, known, used in both sibling apps |
| State | **Riverpod 3** | As in Spendlight |
| Navigation | **go_router** | As in both apps |
| Database | **Drift** on SQLite | Typed, tested migrations, active |
| Reminders | **flutter_local_notifications** | Active, works offline |
| Photos | `image_picker`, later `camera` | Maintained by the Flutter team |
| Backup | `cryptography`, `file_picker` | Proven in Spendlight |
| AI on the phone, later | **flutter_litert** | By Google, Apache-2.0 |
| Weather, later | **Open-Meteo** | No key, free for this use |
| Identification, later | **Pl@ntNet**, user's key | 500 a day free |
| Server | **None** | Nothing in the MVP needs one |
| CI | **GitHub Actions** | Free for public repositories |

## Framework

| Criteria | Flutter | React Native with Expo | Kotlin and Compose Multiplatform |
|---|---|---|---|
| Purpose | One Dart app for both systems | One TypeScript app with native views | Shared Kotlin, shared or native UI |
| Advantages | Same drawing on both, strong offline packages, your experience, code to reuse | Large community, simple cloud builds, [an AR library kept by a company](https://raw.githubusercontent.com/ReactVision/viro/main/README.md) | Best access to Android |
| Disadvantages | **AR is weak** | New language and tools, nothing to reuse | New, smaller choice of iOS packages |
| Cost | Free | Free, [15 iOS builds free](https://expo.dev/pricing) | Free |
| Complexity here | Low | High | High |
| Android, iOS | [Android 7, iOS 15](https://docs.flutter.dev/reference/supported-platforms) | [Android 7, iOS 16.4](https://docs.expo.dev/versions/latest/) | [Android 5, iOS 14](https://kotlinlang.org/docs/multiplatform/compose-compatibility-and-versioning.html) |
| Maintenance | Google, regular releases | Meta and Expo, fast changes | JetBrains |
| **Recommendation** | **Yes** | Only if AR were the core | No |

**The one argument against Flutter is AR.** AR is the least wanted and least certain feature, and a small native module can add it later. It should not decide the framework.

## Database

| Criteria | Drift and SQLite | ObjectBox | Isar | Hive |
|---|---|---|---|---|
| Advantages | Relations, SQL, migrations, open file format | Fast | Easy | Very easy |
| Disadvantages | Generated code | [Native part has own terms](https://pub.dev/packages/objectbox) | [No stable release for 3 years](https://pub.dev/packages/isar) | [None for about 4 years](https://pub.dev/packages/hive), no relations |
| Cost, licence | Free, MIT | Free, mixed | Free | Free |
| Complexity | Medium | Medium | Low | Low |
| Android, iOS | Both | Both | Both | Both |
| Maintenance | [Release three weeks ago](https://pub.dev/packages/drift) | Active | Poor | Poor |
| **Recommendation** | **Yes** | No | No | No |

PostgreSQL is a server database and only matters if sync is built. Sync options are compared in [LOCAL_FIRST_ARCHITECTURE.md](LOCAL_FIRST_ARCHITECTURE.md).

## Running AI models

| Criteria | flutter_litert | flutter_onnxruntime | mediapipe_vision | Cloud service |
|---|---|---|---|---|
| Advantages | [By Google, uses phone hardware](https://pub.dev/packages/flutter_litert) | [Runs most models](https://pub.dev/packages/flutter_onnxruntime) | [Ready-made tasks](https://pub.dev/packages/mediapipe_vision) | Best accuracy today |
| Disadvantages | Models may need converting | Community package | Before version 1.0 | Internet, privacy, limits |
| Cost | Free | Free | Free | Free up to a limit, then paid |
| Complexity | Medium | Medium | Low | Low |
| Android, iOS | Both | Both, iOS 16 and later | Both | Both |
| Maintenance | Active | Active | Active | Depends on the provider |
| **Recommendation** | **On the phone** | Fallback | For small tests | **First step, optional** |

## 3D and AR

| Criteria | Flutter drawing (2D) | thermion | Three.js in a WebView | Native ARCore and ARKit | Unity |
|---|---|---|---|---|---|
| Advantages | No package, light, accessible | Real 3D in Flutter | Mature | Full features | Powerful |
| Disadvantages | Flat | Before version 1.0 | Two worlds to connect | Two modules, iOS hard without a Mac | Heavy, proprietary |
| Cost | Free | Free | Free | Free | Free under $200,000 |
| Complexity | Low | High | High | Very high | Very high |
| **Recommendation** | **First** | Test later | Test later | Only after a good test | No |

Details and sources are in [SPATIAL_INTELLIGENCE.md](SPATIAL_INTELLIGENCE.md).

## Packages for the MVP

Kept few on purpose: `flutter_riverpod`, `go_router`, `drift`, `drift_dev`, `build_runner`, `sqlite3`, `path_provider`, `path`, `uuid`, `intl`, `image_picker`, `image`, `flutter_local_notifications`, `timezone`, `file_picker`, `share_plus`, `cryptography`, `archive`, `flutter_lints`.

Versions and licences are fixed when the project is created, with the licence check in CI from the first commit. `flutter_local_notifications` 23 [needs compileSdk 37 and Android Gradle plugin 9.1.1](https://pub.dev/packages/flutter_local_notifications).

## On this computer

| Tool | State on 31 December 2026 |
|---|---|
| Git, GitHub CLI, Node, Python | Installed |
| Flutter 3.50.4 | Installed |
| Java and `adb` | Not on the path. Android Studio may include them. To check with `flutter doctor` before the first build |

## Cost

| Item | Cost |
|---|---|
| Development, CI, GitHub releases, F-Droid | Free |
| Google Play | [25 USD once](https://support.google.com/googleplay/android-developer/answer/6112435?hl=en), if no account exists yet |
| Apple | [99 USD a year](https://developer.apple.com/programs/enroll/), only when iOS is released, plus access to an iPhone |
| Servers | None planned |
