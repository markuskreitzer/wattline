# Wattline

[![CI](https://github.com/markuskreitzer/wattline/actions/workflows/ci.yml/badge.svg)](https://github.com/markuskreitzer/wattline/actions/workflows/ci.yml)
[![Quality](https://github.com/markuskreitzer/wattline/actions/workflows/quality.yml/badge.svg)](https://github.com/markuskreitzer/wattline/actions/workflows/quality.yml)
[Releases](https://github.com/markuskreitzer/wattline/releases) · [MIT license](LICENSE) · [Agent guide](AGENTS.md)

A native macOS menu bar monitor for Apple silicon MacBooks. See how much power reaches your Mac, how much it uses, and how much actually goes into the battery.

<p align="center">
  <a href="docs/screenshots/Power.png"><img src="docs/screenshots/Power.png" width="32%" alt="Power view with a five-minute graph and a 15.2 W charging rate"></a>
  <a href="docs/screenshots/Health.png"><img src="docs/screenshots/Health.png" width="32%" alt="Health view showing cycle count, current capacity, and pack records"></a>
  <a href="docs/screenshots/Charger.png"><img src="docs/screenshots/Charger.png" width="32%" alt="Charger view showing the selected 12 V, 2.5 A profile"></a>
</p>

In the Power screenshot, a 30 W charger delivers **28.9 W**. The Mac uses **13.7 W**, leaving **15.2 W** for the battery. The dip below zero shows a moment when the battery supplied extra power even though the charger stayed connected.

## Install

Wattline requires an Apple silicon MacBook running macOS 14 or later. The first release is ad hoc signed. Downloaded copies may be blocked by Gatekeeper because they have no Developer ID signature or Apple notarization. Building locally is the recommended path if that happens.

### From source

Install [Apple Command Line Tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/) with `xcode-select --install` if needed. Run these commands after installation completes.

```sh
git clone https://github.com/markuskreitzer/wattline.git
cd wattline
make install
open "$HOME/Applications/Wattline.app"
```

To update, quit Wattline and run `git pull --ff-only` and `make install` in the checkout. To remove it, quit and run `make uninstall`. Set `APP_DIR` to select another installation directory for both commands. Preferences are preserved.

### Homebrew

The [personal tap](https://github.com/markuskreitzer/homebrew-tap) distributes the same ARM64 ZIP as GitHub Releases.

```sh
brew install --cask markuskreitzer/tap/wattline
open /Applications/Wattline.app
```

Quit before running `brew upgrade --cask wattline` or `brew uninstall --cask wattline`. Homebrew handles upgrades on request. Wattline contains no in-app updater.

### Release ZIP

Download the ARM64 ZIP and `SHA256SUMS` from the [same release](https://github.com/markuskreitzer/wattline/releases/latest). In their download directory, run `shasum -a 256 -c SHA256SUMS`. Extract the verified ZIP and move Wattline.app to Applications. To update, quit and replace that copy. Use a single installation method at a time.

The app runs in the menu bar. To start it at login, add the installed app in System Settings under General → Login Items. It leaves the built-in battery indicator and charging settings alone.

## Using Wattline

- **Click** the battery icon to open the panel. **Right-click** to toggle watts alongside the percentage.
- **Power** lets you graph Input, Mac use, or Battery over one minute to one hour. Positive battery watts mean charging. Negative watts mean discharging.
- **Health** shows Apple's maximum capacity estimate, charge cycles, remaining and full capacities, and temperature records.
- **Charger** shows the selected voltage and current, other available profiles, actual input readings, and the independent system power meter.
- **Gear menu** offers an icon-only display, percent, percent with watts, or percent with time.

## How the readings work

Wattline reads battery voltage and current through AppleSMC and multiplies them to get signed battery power. It estimates Mac use by subtracting that power from adapter input. The Charger view also shows an independent system reading, which can differ as the sensors update at different times.

The panel samples every two seconds while open and about every twelve seconds while closed. The top readings use a short average. The graph shows individual samples. The charge trend uses up to fifteen minutes of capacity readings. Time to full or empty comes from the controller and can change with workload.

Sensor availability varies across Macs and macOS versions. Wattline falls back to macOS telemetry when direct readings are unavailable. See the [measurement guide](docs/guide.txt) for details.

## Privacy

Wattline reads hardware data locally. It makes no network requests, installs no privileged helper, and keeps up to one hour of graph history in memory. Only your menu bar display preference persists across launches.

## Development

| Command | Result |
| --- | --- |
| `make build` or `make run` | Build in `build/` or build and launch |
| `make test` | Test simulated sensor data and the app installation lifecycle |
| `make hardware` | Check live readings on an actual MacBook |
| `make format` and `make quality` | Format Swift and check Swift, C, plist and shell files |
| `make ci` | Run quality checks, tests and ZIP verification |
| `make package` | Produce an ARM64 archive and SHA-256 manifest in `dist/` |
| `make clean` | Remove local build products |

GitHub Actions tests pushes to main and pull requests on an ARM64 macOS runner. A matching version tag publishes the checked ZIP and checksums. See [AGENTS.md](AGENTS.md) for release instructions and [CHANGELOG.md](CHANGELOG.md) for release notes.

## License

Wattline is available under the [MIT license](LICENSE). The [BatteryBar notice](BatteryBar-LICENSE.txt) accompanies the adapted registry code and every app bundle.

## Credits

The [Omarchy power panel](https://github.com/omacom/omarchy/tree/quattro/shell/plugins/panels/power) inspired the interface. The registry reader adapts code from Isaac Olson’s [BatteryBar](https://github.com/isolson/BatteryBar/blob/3d1f06e57afe92d444d15ab2ec1239fe1a01de3d/BatteryBar/Model/BatteryService.swift) under its [MIT license](BatteryBar-LICENSE.txt). The [macOS 27 battery notes](https://github.com/XBTDMT/xbt-battery/blob/main/docs/MACOS-27.md) and [Apple silicon sensor reference](https://github.com/sebhildebrandt/macos-smc/blob/main/docs/smc-keys.md) document the hardware interfaces.
