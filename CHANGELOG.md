# Changelog

## 1.0.0

Wattline puts signed battery watts and charge level in the menu bar on Apple silicon MacBooks running macOS 14 or later.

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
