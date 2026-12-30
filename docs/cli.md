# Display Studio command line

**Linux CLI (x86_64 or ARM64).** Extract the archive on a compatible GNU/Linux system (built on Ubuntu 24.04). Run `./display-studio --version` from that directory. The `msi-monitor` alias remains available.

**macOS (Apple silicon).** Build the standalone tool with `make cli` and run the examples from the `build` directory. For DDC/CI, install [m1ddc](https://github.com/waydabber/m1ddc) separately. The Mac app bundles its own copy.

## Examples

Start with the demo. Before sending changes to a physical display, confirm its identity and compare readings with the monitor menu.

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

For MAG401QR over USB HID, use `set pip=2` to enable PBP. Then use `set pbp-layout=0` (Mode 1) or `set pbp-layout=1` (Mode 2). Use `set pip=0` to return to a single picture. Switching modes can briefly interrupt video.
