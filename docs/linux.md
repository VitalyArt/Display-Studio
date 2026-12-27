# Display Studio on Linux

The Qt Quick desktop app uses the same Rust monitor library as the Mac app and CLI. The DEBs target Ubuntu 24.04 and Debian 13, including compatible derivatives. The interface follows the system language (Russian or English). The CLI uses separate profile storage and remains available as a tar archive.

## First run

1. Install the DEB for the architecture reported by `dpkg --print-architecture` using `sudo apt install ./<downloaded-file>.deb`. Start Display Studio as your normal desktop user.
2. Select **Demo** to test all seven sections without hardware. Changes to demo display values last until exit. Saved demo profiles stay separate from real displays.
3. Select **Scan** and choose a connection. Confirm the display and compare the current settings with its on-screen menu. **Refresh** reads the selected monitor again.
4. Adjust a setting, compare pending values, then choose **Apply** or press Ctrl+S. **Apply immediately**, profile activation and tray actions write directly. Open Diagnostics after a partial failure. Earlier settings may have changed.

Closing the window discards the draft and keeps automation running only when a system tray is available. Reopen from the tray or application launcher to read back the settings. With no tray, closing exits. GNOME installations may need the AppIndicator extension. Use **Quit** in the tray to stop all automation.

### Devices

- Enable DDC/CI in the display menu. The built-in driver uses the DRM connector EDID and its DDC link. The DEB loads i2c-dev and requests active-seat access only to external DRM display buses. If controls are missing, check access to the corresponding /dev/i2c-N and rescan after reconnecting. If installed, ddcutil remains available for compatibility. Docks and cables may limit available controls.
- MSI USB HID requires a data cable and access to the correct hidraw node. The experimental controller ID is 1462:3fa4. Verify the monitor before applying changes. The package does not grant unrestricted device access.
- If the display lacks a unique identity, profiles become unassigned after disconnect. Assign them manually to a known display. Rules require a unique identity. Select the monitor again after waking up.

### Profiles and automation

Save the pending settings as a profile. With no draft, the app captures current settings except input and KVM. Choose **Edit** to stage a profile, edit its settings, then return to Profiles to update it. Removing a profile removes linked rules.

Use 24-hour local time or an executable basename such as `firefox`. The app checks the current user's running executable names every 1.5 seconds while application rules are enabled. Short-lived processes, a second instance of a running program and sandbox launchers may not trigger a rule. Only the first matching enabled rule runs. Events skipped during editing or I/O are not replayed. Enable input and KVM switching explicitly per rule.

Request global shortcuts from the desktop portal in Automation. The desktop decides which keys are available. If the portal is unavailable, assign `display-studio-gui --profile 1` in the desktop keyboard settings. Use numbers 1–9 for profile positions on the currently selected display. The command requires a running instance.

### Updates

Tagged builds check GitHub Releases on startup. Diagnostics also offers a manual check. Stable and Beta track their own channels. The app downloads the selected DEB only on request, checks SHA-256 against the same release's SHA256SUMS and opens it with the desktop handler. The path remains visible for manual installation with apt. The checksum checks integrity and is not an independent publisher signature. Quit and reopen after installation. Settings are stored under the user's Qt configuration directory.

## Build

Use a current stable Rust toolchain with Cargo.lock v4 support. On Ubuntu 24.04 install the build and test dependencies with:

```sh
sudo apt install git build-essential cmake python3 pkg-config libudev-dev \
  qt6-base-dev qt6-declarative-dev qt6-wayland \
  qml6-module-qtquick qml6-module-qtquick-controls qml6-module-qtquick-layouts \
  qml6-module-qtquick-templates qml6-module-qtquick-window qml6-module-qtqml-workerscript
make linux-deb
build/linux/display-studio-gui --demo
```

Build each architecture on a matching Ubuntu 24.04 runner for the release ABI. CMake links the Rust static library. A worker thread sends JSON through `msi_request`, copies the response and releases it with `msi_free`. The QML layer only consumes model state. The package installs `/usr/bin/display-studio-gui`, an application menu entry, the icon and license. Remove with `sudo apt remove display-studio`.

## Release checks

- Run `make test linux-deb`. Run `sh linux/tests/smoke.sh /usr/bin/display-studio-gui` after installing the package. The test uses temporary settings and a demo display. With dbus-daemon, python3-gi and python3-dbus installed, run `dbus-run-session -- /usr/bin/python3 linux/tests/portal.py /usr/bin/display-studio-gui` to verify shortcut registration against a mock portal.
- On GNOME and KDE Plasma, exercise X11 and Wayland. Check the tray with and without a watcher, close and relaunch with a pending edit, test shortcuts and deny a portal request. Check that wake clears the selection.
- Test updating over the preceding DEB with saved profiles, cancelling a download, a missing checksum and a corrupt package. Verify both language variants and that the CLI still works.
- On a test monitor, record connection type, model, driver and initial brightness. Change brightness by one step, compare the on-screen menu, refresh and restore the original value. Repeat for DDC/CI and MSI USB where supported. Check disconnect and permission errors separately. Do not infer physical write support from a demo run.
