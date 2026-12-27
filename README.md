# Display Studio

[![Build](https://github.com/VitalyArt/Display-Studio/actions/workflows/check.yml/badge.svg)](https://github.com/VitalyArt/Display-Studio/actions/workflows/check.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Control external monitors on **macOS, Linux and Android**. Preview picture settings, adjust volume and save profiles for each display. Desktop apps also support application-triggered profiles and a command-line interface.

[Website](https://vitalyart.github.io/Display-Studio/) · [Downloads](https://github.com/VitalyArt/Display-Studio/releases) · [Android APK](https://vitalyart.github.io/Display-Studio/#android) · [Linux guide](docs/linux.md) · [Build](#build) · [Protocol](docs/protocol.md) · [Report an issue](https://github.com/VitalyArt/Display-Studio/issues/new/choose)

> [!WARNING]
> Experimental hardware support. USB-C testing on a Mac with an MSI MAG401QR confirmed 26 of 30 reads. Physical writes and DDC/CI still need hardware verification. Start in demo mode. Keep access to the monitor controls when switching inputs.

<img src="docs/overview.png" width="490" alt="Display Studio demo with brightness, volume and three profile templates">

## Compatibility

| Connection | Controls | Requirements |
| --- | --- | --- |
| DDC/CI, multiple brands | Brightness, contrast, RGB gain, volume and supported inputs | Enable DDC/CI on the panel. The Apple silicon app includes [m1ddc](https://github.com/waydabber/m1ddc). The standalone Mac CLI needs a separate copy. Linux includes an i2c-dev driver and can also use an existing ddcutil installation. Docks and cables can limit support. |
| MSI USB HID | [30 experimental settings](docs/commands.md) including gaming, PIP/PBP and KVM | Data-capable USB connection and controller 1462:3fa4. Other models share this ID. Verify the selected device before applying changes. On Linux check permissions on its hidraw node. |
| Android 8.0+ | Experimental DDC/CI, MSI USB HID and demo mode | USB host with an I²C-Tiny-USB DDC adapter or an MSI data cable. Android hardware testing is pending. |
| Demo | In-memory display, no hardware writes | No monitor or DDC utility required |

The desktop apps probe settings when you select a display. Controls appear after successful reads, so changing a preset may require a refresh. Overview matches the connection to a system screen and uses its current aspect ratio. Unmatched displays default to 16:9. Demo uses 3440 × 1440.

Inputs depend on known codes. On Mac, input switching over DDC is limited to the experimental MAG401QR mapping. Linux also uses reported capabilities. Percentage controls use the display's reported range. Missing or unreadable features may be unavailable.

## Install

**Android 8.0+.** [Download the signed APK](https://vitalyart.github.io/Display-Studio/#android) and compare its SHA-256 with SHA256SUMS in the same release. If upgrading from the old debug beta, save your settings first. You may need to uninstall that build, which removes local data. Open the file on your device and tap **Install**. You can also [build the APK](#build-the-android-apk) or run the Android Studio project directly.

**Desktop packages.** Download the matching package and SHA256SUMS from the same [release](https://github.com/VitalyArt/Display-Studio/releases). Compare the file digest using `shasum -a 256 FILE` on Mac or `sha256sum FILE` on Linux.

**macOS 14+, Apple silicon.** Copy Display Studio.app from the DMG into Applications. Builds use ad hoc signing without Apple notarization. If Gatekeeper blocks a trusted, verified download, use System Settings → Privacy & Security → Open Anyway. Never turn off Gatekeeper globally. Use **Open demo** to preview settings. English and Russian follow the system language.

The first upgrade from MSI Display requires manual installation. Quit the old app first. Saved profiles from earlier versions must be assigned to a screen in Profiles. Review existing rules before assigning. Sparkle verifies signed updates within the installed Beta or Stable channel. To change channels, install a matching DMG manually.

**Linux desktop.** Use the DEB for Ubuntu 24.04 or Debian 13 on amd64 or arm64. Check your architecture with `dpkg --print-architecture`. Install the downloaded package with `sudo apt install ./Display-Studio-vVERSION-linux-ARCH.deb`, replacing VERSION and ARCH with the downloaded filename components. Launch **Display Studio** from the applications menu or run `display-studio-gui --demo`. See the [Linux guide](docs/linux.md) for building, access, shortcuts and updates.

**Linux CLI (x86_64 or ARM64).** Extract the archive on a compatible GNU/Linux system (built on Ubuntu 24.04). Run `./display-studio --version` from that directory. The `msi-monitor` alias remains available.

## Using the Android app

<img src="site/android-overview-en.png" width="30%" alt="Android overview and profiles"> <img src="site/android-picture-en.png" width="30%" alt="Picture comparison on Android"> <img src="site/android-gaming-en.png" width="30%" alt="Android gaming controls">

Choose **Open demo** to explore all 30 settings without hardware. To connect MSI HID, plug its upstream USB data port into an Android device with USB host support. Tap **Scan**, select the MSI controller (`1462:3fa4`) and grant USB access. Compare the readings with the monitor menu.

For **Android DDC/CI**, use a USB host device and an I²C-Tiny-USB adapter (`0403:c631` or `1c40:0534`) connected to the monitor’s DDC bus. Select the adapter and grant USB permission. An ordinary USB-C video cable or HDMI dongle alone does not provide this interface. No separate software or root access is required. The driver requires a readable EDID and supports brightness, contrast, RGB gain and volume. Profiles for this connection are session-only because adapter serials do not identify the panel.

- **Overview** gives quick access to brightness, volume and profiles.
- **Picture** shows a simulated preview. Drag the divider to compare edits with the current settings.
- **Gaming** lets you preview crosshairs, choose game modes and adjust response time.
- **Inputs & sound** covers volume, PIP/PBP, video input and KVM. Source and KVM changes require confirmation.
- **More** opens **Profiles**, **Automation** and **Diagnostics**. It also contains refresh and **Apply immediately**.

Tap **Apply** to send pending edits. The app checks each value and stops the batch on a failed write. Check **Diagnostics** and refresh before retrying.

Save a template or edited settings under a new or existing name. Demo profiles are separate. USB profiles use the reported serial number. Without one, profiles last only for the current session. Enable daily schedules after selecting a display. They run while the app is visible, skip pending edits and exclude input and KVM.

## Using the Linux app

Choose **Demo** to explore the controls without a monitor. For a connected monitor, choose **Scan**, select the connection and compare the readings with the monitor’s on-screen menu. Edit a setting and press **Ctrl+S** to apply it. Use **Refresh** to read the values back.

Save a profile to reuse settings for that display. In **Automation**, choose a local time or an application name such as `firefox` to activate a profile. With a system tray, closing the window keeps rules running. Choose **Quit** from the tray to stop them. Without a tray, closing the window exits the app.

## Using the Mac app

Scan for displays and choose a connection. Read the values and compare them with the monitor menu. The main window previews changes until you apply them with ⌘S. Menu bar actions, profiles, rules and optional automatic mode send commands immediately. A failed operation can leave earlier edits applied. Check Diagnostics and refresh before retrying.

Keep the app running and select the target screen for automation. Only the first matching rule runs. Input and KVM changes require explicit permission per rule. Skipped events are not replayed. After sleep, select the screen again. Automatic rules require a unique device identity. Demo profiles are separate.

## Command line

```sh
./display-studio list
./display-studio schema
./display-studio --demo status
./display-studio --demo set brightness=37 contrast=60
./display-studio --demo profile save Work brightness=45
./display-studio --demo profile apply Work
./display-studio --device 'ID_FROM_LIST' status brightness
```

Each demo process starts fresh. Use the current device ID for physical commands. Profiles persist under `$XDG_CONFIG_HOME/msi-monitor` or `~/.config/msi-monitor`. The original profiles.json stays intact. Run `profile list` without a target to see unassigned profiles, then `--device ID profile assign NAME` to migrate one. Saving a name again replaces it for that display.

JSON responses separate values, errors, unconfirmed writes and skipped commands. Exit codes are 0 for success, 1 for invalid requests or connection failures and 2 for partial errors or uncertain writes.

## Build the Android APK

Open [android](android/) in Android Studio and run it on an Android 8.0+ device, or use the Gradle wrapper from the repository root. The command-line build uses JDK 17, Android SDK Platform 35 and `ANDROID_HOME` pointing to the SDK. For installation, connect a device with USB debugging enabled and authorize it for ADB.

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

See [Contributing](CONTRIBUTING.md), [Security](SECURITY.md) and the [release process](docs/releases.md). Independent project, unaffiliated with MSI. [MIT](LICENSE).
