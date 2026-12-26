# Display Studio

[![Build](https://github.com/VitalyArt/Display-Studio/actions/workflows/check.yml/badge.svg)](https://github.com/VitalyArt/Display-Studio/actions/workflows/check.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Control external monitors from a native Mac app or the Linux command line. Each display gets its own profiles. On macOS you can also schedule a profile or activate it when an app opens.

[Website](https://vitalyart.github.io/Display-Studio/) · [Downloads](https://github.com/VitalyArt/Display-Studio/releases) · [Build](#build) · [Protocol](docs/protocol.md) · [Report an issue](https://github.com/VitalyArt/Display-Studio/issues/new/choose)

> [!WARNING]
> Experimental hardware support. USB-C testing on an MSI MAG401QR confirmed 26 of 30 reads. Physical writes and DDC/CI still need hardware verification. Start in demo mode. Keep access to the monitor controls when switching inputs.

<img src="docs/overview.png" width="490" alt="Display Studio demo with brightness, volume and three profile templates">

## Compatibility

| Connection | Controls | Requirements |
| --- | --- | --- |
| DDC/CI, multiple brands | Brightness, contrast, volume and supported inputs | Enable DDC/CI on the panel. Install [m1ddc](https://github.com/waydabber/m1ddc) on Apple silicon or [ddcutil](https://www.ddcutil.com/) with access to the relevant I²C bus on Linux. Docks and cables can limit support. |
| MSI USB HID | [30 experimental settings](docs/commands.md) including gaming, PIP/PBP and KVM | Data-capable USB connection and controller 1462:3fa4. Other models share this ID. Verify the selected device before applying changes. On Linux check permissions on its hidraw node. |
| Demo | In-memory display, no hardware writes | No monitor or DDC utility required |

Inputs depend on known codes. On Mac, input switching over DDC is limited to the experimental MAG401QR mapping. Linux also uses reported capabilities. Percentage controls use the display's reported range. Missing or unreadable features may be unavailable.

## Install

Download the matching package and SHA256SUMS from the same [release](https://github.com/VitalyArt/Display-Studio/releases). Compare the file digest using `shasum -a 256 FILE` on Mac or `sha256sum FILE` on Linux.

**macOS 14+, Apple silicon.** Copy Display Studio.app from the DMG into Applications. Builds use ad hoc signing without Apple notarization. If Gatekeeper blocks a trusted, verified download, use System Settings → Privacy & Security → Open Anyway. Never turn off Gatekeeper globally. Use **Open demo** to preview settings. English and Russian follow the system language.

The first upgrade from MSI Display requires manual installation. Quit the old app first. Saved profiles from earlier versions must be assigned to a screen in Profiles. Review existing rules before assigning. Sparkle verifies signed updates within the installed Beta or Stable channel. To change channels, install a matching DMG manually.

**Linux x86_64 or ARM64.** Extract the archive on a compatible GNU/Linux system (built on Ubuntu 24.04). Run `./display-studio --version` from that directory. The `msi-monitor` alias remains available.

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

## Build

Use stable Rust, Cargo, Python 3.9+, Make and a C toolchain. Mac builds require Xcode and its command line tools. The Mac target downloads a checksum-pinned Sparkle framework.

```sh
make test
make cli
build/display-studio --demo status brightness
# Apple silicon only
make smoke render-test dmg
open "build/Display Studio.app"
```

See [Contributing](CONTRIBUTING.md), [Security](SECURITY.md) and the [release process](docs/releases.md). Independent project, unaffiliated with MSI. [MIT](LICENSE).
