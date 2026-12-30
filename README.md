# Display Studio

[![Build](https://github.com/VitalyArt/Display-Studio/actions/workflows/check.yml/badge.svg)](https://github.com/VitalyArt/Display-Studio/actions/workflows/check.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

**Control your MSI monitor from your Mac, Linux computer or Android device.** Turn down the brightness for late-night work, preview a crosshair for a game or save your favorite settings as a profile.

[Download Display Studio](https://vitalyart.github.io/Display-Studio/#download) · [See the features](https://vitalyart.github.io/Display-Studio/) · [User guide](docs/usage.md) · [Report an issue](https://github.com/VitalyArt/Display-Studio/issues/new/choose)

<img src="docs/overview.png" width="490" alt="Display Studio demo with brightness, volume and three profile templates">

## What can I change on my MSI monitor?

- **Picture and sound.** Adjust brightness, contrast, color and volume. Use the simulated preview to compare picture settings before applying them.
- **Gaming.** Try different crosshairs, game modes and response times.
- **Two computers, one screen.** Show two sources side by side or place one in a small window over the other. On models with a KVM switch, you can also switch your keyboard and mouse between computers.
- **Profiles.** Save settings for work and gaming. On Mac and Linux, you can apply a profile automatically when you open an app.

Available controls depend on your model, firmware and connection. For MSI features, connect the monitor’s upstream USB port with a cable that carries data. You may need a separate USB cable even if you already have a picture over HDMI or DisplayPort.

> [!IMPORTANT]
> Hardware support is experimental. On an MSI MAG401QR (V51) connected to a Mac via USB-C, USB HID readback confirmed PBP on/off and both layout settings. A [V52 report](https://github.com/VitalyArt/Display-Studio/issues/16) also confirms brightness and PBP writes via USB-B. Try the demo first and keep the monitor’s buttons within reach when switching inputs.

## What if I have another brand?

You may still be able to adjust brightness, contrast, color and volume. On Mac and Linux, turn on **DDC/CI** in your monitor’s menu. This lets your computer send settings through the video cable. If the display doesn’t appear, try connecting it directly without a dock. DDC/CI still needs hardware testing.

## Download and install

Choose your file from the [downloads page](https://vitalyart.github.io/Display-Studio/#download).

| Device | How to install |
| --- | --- |
| Mac with Apple silicon and macOS 14 or later | Open the DMG and drag Display Studio into Applications. The app isn't notarized by Apple. If macOS blocks it, follow the [verification and installation steps](docs/usage.md#installation-and-upgrades). |
| Ubuntu 24.04 or Debian 13 | Download the DEB for your processor (amd64 or arm64). Follow the [Linux guide](docs/linux.md) for installation and monitor access. |
| Android 8.0 or later | Open the APK and tap **Install**. If you're upgrading from the old debug beta, [back up your settings first](docs/usage.md#installation-and-upgrades). |

On Android, your device needs USB host support to connect to an MSI monitor. Other monitors require a [special DDC/CI adapter](docs/usage.md#using-the-android-app). Hardware control on Android is still untested.

<img src="site/android-overview-en.png" width="30%" alt="Android overview and profiles"> <img src="site/android-picture-en.png" width="30%" alt="Picture comparison on Android"> <img src="site/android-gaming-en.png" width="30%" alt="Android gaming controls">

## Try it for the first time

1. Choose **Open demo** (**Demo** on Linux) to explore the controls without changing your monitor.
2. Connect your monitor, choose **Scan** and select your display. On Android, allow USB access when prompted.
3. Compare the readings with the monitor’s own menu. If a setting is missing, try refreshing after changing the picture preset.
4. Make a small adjustment and apply it with **⌘S** on Mac, **Ctrl+S** on Linux or **Apply** on Android. Refresh to check the result.

See the [user guide](docs/usage.md) for profiles, schedules and troubleshooting.

## More resources

[Command-line guide](docs/cli.md) · [Build from source](docs/development.md) · [Monitor protocol](docs/protocol.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md)

Display Studio is an independent project and is not affiliated with MSI. [MIT License](LICENSE)
