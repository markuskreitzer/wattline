# Changelog

## 1.0.1

The Apple silicon executable now targets macOS 14.0 as declared in the app bundle. Automated checks inspect the minimum macOS version in the executable and compare it with the bundle metadata.

Install using `brew install --cask markuskreitzer/tap/wattline`. For an existing Homebrew installation, quit Wattline and run `brew update` then `brew upgrade --cask wattline`.

The ARM64 ZIP is ad hoc signed without Developer ID or Apple notarization. If macOS blocks a downloaded build, use the [source installation instructions](https://github.com/markuskreitzer/wattline/tree/v1.0.1#from-source). Download the ZIP and SHA256SUMS to the same folder and run `shasum -a 256 -c SHA256SUMS` to verify the archive.

## 1.0.0

**Compatibility notice** — The 1.0.0 prebuilt ZIP requires macOS 26. Use [1.0.1 or later](https://github.com/markuskreitzer/wattline/releases/latest) for macOS 14 and 15.

Wattline puts signed battery watts and charge level in the menu bar on Apple silicon MacBooks.

- Compare adapter input, estimated Mac use and battery power, including brief battery drain while plugged in.
- Explore up to one hour of local history, plus battery health, cycle count, temperature and charger profiles.
- Choose icon, percent, time or power display. No network access, privileged helper or background login service.

**Installation**

The ARM64 ZIP contains an ad hoc signed app. It has no Apple Developer ID signature or notarization. macOS may block downloaded builds. For a local build with Apple Command Line Tools, run the following.

```sh
git clone --branch v1.0.0 --depth 1 https://github.com/markuskreitzer/wattline.git
cd wattline
make install
open "$HOME/Applications/Wattline.app"
```

See the [installation guide](https://github.com/markuskreitzer/wattline#install) for Homebrew, ZIP verification and updates.
