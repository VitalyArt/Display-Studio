# Building Display Studio

## Build the Android APK

Open [android](../android/) in Android Studio and run it on an Android 8.0+ device, or use the Gradle wrapper from the repository root. The command-line build uses JDK 17, Android SDK Platform 35 and `ANDROID_HOME` pointing to the SDK. For installation, connect a device with USB debugging enabled and authorize it for ADB.

```sh
cd android
./gradlew assembleDebug lintDebug
adb install -r build/outputs/apk/debug/DisplayStudio-debug.apk
```

The debug APK is written to `android/build/outputs/apk/debug/DisplayStudio-debug.apk`. English and Russian follow the device language.

After changing the Rust command schema, regenerate the Android snapshot from the repository root with `cargo run --quiet --bin msi-monitor -- schema > android/src/main/assets/settings.json`.

## Build

Use stable Rust, Cargo, Python 3.9+, Make and a C toolchain. Mac builds require Xcode and its command line tools. The Mac target downloads a checksum-pinned Sparkle framework.

```sh
make test
make cli
build/display-studio --demo status brightness
# Linux desktop, after installing the dependencies in docs/linux.md
make linux-deb
build/linux/display-studio-gui --demo
# Apple silicon only
make smoke render-test dmg
open "build/Display Studio.app"
```

See [Contributing](../CONTRIBUTING.md), [Security](../SECURITY.md) and the [release process](releases.md). Independent project, unaffiliated with MSI. [MIT](../LICENSE).
