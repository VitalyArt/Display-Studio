# MSI MAG401QR protocol notes

The [Gaming Intelligence x64 installer](https://download-2.msi.com/uti_exe/monitor/Gaming-Intelligence-x64.zip) for version 0.1.4.11 was extracted on macOS without running it. The ZIP matched the [WinGet manifest](https://github.com/microsoft/winget-pkgs/blob/master/manifests/m/MSI/GamingIntelligence/0.1.4.11/MSI.GamingIntelligence.installer.yaml). The download may change.

|File|SHA-256|
|---|---|
|Gaming-Intelligence-x64.zip|06eeaa63fd1ca514ba61e5874a93130dccca9eb5f4c7b96fd42462069948bb91|
|MonitorControlLibrary.dll|bf25fadfbbd12339d9c073774711196e5fb648368d92765451629b46e8c4470c|
|GamingIntelligence.exe|715b2bffa1faecff61e81d78a63c798cfaee154eadf8b85de519f8152a583d71|

## Findings

MonitorControlLibrary.dll assigns enum values 91 and 153 to MAG401QR and MAG401QR20. These are internal model IDs. Nuvoton maps CommandType entries to byte arrays. SetCommandValue encodes ordinary settings as decimal digits. Composite operations use other formats.

The [30 entries](commands.md) have matching read and write templates. They span multiple models, so firmware support remains uncertain. MPRT can block brightness and response changes and disable Adaptive Sync, HDCR, PIP/PBP and AI Vision. The core skips conflicting motion requests. The separate USB-B and USB-C masks in MAG401QR20 are unimplemented.

## Experimental transport

USB HID 1462:3fa4 uses 64-byte frames with report ID 01, ASCII, CR and zero padding. PID 3fa3 is excluded. Compare [msigd](https://github.com/couriersud/msigd/tree/master/src) for packet and acknowledgment conventions. Check source routing, especially PIPSource 00620 and PBPSource 00610, against the panel.

|Operation|Payload before CR|
|---|---|
|Read brightness|5800400|
|Value or write of 37|5b00400037|
|Expected acknowledgment|5600+|

The core reads first, validates replies and reads back after writing. An interrupted write is never automatically retried. A readback does not confirm a visible effect.

All DDC/CI drivers use hex VCP codes 10, 12, 16, 18, 1A and 62 for brightness, contrast, red, green, blue and volume. Desktop drivers also support input (60) when the mapping is known. Linux uses the DRM connector’s DDC bus at seven-bit address 0x37. Android uses the same Get/Set VCP messages through an I²C-Tiny-USB bridge, checking the EDID at 0x50 before writes. Both validate reply length, checksum, echoed code, result and range, and read back changes. The experimental MAG401QR map uses decimal 17, 18, 15 and 27 for HDMI 1, HDMI 2, DP and USB-C. Other displays require an input list. Channel selection is manual.

## Reproduce the comparison

Extract the verified ZIP separately. The following commands assume the listed installer version and a clean temporary directory.

```sh
innoextract -d /tmp/gi-check -I app/MonitorControlLibrary.dll /path/to/setup.exe
python3 -m venv /tmp/gi-venv
/tmp/gi-venv/bin/pip install dnfile==0.18.0 dncil==1.0.2
cargo build --release --locked
target/release/msi-monitor schema | /tmp/gi-venv/bin/python research/check.py /tmp/gi-check/app/MonitorControlLibrary.dll
```

No MSI binaries are included.

## Previous checks

|Setup|Observation|
|---|---|
|Mac M1 demo|Brightness 50 → 37, readback 37 on an earlier 28-setting build|
|Linux ARM64 Alpine demo|Brightness 42, saved profile 45|
|Linux x86-64 Alpine under QEMU|CLI brightness 42|
|Mac and MAG401QR via USB-C|26 of 30 reads. Timeouts for ai-vision, crosshair-color and volume. Unrecognized night reply. PBP writes verified separately on V51 by HID readback. DDC/CI, sleep and reconnection remain unverified.|
|Linux hardware|Pending|

Record OS, firmware, cable, transport and on-screen menu readings. Read brightness first. If it matches, test one step and restore the original setting. Only test routing if you have physical access to the monitor controls.

## PBP on MAG401QR

Read `00600` values `002` and `003` as PBP. Only write `002` to enable PBP or `000` to disable it. Once PBP is active, read or write `006=0` separately (`000` for Mode 1, `001` for Mode 2). V51 can return a NUL in place of the last digit while PBP is off or switching.

V51 returned `002` for layout `000` and `003` for layout `001`. The [V52 report](https://github.com/VitalyArt/Display-Studio/issues/16) observed the opposite mapping. Avoid inferring the layout from the combined state. macOS reported 3440 × 1440 throughout the V51 test, so the window sizes remain unverified.
