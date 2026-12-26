# Release operations

Run tests on main first. Use a dedicated Sparkle account named VitalyArt.DisplayStudio in macOS Keychain. Back up the key securely. The public key belongs in macos/Info.plist and the private key belongs only in the signing account and the SPARKLE_PRIVATE_KEY Actions secret. Restrict tag creation to trusted maintainers.

A tag is the only source of the public version. Create and push one tag on a tested commit.

```sh
git tag v0.1.0-beta.1
git push origin v0.1.0-beta.1
```

Use vX.Y.Z-beta.N or vX.Y.Z. Branches build dev versions. The numeric macOS build is the Build workflow run number plus four. Keep that counter increasing across workflow migrations. The numeric plist version omits prerelease text. Settings and the CLI show the full version.

The release job signs the DMG and XML, checks SHA-256 and publishes a complete draft. Pages rebuilds both update channels from published assets. The visible release is independent of the website deploy. If deployment fails, run Pages from main again. For a bad release, return it to draft, run Pages and issue a new tag. Never reuse a tag or replace a signed binary.

Each Linux job builds the CLI archive and a desktop DEB. Keep the filenames `Display-Studio-vVERSION-linux-amd64.deb` and `Display-Studio-vVERSION-linux-arm64.deb` in sync with the Qt updater and Pages. Include both in SHA256SUMS. CI installs and removes each package on Ubuntu 24.04 and Debian 13. Follow the [Linux validation checklist](linux.md#release-checks) before publishing.

Verify the DMG, Linux archives, downloads and both language variants. Test upgrading from the preceding beta on a disposable Mac. Confirm that Stable does not offer betas. Do not edit signed XML. When enabling display.vitalyart.ru, first bind the domain in Pages, then set its DNS-only CNAME to vitalyart.github.io. Verify HTTPS and the previous update URL before switching links.
